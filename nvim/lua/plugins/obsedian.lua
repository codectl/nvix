-- Deferred call into the module `config` registers as "obsidian-config": lazy.nvim builds
-- `keys` before the plugin (and telescope) is loaded.
local function note_action(name, ...)
  local args = { ... }
  return function()
    local ok, err = pcall(require("obsidian-config")[name], unpack(args))
    if not ok then vim.notify("Obsidian error: " .. tostring(err), vim.log.levels.ERROR) end
  end
end

return {
  "epwalsh/obsidian.nvim",
  version = "*",
  lazy = true,
  ft = "markdown",
  dependencies = { "nvim-lua/plenary.nvim" },
  keys = {
    { "<leader>onf", note_action("create_note", "fleeting", "Fleeting note title: "),     desc = "Obsidian: New fleeting note" },
    { "<leader>onl", note_action("create_note", "literature", "Literature note title: "), desc = "Obsidian: New literature note" },
    { "<leader>onp", note_action("create_note", "permanent", "Permanent note title: "),   desc = "Obsidian: New permanent note" },
    { "<leader>os",  note_action("search_notes"),                                         desc = "Obsidian: Search notes content" },
    { "<leader>of",  note_action("find_notes"),                                           desc = "Obsidian: Find notes" },
    { "<leader>ob",  note_action("show_backlinks"),                                       desc = "Obsidian: Show backlinks" },
    { "<leader>ol",  note_action("show_links"),                                           desc = "Obsidian: Show links" },
    { "<leader>or",  "<cmd>Obsidian rename<CR>",                                          desc = "Obsidian: Rename note" },
    { "<leader>ow",  note_action("switch_workspace"),                                     desc = "Obsidian: Switch workspace" },
    { "<leader>ot",  note_action("find_tags"),                                            desc = "Obsidian: Find tags" },
  },

  config = function()
    local themes = require("telescope.themes")
    local pickers = require("telescope.pickers")
    local finders = require("telescope.finders")
    local actions = require("telescope.actions")
    local action_state = require("telescope.actions.state")
    local telescope_config_values = require("telescope.config").values

    local NOTES_PATH_PATTERN = "obsidian%-notes"
    local CACHE_DURATION = 10 -- seconds the <leader>of file list is reused
    local PANEL_HEIGHT = 0.31 -- ivy panel height; <C-z> toggles to the full screen
    local WORKSPACES = {
      { name = "tech",    path = "~/workspaces/internal/obsidian-notes/tech" },
      { name = "worship", path = "~/workspaces/internal/obsidian-notes/worship" },
    }

    -- note highlights come from the theme (tokyonight.lua), defined there with the rest.
    -- winhighlight stops at the first *defined* group of a capture's fallback chain, so the
    -- language-specific variants tokyonight defines (".markdown", ".yaml") are listed next
    -- to the generic ones.
    local NOTES_HIGHLIGHTS = table.concat({
      "@punctuation.special:NotesBrown", "@punctuation.special.markdown:NotesBrown",
      "@markup.list:NotesBrown", "@markup.list.markdown:NotesBrown",
      "@markup.list.unchecked:NotesBrown", "@markup.list.checked:NotesBrown",
      "@markup.heading.1.markdown:NotesLightItalic", "@markup.heading.2.markdown:NotesLightItalic",
      "@markup.heading.3.markdown:NotesLightItalic", "@markup.heading.4.markdown:NotesLightItalic",
      "@markup.heading.5.markdown:NotesLightItalic", "@markup.heading.6.markdown:NotesLightItalic",
      "@markup.heading:NotesLightItalic",
      "@markup.raw.markdown_inline:NotesWhiteItalic",
      "@markup.strong.markdown_inline:NotesLightItalic", "@markup.italic.markdown_inline:NotesLightItalic",
      "@markup.link.label:NotesBlue", "@markup.link:NotesBlue", "@markup.link.url:NotesBlue",
      "@keyword.directive:NotesWhiteItalic", "@keyword.directive.markdown:NotesWhiteItalic",
      -- the reading-mode float (a note window with a top rule) uses the picker's rule colour
      "FloatBorder:TelescopeResultsBorder",
    }, ",")

    vim.g.obsidian_current_workspace = WORKSPACES[1].name
    local files_cache = nil -- { workspace, files, time }

    local function is_note(filename)
      return filename:match("%.md$") ~= nil and filename:find(NOTES_PATH_PATTERN) ~= nil
    end

    -- Window-local look of a note: palette remap, soft wrap, concealed markup.
    local function style_note_window(winid)
      for opt, val in pairs({ winhighlight = NOTES_HIGHLIGHTS, wrap = true, linebreak = true, conceallevel = 2 }) do
        vim.api.nvim_set_option_value(opt, val, { win = winid })
      end
    end

    local frontmatter_ns = vim.api.nvim_create_namespace("obsidian_frontmatter")

    local function apply_frontmatter_highlights(bufnr)
      vim.api.nvim_buf_clear_namespace(bufnr, frontmatter_ns, 0, -1)
      local lines = vim.api.nvim_buf_get_lines(bufnr, 0, 50, false)
      if #lines == 0 or lines[1] ~= "---" then return end

      local end_line = nil
      for i = 2, #lines do
        if lines[i] == "---" then
          end_line = i; break
        end
      end
      if not end_line then return end

      for i = 2, end_line - 1 do
        local line = lines[i]
        -- base layer: mutes the yaml punctuation (`:`, `- `, brackets) of the frontmatter only,
        -- so fenced yaml blocks in the note body keep their normal syntax colours
        vim.api.nvim_buf_set_extmark(bufnr, frontmatter_ns, i - 1, 0, {
          end_col = #line, hl_group = "notesbrown", priority = 199,
        })
        local colon_pos = line:find(":")
        if colon_pos then
          vim.api.nvim_buf_set_extmark(bufnr, frontmatter_ns, i - 1, 0, {
            end_col = colon_pos - 1, hl_group = "notesyamlkey", priority = 200,
          })
          if #line > colon_pos + 1 then
            vim.api.nvim_buf_set_extmark(bufnr, frontmatter_ns, i - 1, colon_pos + 1, {
              end_col = #line, hl_group = "notesyamlstring", priority = 200,
            })
          end
        elseif line:match("^  %- ") then
          vim.api.nvim_buf_set_extmark(bufnr, frontmatter_ns, i - 1, 4, {
            end_col = #line, hl_group = "notesyamlstring", priority = 200,
          })
        end
      end
    end

    -- Runs an argv list (no shell, no quoting) and returns its non-empty output lines.
    local function system_lines(argv)
      local lines = vim.fn.systemlist(argv)
      if vim.v.shell_error ~= 0 then return {} end
      return vim.tbl_filter(function(l) return l ~= "" end, lines)
    end

    local function get_workspace()
      local name = vim.g.obsidian_current_workspace or WORKSPACES[1].name
      for _, ws in ipairs(WORKSPACES) do
        if ws.name == name then
          local path = vim.fn.expand(ws.path)
          if vim.fn.isdirectory(path) == 1 then return path end
          vim.notify("Workspace directory does not exist: " .. path, vim.log.levels.ERROR)
          break
        end
      end
      return vim.fn.expand(WORKSPACES[1].path)
    end

    -- Opens `spec` as an ivy-panel picker with the generic sorter. A `spec.previewer` gets a
    -- borderless pane that is always shown (the global default hides it below 120 columns).
    local function open_picker(spec)
      spec.sorter = telescope_config_values.generic_sorter({})
      pickers.new(themes.get_ivy({
        layout_config = { height = PANEL_HEIGHT, preview_cutoff = 1 },
        borderchars = { preview = { " ", " ", " ", " ", " ", " ", " ", " " } },
      }), spec):find()
    end

    local function relative_path(path, workspace)
      local prefix = workspace .. "/"
      return path:sub(1, #prefix) == prefix and path:sub(#prefix + 1) or path
    end

    -- "folder/name.md" with the file name highlighted; returns (text, highlights).
    local function make_file_display(relative)
      local name_start = relative:find("[^/]+$")
      if name_start == 1 then return relative end
      return relative, { { { name_start - 1, #relative }, "ObsidianParentDir" } }
    end

    -- Entry of the notes pickers (find + grep). `match` ({ lnum, col }) and `text` are the
    -- first grep hit; without them the entry is a plain file positioned at its first line.
    -- `matches` collects every hit, `lnum`/`col` mirror `matches[idx]`, the one in view.
    local function note_entry(path, workspace, match, text)
      local relative = relative_path(path, workspace)
      return {
        value = path,
        filename = path,
        ordinal = text and (relative .. " " .. text) or relative,
        display = function() return make_file_display(relative) end,
        matches = { match },
        idx = 1,
        lnum = match and match.lnum or 1,
        col = match and match.col or 1,
      }
    end

    -- Picker over `rg --with-filename --line-number` output; <CR> is Telescope's default
    -- (opens entry.filename at entry.lnum). `display(relative, text)` renders a row.
    local function rg_lines_picker(argv, empty_msg, display)
      local results = system_lines(argv)
      if #results == 0 then
        vim.notify(empty_msg, vim.log.levels.INFO)
        return
      end
      local workspace = get_workspace()
      open_picker({
        finder = finders.new_table({
          results = results,
          entry_maker = function(line)
            local filename, lnum, text = line:match("^(.-):(%d+):(.*)$")
            if not filename then return nil end
            local relative = relative_path(filename, workspace)
            return {
              value = line,
              filename = filename,
              lnum = tonumber(lnum),
              ordinal = relative .. " " .. text,
              display = function() return display(relative, text) end,
            }
          end,
        }),
      })
    end

    -- Notes pickers (<leader>of / os / ot): one entry per file with a preview; live grep
    -- groups its hits per file and <C-n>/<C-p> cycle them.
    local search_hl_ns = vim.api.nvim_create_namespace("obsidian_search_hl")

    -- Returns (entry_maker, reset). Call reset before each rg run: plenary shuts the old job
    -- down (flushing its output) before the next command is generated, so a stale line can
    -- never land in the new run's table.
    local function grep_entry_maker(workspace)
      local files = {}
      local function reset() files = {} end
      local function make(line)
        local filename, lnum, col, text = line:match("^(.-):(%d+):(%d+):(.*)$")
        if not filename then return nil end
        local match = { lnum = tonumber(lnum), col = tonumber(col) }
        local entry = files[filename]
        if entry then
          entry.matches[#entry.matches + 1] = match
          return nil
        end
        entry = note_entry(filename, workspace, match, text)
        files[filename] = entry
        return entry
      end
      return make, reset
    end

    local function highlight_matches(bufnr, entry)
      vim.api.nvim_buf_clear_namespace(bufnr, search_hl_ns, 0, -1)
      for _, m in ipairs(entry.matches) do
        local row, col = m.lnum - 1, m.col - 1
        local line = vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1] or ""
        -- rg --column gives no match end; extend to the end of the word at/after the hit
        local _, finish = line:find("[%w_]+", col + 1)
        pcall(vim.api.nvim_buf_set_extmark, bufnr, search_hl_ns, row, col, {
          end_row = row,
          end_col = finish or (col + 1),
          hl_group = "NotesSearchMatch",
        })
      end
    end

    local function jump_to_match(winid, entry)
      pcall(vim.api.nvim_win_set_cursor, winid, { entry.lnum, entry.col - 1 })
      vim.api.nvim_win_call(winid, function() vim.cmd("norm! zz") end)
    end

    -- `cmd`: "edit" (default) or a split command such as "botright vsplit".
    local function open_at(entry, pos, cmd)
      vim.cmd((cmd or "edit") .. " " .. vim.fn.fnameescape(entry.filename))
      vim.api.nvim_win_set_cursor(0, pos)
    end

    local function notes_previewer()
      return require("telescope.previewers").new_buffer_previewer({
        title = "Preview",
        -- cache key of the preview buffer; `rev` changes once the note was edited in reading
        -- mode, which makes telescope load the file again
        get_buffer_by_name = function(_, entry)
          return entry.rev and (entry.filename .. "#" .. entry.rev) or entry.filename
        end,
        define_preview = function(self, entry)
          local bufnr, winid = self.state.bufnr, self.state.winid
          telescope_config_values.buffer_previewer_maker(entry.filename, bufnr, {
            bufname = self.state.bufname,
            winid = winid,
            callback = function()
              if not (bufnr and vim.api.nvim_buf_is_valid(bufnr)) then return end
              apply_frontmatter_highlights(bufnr)
              highlight_matches(bufnr, entry)
              -- the file loads asynchronously: the window may show another entry by now
              if winid and vim.api.nvim_win_is_valid(winid) and vim.api.nvim_win_get_buf(winid) == bufnr then
                style_note_window(winid)
                jump_to_match(winid, entry)
              end
            end,
          })
        end,
      })
    end

    -- Reading mode: <CR> opens the note's real buffer (editable, `:w` works) in a float
    -- laid over every picker window, under the ivy top rule. Telescope closes the picker on
    -- BufLeave of the prompt, so that autocmd is removed while reading and re-armed on the
    -- way back. `full` toggles the ivy panel between PANEL_HEIGHT and the whole screen in
    -- either mode.
    local READING_BORDER = { "─", "─", "─", " ", " ", " ", " ", " " }
    local reading_group = vim.api.nvim_create_augroup("ObsidianNotesReading", { clear = true })

    -- Float geometry covering every picker window, including their border windows.
    local function picker_area(layout)
      local top, left, bottom, right = math.huge, math.huge, 0, 0
      for _, w in ipairs({ layout.prompt, layout.results, layout.preview }) do
        for _, id in ipairs({ w.winid, w.border and w.border.winid }) do
          if id and vim.api.nvim_win_is_valid(id) then
            local c = vim.api.nvim_win_get_config(id)
            top, left = math.min(top, c.row), math.min(left, c.col)
            bottom, right = math.max(bottom, c.row + c.height), math.max(right, c.col + c.width)
          end
        end
      end
      return {
        relative = "editor", row = top, col = left, zindex = 150,
        width = right - left - 2, height = bottom - top - 2, border = READING_BORDER,
      }
    end

    local function notes_view(prompt_bufnr)
      local picker = action_state.get_current_picker(prompt_bufnr)
      -- `note` is set while reading: { win, buf, entry, keys = lhs → handler,
      -- tick = buf's changedtick on entry }
      local view = { full = false, note = nil }

      -- Ends reading mode and returns the float's cursor. The note stays loaded as a hidden
      -- buffer (wiping it races obsidian.nvim's debounced UI update); it is listed only if
      -- it has unsaved edits.
      local function close_note()
        local note = view.note
        view.note = nil
        vim.api.nvim_clear_autocmds({ group = reading_group })
        local pos
        if vim.api.nvim_win_is_valid(note.win) then
          pos = vim.api.nvim_win_get_cursor(note.win)
          vim.api.nvim_win_close(note.win, true)
        end
        if vim.api.nvim_buf_get_changedtick(note.buf) ~= note.tick then
          note.entry.rev = (note.entry.rev or 0) + 1
        end
        -- pcall: leaving must not fail if something else dropped a mapping meanwhile
        for lhs in pairs(note.keys) do pcall(vim.keymap.del, "n", lhs, { buffer = note.buf }) end
        vim.api.nvim_buf_clear_namespace(note.buf, search_hl_ns, 0, -1)
        if vim.bo[note.buf].modified then vim.bo[note.buf].buflisted = true end
        return pos
      end

      function view.cycle_match(step)
        return function()
          local note = view.note
          local entry = note and note.entry or action_state.get_selected_entry()
          if not entry or #entry.matches < 2 then return end
          entry.idx = (entry.idx - 1 + step) % #entry.matches + 1
          local m = entry.matches[entry.idx]
          entry.lnum, entry.col = m.lnum, m.col
          if note then jump_to_match(note.win, entry) else picker:refresh_previewer() end
        end
      end

      function view.toggle_full()
        view.full = not view.full
        local height = view.full and function(_, _, max_lines) return max_lines end or PANEL_HEIGHT
        picker.layout_config.height = height
        picker.layout_config[picker.layout_strategy].height = height -- the strategy table wins
        picker:full_layout_update()
        if view.note then vim.api.nvim_win_set_config(view.note.win, picker_area(picker.layout)) end
      end

      -- Back to the list, prompt in insert mode with the cursor after the query.
      function view.leave_preview()
        close_note()
        vim.api.nvim_set_current_win(picker.prompt_win)
        vim.api.nvim_create_autocmd("BufLeave", {
          buffer = prompt_bufnr, group = "PickerInsert", nested = true, once = true,
          callback = function() require("telescope.pickers").on_close_prompt(prompt_bufnr) end,
        })
        picker:refresh_previewer()
        vim.cmd("startinsert!")
      end

      function view.enter_preview()
        local entry = action_state.get_selected_entry()
        if not entry then return end
        local buf = vim.fn.bufadd(entry.filename)
        vim.fn.bufload(buf)

        vim.api.nvim_clear_autocmds({ group = "PickerInsert", event = "BufLeave", buffer = prompt_bufnr })
        vim.cmd.stopinsert() -- nvim_open_win does not end the prompt's insert mode
        local win = vim.api.nvim_open_win(buf, true,
          vim.tbl_extend("error", picker_area(picker.layout), { style = "minimal" }))
        style_note_window(win)
        vim.wo[win].cursorline = true
        vim.wo[win].winfixbuf = true -- the keys below live on `buf`; keep it in this window
        highlight_matches(buf, entry)
        -- deferred until the prompt's insert mode has ended, which moves the cursor a column
        vim.schedule(function()
          if view.note and view.note.win == win then jump_to_match(win, entry) end
        end)

        local function open_with(cmd)
          return function()
            local pos = close_note()
            actions.close(prompt_bufnr)
            open_at(entry, pos, cmd)
          end
        end
        -- <CR> opens in place; ,h / ,l mirror the global <C-w>H / <C-w>L window moves, which
        -- on a float would detach it and leave the picker open.
        local keys = {
          ["<Esc>"] = view.leave_preview,
          ["<C-z>"] = view.toggle_full,
          ["<C-n>"] = view.cycle_match(1),
          ["<C-p>"] = view.cycle_match(-1),
          ["<CR>"] = open_with("edit"),
          [",l"] = open_with("botright vsplit"),
          [",h"] = open_with("topleft vsplit"),
        }
        view.note = {
          win = win, buf = buf, entry = entry, keys = keys,
          tick = vim.api.nvim_buf_get_changedtick(buf),
        }

        local function map_keys()
          if not (view.note and view.note.buf == buf) then return end
          for lhs, fn in pairs(keys) do vim.keymap.set("n", lhs, fn, { buffer = buf, nowait = true }) end
        end
        map_keys()
        -- obsidian.nvim maps <CR> on every BufEnter of a note (also fired after a save):
        -- put the reading keys back once its handler has run
        vim.api.nvim_create_autocmd("BufEnter", {
          group = reading_group, buffer = buf, callback = vim.schedule_wrap(map_keys),
        })
        -- the float (`:q`) or the picker (another picker opening) can be closed from outside
        vim.api.nvim_create_autocmd("WinClosed", {
          group = reading_group, pattern = { tostring(win), tostring(picker.prompt_win) },
          callback = vim.schedule_wrap(function(args)
            if not view.note then return end
            if tonumber(args.match) == win then view.leave_preview() else close_note() end
          end),
        })
      end

      return view
    end

    local function notes_mappings(prompt_bufnr, map)
      local view = notes_view(prompt_bufnr)
      map({ "i", "n" }, "<C-n>", view.cycle_match(1))
      map({ "i", "n" }, "<C-p>", view.cycle_match(-1))
      map({ "i", "n" }, "<C-f>", actions.preview_scrolling_down)
      map({ "i", "n" }, "<C-b>", actions.preview_scrolling_up)
      map({ "i", "n" }, "<C-z>", view.toggle_full)
      map({ "i", "n" }, "<C-o>", function()
        local entry = action_state.get_selected_entry()
        actions.close(prompt_bufnr)
        if entry then open_at(entry, { entry.lnum, entry.col - 1 }) end
      end)
      actions.select_default:replace(view.enter_preview)
      return true
    end

    -- Picker over note entries with the notes preview and reading mode.
    -- `extra_mappings(prompt_bufnr, map)` adds picker-specific keys.
    local function notes_picker(finder, extra_mappings)
      open_picker({
        finder = finder,
        previewer = notes_previewer(),
        attach_mappings = function(prompt_bufnr, map)
          if extra_mappings then extra_mappings(prompt_bufnr, map) end
          return notes_mappings(prompt_bufnr, map)
        end,
      })
    end

    -- `pattern(prompt)` turns the typed prompt into the rg regex.
    local function grep_picker(pattern)
      local workspace = get_workspace()
      local entry_maker, reset = grep_entry_maker(workspace)
      notes_picker(finders.new_job(function(prompt)
        reset()
        if not prompt or prompt == "" then return nil end
        return { "rg", "--with-filename", "--line-number", "--column", "--smart-case", "--max-count", "50",
          pattern(prompt), workspace, "--type", "md" }
      end, entry_maker, 1000))
    end

    local autocmds = vim.api.nvim_create_augroup("ObsidianNotes", { clear = true })

    vim.api.nvim_create_autocmd("BufWritePre", {
      group = autocmds,
      pattern = "*.md",
      callback = function()
        if not is_note(vim.api.nvim_buf_get_name(0)) then return end
        vim.cmd("silent! undojoin")
        local lnum = vim.fn.search("^modified:", "nw")
        if lnum > 0 then
          vim.api.nvim_buf_set_lines(0, lnum - 1, lnum, false, { "modified: " .. os.date("%Y-%m-%d %H:%M") })
        end
      end,
    })

    vim.api.nvim_create_autocmd("BufWritePost", {
      group = autocmds,
      pattern = "*.md",
      callback = function(args)
        if not is_note(vim.api.nvim_buf_get_name(args.buf)) then return end
        local view = vim.fn.winsaveview()
        vim.defer_fn(function()
          -- `:wq` or a window switch in the meantime: nothing to reload here any more
          if vim.api.nvim_get_current_buf() ~= args.buf then return end
          vim.cmd("silent! edit")
          vim.fn.winrestview(view)
          vim.cmd("silent! doautocmd BufEnter")
        end, 50)
      end,
    })

    vim.api.nvim_create_autocmd({ "BufEnter", "BufWinEnter", "BufRead", "BufNewFile", "WinEnter" }, {
      group = autocmds,
      pattern = "*",
      callback = function()
        if is_note(vim.api.nvim_buf_get_name(0)) then
          style_note_window(0)
          apply_frontmatter_highlights(0)
        elseif vim.wo.winhighlight == NOTES_HIGHLIGHTS then
          vim.wo.winhighlight = '' -- a note window now shows something else
        end
      end,
    })

    vim.api.nvim_create_autocmd("ColorScheme", {
      group = autocmds,
      pattern = "*",
      callback = function()
        vim.schedule(function()
          for _, winid in ipairs(vim.api.nvim_list_wins()) do
            local bufnr = vim.api.nvim_win_get_buf(winid)
            if is_note(vim.api.nvim_buf_get_name(bufnr)) then
              style_note_window(winid)
              apply_frontmatter_highlights(bufnr)
            end
          end
        end)
      end,
    })

    vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
      group = autocmds,
      pattern = "*.md",
      callback = function()
        if vim.api.nvim_win_get_cursor(0)[1] > 50 then return end
        if is_note(vim.api.nvim_buf_get_name(0)) then
          apply_frontmatter_highlights(0)
        end
      end,
    })

    local obsidian_config = {}

    function obsidian_config.create_note(folder, prompt)
      local title = vim.fn.input(prompt)
      if title == "" then
        vim.notify("Invalid title: cannot be empty", vim.log.levels.WARN)
        return
      end

      local workspace = get_workspace()
      local date, time = os.date("%Y-%m-%d"), os.date("%H:%M")
      local safe_title = title:gsub("[^%w%s%-]", ""):gsub("%s+", "-"):lower():sub(1, 50)
      local folder_path = workspace .. "/" .. folder
      local template_path = workspace .. "/templates/" .. folder .. ".md"

      if vim.fn.filereadable(template_path) == 0 then
        vim.notify("Template not found: " .. template_path, vim.log.levels.ERROR)
        return
      end
      if vim.fn.isdirectory(folder_path) == 0 then vim.fn.mkdir(folder_path, "p") end

      local filename = string.format("%s/%s-%s.md", folder_path, date, safe_title)
      local vars = {
        title = title, date = date, time = time,
        id = os.time() .. "-" .. safe_title, modified = date .. " " .. time,
      }
      local content = {}
      for _, line in ipairs(vim.fn.readfile(template_path)) do
        content[#content + 1] = line:gsub("{{(%w+)}}", vars) -- unknown placeholders stay as written
      end

      vim.fn.writefile(content, filename)
      files_cache = nil
      vim.cmd("edit " .. vim.fn.fnameescape(filename))
    end

    function obsidian_config.search_notes()
      grep_picker(function(prompt) return prompt end)
    end

    function obsidian_config.find_tags()
      grep_picker(function(prompt) return "^  - .*" .. prompt end)
    end

    function obsidian_config.find_notes()
      local workspace = get_workspace()
      local now = os.time()

      local function delete_mapping(prompt_bufnr, map)
        map("i", "<C-d>", function()
          local sel = action_state.get_selected_entry()
          if not sel then return end
          os.remove(sel.value)
          files_cache = nil
          local current_line = action_state.get_current_line()
          actions.close(prompt_bufnr)
          vim.schedule(function()
            obsidian_config.find_notes()
            if current_line ~= "" then vim.api.nvim_feedkeys(current_line, "n", false) end
          end)
        end)
      end

      if not (files_cache and files_cache.workspace == workspace and now - files_cache.time < CACHE_DURATION) then
        local files = system_lines({ "fd", "-e", "md", "-t", "f", "-E", "raw", "-E", "log.md", "-E", "templates", ".", workspace })
        table.sort(files)
        files_cache = { workspace = workspace, files = files, time = now }
      end

      notes_picker(finders.new_table({
        results = files_cache.files,
        entry_maker = function(path) return note_entry(path, workspace) end,
      }), delete_mapping)
    end

    function obsidian_config.show_backlinks()
      local current_file = vim.api.nvim_buf_get_name(0)
      if current_file == "" then
        vim.notify("Invalid current file: cannot be empty", vim.log.levels.WARN)
        return
      end
      local name = vim.fn.fnamemodify(current_file, ":t:r")
      local pattern = "\\[\\[.*" .. vim.fn.escape(name, "\\.*+?()[]{}|^$") .. ".*\\]\\]"
      rg_lines_picker(
        { "rg", "--with-filename", "--line-number", "--max-count", "50", pattern, get_workspace(), "--type", "md" },
        "No backlinks found for " .. name,
        function(relative) return make_file_display(relative) end)
    end

    function obsidian_config.show_links()
      rg_lines_picker(
        { "rg", "--with-filename", "--line-number", "\\[\\[.*\\]\\]", vim.api.nvim_buf_get_name(0) },
        "No links found in current file",
        function(_, text) return text:match("%[%[(.-)%]%]") or text end)
    end

    function obsidian_config.switch_workspace()
      local names = {}
      for _, ws in ipairs(WORKSPACES) do
        if ws.name ~= vim.g.obsidian_current_workspace then names[#names + 1] = ws.name end
      end
      if #names == 0 then
        vim.notify("No other workspaces available", vim.log.levels.INFO)
        return
      end
      open_picker({
        finder = finders.new_table({ results = names }),
        attach_mappings = function(prompt_bufnr)
          actions.select_default:replace(function()
            local sel = action_state.get_selected_entry()
            actions.close(prompt_bufnr)
            if not sel then return end
            vim.g.obsidian_current_workspace = sel.value
            vim.notify("Switched to " .. sel.value .. " workspace", vim.log.levels.INFO)
          end)
          return true
        end,
      })
    end

    package.loaded["obsidian-config"] = obsidian_config

    -- note-buffer keymaps (obsidian.nvim dropped `mappings`)
    local function open_external(path)
      vim.fn.system({ "open", path })
      return ''
    end

    local function edit_keys(path)
      return '<cmd>edit ' .. vim.fn.fnameescape(path) .. '<CR>'
    end

    -- Nearest ancestor (≤5 levels) containing attachments/, else the parent of the note's dir.
    local function find_workspace_root()
      local dir = vim.fn.expand('%:p:h')
      for _ = 1, 5 do
        if vim.fn.isdirectory(dir .. '/attachments') == 1 then return dir end
        dir = vim.fn.fnamemodify(dir, ':h')
      end
      return vim.fn.expand('%:p:h:h')
    end

    -- Target of the [[link]] under the cursor (display text stripped), else <cfile> sans brackets.
    local function link_under_cursor()
      local line = vim.api.nvim_get_current_line()
      local col = vim.api.nvim_win_get_cursor(0)[2] + 1
      for link_start, link_path, link_end in line:gmatch('()%[%[([^%]]+)%]%]()') do
        if col >= link_start and col < link_end then return link_path:match('^([^|]+)') end
      end
      return (vim.fn.expand('<cfile>'):gsub('%[%[', ''):gsub('%]%]', ''))
    end

    -- wiki/**/<basename> lookup. Indexed with fd on the first miss per wiki root, re-indexed
    -- when a cached path no longer exists.
    local wiki_index = { root = nil, files = {} }
    local function wiki_lookup(wiki_root, basename)
      local hit = wiki_index.root == wiki_root and wiki_index.files[basename]
      if hit and vim.fn.filereadable(hit) == 1 then return hit end
      local files = {}
      for _, path in ipairs(vim.fn.systemlist({ "fd", "-e", "md", "-t", "f", ".", wiki_root })) do
        files[path:match("[^/]+$")] = path
      end
      wiki_index = { root = wiki_root, files = files }
      return files[basename]
    end

    local function gf_in_note()
      local filename = link_under_cursor()
      if filename:match('^https?://') then return open_external(filename) end

      local workspace_root = find_workspace_root()
      if filename:match('%.png$') or filename:match('%.jpe?g$') then
        return open_external(workspace_root .. '/attachments/' .. filename)
      end
      local wiki_root = workspace_root .. '/wiki/'
      local candidates = {
        workspace_root .. '/' .. filename,
        wiki_root .. filename .. '.md',
        vim.fn.expand('%:p:h') .. '/' .. filename .. '.md',
      }
      if filename:match('%.ya?ml$') then table.insert(candidates, 1, workspace_root .. '/configs/' .. filename) end
      for _, path in ipairs(candidates) do
        if vim.fn.filereadable(path) == 1 then return edit_keys(path) end
      end
      local found = wiki_lookup(wiki_root, (filename:match('[^/]+$') or filename) .. '.md')
      if found then return edit_keys(found) end
      if require("obsidian.api").cursor_link() then
        return '<cmd>Obsidian follow_link<CR>'
      end
      return 'gf'
    end

    vim.api.nvim_create_autocmd("FileType", {
      group = autocmds,
      pattern = "markdown",
      callback = function(args)
        if not is_note(vim.api.nvim_buf_get_name(args.buf)) then return end
        vim.keymap.set("n", "gf", gf_in_note, { buffer = args.buf, expr = true, desc = "Obsidian: Follow link" })
        vim.keymap.set("n", "<leader>ch", function() require("obsidian.actions").toggle_checkbox() end,
          { buffer = args.buf, desc = "Obsidian: Toggle checkbox" })
      end,
    })

    require("obsidian").setup({
      legacy_commands = false,
      workspaces = WORKSPACES,
      log_level = vim.log.levels.WARN,
      templates = { folder = "templates", date_format = "%Y-%m-%d", time_format = "%H:%M" },
      completion = { min_chars = 2, use_path_only = true }, -- completion comes from obsidian-ls via vim.lsp.completion
      new_notes_location = "current_dir",
      link = { style = "wiki", format = "shortest" },
      note_id_func = function(title)
        return os.date("%Y-%m-%d") .. "-" .. title:gsub("[^%w%s%-]", ""):gsub("%s+", "-"):lower()
      end,
      search = { sort_by = "modified", sort_reversed = true },
      checkbox = { order = { " ", "x", ">", "~" } },
      ui = {
        enable = true,
        update_debounce = 200,
        max_file_length = 5000,
        -- every group obsidian.nvim ships with a hardcoded color, mapped to the notes palette
        hl_groups = {
          ObsidianTodo = { link = "NotesAccentBold" },
          ObsidianDone = { link = "NotesAccentBold" },
          ObsidianRightArrow = { link = "NotesAccentBold" },
          ObsidianTilde = { link = "NotesAccentBold" },
          ObsidianImportant = { link = "NotesAccentBold" },
          ObsidianBullet = { link = "NotesBrown" },
          ObsidianTag = { link = "NotesYamlString" },
          ObsidianBlockID = { link = "NotesYamlString" },
          ObsidianRefText = { link = "NotesBlue" },
          ObsidianExtLinkIcon = { link = "NotesBlue" },
          ObsidianHighlightText = { link = "NotesSearchMatch" },
        },
      },
      attachments = {
        folder = "attachments",
        img_text_func = function(path)
          local p = tostring(path)
          return string.format("![%s](%s)", vim.fs.basename(p), p:match("attachments/.*$") or p)
        end,
      },
    })
  end
}
