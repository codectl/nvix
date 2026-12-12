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
    -- With no buttons alpha leaves the cursor in the corner; put it on the line.
    vim.api.nvim_create_autocmd("User", {
      pattern = "AlphaReady",
      callback = function(ev)
        local line = dashboard.section.header.val[1]
        for row, text in ipairs(vim.api.nvim_buf_get_lines(ev.buf, 0, -1, false)) do
          local col = text:find(line, 1, true)
          if col then
            vim.api.nvim_win_set_cursor(0, { row, col - 1 })
            return
          end
        end
      end,
    })
  end,
}
