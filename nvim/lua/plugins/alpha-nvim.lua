return {
  "goolord/alpha-nvim",
  -- The start buffer shows one centred line, "Neovim loaded N plugins in Xms",
  -- and nothing else. It stays until a file is opened; ";" brings it back.
  enabled = true,
  event = "VimEnter",
  priority = 50,
  lazy = true,
  keys = {
    { ";", "<cmd>Alpha<CR>", desc = "Dashboard: Alpha Menu" },
  },
  opts = function()
    local dashboard = require("alpha.themes.dashboard")
    dashboard.section.header.val = {}
    dashboard.section.buttons.val = {}
    dashboard.section.footer.val = ""
    dashboard.section.footer.opts.hl = "AlphaFooter"
    dashboard.opts.layout = {
      { type = "padding", val = math.max(0, math.floor((vim.o.lines - 3) / 2)) },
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
    -- With no buttons alpha leaves the cursor in the corner; put it on the line.
    vim.api.nvim_create_autocmd("User", {
      pattern = "AlphaReady",
      callback = function(ev)
        vim.schedule(function()
          if not vim.api.nvim_buf_is_valid(ev.buf) then return end
          for row, text in ipairs(vim.api.nvim_buf_get_lines(ev.buf, 0, -1, false)) do
            local col = text:find("%S")
            if col then
              pcall(vim.api.nvim_win_set_cursor, 0, { row, col - 1 })
              return
            end
          end
        end)
      end,
    })
  end,
}
