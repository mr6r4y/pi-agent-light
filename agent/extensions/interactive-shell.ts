/*
 * Persistent interactive terminal support for Pi, backed by tmux.
 *
 * The `interactive_shell` tool can discover the tmux server inherited by Pi,
 * use an existing pane, create a detached pane, send literal text or tmux key
 * names, capture the terminal, run finite shell commands, and close panes that
 * this extension created.
 *
 * Pane targets accept tmux syntax plus the user-facing `p%N` alias (`p%3`
 * maps to tmux pane ID `%3`). The pane hosting Pi is never writable through
 * this tool.
 */

import { randomBytes } from "node:crypto";
import { mkdtemp, rm, stat, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { basename, join, resolve } from "node:path";
import { setTimeout as delay } from "node:timers/promises";
import {
	DEFAULT_MAX_BYTES,
	DEFAULT_MAX_LINES,
	formatSize,
	truncateHead,
	truncateTail,
	type ExtensionAPI,
} from "@earendil-works/pi-coding-agent";
import { StringEnum } from "@earendil-works/pi-ai";
import { type Static, Type } from "typebox";

const FIELD_SEPARATOR = "\u001f";
const OWNER_OPTION = "@pi_interactive_shell_owner";
const OWNER_PREFIX = "pi-interactive-shell:";
const MAX_CAPTURE_LINES = 2000;
const DEFAULT_CAPTURE_LINES = 80;
const DEFAULT_WAIT_MS = 300;
const DEFAULT_RUN_TIMEOUT_MS = 30_000;
const RUN_CAPTURE_LINES = 2000;

const PANE_FIELDS = [
	"session_id",
	"session_name",
	"session_attached",
	"window_id",
	"window_index",
	"window_name",
	"pane_id",
	"pane_index",
	"pane_active",
	"pane_pid",
	"pane_tty",
	"pane_current_command",
	"pane_current_path",
	"pane_dead",
	"pane_dead_status",
	"pane_width",
	"pane_height",
	"socket_path",
	OWNER_OPTION,
] as const;

const PANE_FORMAT = PANE_FIELDS.map((field) => `#{${field}}`).join(FIELD_SEPARATOR);
const SESSION_NAME = /^[A-Za-z0-9_-]+$/;
const SHELL_COMMANDS = new Set([
	"ash",
	"bash",
	"csh",
	"dash",
	"elvish",
	"fish",
	"ksh",
	"mksh",
	"nu",
	"pwsh",
	"sh",
	"tcsh",
	"xonsh",
	"zsh",
]);

export const interactiveShellSchema = Type.Object({
	action: StringEnum(["list", "create", "capture", "send", "run", "close"] as const, {
		description:
			"list panes; create a pane; capture its terminal; send text/keys; run a finite shell command; or close a Pi-created pane",
	}),
	target: Type.Optional(
		Type.String({
			description: "tmux pane target, preferably p%N or %N; create treats it as the parent pane",
			maxLength: 256,
		}),
	),
	createMode: Type.Optional(
		StringEnum(["window", "split"] as const, {
			description: "create a detached window (default) or split an existing pane",
		}),
	),
	splitDirection: Type.Optional(
		StringEnum(["vertical", "horizontal"] as const, {
			description: "split layout for createMode=split; vertical means top/bottom (default)",
		}),
	),
	sizePercent: Type.Optional(
		Type.Integer({ description: "new split size as a percentage", minimum: 10, maximum: 90 }),
	),
	sessionName: Type.Optional(
		Type.String({
			description: "session to use or create when create has no target; letters, digits, _ and - only",
			minLength: 1,
			maxLength: 64,
		}),
	),
	windowName: Type.Optional(
		Type.String({ description: "window name used by create", minLength: 1, maxLength: 64 }),
	),
	cwd: Type.Optional(
		Type.String({ description: "working directory for a newly created pane; defaults to Pi's cwd", maxLength: 4096 }),
	),
	text: Type.Optional(
		Type.String({ description: "literal text for send; it is never parsed as tmux key names", maxLength: 65_536 }),
	),
	keys: Type.Optional(
		Type.Array(Type.String({ description: "tmux key name such as C-c, Enter, Up, or Escape", maxLength: 64 }), {
			maxItems: 64,
		}),
	),
	enter: Type.Optional(Type.Boolean({ description: "press Enter after send text; default true" })),
	expectText: Type.Optional(
		Type.String({
			description: "send only if the pane's current capture contains this exact text",
			maxLength: 4096,
		}),
	),
	command: Type.Optional(
		Type.String({ description: "finite shell command or script body for run", minLength: 1, maxLength: 262_144 }),
	),
	shell: Type.Optional(
		StringEnum(["sh", "bash"] as const, {
			description: "interpreter for run command; default sh",
		}),
	),
	timeoutMs: Type.Optional(
		Type.Integer({ description: "maximum time run waits for completion", minimum: 100, maximum: 600_000 }),
	),
	waitMs: Type.Optional(
		Type.Integer({ description: "delay before capture after create/send/capture", minimum: 0, maximum: 10_000 }),
	),
	historyLines: Type.Optional(
		Type.Integer({
			description: "scrollback lines to include; 0 captures only the visible grid",
			minimum: 0,
			maximum: MAX_CAPTURE_LINES,
		}),
	),
	joinWrapped: Type.Optional(Type.Boolean({ description: "join wrapped terminal rows when capturing; default true" })),
});

export type InteractiveShellInput = Static<typeof interactiveShellSchema>;

interface PaneInfo {
	paneId: string;
	target: string;
	location: string;
	sessionId: string;
	sessionName: string;
	sessionAttached: number;
	windowId: string;
	windowIndex: number;
	windowName: string;
	paneIndex: number;
	active: boolean;
	currentPiPane: boolean;
	pid: number;
	tty: string;
	command: string;
	path: string;
	dead: boolean;
	exitStatus?: number;
	width: number;
	height: number;
	socketPath: string;
	owner?: string;
}

interface FormattedOutput {
	text: string;
	fullOutputPath?: string;
	truncation?: {
		totalLines: number;
		totalBytes: number;
		outputLines: number;
		outputBytes: number;
		truncatedBy: "lines" | "bytes" | null;
	};
}

function normalizeTarget(target: string): string {
	const trimmed = target.trim();
	const alias = /^p(%\d+)$/.exec(trimmed);
	return alias ? alias[1] : trimmed;
}

function paneAlias(paneId: string): string {
	return `p${paneId}`;
}

function numberValue(value: string): number {
	const parsed = Number.parseInt(value, 10);
	return Number.isFinite(parsed) ? parsed : 0;
}

function parsePane(line: string): PaneInfo {
	const values = line.replace(/\r$/, "").split(FIELD_SEPARATOR);
	if (values.length !== PANE_FIELDS.length) {
		throw new Error(`Unexpected tmux pane record (${values.length} fields, expected ${PANE_FIELDS.length})`);
	}

	const [
		sessionId,
		sessionName,
		sessionAttached,
		windowId,
		windowIndex,
		windowName,
		paneId,
		paneIndex,
		paneActive,
		panePid,
		paneTty,
		paneCommand,
		panePath,
		paneDead,
		paneDeadStatus,
		paneWidth,
		paneHeight,
		socketPath,
		owner,
	] = values;

	if (!paneId.startsWith("%")) {
		throw new Error("tmux returned a pane without a pane ID");
	}

	return {
		paneId,
		target: paneAlias(paneId),
		location: `${sessionName}:${windowIndex}.${paneIndex}`,
		sessionId,
		sessionName,
		sessionAttached: numberValue(sessionAttached),
		windowId,
		windowIndex: numberValue(windowIndex),
		windowName,
		paneIndex: numberValue(paneIndex),
		active: paneActive === "1",
		currentPiPane: paneId === process.env.TMUX_PANE,
		pid: numberValue(panePid),
		tty: paneTty,
		command: paneCommand,
		path: panePath,
		dead: paneDead === "1",
		exitStatus: paneDeadStatus === "" ? undefined : numberValue(paneDeadStatus),
		width: numberValue(paneWidth),
		height: numberValue(paneHeight),
		socketPath,
		owner: owner || undefined,
	};
}

function cleanOneLine(value: string): string {
	return value.replace(/[\x00-\x1f\x7f]+/g, " ");
}

function quoteForDisplay(value: string): string {
	return `'${value.replace(/'/g, `'"'"'`)}'`;
}

function shellQuote(value: string): string {
	return `'${value.replace(/'/g, `'"'"'`)}'`;
}

function paneSummary(pane: PaneInfo): string {
	const flags = [
		pane.active ? "active" : "",
		pane.sessionAttached > 0 ? `attached=${pane.sessionAttached}` : "detached",
		pane.currentPiPane ? "PI-PANE/read-only" : "",
		pane.owner?.startsWith(OWNER_PREFIX) ? "pi-created" : "",
		pane.dead ? `dead=${pane.exitStatus ?? "?"}` : "",
	]
		.filter(Boolean)
		.join(", ");
	return `${pane.target}  ${cleanOneLine(pane.location)}  [${flags}]  cmd=${cleanOneLine(pane.command) || "?"}  cwd=${cleanOneLine(pane.path) || "?"}  ${pane.width}x${pane.height}`;
}

function observerCommand(pane: PaneInfo): string {
	const socket = pane.socketPath ? ` -S ${quoteForDisplay(pane.socketPath)}` : "";
	return `tmux${socket} attach-session -r -t ${quoteForDisplay(`=${pane.sessionName}`)}`;
}

function isNoServer(stderr: string): boolean {
	return /no server running|failed to connect to server|no sessions|error connecting to/i.test(stderr);
}

function assertWritablePane(pane: PaneInfo): void {
	if (pane.currentPiPane) {
		throw new Error(
			`Refusing to send input to ${pane.target}: it is the pane hosting Pi. Create another pane or choose a different existing pane.`,
		);
	}
	if (pane.dead) {
		throw new Error(`Pane ${pane.target} is dead (exit status ${pane.exitStatus ?? "unknown"})`);
	}
}

function trimTerminalEnd(value: string): string {
	return value.replace(/[\t \r\n]+$/u, "");
}

function removeOneBoundaryNewline(value: string): string {
	return value.replace(/^\r?\n/u, "").replace(/\r?\n$/u, "");
}

export default function interactiveShellExtension(pi: ExtensionAPI) {
	async function tmux(
		args: string[],
		signal?: AbortSignal,
		options: { allowFailure?: boolean; timeout?: number } = {},
	) {
		let result;
		try {
			result = await pi.exec("tmux", args, { signal, timeout: options.timeout ?? 5000 });
		} catch (error) {
			if (signal?.aborted) throw error;
			const message = error instanceof Error ? error.message : String(error);
			throw new Error(`Unable to execute tmux: ${message}`);
		}

		if (result.code !== 0 && !options.allowFailure) {
			const message = trimTerminalEnd(result.stderr || result.stdout) || `exit code ${result.code}`;
			throw new Error(`tmux ${args[0]} failed: ${message}`);
		}
		return result;
	}

	async function listPanes(signal?: AbortSignal): Promise<PaneInfo[]> {
		const result = await tmux(["list-panes", "-a", "-F", PANE_FORMAT], signal, { allowFailure: true });
		if (result.code !== 0) {
			if (isNoServer(result.stderr || result.stdout)) return [];
			const message = trimTerminalEnd(result.stderr || result.stdout) || `exit code ${result.code}`;
			throw new Error(`tmux list-panes failed: ${message}`);
		}
		return result.stdout
			.split("\n")
			.filter((line) => line.length > 0)
			.map(parsePane);
	}

	async function resolvePane(target: string | undefined, signal?: AbortSignal): Promise<PaneInfo> {
		if (!target?.trim()) {
			throw new Error("This action requires target. Use action=list to discover p%N pane IDs.");
		}
		const normalized = normalizeTarget(target);
		const result = await tmux(["display-message", "-p", "-F", PANE_FORMAT, "-t", normalized], signal);
		return parsePane(result.stdout.split("\n", 1)[0]);
	}

	async function hasSession(name: string, signal?: AbortSignal): Promise<boolean> {
		const result = await tmux(["has-session", "-t", `=${name}`], signal, { allowFailure: true });
		if (result.code === 0) return true;
		if (isNoServer(result.stderr || result.stdout) || /can't find session/i.test(result.stderr || result.stdout)) {
			return false;
		}
		const message = trimTerminalEnd(result.stderr || result.stdout) || `exit code ${result.code}`;
		throw new Error(`tmux has-session failed: ${message}`);
	}

	async function capturePane(
		paneId: string,
		historyLines: number,
		joinWrapped: boolean,
		signal?: AbortSignal,
	): Promise<string> {
		const args = ["capture-pane", "-p"];
		if (joinWrapped) args.push("-J");
		if (historyLines > 0) args.push("-S", `-${historyLines}`);
		args.push("-t", paneId);
		const result = await tmux(args, signal);
		return trimTerminalEnd(result.stdout);
	}

	async function writeFullOutput(value: string): Promise<string> {
		const path = join(
			tmpdir(),
			`pi-interactive-shell-${Date.now()}-${randomBytes(6).toString("hex")}.log`,
		);
		await writeFile(path, value, { encoding: "utf8", mode: 0o600 });
		return path;
	}

	async function formatOutput(value: string, direction: "head" | "tail"): Promise<FormattedOutput> {
		const truncation =
			direction === "head"
				? truncateHead(value, { maxLines: DEFAULT_MAX_LINES, maxBytes: DEFAULT_MAX_BYTES })
				: truncateTail(value, { maxLines: DEFAULT_MAX_LINES, maxBytes: DEFAULT_MAX_BYTES });

		if (!truncation.truncated) {
			return { text: truncation.content || "(terminal screen is empty)" };
		}

		const fullOutputPath = await writeFullOutput(value);
		const note =
			`\n\n[Output truncated: ${truncation.outputLines} of ${truncation.totalLines} lines ` +
			`(${formatSize(truncation.outputBytes)} of ${formatSize(truncation.totalBytes)}). ` +
			`Full output saved to: ${fullOutputPath}]`;
		return {
			text: `${truncation.content}${note}`,
			fullOutputPath,
			truncation: {
				totalLines: truncation.totalLines,
				totalBytes: truncation.totalBytes,
				outputLines: truncation.outputLines,
				outputBytes: truncation.outputBytes,
				truncatedBy: truncation.truncatedBy,
			},
		};
	}

	async function resolveCreateCwd(cwd: string | undefined, contextCwd: string): Promise<string> {
		const supplied = cwd?.startsWith("@") ? cwd.slice(1) : cwd;
		const path = supplied ? resolve(contextCwd, supplied) : contextCwd;
		let info;
		try {
			info = await stat(path);
		} catch (error) {
			const message = error instanceof Error ? error.message : String(error);
			throw new Error(`Cannot use pane cwd ${path}: ${message}`);
		}
		if (!info.isDirectory()) throw new Error(`Pane cwd is not a directory: ${path}`);
		return path;
	}

	async function unusedSessionName(signal?: AbortSignal): Promise<string> {
		const baseId = (process.env.PI_SESSION_ID ?? `${process.pid}`).replace(/[^A-Za-z0-9]/g, "").slice(0, 10);
		const base = `pi-shell-${baseId || process.pid}`;
		if (!(await hasSession(base, signal))) return base;
		for (let index = 2; index < 1000; index++) {
			const candidate = `${base}-${index}`;
			if (!(await hasSession(candidate, signal))) return candidate;
		}
		throw new Error("Could not allocate a unique tmux session name");
	}

	async function markCreatedPane(paneId: string, sessionId: string, signal?: AbortSignal): Promise<void> {
		const owner = `${OWNER_PREFIX}${sessionId}:${Date.now()}`;
		await tmux(["set-option", "-p", "-t", paneId, OWNER_OPTION, owner], signal);
	}

	async function createPane(params: InteractiveShellInput, signal: AbortSignal | undefined, contextCwd: string, piSessionId: string) {
		if (params.sessionName && !SESSION_NAME.test(params.sessionName)) {
			throw new Error("sessionName may contain only letters, digits, _ and -");
		}
		if (params.target && params.sessionName) {
			throw new Error("create accepts target or sessionName, not both");
		}
		if (params.windowName && /[\x00-\x1f\x7f]/u.test(params.windowName)) {
			throw new Error("windowName must not contain control characters");
		}

		const cwd = await resolveCreateCwd(params.cwd, contextCwd);
		const panes = await listPanes(signal);
		let parent: PaneInfo | undefined;
		let createSessionName: string | undefined;

		if (params.target) {
			parent = await resolvePane(params.target, signal);
		} else if (params.sessionName) {
			if (await hasSession(params.sessionName, signal)) {
				// `=` is valid for target-session (has-session) but means an exact
				// pane target to display-message, so resolve the active pane by name.
				parent = await resolvePane(params.sessionName, signal);
			} else {
				createSessionName = params.sessionName;
			}
		} else if (panes.length > 0) {
			parent =
				panes.find((pane) => pane.currentPiPane) ??
				panes.find((pane) => pane.sessionAttached > 0 && pane.active && !pane.dead) ??
				panes.find((pane) => pane.active && !pane.dead) ??
				panes.find((pane) => !pane.dead);
		} else {
			createSessionName = await unusedSessionName(signal);
		}

		let paneId: string;
		const windowName = params.windowName ?? "pi-shell";
		if (createSessionName) {
			const result = await tmux(
				[
					"new-session",
					"-d",
					"-P",
					"-F",
					"#{pane_id}",
					"-s",
					createSessionName,
					"-n",
					windowName,
					"-c",
					cwd,
					"-x",
					"140",
					"-y",
					"45",
				],
				signal,
			);
			paneId = result.stdout.trim();
		} else {
			if (!parent) throw new Error("No live tmux pane is available as a creation target");
			if (params.createMode === "split") {
				const args = ["split-window", "-d", "-P", "-F", "#{pane_id}", "-t", parent.paneId, "-c", cwd];
				args.push(params.splitDirection === "horizontal" ? "-h" : "-v");
				if (params.sizePercent !== undefined) args.push("-p", String(params.sizePercent));
				const result = await tmux(args, signal);
				paneId = result.stdout.trim();
			} else {
				const result = await tmux(
					[
						"new-window",
						"-d",
						"-P",
						"-F",
						"#{pane_id}",
						"-t",
						`${parent.sessionId}:`,
						"-n",
						windowName,
						"-c",
						cwd,
					],
					signal,
				);
				paneId = result.stdout.trim();
			}
		}

		if (!/^%\d+$/.test(paneId)) {
			throw new Error(`tmux created a pane but returned an invalid pane ID: ${paneId || "(empty)"}`);
		}

		try {
			await markCreatedPane(paneId, piSessionId, signal);
		} catch (error) {
			await tmux(["kill-pane", "-t", paneId], undefined, { allowFailure: true });
			throw error;
		}

		if ((params.waitMs ?? 100) > 0) {
			await delay(params.waitMs ?? 100, undefined, { signal });
		}
		const pane = await resolvePane(paneId, signal);
		const screen = await capturePane(pane.paneId, params.historyLines ?? 0, params.joinWrapped !== false, signal);
		const formatted = await formatOutput(screen, "tail");
		return { pane, formatted };
	}

	async function createRunFiles(command: string, interpreter: "sh" | "bash", beginMarker: string, endMarker: string) {
		const directory = await mkdtemp(join(tmpdir(), "pi-interactive-shell-run-"));
		const payloadPath = join(directory, "payload");
		const runnerPath = join(directory, "runner");
		await writeFile(payloadPath, `${command}\n`, { encoding: "utf8", mode: 0o600 });

		const interpreterCommand = interpreter === "bash" ? "bash" : "/bin/sh";
		const runner = `#!/bin/sh
payload=${shellQuote(payloadPath)}
self=${shellQuote(runnerPath)}
directory=${shellQuote(directory)}
begin=${shellQuote(beginMarker)}
end=${shellQuote(endMarker)}
cleanup() {
  rm -f "$payload" "$self"
  rmdir "$directory" 2>/dev/null || :
}
finish_signal() {
  rc="$1"
  trap - HUP INT TERM
  printf '\\n%s:%s\\n' "$end" "$rc"
  cleanup
  exit "$rc"
}
trap 'finish_signal 129' HUP
trap 'finish_signal 130' INT
trap 'finish_signal 143' TERM
printf '\\n%s\\n' "$begin"
${interpreterCommand} "$payload"
rc=$?
trap - HUP INT TERM
printf '\\n%s:%s\\n' "$end" "$rc"
cleanup
exit "$rc"
`;
		await writeFile(runnerPath, runner, { encoding: "utf8", mode: 0o600 });
		return { directory, runnerPath };
	}

	function parseRunCompletion(screen: string, beginMarker: string, endMarker: string) {
		const endIndex = screen.lastIndexOf(`${endMarker}:`);
		if (endIndex < 0) return undefined;
		const statusText = screen.slice(endIndex + endMarker.length + 1);
		const match = /^(\d+)/u.exec(statusText);
		if (!match) return undefined;
		const beginIndex = screen.lastIndexOf(beginMarker, endIndex);
		const outputStart = beginIndex < 0 ? 0 : beginIndex + beginMarker.length;
		return {
			exitCode: Number.parseInt(match[1], 10),
			output: removeOneBoundaryNewline(screen.slice(outputStart, endIndex)),
			outputComplete: beginIndex >= 0,
		};
	}

	pi.registerTool({
		name: "interactive_shell",
		label: "Interactive Shell",
		description:
			"Operate persistent interactive terminals through the tmux server inherited by Pi. Lists existing sessions/panes, accepts p%N pane aliases, creates detached windows or splits, sends literal text and special keys, captures terminal history, runs finite shell commands with completion detection, and closes only panes created by this tool. Output is limited to 50KB/2000 lines.",
		promptSnippet: "Discover and control persistent tmux panes for interactive terminal work",
		promptGuidelines: [
			"Use interactive_shell instead of bash for terminal work explicitly directed to p%N and for programs that need a TTY, ongoing input, or persistence across tool calls.",
			"Call interactive_shell with action=list when no pane target was supplied; p%N maps to tmux pane ID %N, which is server-wide.",
			"Use interactive_shell action=send for REPLs, debuggers, and TUIs, then inspect the returned capture before choosing the next input; use keys=[\"C-c\"] to interrupt.",
			"Use interactive_shell action=run only when the target is at a shell prompt and the command is finite; use send for input to an already-running program.",
			"Never send passwords, tokens, or other secrets through interactive_shell because tool arguments and tmux history may persist.",
		],
		parameters: interactiveShellSchema,
		executionMode: "sequential",

		async execute(_toolCallId, params, signal, onUpdate, ctx) {
			switch (params.action) {
				case "list": {
					const panes = await listPanes(signal);
					if (panes.length === 0) {
						return {
							content: [
								{
									type: "text",
									text: "No tmux sessions are reachable on Pi's current/default tmux server. Use action=create to start one.",
								},
							],
							details: { action: "list", panes: [], currentPiPane: process.env.TMUX_PANE },
						};
					}

					const sessions = new Set(panes.map((pane) => pane.sessionId));
					const lines = [
						`tmux server: ${panes[0].socketPath || "(default socket)"}`,
						`sessions=${sessions.size} panes=${panes.length} current_pi_pane=${process.env.TMUX_PANE ? paneAlias(process.env.TMUX_PANE) : "outside-tmux"}`,
						"",
						...panes.map(paneSummary),
					];
					const formatted = await formatOutput(lines.join("\n"), "head");
					return {
						content: [{ type: "text", text: formatted.text }],
						details: {
							action: "list",
							panes: panes.slice(0, 200),
							paneDetailsTruncated: panes.length > 200,
							currentPiPane: process.env.TMUX_PANE,
							fullOutputPath: formatted.fullOutputPath,
							truncation: formatted.truncation,
						},
					};
				}

				case "create": {
					const { pane, formatted } = await createPane(
						params,
						signal,
						ctx.cwd,
						ctx.sessionManager.getSessionId(),
					);
					return {
						content: [
							{
								type: "text",
								text:
									`Created ${pane.target} at ${cleanOneLine(pane.location)}\n` +
									`Observe read-only: ${observerCommand(pane)}\n\n${formatted.text}`,
							},
						],
						details: {
							action: "create",
							pane,
							created: true,
							fullOutputPath: formatted.fullOutputPath,
							truncation: formatted.truncation,
						},
					};
				}

				case "capture": {
					let pane = await resolvePane(params.target, signal);
					if ((params.waitMs ?? 0) > 0) await delay(params.waitMs ?? 0, undefined, { signal });
					const screen = await capturePane(
						pane.paneId,
						params.historyLines ?? DEFAULT_CAPTURE_LINES,
						params.joinWrapped !== false,
						signal,
					);
					pane = await resolvePane(pane.paneId, signal);
					const formatted = await formatOutput(screen, "tail");
					return {
						content: [
							{
								type: "text",
								text: `${paneSummary(pane)}\nObserve read-only: ${observerCommand(pane)}\n\n${formatted.text}`,
							},
						],
						details: {
							action: "capture",
							pane,
							fullOutputPath: formatted.fullOutputPath,
							truncation: formatted.truncation,
						},
					};
				}

				case "send": {
					let pane = await resolvePane(params.target, signal);
					assertWritablePane(pane);
					const hasText = params.text !== undefined;
					const hasKeys = (params.keys?.length ?? 0) > 0;
					if (!hasText && !hasKeys) throw new Error("send requires text and/or at least one key");

					if (params.expectText !== undefined) {
						const before = await capturePane(
							pane.paneId,
							params.historyLines ?? DEFAULT_CAPTURE_LINES,
							params.joinWrapped !== false,
							signal,
						);
						if (!before.includes(params.expectText)) {
							const preview = before.slice(-1200) || "(terminal screen is empty)";
							throw new Error(
								`Pane ${pane.target} changed: expectText was not found. Capture it again before sending input.\n\n${preview}`,
							);
						}
					}

					if (hasText) {
						await tmux(["send-keys", "-t", pane.paneId, "-l", "--", params.text ?? ""], signal);
						if (params.enter !== false) await tmux(["send-keys", "-t", pane.paneId, "Enter"], signal);
					}
					if (hasKeys) await tmux(["send-keys", "-t", pane.paneId, "--", ...(params.keys ?? [])], signal);

					if ((params.waitMs ?? DEFAULT_WAIT_MS) > 0) {
						await delay(params.waitMs ?? DEFAULT_WAIT_MS, undefined, { signal });
					}
					const screen = await capturePane(
						pane.paneId,
						params.historyLines ?? DEFAULT_CAPTURE_LINES,
						params.joinWrapped !== false,
						signal,
					);
					pane = await resolvePane(pane.paneId, signal);
					const formatted = await formatOutput(screen, "tail");
					return {
						content: [{ type: "text", text: `Sent input to ${pane.target}\n${paneSummary(pane)}\n\n${formatted.text}` }],
						details: {
							action: "send",
							pane,
							textLength: params.text?.length ?? 0,
							keyCount: params.keys?.length ?? 0,
							fullOutputPath: formatted.fullOutputPath,
							truncation: formatted.truncation,
						},
					};
				}

				case "run": {
					if (!params.command) throw new Error("run requires command");
					let pane = await resolvePane(params.target, signal);
					assertWritablePane(pane);
					if (!SHELL_COMMANDS.has(basename(pane.command))) {
						throw new Error(
							`Pane ${pane.target} is running ${pane.command || "an unknown program"}, not a shell. Use action=send to interact with it.`,
						);
					}

					const token = randomBytes(12).toString("hex");
					const beginMarker = `__PI_TMUX_BEGIN_${token}__`;
					const endMarker = `__PI_TMUX_END_${token}__`;
					const files = await createRunFiles(params.command, params.shell ?? "sh", beginMarker, endMarker);
					let sent = false;
					let completed: ReturnType<typeof parseRunCompletion> = undefined;
					let latestScreen = "";
					const timeoutMs = params.timeoutMs ?? DEFAULT_RUN_TIMEOUT_MS;
					const startedAt = Date.now();

					try {
						await tmux(["send-keys", "-t", pane.paneId, "-l", "--", `/bin/sh ${shellQuote(files.runnerPath)}`], signal);
						await tmux(["send-keys", "-t", pane.paneId, "Enter"], signal);
						sent = true;
						onUpdate?.({
							content: [{ type: "text", text: `Running command in ${pane.target}...` }],
							details: { action: "run", pane, completed: false },
						});

						let pauseMs = 100;
						let nextUpdateAt = 2000;
						do {
							await delay(pauseMs, undefined, { signal });
							latestScreen = await capturePane(pane.paneId, RUN_CAPTURE_LINES, true, signal);
							completed = parseRunCompletion(latestScreen, beginMarker, endMarker);
							if (completed) break;
							const elapsed = Date.now() - startedAt;
							if (elapsed >= nextUpdateAt) {
								onUpdate?.({
									content: [{ type: "text", text: `Command still running in ${pane.target} (${Math.round(elapsed / 1000)}s)...` }],
									details: { action: "run", pane, completed: false, elapsedMs: elapsed },
								});
								nextUpdateAt += 2000;
							}
							pauseMs = Math.min(Math.round(pauseMs * 1.5), 1000);
						} while (Date.now() - startedAt < timeoutMs);
					} finally {
						if (!sent || completed) await rm(files.directory, { recursive: true, force: true });
					}

					pane = await resolvePane(pane.paneId, signal);
					if (!completed) {
						const formatted = await formatOutput(latestScreen, "tail");
						return {
							content: [
								{
									type: "text",
									text:
										`Command has not reported completion after ${timeoutMs}ms in ${pane.target}. ` +
										`It remains in the pane; capture it again or send keys=[\"C-c\"] to interrupt.\n` +
										`${paneSummary(pane)}\n\n${formatted.text}`,
								},
							],
							details: {
								action: "run",
								pane,
								completed: false,
								timeoutMs,
								fullOutputPath: formatted.fullOutputPath,
								truncation: formatted.truncation,
							},
						};
					}

					const formatted = await formatOutput(completed.output, "tail");
					const completeness = completed.outputComplete
						? ""
						: "\n[The beginning of command output was no longer present in tmux history.]";
					return {
						content: [
							{
								type: "text",
								text:
									`Command completed in ${pane.target} with exit code ${completed.exitCode}.\n` +
									`${paneSummary(pane)}\n\n${formatted.text}${completeness}`,
							},
						],
						details: {
							action: "run",
							pane,
							completed: true,
							exitCode: completed.exitCode,
							outputComplete: completed.outputComplete,
							fullOutputPath: formatted.fullOutputPath,
							truncation: formatted.truncation,
						},
					};
				}

				case "close": {
					const pane = await resolvePane(params.target, signal);
					assertWritablePane(pane);
					if (!pane.owner?.startsWith(OWNER_PREFIX)) {
						throw new Error(
							`Refusing to close ${pane.target}: it was not created by interactive_shell. Exit its program normally or ask the user to manage the pane.`,
						);
					}
					await tmux(["kill-pane", "-t", pane.paneId], signal);
					return {
						content: [{ type: "text", text: `Closed Pi-created pane ${pane.target} (${cleanOneLine(pane.location)})` }],
						details: { action: "close", pane, closed: true },
					};
				}
			}
		},
	});
}
