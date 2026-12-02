local M = {}
local api = vim.api
local plugins = require("ainvim.plugins")
local preferences = require("ainvim.preferences")
local ns = api.nvim_create_namespace("AiNvimPluginManager")
local window

local markers = {
  Installed = { "●", "AiDashboardReady" },
  Missing = { "○", "AiDashboardMuted" },
  Installing = { "◐", "AiDashboardTitle" },
  Failed = { "×", "DiagnosticError" },
}

local function layout(rows)
  local width = math.max(1, math.min(82, vim.o.columns - 4))
  local height = math.max(1, math.min(rows, vim.o.lines - vim.o.cmdheight - 4))
  return {
    relative = "editor",
    style = "minimal",
    border = "rounded",
    title = " " .. preferences.icon("plugins") .. " AI-NVIM / Plugins ",
    width = width,
    height = height,
    row = math.max(0, math.floor((vim.o.lines - vim.o.cmdheight - height - 2) / 2)),
    col = math.max(0, math.floor((vim.o.columns - width - 2) / 2)),
  }
end

function M.open()
  if window and api.nvim_win_is_valid(window) then
    api.nvim_set_current_win(window)
    return
  end

  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "ainvim-plugins"
  local win = api.nvim_open_win(buf, true, layout(14))
  window = win
  vim.wo[win][0].winhighlight =
    "Normal:AiPopup,NormalFloat:AiPopup,FloatBorder:AiPopupBorder,FloatTitle:AiPopupKey,CursorLine:PmenuSel"
  vim.wo[win][0].cursorline = true
  vim.wo[win][0].wrap = true
  vim.wo[win][0].linebreak = true

  local row_plugins = {}
  local details

  local function selected()
    return row_plugins[api.nvim_win_get_cursor(win)[1]]
  end

  local function draw()
    if not api.nvim_win_is_valid(win) or api.nvim_win_get_buf(win) ~= buf then
      return
    end

    local current = selected()
    local lines, highlights, counts = {}, {}, {}
    local items = plugins.list()
    for _, item in ipairs(items) do
      counts[item.status] = (counts[item.status] or 0) + 1
    end

    local function mark(first, last, group)
      highlights[#highlights + 1] = { #lines - 1, first, last, group }
    end
    local function line(text, hl)
      lines[#lines + 1] = text
      if hl then mark(0, #text, hl) end
    end

    line("  Plugin manager", "AiDashboardTitle")
    line(("  %d installed  ·  %d missing  ·  %d installing  ·  %d failed"):format(
      counts.Installed or 0, counts.Missing or 0, counts.Installing or 0, counts.Failed or 0), "AiDashboardMuted")
    line("")
    line("  i/I Install   u/U Update   c Inspect   r Refresh   Enter Details   q Close", "AiDashboardKey")
    line("")
    row_plugins = {}
    local selected_row = 6
    local wide = layout(1).width >= 68
    for _, item in ipairs(items) do
      local badge, hl = unpack(markers[item.status])
      local name = ("  %s  %-21s"):format(badge, item.name)
      local text = ("%s %s"):format(name, item.status)
      local status_end = #text
      if wide then
        text = ("%-39s %s"):format(text, item.repo)
      end
      line(text)
      mark(2, 2 + #badge, hl)
      mark(#name + 1, status_end, hl)
      if wide then mark(40, #text, "AiDashboardMuted") end
      local row = #lines
      row_plugins[row] = item
      if current and current.name == item.name then
        selected_row = row
      end

      if details == item.name then
        line("     Repository  github.com/" .. item.repo, "AiDashboardMuted")
        line("     Tracks      " .. (item.ref or "default branch"), "AiDashboardMuted")
        local revision = plugins.revision(item.name)
        if revision then line("     Commit      " .. revision:sub(1, 12), "AiDashboardMuted") end
        if item.backend then line("     Managed by  " .. item.backend, "AiDashboardMuted") end
        if item.deferred then line("     Load on     " .. item.deferred .. " filetype", "AiDashboardMuted") end
        if item.error then
          for _, entry in ipairs(vim.split(item.error, "\n", { plain = true })) do
            line("     " .. vim.fn.strtrans(entry), "DiagnosticError")
          end
        end
      end
    end

    vim.bo[buf].modifiable = true
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for _, span in ipairs(highlights) do
      api.nvim_buf_set_extmark(buf, ns, span[1], span[2], { end_col = span[3], hl_group = span[4] })
    end
    api.nvim_win_set_config(win, layout(#lines + 1))
    api.nvim_win_set_cursor(win, { selected_row, 0 })
  end

  local function map(key, action, desc)
    vim.keymap.set("n", key, action, { buffer = buf, desc = desc })
  end
  local function close()
    api.nvim_win_close(win, false)
  end
  map("q", close, "Close plugin manager")
  map("<Esc>", close, "Close plugin manager")
  map("i", function()
    local item = selected()
    if item then
      plugins.install(item.name)
    end
  end, "Install selected plugin")
  map("I", function() plugins.install() end, "Install all missing plugins")
  map("u", function()
    local item = selected()
    if item then plugins.update(item.name) end
  end, "Review update for selected plugin")
  map("U", function() plugins.update() end, "Review all updates")
  map("c", function() plugins.update(nil, { offline = true }) end, "Inspect local plugin revisions")
  map("r", plugins.refresh, "Refresh plugin status")
  map("<CR>", function()
    local item = selected()
    if item then
      details = details ~= item.name and item.name or nil
      draw()
    end
  end, "Toggle selected plugin details")

  local group = api.nvim_create_augroup("AiNvimPluginManager" .. buf, { clear = true })
  api.nvim_create_autocmd("User", { group = group, pattern = "AiNvimPluginsChanged", callback = draw })
  api.nvim_create_autocmd("VimResized", { group = group, callback = draw })
  api.nvim_create_autocmd("BufWipeout", {
    group = group,
    buffer = buf,
    once = true,
    callback = function()
      api.nvim_del_augroup_by_id(group)
    end,
  })
  draw()
end

return M
