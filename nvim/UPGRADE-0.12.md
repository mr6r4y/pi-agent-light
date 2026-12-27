# Neovim 0.12 migration

This configuration now requires **Neovim 0.12 or newer** and targets stable
**0.12.6**. Neovim itself and already downloaded plugins have not been upgraded by
the configuration edits.

## Finish the upgrade

1. Keep a copy of the old configuration, lockfile, and Neovim binary.
   For a parallel trial, use a separate `NVIM_APPNAME` and its own configuration
   and data directories; do not share parser installations with the old editor.
2. Install Neovim 0.12.6 and the parser build prerequisites:
   - a C compiler;
   - `tree-sitter-cli >= 0.26.1`, installed through your package manager, **not npm**;
   - `tar`, `curl`, `git`, and `make`.
   Existing language tooling still needs its platform prerequisites, including
   Node/npm, Go, and a suitable Java installation where relevant.
3. Start the new Neovim and run:

   ```vim
   :Lazy restore
   ```

   The lockfile changes only the two Tree-sitter revisions and removes unused
   plugin entries. Other versions remain pinned. Restore checks out the new
   revisions; it can download plugins and run their build steps. If an old
   Tree-sitter checkout is still installed, the config reports this and leaves
   the rest of Neovim available so you can run Restore.
4. Build the Docker image before use. Its `install/install-neovim.sh` provisions
   the configured servers/formatters and the Tree-sitter parser whitelist, plus
   declared parser/query dependencies. Startup, filetype events, and Lazy build
   hooks do not install or update parsers. To support another language, add it
   to the installer's whitelist and rebuild the image. Missing parsers leave
   Tree-sitter features disabled without triggering a runtime download.
5. Check the result:

   ```vim
   :checkhealth kickstart vim.lsp nvim-treesitter mason
   :ConformInfo
   :verbose nmap ]c
   :verbose xmap an
   ```

   Test a C/C++ buffer, Lua buffer, JavaScript/TypeScript buffer, Markdown file,
   and Java project. A JS/TS buffer should have one TypeScript client
   (`ts_ls`), plus ESLint when applicable. C/C++ should use `clangd --clang-tidy`.

Do not use a blanket `:Lazy update` as part of this first migration. Once the
pinned configuration works, update additional plugins in small groups.
Unused downloaded plugins may remain on disk; cleaning them is optional.

## Intentional changes

| Feature | New behavior |
| --- | --- |
| Flash jump / Tree-sitter jump | `<leader>j` / `<leader>J`; MiniSurround retains `sa`, `sd`, `sr`, etc. |
| Comments | Native `gc` / `gcc`; `<C-c>` toggles line comments in normal/visual mode. Comment.nvim's `gb` / `gbc` block workflow is removed. |
| Node selection | Native visual `an` / `in`; `<C-space>` expands and visual `<BS>` shrinks a Tree-sitter selection. |
| MiniAI next object | `aN` / `iN` instead of `an` / `in`; previous-object `al` / `il` remains. |
| Class navigation | `]]` / `[[` for class starts, `]C` / `[C` for ends. |
| Git navigation | `]c` / `[c` belongs to Gitsigns/diff, not Tree-sitter classes. |
| Snippets | Blink uses `vim.snippet`; LuaSnip and its regex build are removed. |
| Icons | MiniIcons supplies the devicons compatibility API; a separate devicons plugin is unnecessary. |
| TypeScript | Only `ts_ls` is installed/enabled; leftover `vtsls` packages are not automatically enabled. |
| C/C++ formatting | Save formatting remains disabled; manual `<leader>f` remains available. |
| Trimming | No automatic trim for Markdown, diff, or gitcommit buffers. Leading/trailing blank lines are preserved elsewhere. |
| Large files | At least 5 MiB: stop Tree-sitter highlighting, detach LSP from that buffer, skip Conform formatting, and disable cursor-word highlights/folding. Keep the filetype and undo behavior. |

Core LSP rename and code-action mappings are retained. Telescope still supplies
the configured navigation pickers. Mason, nvim-lspconfig, Blink, Lazy, Fidget,
and MiniStatusline remain because their useful features are not all replaced by
core APIs.

## Java

JDTLS is installed by Mason but starts only through `ftplugin/java.lua`, preventing
duplicate clients. The `jdtls` launcher uses `JAVA_HOME`/PATH and determines the
installed launcher JAR and OS configuration itself. Ensure that the selected JDK
meets the requirements of your installed JDTLS version.

If a project specifically needs a Java 21 runtime, set `JAVA_21_HOME` to that JDK.
The configuration then registers it with the proper `JavaSE-21` identifier.
Additional project runtimes can be added under
`settings.java.configuration.runtimes`.

Workspaces now live in `stdpath('data')/jdtls-workspace/<name>-<root-hash>`.
Old `~/jdtls-workspace` directories are left untouched; the new workspace may
need to reindex. Missing Java debug/test bundles are ignored until installed.

## Debugger trust

Repository-local `.nvim-dap.lua` and related Lua files are no longer discovered
or executed automatically.

Your explicit `~/configs/nvim-dap/c.lua` is still supported, but
`vim.secure.read()` requires trust approval before its contents execute.
Declining trust leaves the other debugger configurations intact.
Review such code before trusting it.

## Offline checks

From this configuration directory:

```sh
NVIM_LOG_FILE=/dev/null nvim --headless -u NONE --noplugin -n -i NONE -l tests/config_spec.lua
```

The checks compile Lua and exercise the configuration with mocked installers,
parsers, clients, and trust decisions. They never start Lazy, install tools,
launch servers/debuggers, create JDTLS workspaces, or write buffers. They can run
on Neovim 0.11.7 as well, but **do not substitute for a full 0.12.6 runtime test**.
