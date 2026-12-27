## Interactive terminal

Use the `interactive_shell` tool for persistent or explicitly targeted terminal work. Do not reproduce its operations with `bash` and raw `tmux` commands.

When the user directs work with phrases such as “at p%1” or “in p%3”, treat `p%N` as the server-wide tmux pane ID `%N` and pass it unchanged as `interactive_shell.target`. Run every terminal command for that task through that pane; do not run task commands in a separate shell.

- Use `action=list` to discover sessions and panes when no target was supplied.
- If the user supplied a target, use that pane. If it does not exist, report this and ask how to proceed rather than silently creating another pane.
- Use `action=capture` before deciding what input an existing interactive program needs.
- Use `action=send` for shell input, REPL/debugger commands, TUI interaction, or special keys such as `C-c`, `Enter`, `Up`, and `Escape`. Inspect the capture returned after each input before continuing.
- Use `action=run` only for a finite command when the pane is at a shell prompt. Use `send` for an already-running program.
- Use `action=create` when the user requests a new pane or when interactive work needs a persistent TTY and no pane was specified. Continue using the returned `p%N` target.
- Use `action=close` only for panes created by `interactive_shell`, and preserve useful panes unless cleanup was requested or clearly appropriate.

Never send passwords, tokens, or other secrets through `interactive_shell`; tool arguments and tmux history may persist. The tool refuses to write to the pane hosting Pi itself.
