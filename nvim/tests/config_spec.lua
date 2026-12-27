-- Offline regression checks: no Lazy startup, installs, servers, or file writes.
-- Run from the config directory with:
-- NVIM_LOG_FILE=/dev/null nvim --headless -u NONE --noplugin -n -i NONE -l tests/config_spec.lua
local root = vim.fs.dirname(vim.fs.dirname(vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p')))
-- Neovim's runtime Lua loader precedes package.path; exclude the installed user config too.
vim.opt.runtimepath = { root, vim.env.VIMRUNTIME, root .. '/after' }
package.path = root .. '/lua/?.lua;' .. root .. '/lua/?/init.lua;' .. package.path
vim.g.mapleader = ' '
local passed = 0

local function eq(actual, expected)
  assert(vim.deep_equal(actual, expected), 'expected ' .. vim.inspect(expected) .. ', got ' .. vim.inspect(actual))
end

local function load(path)
  return assert(loadfile(root .. '/' .. path))()
end

local function buffer(ft)
  local bufnr = vim.api.nvim_create_buf(false, false)
  vim.bo[bufnr].filetype = ft or ''
  return bufnr
end

local function mapping(bufnr, mode, lhs)
  return vim.api.nvim_buf_call(bufnr, function()
    return vim.fn.maparg(lhs, mode, false, true)
  end)
end

local function run(name, callback)
  local restore = {}
  local function patch(object, key, value)
    local original = object[key]
    restore[#restore + 1] = function()
      object[key] = original
    end
    object[key] = value
  end
  local ok, err = xpcall(function()
    callback(patch)
  end, debug.traceback)
  for i = #restore, 1, -1 do
    restore[i]()
  end
  for _, group in ipairs { 'kickstart-lsp-lifecycle', 'kickstart-lsp-highlight', 'kickstart-treesitter', 'kickstart-largefile' } do
    pcall(vim.api.nvim_del_augroup_by_name, group)
  end
  if not ok then
    error(name .. ': ' .. err)
  end
  passed = passed + 1
  print('PASS ' .. name)
end

run('all Lua files compile and lockfile is migrated', function()
  for _, path in ipairs(vim.fn.glob(root .. '/**/*.lua', false, true)) do
    assert(loadfile(path))
  end
  local lock = vim.json.decode(table.concat(vim.fn.readfile(root .. '/lazy-lock.json'), '\n'))
  for _, name in ipairs { 'Comment.nvim', 'LuaSnip', 'bigfile.nvim', 'nvim-dap-projects', 'nvim-web-devicons' } do
    assert(lock[name] == nil, name .. ' is still locked')
  end
  eq(lock['nvim-treesitter'].commit, 'ca581c3436fc2b236847f5b739ebc263739e5ca6')
  eq(lock['nvim-treesitter-textobjects'].commit, '5c7b0263797dfd1bd6202f2b219f3b53a80b2187')
end)

run('native commenting and indentation overrides', function()
  load 'lua/keymaps.lua'
  eq(vim.fn.maparg('<C-c>', 'n'), 'gcc')
  eq(vim.fn.maparg('<C-c>', 'x'), 'gc')
  assert(vim.fn.maparg('s', 'n') ~= '<Nop>')
  eq(vim.filetype.match { filename = 'example.js' }, 'javascript')
  for _, ft in ipairs { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact', 'lua', 'toml' } do
    local bufnr = buffer(ft)
    vim.api.nvim_buf_call(bufnr, function()
      load('after/ftplugin/' .. ft .. '.lua')
      eq(vim.bo.shiftwidth, 2)
      eq(vim.bo.tabstop, 2)
      assert(vim.bo.expandtab)
      assert(vim.b.undo_ftplugin:find('shiftwidth<', 1, true))
    end)
  end
end)

run('large-file detection preserves filetypes and handles nil/zero buffers', function(patch)
  local largefile = require 'kickstart.largefile'
  local bufnr = buffer('cpp')
  vim.api.nvim_set_current_buf(bufnr)
  local size = largefile.limit - 1
  patch(vim.uv, 'fs_stat', function()
    return { size = size }
  end)
  eq(largefile.is_large(), false)
  size = largefile.limit
  eq(largefile.is_large(0), true)
  largefile.setup()
  vim.api.nvim_exec_autocmds('BufReadPre', { buffer = bufnr })
  vim.api.nvim_exec_autocmds('BufWinEnter', { buffer = bufnr })
  assert(vim.wait(100, function()
    return vim.bo[bufnr].syntax == 'OFF'
  end))
  eq(vim.bo[bufnr].filetype, 'cpp')
  assert(vim.b[bufnr].minicursorword_disable)
end)

run('native LSP setup, multi-client lifecycle, and buffer-scoped hints', function(patch)
  local configs, installer, bridge, enabled = {}, nil, nil, nil
  local clients, detached = {}, {}
  patch(package.loaded, 'blink.cmp', { get_lsp_capabilities = function() return { test_completion = true } end })
  patch(package.loaded, 'mason-tool-installer', { setup = function(opts) installer = opts end })
  patch(package.loaded, 'mason-lspconfig', { setup = function(opts) bridge = opts end })
  patch(package.loaded, 'telescope.builtin', setmetatable({}, { __index = function() return function() end end }))
  patch(vim.lsp, 'config', function(name, config) configs[name] = config end)
  patch(vim.lsp, 'enable', function(name) enabled = name end)
  patch(vim.lsp, 'get_clients', function(filter) return clients[filter.bufnr] or {} end)
  patch(vim.lsp, 'buf_detach_client', function(bufnr, id) detached[#detached + 1] = { bufnr, id } end)
  load('lua/kickstart/plugins/lspconfig.lua')[2].config()
  eq(configs.clangd.cmd, { 'clangd', '--clang-tidy' })
  eq(configs.lua_ls.settings.Lua.completion.callSnippet, 'Replace')
  assert(configs['*'].capabilities.test_completion)
  eq(configs.pylsp.cmd, { '/v/bin/pylsp' })
  eq(enabled, 'pylsp')
  assert(bridge.handlers == nil and bridge.automatic_installation == nil)
  assert(not vim.tbl_contains(bridge.automatic_enable, 'jdtls'))
  assert(not vim.tbl_contains(bridge.automatic_enable, 'vtsls'))
  for _, tool in ipairs { 'jdtls', 'stylua', 'isort', 'goimports', 'prettier' } do
    assert(vim.tbl_contains(installer.ensure_installed, tool))
  end
  for _, tool in ipairs { 'pylsp', 'black' } do
    assert(not vim.tbl_contains(installer.ensure_installed, tool))
  end

  local a, b = buffer('lua'), buffer('lua')
  local function client(id)
    return { id = id, supports_method = function() return true end }
  end
  clients[a], clients[b] = { client(1), client(2) }, { client(3) }
  local function event(kind, bufnr, id)
    vim.api.nvim_exec_autocmds(kind, { buffer = bufnr, data = { client_id = id } })
  end
  local function count(bufnr)
    return #vim.api.nvim_get_autocmds { group = 'kickstart-lsp-highlight', buffer = bufnr, event = 'CursorHold' }
  end
  event('LspAttach', a, 1)
  event('LspAttach', a, 2)
  event('LspAttach', b, 3)
  eq(count(a), 1)
  eq(count(b), 1)
  local hint_state = { [a] = false, [b] = false }
  patch(vim.lsp.inlay_hint, 'is_enabled', function(filter) return hint_state[filter.bufnr] end)
  patch(vim.lsp.inlay_hint, 'enable', function(state, filter)
    assert(filter and filter.bufnr, 'inlay toggle must be buffer-local')
    hint_state[filter.bufnr] = state
  end)
  mapping(a, 'n', '<leader>th').callback()
  eq(hint_state[a], true)
  eq(hint_state[b], false)
  event('LspDetach', a, 1)
  eq(count(a), 1)
  clients[a] = { clients[a][2] }
  event('LspDetach', a, 2)
  eq(count(a), 0)
  eq(count(b), 1)
  eq(vim.b[a].minicursorword_disable, false)
  vim.b[a].kickstart_largefile = true
  event('LspAttach', a, 4)
  assert(vim.wait(100, function() return #detached == 1 end))
  eq(detached[1], { a, 4 })
end)

run('Tree-sitter uses prebuilt parsers without runtime installs or key conflicts', function(patch)
  local starts, moves = {}, {}
  local installs, updates = 0, 0
  local have_parser = { lua = true, ruby = true, dockerfile = true }
  patch(package.loaded, 'nvim-treesitter', {
    setup = function() end,
    install = function()
      installs = installs + 1
      error('Runtime parser installation is forbidden')
    end,
    update = function()
      updates = updates + 1
      error('Runtime parser updates are forbidden')
    end,
  })
  patch(package.loaded, 'nvim-treesitter-textobjects', { setup = function() end })
  patch(package.loaded, 'nvim-treesitter-textobjects.move', setmetatable({}, {
    __index = function(_, method)
      return function(capture) moves[#moves + 1] = { method, capture } end
    end,
  }))
  -- Using prebuilt parsers must not depend on the CLI being available.
  local executable = vim.fn.executable
  patch(vim.fn, 'executable', function(name) return name == 'tree-sitter' and 0 or executable(name) end)
  patch(vim.treesitter, 'get_parser', function(_, lang) return have_parser[lang] and {} or nil end)
  patch(vim.treesitter, 'start', function(bufnr, lang) starts[bufnr] = lang end)
  patch(vim.treesitter.query, 'get', function() return {} end)
  local selected
  patch(vim.treesitter, 'select', function(target) selected = target end)
  local a, b, ruby, docker, big = buffer('lua'), buffer('python'), buffer('ruby'), buffer('dockerfile'), buffer('lua')
  vim.bo[b].syntax, vim.bo[b].indentexpr = 'python', 'GetPythonIndent()'
  vim.bo[ruby].indentexpr = 'GetRubyIndent()'
  vim.b[big].kickstart_largefile = true
  local spec = load('lua/kickstart/plugins/treesitter.lua')[1]
  eq(spec.build, nil) -- Lazy must not run TSUpdate at runtime either.
  spec.config()
  eq(starts[a], 'lua')
  eq(starts[b], nil)
  eq(starts[docker], nil)
  eq(starts[big], nil)
  eq(vim.bo[b].syntax, 'python')
  eq(vim.bo[b].indentexpr, 'GetPythonIndent()')
  eq(vim.bo[ruby].indentexpr, 'GetRubyIndent()')
  eq(vim.bo[ruby].syntax, 'ruby')
  eq(vim.bo[a].indentexpr, "v:lua.require'nvim-treesitter'.indentexpr()")
  eq(mapping(a, 'n', ']c'), {})
  mapping(a, 'n', ']]').callback()
  eq(moves[1], { 'goto_next_start', '@class.outer' })
  mapping(a, 'n', ']a').callback()
  eq(moves[2], { 'goto_next_start', '@parameter.inner' })
  mapping(a, 'n', '<C-space>').callback()
  eq(selected, 'parent')

  -- Missing selected and unselected languages never trigger downloads.
  local missing, present = buffer('ada'), buffer('lua')
  for _, bufnr in ipairs { b, missing, present } do
    vim.api.nvim_exec_autocmds('FileType', { buffer = bufnr })
  end
  assert(vim.wait(100, function() return starts[present] == 'lua' end))
  eq(starts[b], nil)
  eq(starts[missing], nil)
  eq(installs, 0)
  eq(updates, 0)
end)

run('Tree-sitter context is compact, toggleable, and skips large or special buffers', function()
  local spec = load('lua/custom/plugins/treesitter-context.lua')[1]
  eq(spec[1], 'nvim-treesitter/nvim-treesitter-context')
  eq(spec.event, { 'BufReadPost', 'BufNewFile' })
  eq(spec.keys[1][1], '<leader>tt')
  eq(spec.keys[1][2], '<cmd>TSContext toggle<CR>')
  eq(spec.opts.max_lines, 3)
  eq(spec.opts.multiline_threshold, 1)
  eq(spec.opts.trim_scope, 'inner')
  eq(spec.opts.mode, 'cursor')

  local normal, big, special = buffer('lua'), buffer('lua'), buffer('lua')
  vim.b[big].kickstart_largefile = true
  vim.bo[special].buftype = 'nofile'
  eq(spec.opts.on_attach(normal), true)
  eq(spec.opts.on_attach(big), false)
  eq(spec.opts.on_attach(special), false)
end)

run('Java launcher, root-hashed workspaces, bundles, and snippet capabilities', function(patch)
  local configs, directories = {}, {}
  local root_dir = '/projects/one/app'
  local executable = vim.fn.executable
  patch(vim.fn, 'executable', function(name) return name == 'jdtls' and 1 or executable(name) end)
  patch(vim.fn, 'stdpath', function() return '/isolated/data' end)
  patch(vim.fn, 'mkdir', function(path) directories[#directories + 1] = path end)
  patch(vim.fn, 'filereadable', function(path) return path:match('%.jar$') and 1 or 0 end)
  patch(vim.fn, 'glob', function()
    return { '/test/test.jar', '/test/jacocoagent.jar', '/test/com.microsoft.java.test.runner-jar-with-dependencies.jar' }
  end)
  patch(vim.fs, 'root', function() return root_dir end)
  patch(vim.uv, 'fs_realpath', function(path) return path end)
  patch(vim.env, 'JAVA_21_HOME', '/jdks/21')
  patch(package.loaded, 'blink.cmp', { get_lsp_capabilities = function() return { test_completion = true } end })
  patch(package.loaded, 'jdtls', {
    extendedClientCapabilities = {},
    start_or_attach = function(config) configs[#configs + 1] = config end,
  })
  vim.api.nvim_set_current_buf(buffer('java'))
  load 'ftplugin/java.lua'
  root_dir = '/projects/two/app'
  load 'ftplugin/java.lua'
  assert(directories[1] ~= directories[2], 'equal project basenames must not share a workspace')
  eq(configs[1].cmd[1], 'jdtls')
  eq(configs[1].cmd[#configs[1].cmd - 1], '-data')
  eq(configs[1].root_dir, '/projects/one/app')
  eq(configs[1].settings.java.configuration.runtimes[1].name, 'JavaSE-21')
  assert(configs[1].capabilities.test_completion)
  eq(#configs[1].init_options.bundles, 2)
end)

run('DAP only executes the explicit global file after trust approval', function(patch)
  local dap = {
    adapters = { keep = true }, configurations = { keep = true },
    listeners = { after = { event_initialized = {} }, before = { event_terminated = {}, event_exited = {} } },
  }
  patch(package.loaded, 'dap', dap)
  patch(package.loaded, 'dapui', { setup = function() end, open = function() end, close = function() end })
  for _, name in ipairs { 'mason-nvim-dap', 'nvim-dap-virtual-text', 'dap-go' } do
    patch(package.loaded, name, { setup = function() end })
  end
  patch(vim.fn, 'filereadable', function() return 1 end)
  local trusted, asked = false, nil
  patch(vim.secure, 'read', function(path)
    asked = path
    return trusted and 'vim.g.kickstart_dap_test = true' or nil
  end)
  local spec = load 'lua/kickstart/plugins/debug.lua'
  assert(not vim.tbl_contains(spec.dependencies, 'ldelossa/nvim-dap-projects'))
  spec.config()
  eq(vim.g.kickstart_dap_test, nil)
  eq(asked, vim.fn.expand '~/configs/nvim-dap/c.lua')
  trusted = true
  spec.config()
  eq(vim.g.kickstart_dap_test, true)
  vim.g.kickstart_dap_test = nil
  assert(dap.adapters.keep and dap.configurations.keep)
end)

run('formatting policies and whitespace-sensitive filetypes', function()
  local opts = load('lua/kickstart/plugins/conform.lua')[1].opts
  eq(opts.formatters.black.command, '/v/bin/black')
  eq(opts.formatters_by_ft.python, { 'isort', 'black' })
  eq(opts.format_on_save(buffer('c')), nil)
  local big = buffer('lua')
  vim.b[big].kickstart_largefile = true
  eq(opts.format_on_save(big), nil)
  eq(opts.format_on_save(buffer('lua')).lsp_format, 'fallback')
  for _, ft in ipairs { 'javascriptreact', 'typescript', 'typescriptreact' } do
    assert(vim.tbl_contains(opts.formatters_by_ft[ft], 'prettier'))
  end
  local trim = load('lua/custom/plugins/trim.lua')[1].opts
  assert(vim.tbl_contains(trim.ft_blocklist, 'markdown'))
  assert(vim.tbl_contains(trim.ft_blocklist, 'diff'))
end)

run('MiniAI preserves native node selection and MiniIcons supplies devicons', function(patch)
  local ai, icons, mocked
  patch(package.loaded, 'mini.ai', { setup = function(opts) ai = opts end })
  patch(package.loaded, 'mini.surround', { setup = function() end })
  patch(package.loaded, 'mini.cursorword', { setup = function() end })
  patch(package.loaded, 'mini.icons', {
    setup = function(opts) icons = opts end,
    mock_nvim_web_devicons = function() mocked = true end,
  })
  patch(package.loaded, 'mini.statusline', { setup = function() end })
  load('lua/kickstart/plugins/mini.lua')[1].config()
  eq(ai.mappings, { around_next = 'aN', inside_next = 'iN' })
  assert(icons and mocked)
  local flash = load('lua/custom/plugins/flash.lua')[1]
  eq(flash.keys[1][1], '<leader>j')
  eq(flash.keys[2][1], '<leader>J')
end)

run('active plugin graph has no superseded dependencies', function(patch)
  local specs
  patch(package.loaded, 'lazy', { setup = function(value) specs = value end })
  load 'lua/lazy-plugins.lua'
  local plugins = {}
  local function visit(spec)
    if type(spec) == 'string' then
      plugins[spec] = true
    elseif type(spec) == 'table' then
      if type(spec[1]) == 'string' then
        plugins[spec[1]] = true
      end
      for _, child in ipairs(spec) do visit(child) end
      for _, child in ipairs(spec.dependencies or {}) do visit(child) end
    end
  end
  visit(specs)
  for _, name in ipairs { 'numToStr/Comment.nvim', 'L3MON4D3/LuaSnip', 'LunarVim/bigfile.nvim', 'ldelossa/nvim-dap-projects', 'nvim-tree/nvim-web-devicons' } do
    assert(not plugins[name], name .. ' is still active')
  end
  assert(plugins['nvim-mini/mini.nvim'])
  assert(plugins['nvim-telescope/telescope-file-browser.nvim'])
  assert(plugins['nvim-treesitter/nvim-treesitter-context'])
end)

print(('All %d offline configuration checks passed.'):format(passed))
