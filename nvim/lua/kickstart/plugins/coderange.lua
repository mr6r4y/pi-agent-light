return {
  'mr6r4y/coderange.nvim',
  name = 'coderange.nvim',
  opts = {
    path_type = 'absolute',
  },
  keys = {
    {
      '<leader>;', -- Change this to your preferred mapping.
      function()
        require('coderange').copy()
      end,
      mode = { 'n', 'x' }, -- Normal and Visual modes.
      desc = 'Copy file path and line range',
    },
  },
}
