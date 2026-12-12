return {
  "goolord/alpha-nvim",
  -- One centred line on the start buffer, Neovim's own: nothing else. It stays
  -- until a file is opened, and ";" brings it back.
  enabled = true,
  event = "VimEnter",
  priority = 50,
  lazy = true,
  keys = {
    { ";", "<cmd>Alpha<CR>", desc = "Dashboard: Alpha Menu" },
  },
  opts = function()
    local dashboard = require("alpha.themes.dashboard")
    dashboard.section.header.val = { "Nvim is open source and freely distributable" }
    dashboard.section.header.opts.hl = "AlphaHeader"
    dashboard.section.buttons.val = {}
    dashboard.section.footer.val = ""
    dashboard.opts.layout = {
      { type = "padding", val = math.max(0, math.floor((vim.o.lines - 3) / 2)) },
      dashboard.section.header,
    }
    return dashboard
  end,
  config = function(_, dashboard)
    require("alpha").setup(dashboard.opts)
  end,
}
