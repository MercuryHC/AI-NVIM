local M = {}
local api = vim.api
local preferences = require("ainvim.preferences")
local namespace = api.nvim_create_namespace("AiNvimMenu")
local placements = {
  { "Right", "right" },
  { "Bottom", "bottom" },
  { "Floating", "float" },
}
local themes = {
  { "AI Night", "ai-night" },
  { "Tokyo Night palette", "ai-tokyo" },
  { "Catppuccin Mocha palette", "ai-mocha" },
  { "Gruvbox Dark palette", "ai-gruvbox" },
}
local shortcut_lines = {
  "  General",
  "  Space s        Open settings",
  "  Space ?       Show shortcuts",
  "  Space t       Preview and switch themes",
  "  :AIHome        Open start screen",
  "",
  "  Files · LSP",
  "  Space e        Toggle left file tree",
  "  Space E        Reveal current file in tree",
  "  Space f f      Find a file",
  "  Space f g      Search file contents",
  "  Space f r      Recent project files",
  "  Space f q      Open search results",
  "  Space w        Save file",
  "  gd             Go to definition",
  "  Space l p      Preview definition in a floating window",
  "  grr / gri      References / implementation",
  "  Space l d      Line diagnostics",
  "  Space l f      Format buffer",
  "",
  "  AI assistants",
  "  Ctrl-H / L     Focus code / AI",
  "  Space a a      Choose an assistant",
  "  Space a c/l/g  Codex / Claude / Gemini",
  "  Space a s      Check CLI paths",
  "  Space a p       Cycle right → bottom → float",
  "  Space a j       Jump between editor and AI",
  "  Space a x      Draft file and line reference (Visual)",
  "  Space a v       Paste queued code draft",
  "  Space a r/b/f  Right / bottom / float",
  "  Space Ctrl-L   Cycle layout (terminal input)",
  "  Space Ctrl-G   Jump to code (terminal input)",
  "  Space Ctrl-V   Paste draft (terminal input)",
  "  Ctrl-]         Hide AI terminal",
  "  Ctrl-\\ Ctrl-N  Terminal normal mode",
  "",
  "  Plugins",
  "  :AIPlugins     Open plugin manager",
  "  Space g g      Open LazyGit",
  "  Space g l      Show Git commit graph",
  "  Space g s      Show Git status",
  "  Space g b      Toggle current-line Git blame",
  "  Space g B      Show current-line commit details",
  "  Space h p      Preview Git hunk",
  "  Space m m      Toggle Markdown rendering",
}

local function popup(title, lines, footer)
  local width = math.max(1, math.min(64, vim.o.columns - 4))
  local height = math.max(1, math.min(#lines, vim.o.lines - vim.o.cmdheight - 4))
  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  local config = {
    relative = "editor", style = "minimal", border = "rounded",
    width = width, height = height,
    row = math.max(0, math.floor((vim.o.lines - height - 3) / 2)),
    col = math.max(0, math.floor((vim.o.columns - width - 2) / 2)),
    title = " " .. title .. " ",
  }
  if vim.fn.strdisplaywidth(footer) <= width then
    config.footer = footer
  end
  local win = api.nvim_open_win(buf, true, config)
  vim.wo[win][0].wrap = false
  vim.wo[win][0].winhighlight =
    "Normal:AiPopup,NormalFloat:AiPopup,FloatBorder:AiPopupBorder,FloatTitle:AiPopupKey,FloatFooter:AiPopupMuted,CursorLine:PmenuSel"
  local function close()
    api.nvim_win_close(win, false)
  end
  vim.keymap.set("n", "q", close, { buffer = buf })
  vim.keymap.set("n", "<Esc>", close, { buffer = buf })
  return buf, win
end

local function shortcuts()
  local icons = { General = "keys", ["Files · LSP"] = "files", ["AI assistants"] = "ai", Plugins = "plugins" }
  local lines = vim.tbl_map(function(line)
    local heading = line:sub(3)
    return icons[heading] and ("  " .. preferences.icon(icons[heading]) .. "  " .. heading) or line
  end, shortcut_lines)
  local buf = popup(preferences.icon("keys") .. " Keyboard shortcuts", lines, " Esc close ")
  for row, line in ipairs(shortcut_lines) do
    if icons[line:sub(3)] then
      api.nvim_buf_set_extmark(buf, namespace, row - 1, 0, { line_hl_group = "AiDashboardTitle" })
    end
  end
end

local function toggle_icon(enabled)
  if preferences.get("nerd_icons") then
    return enabled and "󰔡" or "󰔢"
  end
  return enabled and "─●" or "○─"
end

local function toggle_label(label, enabled)
  return (enabled and "Disable " or "Enable ") .. label
end

local function choices(title, icon, entries, footer)
  local initial = {}
  for i = 1, #entries do initial[i] = "" end
  local buf, win = popup(preferences.icon(icon) .. " " .. title, initial, footer)
  vim.wo[win][0].cursorline = true
  local function draw()
    local width = api.nvim_win_get_width(win)
    local lines, marks = {}, {}
    for i, entry in ipairs(entries) do
      local enabled = entry.toggle and preferences.get(entry.toggle)
      local value = entry.value and entry.value() or ""
      local value_width = math.max(5, math.floor(width * 0.47))
      if vim.fn.strdisplaywidth(value) > value_width then
        repeat
          value = vim.fn.strcharpart(value, 0, vim.fn.strchars(value) - 1)
        until vim.fn.strdisplaywidth(value) < value_width
        value = value .. "…"
      end
      local marker = entry.active == nil and " " or (entry.active and "✓" or "○")
      local glyph = entry.toggle and toggle_icon(enabled) or preferences.icon(entry.icon or icon)
      local prefix = " " .. marker .. "  " .. glyph .. string.rep(" ", math.max(1, 3 - vim.fn.strdisplaywidth(glyph)))
      local label = prefix .. (entry.toggle and toggle_label(entry.label, enabled) or entry.label)
      local available = math.max(1, width - vim.fn.strdisplaywidth(value) - (value == "" and 1 or 2))
      while vim.fn.strdisplaywidth(label) > available do
        label = vim.fn.strcharpart(label, 0, vim.fn.strchars(label) - 1)
      end
      local fill = value == "" and "" or string.rep(" ", math.max(1, available - vim.fn.strdisplaywidth(label) + 1))
      lines[i] = label .. fill .. value
      marks[i] = { #label + #fill, value, "AiPopupGroup", math.min(#prefix, #label),
        entry.toggle and (enabled and "AiDashboardReady" or "AiPopupToggleOff")
          or preferences.icon_highlight(entry.icon or icon) }
    end
    vim.bo[buf].modifiable = true
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    api.nvim_buf_clear_namespace(buf, namespace, 0, -1)
    for i, mark in ipairs(marks) do
      api.nvim_buf_set_extmark(buf, namespace, i - 1, 0, {
        end_col = math.min(mark[4], #lines[i]), hl_group = mark[5],
      })
      if entries[i].active and lines[i]:sub(1, #(" ✓")) == " ✓" then
        api.nvim_buf_set_extmark(buf, namespace, i - 1, 1, { end_col = #(" ✓"), hl_group = "AiDashboardReady" })
      end
      if mark[2] ~= "" then
        api.nvim_buf_set_extmark(buf, namespace, i - 1, mark[1], {
          end_col = mark[1] + #mark[2], hl_group = mark[3],
        })
      end
    end
  end
  draw()
  for i, entry in ipairs(entries) do
    if entry.active then
      api.nvim_win_set_cursor(win, { i, 0 })
      break
    end
  end
  return buf, win, draw
end

local function toggle(entry)
  local enabled = not preferences.get(entry.toggle)
  preferences.set(entry.toggle, enabled)
  if entry.action then entry.action(enabled) end
end

local function menu(title, icon, entries)
  local buf, win, redraw = choices(title, icon, entries, " Enter select   Esc close ")
  vim.keymap.set("n", "<CR>", function()
    local entry = entries[api.nvim_win_get_cursor(win)[1]]
    if entry.toggle then
      toggle(entry)
      redraw()
    else
      api.nvim_win_close(win, false)
      entry.action()
    end
  end, { buffer = buf, desc = "Open or toggle selected setting" })
end

local function theme_path()
  return vim.fn.stdpath("state") .. "/theme"
end

local function choose_theme()
  local original = vim.g.colors_name or "ai-night"
  local entries = vim.tbl_map(function(theme)
    return { label = theme[1], active = theme[2] == original }
  end, themes)
  local buf, win = choices("Color themes", "theme", entries, " ↑↓ Preview   Enter Apply   Esc Cancel ")
  vim.wo[win][0].winblend = 0
  local committed = false
  local function selected()
    return themes[api.nvim_win_get_cursor(win)[1]][2]
  end
  api.nvim_create_autocmd("CursorMoved", {
    buffer = buf,
    callback = function()
      if vim.g.colors_name ~= selected() then
        vim.cmd.colorscheme(selected())
      end
    end,
  })
  api.nvim_create_autocmd("WinClosed", {
    pattern = tostring(win),
    once = true,
    callback = function()
      if not committed and vim.g.colors_name ~= original then
        vim.cmd.colorscheme(original)
      end
    end,
  })
  vim.keymap.set("n", "<CR>", function()
    local name = selected()
    vim.cmd.colorscheme(name)
    committed = true
    local ok, result = pcall(vim.fn.writefile, { name }, theme_path())
    if not ok or result ~= 0 then
      vim.notify("Could not save the selected theme", vim.log.levels.WARN, { title = "AI-NVIM" })
    end
    api.nvim_win_close(win, false)
  end, { buffer = buf, desc = "Apply and save selected theme" })
end

local function active_label(items, value)
  for _, item in ipairs(items) do
    if item[2] == value then return item[1] end
  end
  return value or ""
end

local function current_layout()
  return vim.t.ainvim_layout or "right"
end

local function change_editor_option(option, value)
  vim.go[option] = value
  for _, win in ipairs(api.nvim_list_wins()) do
    if api.nvim_win_get_config(win).relative == "" and vim.bo[api.nvim_win_get_buf(win)].buftype == "" then
      api.nvim_win_call(win, function() vim.wo[0][0][option] = value end)
    end
  end
end

local toggles = {
  { key = "L", label = "relative line numbers", toggle = "relative_numbers",
    action = function(value) change_editor_option("relativenumber", value) end },
  { key = "c", label = "cursor line highlight", toggle = "cursor_line",
    action = function(value) change_editor_option("cursorline", value) end },
  { key = "d", label = "inline diagnostics", toggle = "inline_diagnostics",
    action = function(value) vim.diagnostic.config({ virtual_text = value and { spacing = 2 } or false }) end },
  { key = "i", label = "Nerd Font icons", toggle = "nerd_icons" },
  { key = "p", label = "editor cursor glow", toggle = "editor_halo",
    action = function() require("ainvim.editor_halo").redraw() end },
}

local git_blame = {
  label = "current-line Git blame",
  toggle = "git_blame",
  action = function(enabled)
    if require("ainvim.plugins").has("gitsigns.nvim") then
      require("gitsigns").toggle_current_line_blame(enabled)
    end
  end,
}

function M.toggle_git_blame()
  toggle(git_blame)
end

function M.toggle_hint(keys)
  if keys == "gb" then
    local enabled = preferences.get(git_blame.toggle)
    return toggle_label(git_blame.label, enabled), toggle_icon(enabled), enabled
  end
  local key = keys:match("^u(.)$")

  for _, entry in ipairs(toggles) do
    if entry.key == key then
      local enabled = preferences.get(entry.toggle)
      return toggle_label(entry.label, enabled), toggle_icon(enabled), enabled
    end
  end
end

function M.toggle_specs()
  local keys = vim.tbl_map(function(entry) return "u" .. entry.key end, toggles)
  keys[#keys + 1] = "gb"
  return vim.tbl_map(function(lhs)
    return {
      "<leader>" .. lhs,
      desc = function() return (M.toggle_hint(lhs)) end,
      icon = function()
        local _, glyph, enabled = M.toggle_hint(lhs)
        return { icon = glyph, hl = enabled and "AiDashboardReady" or "AiPopupToggleOff" }
      end,
    }
  end, keys)
end

local function settings()
  local entries = {
    { label = "Color theme", icon = "theme", action = choose_theme,
      value = function() return active_label(themes, vim.g.colors_name) end },
    { label = "Keyboard shortcuts", icon = "keys", action = shortcuts },
    { label = "AI terminal layout", icon = "layout",
      value = function() return active_label(placements, current_layout()) end,
      action = function()
        local entries = vim.tbl_map(function(placement)
          return { label = placement[1], active = placement[2] == current_layout(),
            action = function() vim.cmd.AILayout(placement[2]) end }
        end, placements)
        menu("AI terminal layout", "layout", entries)
      end },
    { label = "AI CLI status", icon = "ai", action = function() vim.cmd.AIStatus() end },
    { label = "Plugin manager", icon = "plugins", action = function() vim.cmd.AIPlugins() end },
  }
  vim.list_extend(entries, toggles)
  entries[#entries + 1] = git_blame
  menu("Settings", "settings", entries)
end

function M.setup()
  if vim.fn.filereadable(theme_path()) == 1 then
    local saved = vim.fn.readfile(theme_path(), "", 1)[1]
    for _, theme in ipairs(themes) do
      if theme[2] == saved then
        vim.cmd.colorscheme(saved)
        break
      end
    end
  end
  api.nvim_create_user_command("AIKeys", shortcuts, { desc = "Preview keyboard shortcuts" })
  api.nvim_create_user_command("AITheme", choose_theme, { desc = "Preview and choose a color theme" })
  api.nvim_create_user_command("AISettings", settings, { desc = "Open AI-NVIM settings" })
  vim.keymap.set("n", "<leader>?", shortcuts, { desc = "Preview keyboard shortcuts" })
  vim.keymap.set("n", "<leader>t", choose_theme, { desc = "Preview and choose a color theme" })
  vim.keymap.set("n", "<leader>s", settings, { desc = "Open settings" })
  for _, entry in ipairs(toggles) do
    vim.keymap.set("n", "<leader>u" .. entry.key, function() toggle(entry) end, { desc = "Toggle " .. entry.label })
  end
end

return M
