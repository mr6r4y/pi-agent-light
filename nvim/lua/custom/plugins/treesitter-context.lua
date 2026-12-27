return {
  {
    'nvim-treesitter/nvim-treesitter-context',
    event = { 'BufReadPost', 'BufNewFile' },
    keys = {
      {
        '<leader>tt',
        '<cmd>TSContext toggle<CR>',
        desc = '[T]oggle [T]ree-sitter context',
      },
    },
    opts = {
      max_lines = 5,
      multiline_threshold = 1, -- Keep multiline signatures compact.
      trim_scope = 'inner', -- Preserve outer function/class headers.
      mode = 'cursor',
      on_attach = function(bufnr)
        -- Respect the shared large-file performance policy.
        return vim.bo[bufnr].buftype == '' and not require('kickstart.largefile').is_large(bufnr)
      end,
    },
  },
}
