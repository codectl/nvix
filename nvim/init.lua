if vim.loader then
  vim.loader.enable()
end

require("config.options")
require("config.keymaps")
require("config.autocmds")
require("config.plugins")
require("config.completion")
-- LSP setup reads every server config: run it right after startup instead of during it.
-- vim.lsp.enable() attaches to the buffers that are already open by then.
vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = vim.schedule_wrap(function() require("config.lsp") end),
})
require("config.tabline")
