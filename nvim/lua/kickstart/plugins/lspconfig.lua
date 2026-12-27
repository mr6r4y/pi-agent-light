-- Neovim owns LSP configuration; nvim-lspconfig supplies server defaults.
return {
  {
    'folke/lazydev.nvim',
    ft = 'lua',
    opts = {
      library = {
        { path = '${3rd}/luv/library', words = { 'vim%.uv' } },
      },
    },
  },
  {
    'neovim/nvim-lspconfig',
    dependencies = {
      { 'mason-org/mason.nvim', opts = {} },
      'mason-org/mason-lspconfig.nvim',
      'WhoIsSethDaniel/mason-tool-installer.nvim',
      { 'j-hui/fidget.nvim', opts = {} },
      'saghen/blink.cmp',
    },
    config = function()
      local function disable_inactive_highlight()
        vim.api.nvim_set_hl(0, '@lsp.type.comment.cpp', {})
        vim.api.nvim_set_hl(0, '@lsp.type.comment.c', {})
      end

      vim.api.nvim_create_autocmd('ColorScheme', {
        group = vim.api.nvim_create_augroup('kickstart-lsp-inactive-highlight', { clear = true }),
        callback = disable_inactive_highlight,
      })
      disable_inactive_highlight()

      local largefile = require 'kickstart.largefile'
      local methods = vim.lsp.protocol.Methods
      local highlight_group = vim.api.nvim_create_augroup('kickstart-lsp-highlight', { clear = true })
      local lifecycle_group = vim.api.nvim_create_augroup('kickstart-lsp-lifecycle', { clear = true })

      local function supports(bufnr, method, excluded_client)
        for _, client in ipairs(vim.lsp.get_clients { bufnr = bufnr }) do
          if client.id ~= excluded_client and client:supports_method(method, bufnr) then
            return true
          end
        end
        return false
      end

      local function update_buffer_features(bufnr, excluded_client)
        if not vim.api.nvim_buf_is_valid(bufnr) or not vim.api.nvim_buf_is_loaded(bufnr) then
          return
        end

        -- Replace the buffer's callbacks rather than adding one pair per client.
        vim.api.nvim_clear_autocmds { group = highlight_group, buffer = bufnr }
        local highlight = not largefile.is_large(bufnr) and supports(bufnr, methods.textDocument_documentHighlight, excluded_client)
        vim.b[bufnr].minicursorword_disable = highlight or largefile.is_large(bufnr)
        if highlight then
          vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
            group = highlight_group,
            buffer = bufnr,
            callback = vim.lsp.buf.document_highlight,
          })
          vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
            group = highlight_group,
            buffer = bufnr,
            callback = vim.lsp.buf.clear_references,
          })
        else
          vim.api.nvim_buf_call(bufnr, vim.lsp.buf.clear_references)
        end

        if not largefile.is_large(bufnr) and supports(bufnr, methods.textDocument_inlayHint, excluded_client) then
          vim.keymap.set('n', '<leader>th', function()
            local filter = { bufnr = bufnr }
            vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled(filter), filter)
          end, { buffer = bufnr, desc = 'LSP: [T]oggle Inlay [H]ints' })
        else
          pcall(vim.keymap.del, 'n', '<leader>th', { buffer = bufnr })
        end
      end

      vim.api.nvim_create_autocmd('LspAttach', {
        group = lifecycle_group,
        callback = function(event)
          if largefile.is_large(event.buf) then
            -- Detach only this buffer, never stop a client shared by other buffers.
            vim.schedule(function()
              if vim.api.nvim_buf_is_valid(event.buf) then
                vim.lsp.buf_detach_client(event.buf, event.data.client_id)
              end
            end)
            return
          end

          local function map(keys, callback, desc)
            vim.keymap.set('n', keys, callback, { buffer = event.buf, desc = 'LSP: ' .. desc })
          end

          -- Keep core grn/gra/K mappings; these overrides intentionally use Telescope.
          local telescope = require 'telescope.builtin'
          map('grr', telescope.lsp_references, '[G]oto [R]eferences')
          map('gri', telescope.lsp_implementations, '[G]oto [I]mplementation')
          map('grd', telescope.lsp_definitions, '[G]oto [D]efinition')
          map('grD', vim.lsp.buf.declaration, '[G]oto [D]eclaration')
          map('gO', telescope.lsp_document_symbols, 'Open Document Symbols')
          map('gW', telescope.lsp_dynamic_workspace_symbols, 'Open Workspace Symbols')
          map('grt', telescope.lsp_type_definitions, '[G]oto [T]ype Definition')

          -- Preserve your preference for ctags rather than LSP-backed tag lookup.
          vim.bo[event.buf].tagfunc = ''
          update_buffer_features(event.buf)
        end,
      })

      vim.api.nvim_create_autocmd('LspDetach', {
        group = lifecycle_group,
        callback = function(event)
          -- LspDetach fires before the departing client disappears from get_clients().
          update_buffer_features(event.buf, event.data.client_id)
        end,
      })

      vim.diagnostic.config {
        severity_sort = true,
        float = { border = 'rounded', source = 'if_many' },
        underline = { severity = vim.diagnostic.severity.ERROR },
        signs = vim.g.have_nerd_font and {
          text = {
            [vim.diagnostic.severity.ERROR] = '󰅚 ',
            [vim.diagnostic.severity.WARN] = '󰀪 ',
            [vim.diagnostic.severity.INFO] = '󰋽 ',
            [vim.diagnostic.severity.HINT] = '󰌶 ',
          },
        } or {},
        virtual_text = { source = 'if_many', spacing = 2 },
      }

      vim.lsp.config('*', {
        capabilities = require('blink.cmp').get_lsp_capabilities(),
      })

      local servers = {
        clangd = { cmd = { 'clangd', '--clang-tidy' } },
        -- marksman = {},
        gopls = {},
        rust_analyzer = {},
        tsc = {}, -- Native TypeScript LSP; avoids ts_ls's tsserver.js dependency.
        jsonls = {},
        eslint = {},
        lua_ls = {
          settings = {
            Lua = { completion = { callSnippet = 'Replace' }, diagnostics = { globals = { 'vim' } } },
          },
        },
      }
      local server_names = vim.tbl_keys(servers)
      table.sort(server_names)
      for name, config in pairs(servers) do
        vim.lsp.config(name, config)
      end

      local ensure_installed = vim.list_extend(vim.deepcopy(server_names), {
        'stylua',
        'isort',
        'goimports',
        'prettier',
        'jdtls',
        'java-debug-adapter',
        'java-test',
      })
      require('mason-tool-installer').setup { ensure_installed = ensure_installed }

      -- Only enable intentional servers, not every package left over in Mason.
      -- JDTLS is installed above but started exclusively by ftplugin/java.lua.
      require('mason-lspconfig').setup {
        ensure_installed = {},
        automatic_enable = server_names,
      }

      -- Use the shared venv independently of shell activation or Mason's PATH.
      vim.lsp.config('pylsp', {
        cmd = { '/v/bin/pylsp' },
      })
      vim.lsp.enable 'pylsp'
    end,
  },
}
