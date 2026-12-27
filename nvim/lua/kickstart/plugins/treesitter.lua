return {
  {
    'nvim-treesitter/nvim-treesitter',
    branch = 'main',
    lazy = false, -- The rewritten plugin does not support lazy-loading.
    dependencies = {
      { 'nvim-treesitter/nvim-treesitter-textobjects', branch = 'main' },
    },
    config = function()
      local ok, ts = pcall(require, 'nvim-treesitter')
      if not ok or type(ts.install) ~= 'function' then
        vim.notify('Tree-sitter needs its new main branch. Run :Lazy restore, then restart Neovim.', vim.log.levels.ERROR)
        return
      end

      ts.setup { install_dir = vim.fn.stdpath 'data' .. '/site' }
      require('nvim-treesitter-textobjects').setup { move = { set_jumps = true } }

      local largefile = require 'kickstart.largefile'

      local function configure_buffer(bufnr)
        if not vim.api.nvim_buf_is_valid(bufnr) or not vim.api.nvim_buf_is_loaded(bufnr) then
          return
        end
        if vim.bo[bufnr].buftype ~= '' or largefile.is_large(bufnr) then
          return
        end

        local ft = vim.bo[bufnr].filetype
        local lang = vim.treesitter.language.get_lang(ft)
        if not lang then
          return
        end
        local ok, parser = pcall(vim.treesitter.get_parser, bufnr, lang)
        if not ok or not parser then
          return -- Parsers are provisioned at image build time; never install here.
        end

        if ft ~= 'dockerfile' then
          pcall(vim.treesitter.start, bufnr, lang)
        end
        if ft == 'ruby' then
          vim.bo[bufnr].syntax = 'ruby' -- Ruby indentation still needs regex syntax.
        elseif vim.treesitter.query.get(lang, 'indents') then
          vim.bo[bufnr].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        end

        vim.keymap.set({ 'n', 'x' }, '<C-space>', function()
          vim.treesitter.select('parent', vim.v.count1)
        end, { buffer = bufnr, desc = 'Expand syntax node selection' })
        vim.keymap.set('x', '<BS>', function()
          vim.treesitter.select('child', vim.v.count1)
        end, { buffer = bufnr, desc = 'Shrink syntax node selection' })

        if not vim.treesitter.query.get(lang, 'textobjects') then
          return
        end
        local bindings = {
          { ']f', 'goto_next_start', '@function.outer' },
          { ']F', 'goto_next_end', '@function.outer' },
          { '[f', 'goto_previous_start', '@function.outer' },
          { '[F', 'goto_previous_end', '@function.outer' },
          { ']]', 'goto_next_start', '@class.outer' },
          { ']C', 'goto_next_end', '@class.outer' },
          { '[[', 'goto_previous_start', '@class.outer' },
          { '[C', 'goto_previous_end', '@class.outer' },
          { ']a', 'goto_next_start', '@parameter.inner' },
          { ']A', 'goto_next_end', '@parameter.inner' },
          { '[a', 'goto_previous_start', '@parameter.inner' },
          { '[A', 'goto_previous_end', '@parameter.inner' },
        }
        for _, binding in ipairs(bindings) do
          local lhs, method, capture = unpack(binding)
          vim.keymap.set({ 'n', 'x', 'o' }, lhs, function()
            require('nvim-treesitter-textobjects.move')[method](capture, 'textobjects')
          end, { buffer = bufnr, desc = 'Tree-sitter: ' .. method .. ' ' .. capture })
        end
      end

      local group = vim.api.nvim_create_augroup('kickstart-treesitter', { clear = true })
      vim.api.nvim_create_autocmd('FileType', {
        group = group,
        callback = function(event)
          vim.schedule(function()
            if not vim.api.nvim_buf_is_valid(event.buf) or largefile.is_large(event.buf) then
              return
            end
            configure_buffer(event.buf)
          end)
        end,
      })

      for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
        configure_buffer(bufnr)
      end
    end,
  },
}
