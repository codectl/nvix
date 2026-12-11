local api = vim.api
local opt = vim.opt

local myGroup = api.nvim_create_augroup("MyAutocmds", { clear = true })

-- Helper for creating autocommands
local function create_autocmd(event, pattern, callback)
  api.nvim_create_autocmd(event, {
    pattern = pattern,
    callback = callback,
    group = myGroup,
  })
end

-- Don’t auto-comment new lines
opt.formatoptions:remove({ 'c', 'r', 'o' })

-- Remove trailing whitespace on save (skip binary buffers)
create_autocmd("BufWritePre", "*", function()
  if vim.bo.binary then
    return
  end
  vim.cmd([[silent! keepjumps keeppatterns %s/\s\+$//e]])
end)

-- Go to last location when opening a file
create_autocmd("BufReadPost", "*", function()
  local mark = api.nvim_buf_get_mark(0, '"')
  local lcount = api.nvim_buf_line_count(0)
  if mark[1] > 0 and mark[1] <= lcount then
    pcall(api.nvim_win_set_cursor, 0, mark)
  end
end)

-- Close man pages with 'q'
create_autocmd("FileType", "man", function()
  vim.keymap.set('n', 'q', ':quit<CR>', { buffer = true, silent = true })
end)

-- Quickfix window looks like the telescope ivy pickers: same height (ivy_layout.height in
-- plugins/telescope.lua; ivy spends one row on its border and one over the cmdline) and the
-- statusline of the window above it is drawn as the ivy border line instead of the file name
-- (the tabline already shows that).
create_autocmd("FileType", "qf", function()
  api.nvim_win_set_height(0, math.floor(vim.o.lines * 0.31) - 2)
end)

function _G.custom_statusline()
  local below = vim.fn.win_getid(vim.fn.winnr('j'))
  if below ~= api.nvim_get_current_win() and vim.bo[api.nvim_win_get_buf(below)].buftype == 'quickfix' then
    return '%#TelescopeBorder#' .. string.rep('─', api.nvim_win_get_width(0))
  end
  return '%<%f %h%w%m%r'
end
vim.o.statusline = '%{%v:lua.custom_statusline()%}'

-- Detect Helm template files
create_autocmd({ "BufRead", "BufNewFile" }, { "*.yaml.tpl", "*.yml.tpl", "*.tpl", "*.gotmpl" }, function()
  vim.bo.filetype = "helm"
end)

-- Detect YAML files in Helm chart directories
create_autocmd({ "BufRead", "BufNewFile" }, { "*.yaml", "*.yml" }, function()
  local file_path = vim.fn.expand("%:p"):gsub("\\", "/")
  -- Helm template YAML in templates/ should use helm filetype.
  if file_path:match("/templates/.*%.ya?ml$") then
    vim.bo.filetype = "helm"
    return
  end

end)

-- Clear cursor line after colorscheme load
create_autocmd("ColorScheme", "*", function()
  api.nvim_set_hl(0, 'CursorLine', { bg = 'NONE' })
end)

