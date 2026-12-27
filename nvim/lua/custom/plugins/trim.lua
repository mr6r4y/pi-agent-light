return {
  {
    'cappyzawa/trim.nvim',
    opts = {
      trim_on_write = true,
      trim_trailing = true,
      trim_first_line = false,
      trim_last_line = false,
      ft_blocklist = { 'markdown', 'diff', 'gitcommit' }, -- Preserve Markdown hard breaks and patch content.
      highlight = false, -- 'listchars' already shows trailing whitespace.
    },
  },
}
