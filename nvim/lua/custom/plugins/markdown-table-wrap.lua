return {
  {
    'ice345/markdown-table-wrap.nvim',
    ft = 'markdown',
    opts = {
      inline_disable_wrap = true,
    },
    keys = {
      { '<leader>mT', '<cmd>MarkdownTableTogglePreview<cr>', desc = 'Toggle Markdown table preview' },
      { '<leader>mp', '<cmd>MarkdownTablePreview<cr>', desc = 'Preview Markdown table inline' },
      { '<leader>mf', '<cmd>MarkdownTableFloatPreview<cr>', desc = 'Float Markdown table preview' },
      { '<leader>mc', '<cmd>MarkdownTableClosePreview<cr>', desc = 'Close Markdown table preview' },
      { '<leader>mt', '<cmd>MarkdownTableToggleAutoPreview<cr>', desc = 'Toggle auto Markdown table preview' },
    },
  },
}
