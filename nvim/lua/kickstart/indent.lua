local M = {}

function M.two_spaces()
  vim.opt_local.expandtab = true
  vim.opt_local.softtabstop = 0
  vim.opt_local.tabstop = 2
  vim.opt_local.shiftwidth = 2
  vim.opt_local.formatoptions:append { c = true, r = true, o = true, q = true }

  -- Let a later filetype change undo these overrides along with the builtin ftplugin.
  local undo = 'setlocal expandtab< softtabstop< tabstop< shiftwidth< formatoptions<'
  vim.b.undo_ftplugin = (vim.b.undo_ftplugin and vim.b.undo_ftplugin .. ' | ' or '') .. undo
end

return M
