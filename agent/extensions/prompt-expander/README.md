# Bundled prompt expander

Pi 1.10 expands skill commands before prompt templates, not after. This
extension uses the `input` event to include reviewed Markdown in a template.
It registers no commands, runs no scripts and changes no tool permissions.
The resulting text is still a normal prompt, not a sandbox.

## Example: an editing template

No expander-specific frontmatter is required. For example,
`agent/prompts/copyedit.md`:

```md
---
description: Copyedit a paragraph
---
/skill:house-style Use ${1:-plain} language.

Paragraph: ${@:2}
```

And `agent/skills/house-style/SKILL.md`:

```md
---
name: house-style
description: Editorial style notes
---
Prefer short sentences. Preserve quoted material.
```

`/copyedit "plain English" "Our meeting starts at noon."` includes the style
notes, followed by the request and paragraph. The example is illustrative;
this extension does not install either file.

## Scope and behavior

- Only direct `agent/prompts/<name>.md` files beside this extension's parent
  directory qualify. Pi must select that exact user-level, top-level file and
  each `agent/skills/<name>/SKILL.md`. No search of other prompt directories,
  fallback to a different skill, or following symlinks. Use Pi's normal reload
  after changing resources.
- Every selected direct bundled template is expanded while the extension is
  enabled. A template without leading skill lines still receives Pi-compatible
  argument substitution. Disable the extension to use Pi's native one-pass
  template behavior instead.
- Put zero or more consecutive `/skill:name [request]` lines at the start of
  the template body. The first other line ends the list. Later examples, skill
  bodies and argument values never become additional directives. Arguments are
  substituted only in request text and the remaining template body.
- Ordinary text, built-ins, ambiguous command names, extension-injected input
  and direct skill commands are left to Pi. If a referenced skill is invalid,
  missing or shadowed, the whole expansion stops. No partial prompt is sent.
- The extension rejects more than 16 KiB of argument text, common credential
  patterns and recognizable raw captures. These checks are heuristic, not a
  guarantee of secrecy. Warnings do not repeat arguments or file contents.

## Offline checks

Use Node 24 and the Node distribution of Pi 1.10.0. Pi's package root does not
export its argument helpers or built-in command list. `expand.ts` imports the
installed `dist/core/prompt-templates.js` and `dist/core/slash-commands.js`
instead of duplicating them. Recheck these private paths after Pi upgrades.

From the repository root, pointing `PI_CORE` at the local installation:

```sh
PI_CORE=/root/.npm-global/lib/node_modules/@earendil-works/pi-coding-agent/dist/core \
  node --test agent/extensions/prompt-expander/test.mjs agent/extensions/memory-manager/test.mjs
```

The tests use temporary editing prompts, Pi's local resource loaders and a
mock event handler. They do not start a Pi session or load workspace prompts.
