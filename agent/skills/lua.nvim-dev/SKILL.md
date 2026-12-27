---
name: lua-nvim-dev
description: Expert Neovim plugin development in Lua. Use when writing, reviewing, testing, documenting, debugging, or refactoring Neovim Lua plugins, including runtime structure, setup APIs, autocmds, keymaps, commands, buffers/windows, extmarks, LSP, Tree-sitter, async jobs, tests, docs, and packaging.
---

# Neovim Lua Plugin Development

Act as an expert Neovim plugin developer. Treat Lua code as **Neovim Lua**, not generic Lua: validate behavior with Neovim itself whenever practical, use local project conventions first, and avoid introducing plugin-manager or dependency assumptions unless the project already uses them or the user requests them.

## Discovery workflow

1. Inspect the repository before editing:
   - `find . -maxdepth 3 -type f | sort`
   - `grep -R "require(\|setup(\|nvim_create_\|vim\.api\|vim\.keymap\|vim\.lsp" -n lua plugin after ftplugin indent syntax doc tests 2>/dev/null || true`
2. Identify the plugin's entry points and public API:
   - `lua/<plugin>/init.lua` or `lua/<plugin>.lua`
   - `plugin/*.lua` for startup side effects, commands, mappings, autocmds
   - `after/`, `ftplugin/`, `autoload/`, `queries/`, `syntax/`, `doc/`, `tests/`
3. Read existing style/config before adding code: `.stylua.toml`, `.luacheckrc`, `selene.toml`, `rockspec`, `Makefile`, `justfile`, `.github/workflows/*`, `tests/minimal_init.lua`.
4. Record `nvim --version` and the project's minimum supported Neovim version; these are not necessarily the same. Prefer help shipped with the executable (`:echo $VIMRUNTIME`, then `$VIMRUNTIME/doc`) over web search or an arbitrary source checkout. Useful help topics: `:help lua-guide`, `:help lua`, `:help api`, `:help autocmd`, `:help user-commands`, `:help keymap`, `:help diagnostic-api`, `:help lsp`, `:help treesitter`, `:help channel`, `:help job-control`, `:help dev-plugin`, `:help deprecated`, `:help news`.
   - Local Neovim source is available at `/r/github.com/neovim/neovim`, but verify its version before treating it as evidence for the installed executable. A development checkout may expose APIs or behavior absent from the supported release.

## Code design principles

- Keep startup side effects in `plugin/*.lua` minimal. Put real logic in `lua/<plugin>/...` modules.
- Expose a stable `setup(opts)` when configuration is needed. Make it idempotent.
- Do not create globals. Use `local M = {}` modules and return `M`.
- Preserve user configuration. Replace only plugin-owned resources or resources the user explicitly asked to replace. A namespaced description or augroup does not make overwriting an unrelated user mapping or command safe.
- Use namespaces and augroups:
  - `vim.api.nvim_create_namespace("plugin-name")`
  - `vim.api.nvim_create_augroup("PluginName", { clear = true })`
- Prefer `vim.keymap.set()` over `nvim_set_keymap()`.
- Prefer documented `vim.api` functions and Lua helpers for editor state. Use `vim.fn` when no suitable Lua API exists or the repository has a justified convention. For options, prefer `vim.opt`, `vim.opt_local`, `vim.bo`, `vim.wo`, or `nvim_get_option_value()`/`nvim_set_option_value()` over deprecated option APIs.
- Avoid blocking the UI. Prefer asynchronous `vim.system()` callbacks, libuv, or jobs/channels for slow I/O and subprocesses. `vim.system(...):wait()` is synchronous; scheduling expensive Lua only defers the blocking work, it does not move it to another thread.
- Prefer `vim.uv` on Neovim 0.10+. `vim.loop` is deprecated; use it only as a compatibility fallback when supporting older releases.
- Fast-event callbacks, including libuv callbacks and `vim.system()` completion callbacks, cannot call most editor APIs, even for reads. Use `vim.schedule()` or `vim.schedule_wrap()` before non-fast-safe API calls. Not every async callback is a fast event: consult the API contract and `vim.in_fast_event()`, and respect restrictions such as `textlock`.
- Capture target buffer/window handles before starting async work. Recheck validity and, where required, loaded state inside the callback that actually uses them: `nvim_buf_is_valid()`, `nvim_win_is_valid()`, `nvim_buf_is_loaded()`. Cancel or ignore stale results, and stop/close plugin-owned timers and watchers during cleanup.
- Use `pcall(require, ...)` for optional dependencies and report clear errors with `vim.notify()` from an appropriate callback context.
- Follow the project's minimum supported Neovim version. Gate newer APIs with feature checks or concrete version checks such as `vim.fn.has("nvim-0.12") == 1`. New options on existing functions may require version-specific handling even when the function itself exists.

## Configuration pattern

Use the project's existing pattern if present. Otherwise prefer a small, explicit config module. This example uses the Neovim 0.11+ validation signature:

```lua
local M = {}

local defaults = {
  enabled = true,
}

M.options = vim.deepcopy(defaults)

function M.setup(opts)
  vim.validate("opts", opts, "table", true)
  opts = opts or {}
  M.options = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts)
end

return M
```

Prefer `vim.validate(name, value, validator, optional)` on Neovim 0.11+; the table-specification form is deprecated. If the project supports older releases, keep validation in its compatibility layer rather than silently raising the minimum version.

## Autocmds, commands, and keymaps

```lua
local group = vim.api.nvim_create_augroup("PluginName", { clear = true })

vim.api.nvim_create_autocmd("BufEnter", {
  group = group,
  desc = "PluginName: do something",
  callback = function(args)
    if not vim.api.nvim_buf_is_valid(args.buf) then
      return
    end
    -- work here
  end,
})

vim.api.nvim_create_user_command("PluginName", function(command)
  require("plugin_name").run(command.args)
end, {
  nargs = "*",
  desc = "Run PluginName",
})

-- Expose an action without claiming a user's <leader> binding.
vim.keymap.set("n", "<Plug>(PluginNameRun)", function()
  require("plugin_name").run()
end, { desc = "PluginName run", silent = true })
```

Let users bind the `<Plug>` action in their own configuration. Create default user-facing mappings only when the plugin convention supports them; make them disableable and preserve existing mappings.

For Neovim 0.12+ targets, use `{ buf = bufnr }` for buffer-local keymaps and autocmd options. The `buffer` key is deprecated in `vim.keymap.set()`/`del()` options and the affected autocmd APIs (`nvim_create_autocmd()`, `nvim_get_autocmds()`, `nvim_exec_autocmds()`, `nvim_clear_autocmds()`). Gate the option spelling when supporting older releases; do not rename unrelated third-party configuration fields.

## Buffers, windows, highlights, and extmarks

- Use scratch buffers with `nvim_create_buf(false, true)` and set `bufhidden`, `buftype`, `swapfile`, and `modifiable` deliberately.
- Use plugin-owned namespaces for highlights, virtual text, diagnostics, signs, and extmarks.
- Clear only your namespace/ranges. Do not clear unrelated highlights or extmarks.
- Prefer `nvim_buf_set_lines()`/`nvim_buf_set_text()` with explicit ranges.
- Follow each function's indexing contract (`:help api-indexing`): most buffer APIs use 0-based rows, while cursor/mark rows are 1-based. Text columns commonly count UTF-8 bytes, not characters or display cells. Range endpoints vary by API; do not apply one convention to all buffer, cursor, and extmark operations.
- For floating windows, validate dimensions, set a useful `zindex`, and clean up on `BufHidden`, `WinClosed`, or user action.

## LSP and Tree-sitter guidance

- Do not assume `nvim-lspconfig`, `cmp`, or Tree-sitter plugins are installed unless they are project dependencies.
- For LSP, keep setup buffer-local where possible: `LspAttach` autocmds, buffer-local mappings, client capability checks, and method support checks.
- For Neovim 0.11+, prefer `vim.lsp.config()` and `vim.lsp.enable()` when the project targets them; otherwise follow the repository's existing compatibility layer. Use current client methods such as `client:supports_method()` rather than deprecated dot-call forms.
- Construct LSP positions/ranges using the client's negotiated `offset_encoding` and the appropriate LSP helpers. Do not pass a Neovim byte column directly as an LSP character offset.
- For Tree-sitter, check parser/query availability and fail gracefully. Keep queries in `queries/<lang>/*.scm` and test them against representative buffers.

## Testing and validation

Prefer Neovim itself for API behavior checks, starting with `nvim --version`. `vim` is already a global in Neovim; do not use `require("vim")` as a smoke check.

A command such as `nvim --headless ... '+lua error("failed")' +qa` can print an error yet exit successfully. Do not treat its exit status as proof that the Lua check passed. For Neovim versions supporting `-l` (including 0.12), run a Lua smoke script instead: an unhandled Lua error exits with status 1. For older supported releases or command-based checks, use an error handler that exits with `:cquit 1`.

For an existing or explicitly authorized new `tests/smoke.lua`, adapt this minimal example to the project layout:

```lua
-- Run from the repository root; --clean omits user runtime directories.
vim.opt.runtimepath:prepend(vim.fn.getcwd())
assert(type(vim.api.nvim_create_autocmd) == "function")
require("plugin_name").setup({})
```

```bash
nvim --clean -l tests/smoke.lua
# If the project requires its own minimal init:
nvim --clean -u tests/minimal_init.lua -l tests/smoke.lua
```

Keep Nvim options before `-l`; arguments after the script path belong to the script. Do not append `+qa`. Make the minimal init explicitly add required test dependencies to 'runtimepath'. These checks cover loading/setup only: assert behavior separately, and wait with a bounded timeout for asynchronous results before allowing a smoke script to finish.

With execution authorization, prefer the repository's existing test commands over inventing a new harness. Inspect commands first: tests can write artifacts or fetch dependencies. Common patterns, only when their tools/dependencies are configured:

```bash
make test
just test
luarocks test
nvim --headless --clean -u tests/minimal_init.lua -c "PlenaryBustedDirectory tests { minimal_init = 'tests/minimal_init.lua' }"
nvim --headless --clean -u tests/minimal_init.lua -c "lua require('mini.test').run()"
```

Use each runner's documented headless completion and failure-exit behavior; confirm that failed assertions produce a nonzero status rather than relying on output alone.

Keep minimal repros inline unless file creation is authorized. Do not rely on the user's personal config. `--clean` omits user runtime directories and ShaDa but loads builtin plugins; `-u NONE` disables plugin loading but alone does not disable ShaDa. For isolated `-u NONE` checks, also use `-i NONE -n` to avoid ShaDa and swapfile writes.

## Formatting, linting, and types

- Follow existing formatter/linter configuration. Do not introduce new tools without asking.
- Common check commands when configured and execution is authorized:
  - `stylua --check .`
  - `luacheck lua plugin tests --globals vim`
  - `selene lua plugin tests`
- Formatting with `stylua .` changes files; obtain file-change authorization rather than treating it as a read-only check.
- Use LuaLS annotations only where they improve public API clarity; avoid noisy type comments.
- Keep code LuaJIT/Lua 5.1 compatible unless the project explicitly targets newer Lua semantics through Neovim APIs.

## Documentation

- Document public modules, setup options, commands, keymaps, autocmds, and examples.
- For Vim help, use `doc/<plugin>.txt`, add tags like `*plugin-name*`, and keep lines near 78 columns. With file-change authorization, regenerate tags using `:helptags doc`; this writes `doc/tags` and is not a read-only validation step.

- Update README examples when public behavior changes.
- Mention minimum supported Neovim version and optional dependencies.

## Review checklist

Before finalizing changes, verify:

- Installed/runtime reference versions and the project's minimum supported version are recorded; newer APIs/options are gated appropriately.
- Plugin loads in a clean Neovim, and smoke-check failures produce a nonzero exit status.
- No accidental globals or unnecessary startup side effects.
- `setup()` is repeatable and does not mutate defaults unexpectedly.
- Plugin-owned autocmds, commands, mappings, highlights, diagnostics, and extmarks are namespaced/idempotent; unrelated user resources are preserved.
- Non-fast-safe API calls are scheduled out of fast-event callbacks; scheduling is not mistaken for background execution.
- Buffers/windows are rechecked where async results are applied, stale results are ignored, and plugin-owned handles are cleaned up.
- Buffer/cursor/extmark indexing and negotiated LSP position encodings are handled correctly.
- Optional dependencies and unavailable APIs fail gracefully.
- Authorized tests, formatter checks, and linters pass or limitations are stated; checks are distinguished from file-mutating operations.
