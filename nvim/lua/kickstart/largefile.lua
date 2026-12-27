-- Shared, buffer-local policy. Keep filetype detection and ordinary editing intact.
local M = {}
M.limit = 5 * 1024 * 1024

function M.is_large(bufnr)
  bufnr = (bufnr == nil or bufnr == 0) and vim.api.nvim_get_current_buf() or bufnr
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return false
  end
  if vim.b[bufnr].kickstart_largefile then
    return true
  end
  local stat = vim.uv.fs_stat(vim.api.nvim_buf_get_name(bufnr))
  return stat ~= nil and stat.size >= M.limit
end

local function apply(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) or not M.is_large(bufnr) then
    return
  end

  vim.b[bufnr].kickstart_largefile = true
  vim.b[bufnr].minicursorword_disable = true
  vim.bo[bufnr].syntax = 'OFF'
  pcall(vim.treesitter.stop, bufnr)
  for _, win in ipairs(vim.fn.win_findbuf(bufnr)) do
    vim.wo[win][0].foldmethod = 'manual'
  end
end

function M.setup()
  local group = vim.api.nvim_create_augroup('kickstart-largefile', { clear = true })
  vim.api.nvim_create_autocmd('BufReadPre', {
    group = group,
    callback = function(event)
      vim.b[event.buf].kickstart_largefile = M.is_large(event.buf)
    end,
  })
  vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufWinEnter', 'FileType' }, {
    group = group,
    callback = function(event)
      -- Run after builtin ftplugins, some of which start Tree-sitter themselves.
      vim.schedule(function()
        apply(event.buf)
      end)
    end,
  })
end

return M
