local M = {}
local api = vim.api
local preferences = require("ainvim.preferences")
local leader = " "
local delay = 360
local namespace = api.nvim_create_namespace("AiNvimKeyHints")
local hint_desc = "Show prefix key hints"
local groups = {
  a = "AI",
  f = "Files",
  h = "Git hunks",
  l = "Language tools",
  m = "Markdown",
  u = "UI",
}
local group_icons = { a = "ai", f = "files", h = "git", l = "language", m = "markdown", u = "settings" }
local root_icons = { s = "settings", e = "files", E = "files", t = "theme", w = "save", ["?"] = "keys" }
local previous_timeout

local function mappings(mode)
  local result = {}
  local all = api.nvim_get_keymap(mode)
  vim.list_extend(all, api.nvim_buf_get_keymap(0, mode))
  for _, map in ipairs(all) do
    if map.lhs:sub(1, 1) == leader then
      -- Buffer-local mappings replace global ones with the same keys.
      result[map.lhs] = map.desc and map.desc ~= hint_desc and map.desc or nil
    end
  end
  return result
end

local function entries(prefix, maps)
  local choices = {}
  for lhs, desc in pairs(maps) do
    if #lhs > #prefix and lhs:sub(1, #prefix) == prefix then
      local tail = lhs:sub(#prefix + 1)
      local key = tail:match("^<[^>]+>") or tail:sub(1, 1)
      if tail == key then
        choices[key] = { label = desc, lhs = lhs, icon = prefix == leader and root_icons[key] or "action" }
      elseif not choices[key] then
        choices[key] = { label = groups[key] or "More bindings", icon = group_icons[key] }
      end
    end
  end
  return choices
end

local function show(prefix, mode)
  local maps = mappings(mode)
  local buf, win
  local offset, last_offset, page = 0, 0, 1
  local function draw(choices)
    local keys = vim.tbl_keys(choices)
    table.sort(keys, function(a, b)
      local a_leaf, b_leaf = choices[a].lhs ~= nil, choices[b].lhs ~= nil
      if a_leaf ~= b_leaf then return a_leaf end
      return a < b
    end)
    local width = math.max(1, math.min(54, vim.o.columns - 4))
    local height = math.min(#keys, math.max(1, vim.o.lines - vim.o.cmdheight - 4))
    page = math.max(1, math.floor(height / 2))
    last_offset = math.max(0, #keys - height)
    offset = math.min(last_offset, math.max(0, offset))

    local lines, marks = {}, {}
    for i = offset + 1, offset + height do
      local key = keys[i]
      local choice = choices[key]
      local key_text = "  " .. key
      local arrow = string.rep(" ", math.max(1, 3 - vim.fn.strdisplaywidth(key))) .. "→ "
      local toggle_label, toggle_icon, enabled
      if prefix == leader .. "u" then
        toggle_label, toggle_icon, enabled = require("ainvim.ui").toggle_hint(key)
      end
      local glyph = toggle_icon or preferences.icon(choice.icon)
      local icon = glyph .. string.rep(" ", math.max(1, 3 - vim.fn.strdisplaywidth(glyph)))
      local label = (choice.lhs and "" or "+") .. (toggle_label or choice.label)
      local line = key_text .. arrow .. icon .. label
      while vim.fn.strdisplaywidth(line) > width do
        line = vim.fn.strcharpart(line, 0, vim.fn.strchars(line) - 1)
      end
      lines[#lines + 1] = line
      local a, b, c = #key_text, #key_text + #arrow, #key_text + #arrow + #icon
      marks[#marks + 1] = {
        { 2, a, "AiPopupKey" }, { a, b, "AiPopupMuted" },
        { b, c, toggle_icon and (enabled and "AiDashboardReady" or "AiPopupToggleOff")
          or preferences.icon_highlight(choice.icon) },
        { c, #line, choice.lhs and "AiPopup" or "AiPopupGroup" },
      }
    end
    if not buf then
      buf = api.nvim_create_buf(false, true)
      vim.bo[buf].bufhidden = "wipe"
    end
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    api.nvim_buf_clear_namespace(buf, namespace, 0, -1)
    for i, spans in ipairs(marks) do
      for _, span in ipairs(spans) do
        if span[1] < span[2] and span[2] <= #lines[i] then
          api.nvim_buf_set_extmark(buf, namespace, i - 1, span[1], { end_col = span[2], hl_group = span[3] })
        end
      end
    end
    local config = {
      relative = "editor",
      anchor = "SW",
      row = math.max(0, vim.o.lines - vim.o.cmdheight - 1),
      col = math.max(0, vim.o.columns - width - 3),
      width = width,
      height = height,
      border = "rounded",
      style = "minimal",
      focusable = false,
      title = " " .. preferences.icon("keys") .. " Space" .. (prefix == leader and "" or " › " .. prefix:sub(2)) .. " ",
    }
    if width >= 20 then
      config.footer = width >= 43 and " Esc close   ⌫ back   ^D/^U scroll " or " Esc close   ⌫ back "
    end
    if win then
      api.nvim_win_set_config(win, config)
    else
      win = api.nvim_open_win(buf, false, config)
      vim.wo[win][0].wrap = false
      vim.wo[win][0].winhighlight =
        "Normal:AiPopup,NormalFloat:AiPopup,FloatBorder:AiPopupBorder,FloatTitle:AiPopupKey,FloatFooter:AiPopupMuted"
    end
    vim.cmd.redraw()
  end

  local ok, action = pcall(function()
    while true do
      local choices = entries(prefix, maps)
      if not next(choices) then
        return
      end
      draw(choices)
      local key = vim.fn.getcharstr()
      if key == vim.keycode("<Esc>") or key == "\3" then
        return
      elseif key == vim.keycode("<BS>") or key == "\8" then
        if prefix == leader then return end
        prefix = prefix:sub(1, -2)
        offset = 0
      elseif key == "\4" or key == "\21" then
        offset = math.min(last_offset, math.max(0, offset + (key == "\4" and page or -page)))
      else
        local choice = choices[vim.fn.keytrans(key)]
        if choice then
          if choice.lhs then
            return choice.lhs
          end
          prefix = prefix .. vim.fn.keytrans(key)
          offset = 0
        end
      end
    end
  end)
  if win and api.nvim_win_is_valid(win) then
    api.nvim_win_close(win, false)
  end
  if ok and action then
    api.nvim_feedkeys(vim.keycode(action), "mi", false)
  elseif not ok and not tostring(action):find("interrupt", 1, true) then
    vim.notify(tostring(action), vim.log.levels.WARN, { title = "AI-NVIM shortcuts" })
  end
end

local function each_prefix(callback)
  for _, mode in ipairs({ "n", "x" }) do
    callback(mode, leader)
    for group in pairs(groups) do
      callback(mode, leader .. group)
    end
  end
end

function M.disable()
  if not previous_timeout then
    return
  end
  each_prefix(function(mode, prefix)
    local map = vim.fn.maparg(prefix, mode, false, true)
    if map.desc == hint_desc and map.buffer == 0 then
      vim.keymap.del(mode, prefix)
    end
  end)
  if vim.o.timeoutlen == delay then
    vim.o.timeoutlen = previous_timeout
  end
  previous_timeout = nil
end

function M.setup()
  if previous_timeout or require("ainvim.plugins").has("which-key.nvim") then
    return
  end
  previous_timeout = vim.o.timeoutlen
  vim.o.timeoutlen = delay
  each_prefix(function(mode, prefix)
    if vim.fn.maparg(prefix, mode) == "" then
      vim.keymap.set(mode, prefix, function()
        show(prefix, mode)
      end, { desc = hint_desc })
    end
  end)
end

return M
