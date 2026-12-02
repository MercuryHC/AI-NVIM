local M = {}
local defaults = {
  relative_numbers = true,
  cursor_line = true,
  editor_halo = true,
  git_blame = true,
  inline_diagnostics = true,
  nerd_icons = false,
}
local icons = {
  settings = { "⚙", "󰒓" },
  theme = { "◈", "󰏘" },
  keys = { "⌨", "󰌌" },
  layout = { "▤", "󰕰" },
  ai = { "✦", "󰚩" },
  plugins = { "◇", "󰏖" },
  files = { "▣", "󰉋" },
  git = { "⑂", "󰊢" },
  language = { "⌘", "󰅩" },
  markdown = { "¶", "󰍔" },
  numbers = { "#", "󰎠" },
  cursor = { "▬", "󰆿" },
  diagnostics = { "!", "󰀪" },
  font = { "Aa", "󰛖" },
  save = { "▣", "󰆓" },
  action = { "›", "󰁔" },
}
local icon_highlights = {
  files = "AiIconGold", settings = "AiPopupIcon", theme = "AiPopupTool",
  keys = "AiIconBlue", ai = "AiIconPeach", plugins = "AiPopupTool",
  git = "AiIconPeach", language = "AiIconGreen", markdown = "AiIconPink",
  layout = "AiIconBlue", numbers = "AiIconBlue", cursor = "AiPopupIcon",
  diagnostics = "AiIconGold", font = "AiPopupTool", save = "AiPopupIcon",
}
local values

local function file()
  return vim.fn.stdpath("state") .. "/ui-settings.json"
end

local function read()
  local ok, data = pcall(function()
    if vim.fn.filereadable(file()) == 1 then
      return vim.json.decode(table.concat(vim.fn.readfile(file()), "\n"))
    end
  end)
  local result = vim.deepcopy(defaults)
  if ok and type(data) == "table" then
    for key in pairs(defaults) do
      if type(data[key]) == "boolean" then
        result[key] = data[key]
      end
    end
  end
  return result
end

function M.get(key)
  values = values or read()
  return values[key]
end

function M.icon(name)
  local icon = icons[name] or icons.action
  return icon[M.get("nerd_icons") and 2 or 1]
end

function M.icon_highlight(name)
  return icon_highlights[name] or "AiPopupIcon"
end

function M.set(key, value)
  local current = vim.deepcopy(values or read())
  current[key] = value
  values = current
  local path = file()
  local temporary = path .. "." .. vim.fn.getpid()
  local ok, err = pcall(function()
    vim.fn.mkdir(vim.fs.dirname(path), "p")
    assert(vim.fn.writefile({ vim.json.encode(current) }, temporary) == 0)
    assert(vim.uv.fs_rename(temporary, path))
  end)
  if not ok then
    vim.fn.delete(temporary)
    vim.notify("Could not save UI settings: " .. tostring(err), vim.log.levels.WARN, { title = "AI-NVIM" })
  end
end

return M
