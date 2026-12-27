import { Buffer } from "node:buffer";
import { readFileSync, realpathSync, statSync } from "node:fs";
import { dirname, join } from "node:path";
import { pathToFileURL } from "node:url";
import type {
  ExtensionAPI,
  SlashCommandInfo,
  parseFrontmatter,
} from "@earendil-works/pi-coding-agent";

// A file on disk is not sufficient: Pi may have excluded or shadowed it.
function selected(
  commands: SlashCommandInfo[],
  name: string,
  source: "prompt" | "skill",
  path: string,
) {
  const matches = commands.filter((command) => command.name === name);
  if (matches.length !== 1 || matches[0].source !== source) return false;
  const info = matches[0].sourceInfo;
  return (
    info.scope === "user" && info.origin === "top-level" && info.path === path
  );
}

function readBundled(path: string) {
  // Reject redirects in both the leaf and its parent directories.
  if (realpathSync(path) !== path || !statSync(path).isFile())
    throw new Error("Not a bundled file");
  return readFileSync(path, "utf8");
}

export async function registerExpander(
  pi: ExtensionAPI,
  agentDir: string,
  coreDir: string,
  parse: typeof parseFrontmatter,
) {
  const root = realpathSync(agentDir);
  // Pi 1.10 ships these helpers but doesn't re-export them from the package root.
  const { parseCommandArgs, substituteArgs } = await import(
    pathToFileURL(join(coreDir, "prompt-templates.js")).href
  );
  const { BUILTIN_SLASH_COMMANDS } = await import(
    pathToFileURL(join(coreDir, "slash-commands.js")).href
  );
  const reserved = new Set(
    BUILTIN_SLASH_COMMANDS.map(({ name }: { name: string }) => name),
  );

  pi.on("input", (event, ctx) => {
    const pass = { action: "continue" } as const;
    if (event.source === "extension") return pass;
    const match = /^\/([^\s/\\:\0]+)(?:\s+([\s\S]*))?$/.exec(event.text);
    if (!match || reserved.has(match[1])) return pass;
    const [, name, raw = ""] = match;
    const commands = pi.getCommands();
    const template = join(root, "prompts", `${name}.md`);
    if (!selected(commands, name, "prompt", template)) return pass;

    function stop(message: string) {
      if (ctx.hasUI) ctx.ui.notify(message, "warning");
      return { action: "handled" } as const;
    }

    try {
      const { body } = parse(readBundled(template));
      const args: string[] = parseCommandArgs(raw);

      // Parse the template's leading directives before substituting anything. Neither
      // argument text nor included Markdown is ever scanned for more directives.
      const lines = body.split("\n");
      const parts: string[] = [];
      let i = 0;
      while (lines[i]?.startsWith("/skill:")) {
        const directive = /^\/skill:([a-z0-9][a-z0-9-]*)(?:[ \t]+(.*))?$/.exec(
          lines[i++],
        );
        if (!directive) return stop("Expected a literal bundled skill name.");
        const [, skill, request = ""] = directive;
        const path = join(root, "skills", skill, "SKILL.md");
        if (!selected(commands, `skill:${skill}`, "skill", path)) {
          return stop(`No unique bundled skill selected for ${skill}.`);
        }
        const doc = parse(readBundled(path));
        if (doc.frontmatter.name !== skill || !doc.body.trim()) {
          return stop(`Skill ${skill} is not available for text inclusion.`);
        }
        parts.push(
          `<skill name="${skill}" location="${path}">\nReferences are relative to ${dirname(path)}.\n\n${doc.body.trim()}\n</skill>`,
        );
        if (request) parts.push(substituteArgs(request, args));
      }
      // The join below already inserts a paragraph break.
      if (lines[i] === "") i++;
      const rest = lines.slice(i).join("\n");
      if (rest) parts.push(substituteArgs(rest, args));
      return {
        action: "transform",
        text: parts.join("\n\n"),
        images: event.images,
      };
    } catch {
      // File and YAML errors can quote private file contents. Never echo them.
      return stop(
        "Cannot read or parse the bundled prompt or one of its skills.",
      );
    }
  });
}
