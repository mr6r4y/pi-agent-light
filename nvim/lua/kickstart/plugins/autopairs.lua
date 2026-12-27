-- autopairs
-- https://github.com/windwp/nvim-autopairs

return {
  'windwp/nvim-autopairs',
  event = 'InsertEnter',
  -- opts = {},
  config = function()
    require('nvim-autopairs').setup {}
    local Rule = require 'nvim-autopairs.rule'
    require('nvim-autopairs').remove_rule '`'
    require('nvim-autopairs').add_rule(Rule('`', "'", 'm4'))
  end,
}
