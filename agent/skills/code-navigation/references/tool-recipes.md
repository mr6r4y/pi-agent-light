# Targeted navigation tool recipes

Read this reference only when useful. All symbols/paths below are illustrative:
replace them with inspected paths inside the approved root. Run shell examples
only if the profile and assignment permit them. Use the read tool for source
ranges after locating them; do not replace source reading with giant shell dumps.

## Choose the smallest tool

| Need | Start with | Do not infer |
| --- | --- | --- |
| File, string, option, diagnostic, test helper | rg / fd | A text hit is the active implementation |
| Call/assignment shape obscured by formatting | ast-grep | An AST hit resolves types, macros or runtime targets |
| Candidate definitions and enclosing scopes | Universal Ctags | Tags are complete references or a reliable call graph |
| Type-aware definition/reference resolution | Existing permitted semantic tool | Its build variant matches the target automatically |

The deployed baseline was checked with rg 15.2.0, fd 10.4.2, ast-grep 0.51.2 and
Universal Ctags 6.2.0. Recheck flags when versions differ. This rg build lacks
PCRE2: do not use `rg -P`. Do not install a missing tool or substitute the `sg`
executable; use the remaining permitted tools or report the missing capability.

## 1. Lexical and filename discovery

Use explicit narrow roots and purposeful patterns:

```sh
rg --no-config --files ./src ./tests -g '*dispatch*' -g '*restore*'
fd --type f --glob '*dispatch*' ./src ./tests

# Exact anchors; multiple patterns in one bounded search.
rg --no-config -n -F -e 'RestartMode' -e 'dispatch_timer' ./src/core

# Candidate references, registrations, aliases, wrappers.
rg --no-config -n -e '\bdispatch\b' -e 'callback' ./src/runtime

# Search the operation, not only an exact shell invocation.
rg --no-config -n -F -- 'restore' ./tests
```

`--no-config` avoids RIPGREP_CONFIG_PATH options; it does not disable ignore
files. rg/fd normally skip hidden/ignored material. Inspect relevant exclusions
and expand deliberately only within approved roots. Neither directory traversal
defaults nor filename filters prove completeness. Avoid `-L/--follow` without
checking symlink scope. Explicit symlink/file inputs still require review.

Quote patterns and paths; use `-F` for literal strings, `--` before potentially
option-like patterns, and narrow globs when meaningful. Do not use unquoted
command substitution to pass arbitrary filenames. Prefer NUL-delimited output
and safe argument handling if a list must feed another tool.

For rg, exit 1 means no matches and exit 2 indicates an error. Inspect stderr
and preserve useful diagnostics. Do not append `|| true` indiscriminately.
Avoid `head`-truncated searches as absence evidence: constrain the query or use a
tool's file-list mode, then inspect decisive files. If output is bounded, report
what was omitted. A bounded excerpt is not an exhaustive reference list.

## 2. Structural search with ast-grep

Use **ast-grep**, not `sg`. The bundled config has no rule directories or custom
languages. Passing it explicitly avoids automatic repository sgconfig selection.
It is inert unless supplied to the CLI; it does not change global configuration.

Set NAV_SKILL to this skill's absolute directory. At this installation:

```sh
NAV_SKILL=/root/.pi/agent/skills/code-navigation

# Direct call syntax, using explicit context to disambiguate C parsing.
ast-grep run --config "$NAV_SKILL/assets/ast-grep.yml" \
  --custom-languages=ignore --lang c \
  --pattern 'void probe(void) { dispatch($$$ARGS); }' \
  --selector call_expression --json=compact ./src/dispatch.c

# Candidate callback binding.
ast-grep run --config "$NAV_SKILL/assets/ast-grep.yml" \
  --custom-languages=ignore --lang c \
  --pattern '$OBJ->callback = $HANDLER' --json=compact ./src/dispatch.c

# Flag-setting sites; also search assignments, clears and load/reset paths.
ast-grep run --config "$NAV_SKILL/assets/ast-grep.yml" \
  --custom-languages=ignore --lang c \
  --pattern '$OBJ->flags |= $BITS' --json=compact ./src/dispatch.c
```

Single quotes preserve AST metavariables from shell expansion. `$NAME` captures
one node; `$$$ARGS` captures a sequence where supported. Use the actual parser
language; do not parse C as C++ merely to obtain a match. JSON locations are
zero-based: add one to start.line when producing human path:line citations.
Read the matched implementation and its real bindings before drawing conclusions.

Start with one explicit file and a small, unambiguous pattern. In the checked
C parser, bare `dispatch($$$ARGS)` parsed as a `macro_type_specifier` and missed
a real call. The function context and `--selector call_expression` above select
the intended syntax without requiring the surrounding function to match.
If a known construct is missed, check language, parser shape, macro/preprocessor
representation and ignore/path filters before claiming absence. Add
`--debug-query=ast` to inspect the pattern's tree, or `--inspect=summary` for
file-discovery diagnostics; neither requires a separate Tree-sitter CLI. A macro
invocation is not its expansion, and inactive preprocessor branches may still
be parsed.

The explicit config intentionally omits repository custom languages and mappings.
A language needing a native parser or a semantic tool needs separate review and
permission; do not silently allow/trust native libraries or change trust state.
Do not use rewrite/edit flags (`--rewrite`, `--interactive`, `--update-all`),
`new`, or an unreviewed project-wide `scan` for read-only navigation.

Use bounded JSON/text output and inspect both return status and diagnostics.
In the checked version, a no-match run returned exit 1 and JSON `[]` with empty
stderr; do not classify every exit 1 as no match without inspecting diagnostics.
A syntactic no-match is not proof of semantic absence. If the parser or pattern
is unsuitable, a targeted lexical fallback is useful; inventing a structural
answer is not.

## 3. Candidate definitions with Universal Ctags

When the assignment permits tag extraction, prefer a few explicit files and
stdout, not a new repository-wide tags file:

```sh
ctags --options=NONE --output-format=json --fields=+n --sort=no \
  -o - --language-force=C ./src/dispatch.c ./include/dispatch.h
```

Keep `--options=NONE` first to avoid options from files/environment; keep `-o -`
to avoid writing a tags file. `--sort=no` avoids unnecessary sorting work.
The C language override is illustrative: choose the correct language or let
verified file mappings select it. Re-read candidate symbols and their scope.
JSON may include pseudo-tags as well as tags; inspect `_type`, `name`, `path`,
`kind`, `scope` and `line` rather than treating every record as a definition.
Ctags line fields are human one-based locations, unlike ast-grep JSON.

A permitted extraction to stdout is still parser execution, not a sandbox, and
does not override a task that forbids all tag/index generation. Without stdout,
ctags can create a persistent tags file by default. Never run bare `ctags -R`
as a navigation convenience in a protected repository.

For existing indexes, verify scope, source revision/working-tree identity,
parser/options and exclusions. Stale or mismatched tags are hints, not evidence.
Do not silently adopt unrelated generated artifacts. Building/persisting an index
requires approval for its output path and effects; prefer an approved external
artifact directory and record provenance. Never update an index as an unnoticed
side effect of answering a question.

## 4. When these tools are insufficient

Use an already available, permitted semantic definition/reference facility when
types or compile-time selection materially determine binding. Check its source
snapshot, compile database, language flags and platform/features. Do not start a
language server, generate a compilation database, build a project or install a
grammar to compensate for missing capabilities without authorization.

For callbacks, command tables and deferred jobs, combine candidate searches
with actual registration, guards and consumer paths. For temporary vs durable
effects, inspect the load/write/commit/rollback boundary, not just a field setter.
For tests, search helper names and parameter values and then read assertions.
These reasoning steps remain necessary even when structural tools find every
syntactic match.
