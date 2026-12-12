return {
  "goolord/alpha-nvim",
  enabled = true,
  event = "VimEnter",
  priority = 50,
  lazy = true,
  keys = {
    { ";", "<cmd>Alpha<CR>", desc = "Dashboard: Alpha Menu" },
  },
  opts = function()
    local dashboard = require("alpha.themes.dashboard")

    -- No logo, no tagline: only the buttons and the footer.
    dashboard.section.header.val = {}
    dashboard.section.buttons.val = vim.tbl_map(function(btn)
      local button = dashboard.button(btn[1], btn[2] .. " " .. btn[3], btn[4])
      button.opts.hl = "AlphaButtons"
      button.opts.hl_shortcut = "AlphaShortcut"
      return button
    end, {
      { "f", "", "Find file", ":Telescope fd <CR>" },
      { "n", "", "New file", ":ene <BAR> startinsert <CR>" },
      { "r", "", "Recent files", ":Telescope oldfiles <CR>" },
      { "g", "", "Find text", ":Telescope live_grep <CR>" },
      { "q", "", "Quit", ":qa<CR>" }
    })

    dashboard.section.buttons.opts.hl = "AlphaButtons"
    dashboard.section.buttons.opts.spacing = 0
    dashboard.section.footer.opts.hl = "AlphaFooter"
    -- Centre the block vertically: buttons, a blank, the footer.
    local block = #dashboard.section.buttons.val + 2
    dashboard.opts.layout = {
      { type = "padding", val = math.max(0, math.floor((vim.o.lines - 2 - block) / 2)) },
      dashboard.section.buttons,
      { type = "padding", val = 1 },
      dashboard.section.footer,
    }
    return dashboard
  end,
  config = function(_, dashboard)
    require("alpha").setup(dashboard.opts)
    vim.api.nvim_create_autocmd("User", {
      pattern = "LazyVimStarted",
      callback = function()
        local lazy_stats = require("lazy.stats").stats()
        local ms = (math.floor(lazy_stats.startuptime * 100 + 0.5) / 100)
        dashboard.section.footer.val = string.format(
          "Neovim loaded %d plugins in %.2fms",
          lazy_stats.count,
          ms
        )
        pcall(vim.cmd.AlphaRedraw)
      end,
    })
  end,
}
