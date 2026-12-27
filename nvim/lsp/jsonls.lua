return {
  cmd = { "vscode-json-language-server", "--stdio" },
  filetypes = { "json", "jsonc" },
  root_markers = { "package.json", ".git" },
  settings = {
    json = {
      validate = { enable = true }
    }
  },
  -- the schema catalog is only loaded when the server actually starts
  before_init = function(_, config)
    config.settings.json.schemas = require("schemastore").json.schemas()
  end,
}