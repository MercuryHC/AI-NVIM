local M = {}
local api = vim.api
local projects = require("ainvim.projects")
local rotation = require("ainvim.rocket_rotation")
local flight_path = require("ainvim.flight_path")
local namespace = api.nvim_create_namespace("AiNvimDashboard")
local button_width, button_height = 12, 2
local logo_namespace = api.nvim_create_namespace("AiNvimLaunch")
local previous_route
local frames = {
  { lift = 0, delay = 500 },
  { lift = 0, delay = 330, thrust = 1 },
  { lift = 0, delay = 300, thrust = 3 },
  { lift = 0.04, delay = 230, thrust = 3 },
  { lift = 0.10, delay = 220, thrust = 2 },
  { lift = 0.19, delay = 210, thrust = 3 },
  { lift = 0.31, delay = 200, thrust = 2 },
  { lift = 0.46, delay = 190, thrust = 3 },
  { lift = 0.63, delay = 180, thrust = 2 },
  { lift = 0.82, delay = 180, thrust = 3 },
  { lift = 1, delay = 3000, away = true },
  { lift = 1, delay = 250, thrust = 2 },
  { lift = 0.85, delay = 190, thrust = 2 },
  { lift = 0.69, delay = 200, thrust = 3 },
  { lift = 0.54, delay = 210, thrust = 2 },
  { lift = 0.41, delay = 220, thrust = 3 },
  { lift = 0.29, delay = 230, thrust = 2 },
  { lift = 0.19, delay = 250, thrust = 3 },
  { lift = 0.11, delay = 270, thrust = 2 },
  { lift = 0.06, delay = 290, thrust = 2 },
  { lift = 0.025, delay = 310, thrust = 1 },
  { lift = 0, delay = 350, thrust = 1 },
  { lift = 0 },
}
local rocket = {
  { "      /\\", "AiLaunchBody" },
  { "     /  \\", "AiLaunchBody" },
  { "    /____\\", "AiLaunchBody" },
  { "    | () |", "AiLaunchGlass" },
  { "    |____|", "AiLaunchBody" },
  { "    |    |", "AiLaunchBody" },
  { "   /|    |\\", "AiLaunchBody" },
  { "  /_|____|_\\", "AiLaunchBody" },
  { "    /____\\", "AiLaunchDeck" },
}
local exhaust = { "     :*:", "    .:*:.", "     .:." }

local rocket_width = 19
local rocket_height = #rocket + #exhaust

local function close_flight(animation)
  local win = animation.flight
  animation.flight = nil
  if win and api.nvim_win_is_valid(win) then api.nvim_win_close(win, true) end
end

local function sprite(thrust)
  local lines = {}
  for i = 1, #rocket + thrust do
    local part = rocket[i] or { exhaust[i - #rocket], "AiLaunchFlame" }
    lines[i] = { "   " .. part[1], part[2] }
  end
  return lines
end

local rotated_sprites = {}

local function flight_position(animation, lift)
  local origin = vim.fn.screenpos(animation.win, animation.row + animation.dock, animation.column + 7)
  if origin.row > 0 and origin.col > 0 then animation.origin = origin end
  origin = animation.origin
  if not origin then return end

  local max_row = math.max(0, vim.o.lines - vim.o.cmdheight - rocket_height - 1)
  local start = { row = math.min(max_row, origin.row - 1), column = origin.col - 4 }
  local inbound = animation.frame > 11
  local route = inbound and animation.route.inbound or animation.route.outbound
  local destination = flight_path.destination(route, start, {
    columns = vim.o.columns,
    offscreen_top = -rocket_height - rotation.offset_y,
    offscreen_left = -rotation.width + rotation.offset_x - 2,
    offscreen_right = vim.o.columns + rotation.offset_x + 2,
  })
  local rise = math.abs(destination.row - start.row)
  local curvature = rise * route.bend
  local row, column, angle = flight_path.position(lift, start, destination, curvature, inbound)
  return math.floor(row + 0.5), math.floor(column + 0.5), angle
end

local function fly(animation, lift, thrust)
  local row, column, angle = flight_position(animation, lift)
  if not row then return end
  local width, height = rocket_width, rocket_height
  if angle ~= 0 then
    row, column = row - rotation.offset_y, column - rotation.offset_x
    width, height = rotation.width, rotation.height
  end
  local left, top = math.max(0, -column), math.max(0, -row)
  local right = math.min(width, vim.o.columns - column)
  local bottom = math.min(height, vim.o.lines - vim.o.cmdheight - 1 - row)
  if right <= left or bottom <= top then
    close_flight(animation)
    return
  end
  local config = {
    relative = "editor", row = row + top, col = column + left, width = right - left, height = bottom - top,
    style = "minimal", focusable = false, mouse = false, border = "none", zindex = 45,
  }
  local win = animation.flight
  if win and api.nvim_win_is_valid(win) then
    api.nvim_win_set_config(win, config)
  else
    local buf = api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = "wipe"
    win = api.nvim_open_win(buf, false, config)
    animation.flight = win
    vim.wo[win].winblend = 100
    vim.wo[win].wrap = false
  end

  local buf = api.nvim_win_get_buf(win)
  local key = table.concat({ buf, thrust, angle, left, right, top, bottom }, ":")
  if animation.sprite_key == key then return end
  animation.sprite_key = key
  local art = sprite(thrust)
  local raster
  if angle ~= 0 then
    local raster_key = angle .. ":" .. thrust
    raster = rotated_sprites[raster_key]
    if not raster then
      raster = rotation.render(art, angle)
      rotated_sprites[raster_key] = raster
    end
  end

  local lines, spans = {}, {}
  local function mark(row, first, last, group)
    if last > first then spans[#spans + 1] = { row, first, last, group } end
  end
  for y = top + 1, bottom do
    local row_index = #lines
    if raster then
      local line, cells = "", raster[y] or {}
      for x = left + 1, right do
        local cell = cells[x]
        if cell then
          mark(row_index, #line, #line + #cell[1], cell[2])
          line = line .. cell[1]
        else
          line = line .. " "
        end
      end
      lines[#lines + 1] = line
    else
      local part = art[y]
      local line = part and part[1]:sub(left + 1, right) or ""
      lines[#lines + 1] = line
      if part then mark(row_index, 0, #line, part[2]) end
    end
  end
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  api.nvim_buf_clear_namespace(buf, logo_namespace, 0, -1)
  for _, span in ipairs(spans) do
    api.nvim_buf_set_extmark(buf, logo_namespace, span[1], span[2], { end_col = span[3], hl_group = span[4] })
  end
end

local function paint_logo(buf, animation)
  api.nvim_buf_clear_namespace(buf, logo_namespace, 0, -1)
  if not animation.row then
    close_flight(animation)
    return
  end
  local thrust = frames[animation.frame].thrust or 0
  local lift = animation.lift or 0
  if frames[animation.frame].away then
    close_flight(animation)
  elseif lift > 0 then
    fly(animation, lift, thrust)
  else
    close_flight(animation)
    for i = 1, #rocket + thrust do
      local row = animation.dock + i - 1
      if row <= animation.height then
        local part = rocket[i] or { exhaust[i - #rocket], "AiLaunchFlame" }
        api.nvim_buf_set_extmark(buf, logo_namespace, animation.row + row - 1, animation.column + 6, {
          virt_text = { part },
          virt_text_pos = "overlay",
        })
      end
    end
  end
  local button = animation.button
  if button then
    local ready = animation.frame == #frames
    local cap = ready and "▆▆▆▆▆▆" or "▂▂▂▂▂▂"
    local label = ready and " LAUNCH " or " LOCKED "
    local panel = {
      { { "╭──", "AiLaunchDeck" }, { cap, ready and "AiLaunchButton" or "AiLaunchDeck" },
        { "──╮", "AiLaunchDeck" } },
      { { "╰─", "AiLaunchDeck" }, { label, ready and "AiLaunchFlame" or "AiDashboardMuted" },
        { "─╯", "AiLaunchDeck" } },
    }
    for row, parts in ipairs(panel) do
      api.nvim_buf_set_extmark(buf, logo_namespace, button.row + row - 1, button.column, {
        virt_text = parts,
        virt_text_pos = "overlay",
      })
    end
  end
end

local function play_logo(buf, win, animation)
  local started = vim.uv.hrtime()
  local function advance()
    if not api.nvim_win_is_valid(win) or api.nvim_win_get_buf(win) ~= buf then
      close_flight(animation)
      return
    end
    local elapsed = (vim.uv.hrtime() - started) / 1e6
    local index = 1
    while frames[index].delay and elapsed >= frames[index].delay do
      elapsed = elapsed - frames[index].delay
      index = index + 1
    end
    local frame, next_frame = frames[index], frames[index + 1]
    animation.frame = index
    animation.lift = next_frame and (frame.lift + (next_frame.lift - frame.lift) * elapsed / frame.delay) or 0
    paint_logo(buf, animation)
    if next_frame then vim.defer_fn(advance, 40) end
  end
  advance()
end

local camera_namespace = api.nvim_create_namespace("AiNvimLaunchCamera")

local function paint_camera(buf, win, camera)
  api.nvim_buf_clear_namespace(buf, camera_namespace, 0, -1)
  if not camera or not api.nvim_win_is_valid(win) or api.nvim_win_get_buf(win) ~= buf then return end

  local row, column = unpack(api.nvim_win_get_cursor(win))
  local screen_column = api.nvim_win_call(win, function()
    return vim.fn.virtcol({ row, column + 1 })
  end)
  local direction = screen_column - camera.column
  local lens = direction > 2 and "◑" or (direction < -2 and "◐" or "◉")
  api.nvim_buf_set_extmark(buf, camera_namespace, camera.row - 1, camera.byte, {
    virt_text = { { lens, "AiCameraLens" } }, virt_text_pos = "overlay", priority = 110,
  })

  local distance = row - camera.row
  if distance ~= 0 then
    local sign = distance > 0 and 1 or -1
    for i = 1, math.abs(distance) - 1 do
      local y = camera.row + i * sign
      local progress = i / math.abs(distance)
      local x = math.floor(camera.column + direction * progress + 0.5)
      local spread = math.floor(progress * 2)
      local line = api.nvim_buf_get_lines(buf, y - 1, y, false)[1] or ""
      for cell = x - spread, x + spread do
        if cell > 0 and cell <= vim.fn.strdisplaywidth(line) then
          local byte = vim.fn.virtcol2col(win, y, cell)
          if byte > 0 and line:sub(byte, byte) == " " then
            api.nvim_buf_set_extmark(buf, camera_namespace, y - 1, byte - 1, {
              end_col = byte, hl_group = "AiCameraBeam", hl_mode = "combine", priority = 82,
            })
          end
        end
      end
    end
  end

  local bands = {
    { 1.35, 7, "AiCameraHalo", 111 },
    { 0.85, 4, "AiCameraGlow", 112 },
    { 0.55, 2, "AiCameraSpot", 113 },
  }
  local count = api.nvim_buf_line_count(buf)
  for _, band in ipairs(bands) do
    local height, width, group, priority = unpack(band)
    for y = math.max(1, row - math.floor(height)), math.min(count, row + math.floor(height)) do
      local line = api.nvim_buf_get_lines(buf, y - 1, y, false)[1]
      local radius = math.floor(width * math.sqrt(1 - ((y - row) / height) ^ 2))
      local first = math.max(1, screen_column - radius)
      local last = math.min(vim.fn.strdisplaywidth(line), screen_column + radius)
      if first <= last then
        local start = vim.fn.virtcol2col(win, y, first)
        local finish = vim.fn.virtcol2col(win, y, last)
        local final_char = vim.fn.strcharpart(line:sub(finish), 0, 1)
        api.nvim_buf_set_extmark(buf, camera_namespace, y - 1, start - 1, {
          end_col = finish + #final_char - 1, hl_group = group, hl_mode = "combine", priority = priority,
        })
      end
    end
  end
end

local function fit(text, width)
  text = vim.fn.strtrans(text)
  if vim.fn.strdisplaywidth(text) <= width then
    return text
  end
  local length = vim.fn.strchars(text)
  repeat
    length = length - 1
    text = vim.fn.strcharpart(text, 0, length)
  until vim.fn.strdisplaywidth(text) < width
  return text .. "…"
end

local function action(key, label, run, status, status_group)
  return { key = key, label = label, run = run, status = status, status_group = status_group }
end

local function sections(cwd)
  local workspace = {
    action("e", "Toggle file tree", "<cmd>AITree<cr>"),
    action("f", "Find a file", "<cmd>AIFiles<cr>"),
    action("g", "Search project text", "<cmd>AIGrep<cr>"),
    action("r", "Recent files", "<cmd>AIRecent<cr>"),
    action("s", "Settings", "<cmd>AISettings<cr>"),
  }
  local assistants = { action("a", "Choose an assistant", "<cmd>AI<cr>") }
  for _, tool in ipairs(require("ainvim.ai").tools()) do
    assistants[#assistants + 1] = action(tool.key == "g" and "m" or tool.key, tool.name, "<cmd>" .. tool.command .. "<cr>",
      tool.available and "On PATH" or "Missing",
      tool.available and "AiDashboardReady" or "AiDashboardMissing")
  end

  local recent = {}
  local seen = {}
  for _, path in ipairs(vim.v.oldfiles) do
    local relative = vim.fs.relpath(cwd, path)
    if relative and not seen[path] and vim.fn.filereadable(path) == 1 then
      seen[path] = true
      local parent = vim.fs.dirname(relative)
      local name = vim.fs.basename(relative)
      recent[#recent + 1] = action(tostring(#recent + 1), name, function()
        vim.cmd.edit({ args = { path } })
      end)
      recent[#recent].detail = parent ~= "." and parent or nil
      if #recent == 3 then
        break
      end
    end
  end

  local recent_projects = {}
  for index, project in ipairs(projects.recent(3)) do
    local parent = vim.fn.fnamemodify(vim.fs.dirname(project), ":~")
    recent_projects[index] = action(tostring(3 + index), vim.fs.basename(project), function()
      vim.cmd.tcd({ args = { project } })
      vim.cmd.AIHome()
    end)
    recent_projects[index].detail = parent
  end

  return {
    { title = "Recent files", icon = "files", actions = recent },
    { title = "Recent projects", icon = "git", actions = recent_projects },
    { title = "Workspace", icon = "layout", actions = workspace },
    { title = "AI assistants", icon = "ai", actions = assistants },
  }
end

local function render(buf, win, cwd, content, targets, animation)
  local window_width = api.nvim_win_get_width(win)
  local window_height = api.nvim_win_get_height(win)
  local full_width = math.max(1, math.floor(window_width * 0.618 + 0.5))
  if full_width < 24 then full_width = math.max(1, window_width - 2) end
  local wide = full_width >= 62 and window_height >= 23
  local indent = string.rep(" ", math.floor((window_width - full_width) / 2))
  local tower_width = wide and (full_width < 76 and 34 or 38) or 0
  local bay_width = tower_width - 14
  local width = full_width - tower_width
  local minimum_height, item_slots = 5, 0
  for _, section in ipairs(content) do
    minimum_height = minimum_height + 2 + math.max(1, #section.actions)
    item_slots = item_slots + math.max(0, #section.actions - 1)
  end
  local panel_height = math.floor(window_height * 0.618 + 0.5)
  local spare = math.max(0, panel_height - minimum_height)
  local item_gap = wide and math.min(2, math.floor(spare * 0.42 / math.max(1, item_slots))) or 0
  local extra_spacing = wide and (spare - item_gap * item_slots) or 0
  local intervals = math.max(1, #content - 1)
  local lines, highlights = {}, {}
  local previous_key = targets.selected
  for index in ipairs(targets) do targets[index] = nil end

  local function scaffold(level)
    if not wide then return "" end
    local structure = "│ ╳ │"
    if type(level) == "number" then
      structure = ("╞═══════╡ %02d"):format(level)
    elseif level == "base" then
      return string.rep("═", tower_width - 6) .. "      "
    elseif level == "controls" then
      return string.rep(" ", tower_width)
    elseif level == "top" then
      structure = "╭─[◉]─╮"
    elseif level == "camera_mount" then
      structure = "╰─┬┴┬─╯"
    end
    return string.rep(" ", bay_width) .. structure .. string.rep(" ", 14 - vim.fn.strdisplaywidth(structure))
  end

  local function add(parts, level)
    local line = indent
    local function append(value, group)
      if group and value ~= "" then
        highlights[#highlights + 1] = { #lines, #line, #line + #value, group }
      end
      line = line .. value
    end
    append(scaffold(level), "AiLaunchDeck")
    for _, part in ipairs(parts) do append(part[1], part[2]) end
    lines[#lines + 1] = line
  end

  animation.row, animation.button, animation.camera = nil, nil, nil
  if width >= 18 then
    if wide then
      animation.row, animation.column = #lines, #indent
      animation.camera = {
        row = #lines + 1,
        column = #indent + bay_width + vim.fn.strdisplaywidth("╭─[") + 1,
        byte = #indent + bay_width + #("╭─["),
      }
    end
    local directory = vim.fn.fnamemodify(cwd, ":~")
    add({ { wide and "AI–NVIM" or "^  AI–NVIM", "AiDashboardHero" } }, "top")
    add({ { fit(directory, width), "AiDashboardMuted" } }, "camera_mount")
    for level, section in ipairs(content) do
      add({})
      if level > 1 then
        local gap = math.floor(extra_spacing * (level - 1) / intervals)
          - math.floor(extra_spacing * (level - 2) / intervals)
        for _ = 1, gap do add({}) end
      end
      add({ { fit(section.title, width), "AiLaunchGlass" } }, level)
      if #section.actions == 0 then
        add({ { fit("   No history yet", width), "AiDashboardMuted" } })
      end
      for index, item in ipairs(section.actions) do
        if index > 1 then
          for _ = 1, item_gap do add({}) end
        end
        targets[#targets + 1] = {
          row = #lines + 1,
          column = #indent + #scaffold(),
          item = item,
        }
        local status = width >= 27 and item.status or nil
        local label = fit(item.label, width - 4 - (status and #status + 2 or 0))
        local used = 4 + vim.fn.strdisplaywidth(label)
        local parts = { { "  " }, { item.key, "AiPopupKey" }, { " " }, { label } }
        if status then
          parts[#parts + 1] = { string.rep(" ", width - used - #status) }
          parts[#parts + 1] = { status, item.status_group }
        elseif item.detail and width - used >= 10 then
          parts[#parts + 1] = { "  " .. fit(item.detail, width - used - 2), "AiDashboardMuted" }
        end
        add(parts)
      end
    end
    if wide then
      animation.height = #lines - animation.row
      animation.dock = math.max(1, animation.height - #rocket - 2)
      add({ { fit("Tab select   Enter open", width), "AiDashboardMuted" } }, "base")
      animation.button = { row = #lines, column = #indent + bay_width - 3 }
      targets[#targets + 1] = {
        row = #lines + 1,
        column = animation.button.column,
        item = { key = "<F24>", run = animation.launch },
      }
      add({ { "Click to launch", "AiDashboardMuted" } }, "controls")
      add({}, "controls")
    else
      add({})
      add({ { fit("Tab select   Enter open", width), "AiDashboardMuted" } })
    end
  else
    add({ { fit("AI–NVIM", width), "AiDashboardHero" } })
  end

  local padding = math.floor(math.max(0, window_height - #lines) * 0.58)
  if padding > 0 then
    local padded = {}
    for i = 1, padding do padded[i] = "" end
    lines = vim.list_extend(padded, lines)
    for _, mark in ipairs(highlights) do mark[1] = mark[1] + padding end
    for _, target in ipairs(targets) do target.row = target.row + padding end
    if animation.row then animation.row = animation.row + padding end
    if animation.button then animation.button.row = animation.button.row + padding end
    if animation.camera then animation.camera.row = animation.camera.row + padding end
  end

  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  api.nvim_buf_clear_namespace(buf, namespace, 0, -1)
  for _, hl in ipairs(highlights) do
    api.nvim_buf_set_extmark(buf, namespace, hl[1], hl[2], { end_col = hl[3], hl_group = hl[4] })
  end
  vim.bo[buf].modifiable = false
  paint_logo(buf, animation)
  local selected = targets[1]
  for _, target in ipairs(targets) do
    if target.item.key == previous_key then
      selected = target
      break
    end
  end
  if selected then
    targets.selected = selected.item.key
    api.nvim_win_set_cursor(win, { selected.row, selected.column + 2 })
  end
  if #lines <= window_height then
    api.nvim_win_call(win, function()
      vim.fn.winrestview({ topline = 1 })
    end)
  end
  paint_camera(buf, win, animation.camera)
end

local function current_target(targets)
  local cursor = api.nvim_win_get_cursor(0)
  local found, index
  for i, target in ipairs(targets) do
    if target.row == cursor[1] and (not found or cursor[2] >= target.column) then
      found, index = target, i
    end
  end
  return found, index
end

local function open()
  local win = api.nvim_get_current_win()
  local cwd = vim.fn.getcwd()
  local content = sections(cwd)
  local targets = {}
  local animation = { frame = #frames, win = win }
  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "ainvim-dashboard"
  api.nvim_win_set_buf(win, buf)
  local options = vim.wo[win][0]
  options.number = false
  options.relativenumber = false
  options.signcolumn = "no"
  options.cursorline = false
  options.wrap = false
  options.scrolloff = 0
  vim.opt_local.fillchars:append({ eob = " " })

  animation.launch = function()
    if not animation.button or animation.frame ~= #frames
      or not api.nvim_win_is_valid(win) or api.nvim_win_get_buf(win) ~= buf
    then
      return
    end
    previous_route = flight_path.plan(previous_route)
    animation.route = previous_route
    animation.frame, animation.lift, animation.origin = 1, 0, nil
    play_logo(buf, win, animation)
  end
  vim.keymap.set("n", "<F24>", animation.launch, { buffer = buf, desc = "Launch rocket (Right Shift bridge)" })
  for _, key in ipairs({ "<LeftMouse>", "<2-LeftMouse>", "<3-LeftMouse>", "<4-LeftMouse>" }) do
    vim.keymap.set("n", key, function()
      local mouse = vim.fn.getmousepos()
      local button = animation.button
      if button and mouse.winid == win and mouse.line > button.row and mouse.line <= button.row + button_height
        and mouse.column > button.column and mouse.column <= button.column + button_width
      then
        vim.schedule(animation.launch)
        return ""
      end
      return key
    end, { buffer = buf, expr = true, desc = "Click launch button" })
  end

  local function redraw()
    if api.nvim_win_is_valid(win) and api.nvim_win_get_buf(win) == buf then
      render(buf, win, cwd, content, targets, animation)
    end
  end
  api.nvim_create_autocmd("CursorMoved", {
    buffer = buf,
    callback = function() paint_camera(buf, win, animation.camera) end,
  })
  local resize = api.nvim_create_autocmd({ "WinResized", "VimResized" }, { callback = redraw })
  api.nvim_create_autocmd("BufWipeout", {
    buffer = buf,
    once = true,
    callback = function()
      close_flight(animation)
      api.nvim_del_autocmd(resize)
    end,
  })
  for _, section in ipairs(content) do
    for _, item in ipairs(section.actions) do
      vim.keymap.set("n", item.key, item.run, { buffer = buf, desc = item.label })
    end
  end
  vim.keymap.set("n", "<CR>", function()
    local target = current_target(targets)
    local run = target and target.item.run
    if type(run) == "string" then
      api.nvim_feedkeys(api.nvim_replace_termcodes(run, true, false, true), "n", false)
    elseif run then
      run()
    end
  end, { buffer = buf, desc = "Run selected shortcut" })
  local function select_target(step)
    if #targets == 0 then
      return
    end
    local _, index = current_target(targets)
    local target = targets[((index or (step > 0 and 0 or 1)) + step - 1) % #targets + 1]
    targets.selected = target.item.key
    api.nvim_win_set_cursor(0, { target.row, target.column + 2 })
    paint_camera(buf, win, animation.camera)
  end
  vim.keymap.set("n", "<Tab>", function() select_target(1) end, { buffer = buf })
  vim.keymap.set("n", "<S-Tab>", function() select_target(-1) end, { buffer = buf })
  redraw()
end

function M.setup()
  projects.setup()
  api.nvim_create_user_command("AIHome", open, { desc = "Open the AI-NVIM dashboard" })
  api.nvim_create_autocmd("VimEnter", {
    once = true,
    callback = function()
      local buf = api.nvim_get_current_buf()
      if #api.nvim_list_uis() == 0 or vim.fn.argc() > 0 or vim.bo[buf].buftype ~= ""
        or api.nvim_buf_get_name(buf) ~= "" or not vim.deep_equal(api.nvim_buf_get_lines(buf, 0, -1, false), { "" })
        or #api.nvim_tabpage_list_wins(0) ~= 1
      then
        return
      end
      open()
    end,
  })
end

return M
