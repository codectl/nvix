return {
  "mrjones2014/legendary.nvim",
  dependencies = {
    "nvim-telescope/telescope.nvim",
  },
  keys = {
    {
      "<S-l>",
      function()
        require("legendary").find()
        vim.api.nvim_feedkeys("i", "n", false)
      end,
      desc = "Legendary: Command Menu",
    },
  },
  config = function()
    require("legendary").setup({
      include_builtin = false,
      include_legendary_cmds = false,
      select_prompt = "Legendary",
      col_separator_char = '',
      sort = {
        most_recent_first = false,
        user_items_first = false,
      },
      keymaps = {
        {
          itemgroup = "Custom",
          description = "Custom keybindings",
          keymaps = {
            { "<C-w> Left",  "<C-w>h",       description = "Move to left window" },
            { "<C-w> Down",  "<C-w>j",       description = "Move to window below" },
            { "<C-w> Up",    "<C-w>k",       description = "Move to window above" },
            { "<C-w> Right", "<C-w>l",       description = "Move to right window" },
            { "<S-k>",       mode = { "v" }, description = "Move selected line up" },
            { "<S-j>",       mode = { "v" }, description = "Move selected line down" },
            { "<C-d>",       "<C-d>zz",      description = "Scroll down half page centered" },
            { "<C-u>",       "<C-u>zz",      description = "Scroll up half page centered" },
          }
        },
        {
          itemgroup = "LSP",
          description = "LSP and editing keybindings (reference)",
          keymaps = {
            { "<leader>c<leader>", mode = { "n", "v" }, description = "Toggle comment" },
            { "<leader>la",        description = "Code actions" },
            { "<leader>lA",        mode = { "v" },      description = "Range code actions" },
            { "<leader>lf",        description = "Format code" },
            { "<leader>lr",        description = "Rename symbol" },
            { "<leader>ls",        description = "Signature help" },
            { "<leader>lR",        description = "Show references (Telescope)" },
            { "<leader>lw",        description = "Show diagnostics (Telescope)" },
            { "<leader>lt",        description = "Refactoring options" },
            { "<C-h>",             mode = { "i" },      description = "Signature help" },
          }
        },
        {
          itemgroup = "Builtin",
          description = "Builtin keybindings",
          keymaps = {
            { "<C-w>s", ":split<CR>",    description = "Horizontal split" },
            { "<C-w>v", ":vsplit<CR>",   description = "Vertical split" },
            { "<C-w>=", ":wincmd =<CR>", description = "Equalize window sizes" },
          }
        },
        {
          itemgroup = "Tmux",
          description = "Tmux keybindings (reference)",
          keymaps = {
            { "<C-a> o",          "Cycle through panes",       mode = { "n" }, description = "Tmux: cycle through panes" },
            { "<C-a> Up",         "Move to pane above",        mode = { "n" }, description = "Tmux: move to pane above" },
            { "<C-a> Down",       "Move to pane below",        mode = { "n" }, description = "Tmux: move to pane below" },
            { "<C-a> Left/Right",   "Move to pane left/right",   mode = { "n" }, description = "Tmux: move to pane left/right" },
            { "<C-a> S-Left/Right", "Previous/next session",     mode = { "n" }, description = "Tmux: switch sessions" },
            { "<C-a> S-Up/Down",    "Previous/next window",      mode = { "n" }, description = "Tmux: switch windows" },
            { "<C-a> C-p/C-n",      "Previous/next window",      mode = { "n" }, description = "Tmux: switch windows (alt)" },
            { "<C-a> |",          "Split window vertically",   mode = { "n" }, description = "Tmux: vertical split" },
            { "<C-a> -",          "Split window horizontally", mode = { "n" }, description = "Tmux: horizontal split" },
            { "<C-a> z",          "Toggle zoom pane",          mode = { "n" }, description = "Tmux: toggle zoom current pane" },
            { "<C-a> c",          "New window",                mode = { "n" }, description = "Tmux: create new window" },
            { "<C-a> t",          "Toggle status bar",         mode = { "n" }, description = "Tmux: toggle status bar" },
            { "<C-a> f",          "Reattach floating popup",   mode = { "n" }, description = "Tmux: open/reattach floating popup" },
            { "<C-a> F",          "New floating popup",        mode = { "n" }, description = "Tmux: create new floating popup" },
            { "<C-a> d",          "Detach/dismiss popup",      mode = { "n" }, description = "Tmux: dismiss floating popup" },
          }
        },
        {
          itemgroup = "Tmuxer Session Picker",
          description = "Tmuxer session picker keybindings (reference)",
          keymaps = {
            { "<Right>/<Left>", "Expand/collapse current item",          description = "Tmuxer: expand/collapse current item" },
            { "<C-e>",          "Toggle expand/collapse everything",     description = "Tmuxer: toggle expand/collapse everything" },
            { "<C-d>",          "Kill selected session(s) or window(s)", description = "Tmuxer: kill selected entries" },
            { "<Tab>",          "Multi-select",                          description = "Tmuxer: multi-select" },
          }
        },
        {
          itemgroup = "Obsidian Pickers",
          description = "Obsidian picker keybindings (reference)",
          keymaps = {
            { "<C-n>", "Next match in selected note",     description = "Obsidian search/tags: next match in preview" },
            { "<C-p>", "Previous match in selected note", description = "Obsidian search/tags: previous match in preview" },
            { "<C-f>", "Scroll preview down",             description = "Obsidian find/search/tags: scroll preview down" },
            { "<C-b>", "Scroll preview up",               description = "Obsidian find/search/tags: scroll preview up" },
            { "<CR>",  "Read/edit note in picker",        description = "Obsidian find/search/tags: read and edit in picker (Esc back, CR opens at cursor)" },
            { ",l",    "Open note in right split",        description = "Obsidian reading mode: close picker, open note in right split" },
            { ",h",    "Open note in left split",         description = "Obsidian reading mode: close picker, open note in left split" },
            { "<C-o>", "Open note directly",              description = "Obsidian find/search/tags: open selected note directly" },
            { "<C-z>", "Toggle full screen",              description = "Obsidian find/search/tags: toggle picker full screen (list or reading)" },
            { "<C-d>", "Delete selected note",            description = "Obsidian find notes: delete selected note" },
          }
        }
      },
    })

    -- every plugin key that carries a description (the mappings themselves come from the loader)
    local keys = {}
    for _, plugin in pairs(require("config.plugins").plugins) do
      for _, key in ipairs(plugin.keys or {}) do
        if key.desc then keys[#keys + 1] = { key[1], mode = key.mode, description = key.desc } end
      end
    end
    require("legendary").keymaps(keys)
  end,
}
