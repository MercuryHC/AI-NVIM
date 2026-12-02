local M = {}
local api = vim.api
local preferences = require("ainvim.preferences")
local namespace = api.nvim_create_namespace("AiNvimEditorHalo")
local pending = {}
local queued = false
local bands = {
  { radius = 6, group = "AiEditorHalo" },
  { radius = 3, group = "AiEditorGlow" },
  { radius = 1, group = "AiEditorSpot" },
}

local function code_window(win, buf)
  return api.nvim_win_is_valid(win) and api.nvim_win_get_config(win).relative == ""
    and vim.bo[buf].buftype == "" and vim.bo[buf].modifiable
end

function M.redraw(win)
  win = win or api.nvim_get_current_win()
  pending[win] = true
  if queued then return end
  queued = true
  vim.schedule(function()
    queued = false
    local windows = pending
    pending = {}
    if not api.nvim__redraw then
      vim.cmd.redraw()
      return
    end
    for target in pairs(windows) do
      if api.nvim_win_is_valid(target) then
        api.nvim__redraw({ win = target, valid = false })
      end
    end
  end)
end

function M.setup()
  local function illuminate(win, buf, row, cursor_row, cursor_column)
    local distance = math.abs(row - cursor_row)
    if distance > 1 then return end
    local n = row + 1
    local line = api.nvim_buf_get_lines(buf, row, n, false)[1] or ""
    local width = vim.fn.strdisplaywidth(line)
    for i, band in ipairs(bands) do
      if distance == 0 or i == 1 then
        local radius = distance == 0 and band.radius or 3
        local first, last = math.max(1, cursor_column - radius), cursor_column + radius
        local priority = 110 + i
        if first <= math.min(last, width) then
          local entry = vim.fn.virtcol2col(win, n, first)
          local exit = vim.fn.virtcol2col(win, n, math.min(last, width))
          local character = vim.fn.strcharpart(line:sub(exit), 0, 1)
          api.nvim_buf_set_extmark(buf, namespace, row, entry - 1, {
            end_col = exit + #character - 1, hl_group = band.group, hl_mode = "combine",
            priority = priority, ephemeral = true,
          })
        end
        if distance == 0 and last > width then
          api.nvim_buf_set_extmark(buf, namespace, row, #line, {
            virt_text = {
              { string.rep(" ", math.max(0, first - width - 1)) },
              { string.rep(" ", last - math.max(width, first - 1)), band.group },
            },
            virt_text_pos = "overlay", hl_mode = "combine", priority = priority, ephemeral = true,
          })
        end
      end
    end
  end
  api.nvim_set_decoration_provider(namespace, {
    on_win = function(_, win, buf, top, bottom)
      if not preferences.get("editor_halo") or win ~= api.nvim_get_current_win()
        or not code_window(win, buf)
      then
        return false
      end
      local pos = api.nvim_win_get_cursor(win)
      local row = pos[1] - 1
      local column = vim.fn.virtcol({ pos[1], pos[2] + 1 }, false, win)
      local last = api.nvim_buf_line_count(buf) - 1
      for line = math.max(0, row - 1, top), math.min(last, row + 1, bottom) do
        illuminate(win, buf, line, row, column)
      end
      return false
    end,
  })
  api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "WinEnter", "WinLeave" }, {
    group = api.nvim_create_augroup("AiNvimEditorHalo", { clear = true }),
    callback = function(event)
      local win = api.nvim_get_current_win()
      if preferences.get("editor_halo") and code_window(win, event.buf) then M.redraw(win) end
    end,
  })
end

return M
