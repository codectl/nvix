-- Plugin loader. Nix provides every plugin as <g:nvix_plugins>/pack/nvix/opt/<name> (flake.nix);
-- this reads the specs in lua/plugins/*.lua and :packadd's a plugin on its first trigger:
-- `keys`, `event`, `cmd`, `ft`, a require() of one of its modules, or at startup (`lazy = false`).
local M = { plugins = {} } ---@type { plugins: table<string, table> } name → spec
local plugins = M.plugins
local root = vim.g.nvix_plugins .. "/pack/nvix/opt/"
local booting = true

-- Hermetic runtime: this config, the Nix plugins and Neovim's own runtime; unused builtins off.
vim.opt.rtp = {
  vim.g.nvix_config,
  vim.env.VIMRUNTIME,
  vim.fn.fnamemodify(vim.v.progpath, ":p:h:h") .. "/lib/nvim",
  vim.g.nvix_config .. "/after",
}
vim.opt.packpath = { vim.g.nvix_plugins, vim.env.VIMRUNTIME }
for _, name in ipairs({ "gzip", "matchit", "matchparen", "tarPlugin", "tutor_mode_plugin", "nvim_zip_plugin" }) do
  vim.g["loaded_" .. name] = 1
end

local function list(v) return type(v) == "table" and v or { v } end
local function name_of(spec) return (type(spec) == "string" and spec or spec[1]):match("[^/]+$") end

local function keymap(key, rhs, expr)
  local opts = { silent = true, expr = expr }
  for field, value in pairs(key) do
    if type(field) == "string" and field ~= "mode" then opts[field] = value end
  end
  vim.keymap.set(key.mode or "n", key[1], rhs, opts)
end

local function load(name)
  local p = plugins[name]
  if not p or p.loaded then return end
  p.loaded = true
  for _, dep in ipairs(p.dependencies or {}) do load(name_of(dep)) end
  for _, cmd in ipairs(list(p.cmd)) do vim.api.nvim_del_user_command(cmd) end
  -- during init.lua Neovim still has to source plugin/ files itself, so only extend the runtimepath
  vim.cmd.packadd({ name, bang = booting })
  local opts = type(p.opts) == "function" and p.opts(p, {}) or p.opts
  if p.config then
    p.config(p, opts or {})
  elseif opts then
    require(p.main or name:gsub("%.nvim$", "")).setup(opts)
  end
  for _, key in ipairs(p.keys or {}) do keymap(key, key[2]) end
end

--- Load `name` on the first of `events`, then replay the event for the autocommands it just added.
local function on_event(name, events, pattern)
  vim.api.nvim_create_autocmd(events, {
    pattern = pattern,
    callback = function(ev)
      if plugins[name].loaded then return true end
      local seen = {}
      for _, au in ipairs(vim.api.nvim_get_autocmds({ event = ev.event })) do
        if au.group then seen[au.group] = true end
      end
      load(name)
      for _, au in ipairs(vim.api.nvim_get_autocmds({ event = ev.event })) do
        if au.group and not seen[au.group] then
          seen[au.group] = true
          vim.api.nvim_exec_autocmds(ev.event, { group = au.group, buffer = ev.buf, data = ev.data, modeline = false })
        end
      end
      return true
    end,
  })
end

local function register(name, p)
  if p.init then p.init(p) end
  if p.event then on_event(name, p.event) end
  if p.ft then on_event(name, "FileType", p.ft) end
  for _, cmd in ipairs(list(p.cmd)) do
    vim.api.nvim_create_user_command(cmd, function(e)
      load(name)
      vim.cmd({ cmd = cmd, args = e.fargs, bang = e.bang, mods = e.smods, range = e.range > 0 and { e.line1, e.line2 } or nil })
    end, {
      nargs = "*",
      bang = true,
      range = true,
      complete = function(_, line)
        load(name)
        return vim.fn.getcompletion(line, "cmdline")
      end,
    })
  end
  for _, key in ipairs(p.keys or {}) do
    -- stub: load the plugin (which installs the real mapping), then replay the key.
    -- `expr` keeps a pending operator alive.
    keymap(key, function()
      load(name)
      vim.api.nvim_feedkeys(vim.keycode("<Ignore>" .. key[1]), "i", false)
    end, true)
  end
end

local function add(spec)
  if type(spec[1]) ~= "string" then
    for _, s in ipairs(spec) do add(s) end
  elseif spec.enabled ~= false then
    plugins[name_of(spec)] = spec
    for _, dep in ipairs(spec.dependencies or {}) do
      plugins[name_of(dep)] = plugins[name_of(dep)] or { dep }
    end
  end
end

for _, file in ipairs(vim.fn.glob(vim.g.nvix_config .. "/lua/plugins/*.lua", false, true)) do
  add(require("plugins." .. vim.fn.fnamemodify(file, ":t:r")))
end

-- require() of a module that lives in a plugin not loaded yet loads that plugin
table.insert(package.loaders, function(mod)
  local top = root .. "%s/lua/" .. mod:match("^[^.]+")
  for name, p in pairs(plugins) do
    if not p.loaded and (vim.uv.fs_stat(top:format(name)) or vim.uv.fs_stat(top:format(name) .. ".lua")) then
      load(name)
      local found = vim.loader.find(mod)[1]
      return found and loadfile(found.modpath)
    end
  end
end)

local eager = {}
for name, p in pairs(plugins) do
  register(name, p)
  if p.lazy == false then eager[#eager + 1] = name end
end
table.sort(eager, function(a, b) return (plugins[a].priority or 50) > (plugins[b].priority or 50) end)
for _, name in ipairs(eager) do load(name) end
booting = false

-- Startup figures for the dashboard footer: plugins known, CPU time until the UI is up.
vim.api.nvim_create_autocmd("UIEnter", {
  once = true,
  callback = vim.schedule_wrap(function()
    M.startup_ms = os.clock() * 1000
    vim.api.nvim_exec_autocmds("User", { pattern = "NvixStarted", modeline = false })
  end),
})

return M
