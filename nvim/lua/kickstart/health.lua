local function check_version()
  if vim.fn.has 'nvim-0.12' == 1 then
    vim.health.ok('Neovim ' .. tostring(vim.version()))
  else
    vim.health.error('This configuration requires Neovim 0.12 or newer; see UPGRADE-0.12.md.')
  end
end

local function check_external_reqs()
  for _, exe in ipairs { 'git', 'make', 'unzip', 'rg', 'tar', 'curl' } do
    if vim.fn.executable(exe) == 1 then
      vim.health.ok('Found executable: ' .. exe)
    else
      vim.health.warn('Missing executable: ' .. exe)
    end
  end

  local compiler = false
  for _, exe in ipairs { 'cc', 'gcc', 'clang', 'cl' } do
    compiler = compiler or vim.fn.executable(exe) == 1
  end
  if compiler then
    vim.health.ok('Found a C compiler for Tree-sitter parsers')
  else
    vim.health.error('A C compiler is required to build Tree-sitter parsers')
  end

  if vim.fn.executable 'tree-sitter' ~= 1 then
    vim.health.error('Install tree-sitter-cli >= 0.26.1 using your package manager (not npm).')
  else
    local result = vim.system({ 'tree-sitter', '--version' }, { text = true }):wait(1000)
    local version = vim.version.parse(result.stdout or '')
    if result.code == 0 and version and vim.version.ge(version, '0.26.1') then
      vim.health.ok('tree-sitter-cli ' .. tostring(version))
    else
      vim.health.error('tree-sitter-cli >= 0.26.1 is required; see :checkhealth nvim-treesitter.')
    end
  end

  vim.health.info('Mason installs configured servers and formatters. Go supplies gofmt; Java/JDTLS also needs a suitable JDK and Python.')
end

return {
  check = function()
    vim.health.start 'kickstart.nvim'
    vim.health.info('System information: ' .. vim.inspect(vim.uv.os_uname()))
    check_version()
    check_external_reqs()
  end,
}
