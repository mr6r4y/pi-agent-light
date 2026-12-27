#!/bin/bash
set -euo pipefail

NVIM_VERSION="${NVIM_VERSION:-0.12.6}"
# Keep the migration's tested lockfile by default. Set to 1 to update plugins too.
export NVIM_UPDATE_PLUGINS="${NVIM_UPDATE_PLUGINS:-0}"
case "$NVIM_UPDATE_PLUGINS" in
    0|1) ;;
    *) echo "NVIM_UPDATE_PLUGINS must be 0 or 1" >&2; exit 1 ;;
esac

# Docker RUN does not source env.sh. Reuse the external Rust toolchain and
# Tree-sitter CLI; /opt must be bind-mounted into this build step.
export CARGO_HOME="${CARGO_HOME:-/opt/cargo}"
export RUSTUP_HOME="${RUSTUP_HOME:-/opt/rustup}"
export NVIM_HOME="/opt/nvim"
export PATH="$CARGO_HOME/bin:$NVIM_HOME/bin:/usr/local/bin:/opt/go/bin:$HOME/go/bin:$PATH"
# Mason's Go packages need /go/bin, and JDTLS needs the installed JDK.
SDKMAN_DIR="${SDKMAN_DIR:-/opt/sdkman}"
if [[ -d "$SDKMAN_DIR/candidates/java/current" ]]; then
    export JAVA_HOME="$SDKMAN_DIR/candidates/java/current"
    export PATH="$JAVA_HOME/bin:$PATH"
fi
for cmd in curl tar gzip git cc make unzip go java node npm python3 cargo tree-sitter; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Missing Neovim build prerequisite: $cmd" >&2
        exit 1
    fi
done
# Fail before downloads if the external toolchain is missing or cannot run.
"$CARGO_HOME/bin/cargo" --version
"$CARGO_HOME/bin/tree-sitter" --version

# Use named downloads and an explicit destination so rerunning is safe and
# does not depend on the working directory or unrelated nvim-* archives.
if [ ! -x "$NVIM_HOME/bin/nvim" ]; then
    tmpdir="$(mktemp -d)"
    trap 'rm -rf "$tmpdir"' EXIT
    curl -fL --retry 3 -o "$tmpdir/nvim.tar.gz" \
        "https://github.com/neovim/neovim/releases/download/v${NVIM_VERSION}/nvim-linux-x86_64.tar.gz"
    mkdir -p "$NVIM_HOME"
    tar -xzf "$tmpdir/nvim.tar.gz" -C "$NVIM_HOME" --strip-components=1
fi

export XDG_DATA_HOME="/opt/local/share"
export XDG_STATE_HOME="/opt/state"

mkdir -p $XDG_DATA_HOME
mkdir -p $XDG_STATE_HOME

# pylsp is intentionally managed outside Mason in this configuration.
python3 -m pip install --upgrade python-lsp-server black

# Do not run init.lua yet: it starts asynchronous parser/tool installers.
# This build-only session discovers the same plugin/tool specs, but explicitly
# owns and waits for each installation. Nothing below changes runtime config.
nvim --headless -u NONE -n -i NONE -l /dev/stdin <<'LUA'
local timeout = 30 * 60 * 1000
local errors = {}
local notify = vim.notify
vim.notify = function(message, level, opts)
  if level == vim.log.levels.ERROR then
    errors[#errors + 1] = tostring(message)
  end
  return notify(message, level, opts)
end

local function check_errors()
  assert(#errors == 0, table.concat(errors, '\n'))
  local plugin = require('lazy.core.plugin')
  for name, spec in pairs(require('lazy.core.config').plugins) do
    assert(spec._.installed, 'Plugin not installed: ' .. name)
    assert(not plugin.has_errors(spec), 'Plugin install/build failed: ' .. name)
  end
end

local function main()
  vim.opt.loadplugins = true -- -u NONE disables this; Lazy needs it enabled.
  vim.opt.rtp:prepend(vim.fn.stdpath('config'))
  vim.g.mapleader, vim.g.maplocalleader = ' ', ' '
  require('lazy-bootstrap')
  local lazy = require('lazy')
  local setup = lazy.setup

  -- Defer configurations and all event/key/filetype triggers until plugins
  -- are checked out. TSUpdate is asynchronous; handle it explicitly below.
  local function defer(spec)
    if type(spec) ~= 'table' then
      return
    end
    if type(spec[1]) == 'string' then
      spec.lazy = true
      spec.init, spec.event, spec.keys, spec.ft, spec.cmd = nil, nil, nil, nil, nil
      if spec[1] == 'nvim-treesitter/nvim-treesitter' then
        spec.build = false
      end
    end
    for _, child in ipairs(spec) do
      defer(child)
    end
    defer(spec.dependencies)
  end
  lazy.setup = function(spec, opts)
    defer(spec)
    opts.install = { missing = false }
    opts.defaults = { lazy = true }
    opts.checker = { enabled = false }
    opts.change_detection = { enabled = false }
    setup(spec, opts)
  end
  require('lazy-plugins')
  lazy.setup = setup

  print('Installing plugins from lazy-lock.json')
  lazy.install { wait = true, show = false, lockfile = true }
  check_errors()
  if vim.env.NVIM_UPDATE_PLUGINS == '1' then
    print('Updating plugin revisions')
    lazy.update { wait = true, show = false }
  else
    lazy.restore { wait = true, show = false }
  end
  check_errors()

  local plugins = require('lazy.core.config').plugins
  local function add_plugin(name)
    assert(plugins[name], 'Missing plugin spec: ' .. name)
    vim.opt.rtp:prepend(plugins[name].dir)
  end

  print('Installing/updating configured Tree-sitter parsers')
  add_plugin('nvim-treesitter')
  local ts = require('nvim-treesitter')
  ts.setup { install_dir = vim.fn.stdpath('data') .. '/site' }
  -- Keep the image focused on these languages; runtime never installs parsers.
  local languages = {
    'bash', 'c', 'cpp', 'c3', 'diff', 'go', 'html', 'java', 'javascript', 'jsdoc', 'json',
    'lua', 'luadoc', 'markdown', 'markdown_inline', 'python', 'query', 'rust', 'toml',
    'tsx', 'typescript', 'vim', 'vimdoc',
  }
  local options = { max_jobs = 4, summary = true }
  assert(ts.install(languages, options):wait(timeout), 'Tree-sitter installation failed')
  assert(ts.update(languages, options):wait(timeout), 'Tree-sitter update failed')
  -- Dependencies include query-only languages (e.g. ecma), not just binaries.
  local expected = require('nvim-treesitter.config').norm_languages(vim.deepcopy(languages), { unsupported = true })
  local definitions = require('nvim-treesitter.parsers')
  local installed = {
    parsers = ts.get_installed('parsers'),
    queries = ts.get_installed('queries'),
  }
  for _, lang in ipairs(expected) do
    local kind = definitions[lang].install_info and 'parsers' or 'queries'
    assert(vim.tbl_contains(installed[kind], lang), 'Missing Tree-sitter ' .. kind .. ': ' .. lang)
  end

  print('Updating Mason registry')
  require('mason').setup()
  local registry = require('mason-registry')
  local refreshed, refresh_ok = false, false
  registry.update(function(ok)
    refreshed, refresh_ok = true, ok
  end)
  assert(vim.wait(timeout, function() return refreshed end, 100), 'Mason registry update timed out')
  assert(refresh_ok, 'Mason registry update failed')

  -- Capture the actual ensure_installed lists instead of duplicating them in
  -- this script. Suppress their background installers in this process only.
  local wanted = {}
  local tools = require('mason-tool-installer')
  local tools_setup = tools.setup
  tools.setup = function(opts)
    vim.list_extend(wanted, vim.deepcopy(opts.ensure_installed or {}))
    opts.run_on_start = false
    tools_setup(opts)
  end
  local dap = require('mason-nvim-dap')
  local dap_setup = dap.setup
  dap.setup = function(opts)
    vim.list_extend(wanted, vim.deepcopy(opts.ensure_installed or {}))
    opts.ensure_installed, opts.automatic_installation = {}, false
    dap_setup(opts)
  end
  lazy.load { plugins = { 'nvim-lspconfig', 'nvim-dap' } }
  tools.setup, dap.setup = tools_setup, dap_setup
  check_errors()
  assert(#wanted > 0, 'No configured Mason tools were discovered')

  local lsp_map = require('mason-lspconfig').get_mappings().lspconfig_to_package
  local dap_map = require('mason-nvim-dap.mappings.source').nvim_dap_to_package
  local packages = {}
  for _, item in ipairs(wanted) do
    item = type(item) == 'table' and item or { item }
    if not item.condition or item.condition() then
      local name = lsp_map[item[1]] or dap_map[item[1]] or item[1]
      local pkg = registry.get_package(name)
      local version = item.version or pkg:get_latest_version()

      -- Work around the mismatched JDTLS v1.64.0 snapshot timestamp.
      if name == 'jdtls' and not item.version and version == 'v1.64.0' then
        version = 'v1.63.0'
      end

      packages[name] = { pkg = pkg, version = version }
    end
  end

  local pending, failures = 0, {}
  for name, target in pairs(packages) do
    local pkg = target.pkg
    if not pkg:is_installed() or pkg:get_installed_version() ~= target.version then
      print('Installing/updating Mason package: ' .. name)
      pending = pending + 1
      pkg:install({ version = target.version }, vim.schedule_wrap(function(ok, err)
        if not ok then
          failures[#failures + 1] = name .. ': ' .. tostring(err)
        end
        pending = pending - 1
      end))
    end
  end
  assert(vim.wait(timeout, function() return pending == 0 end, 100), 'Mason package installation timed out')
  assert(#failures == 0, table.concat(failures, '\n'))
  for name, target in pairs(packages) do
    assert(target.pkg:is_installed(), 'Mason package missing: ' .. name)
    assert(target.pkg:get_installed_version() == target.version, 'Mason package outdated: ' .. name)
  end
  check_errors()
  print('Neovim plugins, parsers, language servers, formatters and debuggers are ready')
end

local ok, err = xpcall(main, debug.traceback)
if not ok then
  io.stderr:write(err .. '\n')
  vim.cmd('cquit 1')
end
vim.cmd('qall!')
LUA
