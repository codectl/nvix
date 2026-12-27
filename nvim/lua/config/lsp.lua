-- Servers: one file per server in <config>/lsp/, picked up by vim.lsp.config from the runtimepath.
-- vim.lsp.enable starts each one lazily, on the first buffer of a matching filetype.
vim.lsp.enable(vim.tbl_map(function(file)
  return vim.fn.fnamemodify(file, ":t:r")
end, vim.fn.glob(vim.g.nvix_config .. "/lsp/*.lua", false, true)))

local word_chars = vim.split("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_", "")
local extended = {} ---@type table<integer, true> client ids whose trigger characters are extended

vim.api.nvim_create_autocmd("LspAttach", {
  group = vim.api.nvim_create_augroup("nvix.lsp", {}),
  callback = function(ev)
    local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
    if client:supports_method("textDocument/completion") then
      -- autotrigger only fires on the server's trigger characters: add identifier characters so
      -- the menu also opens on plain words. One request per word; the menu then filters locally.
      if not extended[client.id] then
        extended[client.id] = true
        local provider = client.server_capabilities.completionProvider
        provider.triggerCharacters = vim.list_extend(provider.triggerCharacters or {}, word_chars)
      end
      vim.bo[ev.buf].autocomplete = false
      vim.lsp.completion.enable(true, client.id, ev.buf, {
        autotrigger = true,
        convert = function(item) return { abbr = item.label, menu = "[LSP]" } end,
      })
    end
  end,
})

local map = vim.keymap.set
map("n", "<leader>la", vim.lsp.buf.code_action, { desc = "Code actions" })
map("v", "<leader>lA", vim.lsp.buf.code_action, { desc = "Range code actions" })
map("n", "<leader>lf", vim.lsp.buf.format, { desc = "Format code" })
map("n", "<leader>lr", vim.lsp.buf.rename, { desc = "Rename symbol" })
map("n", "<leader>ls", vim.lsp.buf.signature_help, { desc = "Signature help" })
map("n", "<leader>lR", "<cmd>Telescope lsp_references<cr>", { desc = "Show references (Telescope)" })
map("n", "<leader>lw", "<cmd>Telescope diagnostics<cr>", { desc = "Show diagnostics (Telescope)" })
map("n", "<leader>lt", [[<Esc><Cmd>lua require('telescope').extensions.refactoring.refactors()<CR>]], { desc = "Refactoring options" })
map("i", "<C-h>", vim.lsp.buf.signature_help, { desc = "Signature help" })

local severity = vim.diagnostic.severity
vim.diagnostic.config({
  virtual_text = true,
  signs = {
    text = {
      [severity.ERROR] = "󰊨",
      [severity.WARN] = "󰝦",
      [severity.HINT] = "󰈧",
      [severity.INFO] = "󰉉",
    },
  },
  update_in_insert = false,
  underline = true,
  severity_sort = true,
  float = {
    focusable = false,
    style = "minimal",
    border = "rounded",
    source = "if_many",
    header = "",
    prefix = "",
  },
})
