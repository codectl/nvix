-- Native insert-mode completion. Buffers with a language server complete from LSP only
-- (vim.lsp.completion, enabled in config/lsp.lua); the rest fall back to 'autocomplete' over
-- buffer words. File paths: built-in CTRL-X CTRL-F.
vim.o.autocomplete = true
vim.o.complete = ".^10,w^10,b^10"
vim.opt.shortmess:append("c") -- no "match 1 of 4" / "Pattern not found" messages while typing
-- noinsert: first item preselected, so its docs popup shows at once ('autocomplete' ignores it)
vim.opt.completeopt = { "menuone", "noinsert", "popup", "fuzzy" }

-- No word menu in pickers, input prompts and other non-file buffers (Telescope, Legendary, searchbox)
vim.api.nvim_create_autocmd("InsertEnter", {
  callback = function(ev)
    if vim.bo[ev.buf].buftype ~= "" then vim.bo[ev.buf].autocomplete = false end
  end,
})

local map = vim.keymap.set
local function pumvisible() return vim.fn.pumvisible() == 1 end

-- Confirm the selected item, or the first one when nothing is selected yet.
local function confirm()
  return vim.fn.complete_info({ "selected" }).selected == -1 and "<C-n><C-y>" or "<C-y>"
end

map("i", "<C-Space>", function() vim.lsp.completion.get() end, { desc = "Trigger completion" })
map("i", "<C-y>", function() return pumvisible() and confirm() or "<C-y>" end, { expr = true, desc = "Confirm completion" })
map("i", "<CR>", function()
  if pumvisible() then return confirm() end
  -- mini.pairs leaves an existing <CR> mapping alone, so hand over to it here
  return _G.MiniPairs and _G.MiniPairs.cr() or "<CR>"
end, { expr = true, desc = "Confirm completion" })

-- <Tab>/<S-Tab>: cycle the menu, else jump inside an active snippet (the default mapping this replaces)
for key, dir in pairs({ ["<Tab>"] = 1, ["<S-Tab>"] = -1 }) do
  map("i", key, function()
    if pumvisible() then return dir == 1 and "<C-n>" or "<C-p>" end
    if vim.snippet.active({ direction = dir }) then return ("<Cmd>lua vim.snippet.jump(%d)<CR>"):format(dir) end
    return key
  end, { expr = true, desc = "Next/previous completion item" })
end
