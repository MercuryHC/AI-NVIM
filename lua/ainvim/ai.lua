local M = {}
local api = vim.api
local sessions = {}
local layouts = { right = "bottom", bottom = "float", float = "right" }
local providers = {
  { id = "codex", name = "Codex", cmd = { "codex" }, key = "c" },
  { id = "claude", name = "Claude Code", cmd = { "claude" }, key = "l" },
  { id = "gemini", name = "Gemini CLI", cmd = { "gemini" }, key = "g" },
}

local function command_name(provider)
  return "AI" .. provider.id:sub(1, 1):upper() .. provider.id:sub(2)
end

function M.tools()
  return vim.tbl_map(function(provider)
    return {
      name = provider.name,
      key = provider.key,
      command = command_name(provider),
      available = vim.fn.executable(provider.cmd[1]) == 1,
    }
  end, providers)
end

local function project_root()
  local buf = api.nvim_get_current_buf()
  if vim.b[buf].ainvim_root then
    return vim.b[buf].ainvim_root
  end
  if vim.bo[buf].buftype == "" and api.nvim_buf_get_name(buf) ~= "" then
    return vim.fs.root(buf, ".git") or vim.fs.dirname(api.nvim_buf_get_name(buf))
  end
  local cwd = vim.uv.cwd()
  return vim.fs.root(cwd, ".git") or cwd
end

local function layout(provider)
  local columns = vim.o.columns
  local lines = vim.o.lines - vim.o.cmdheight - 1
  local width = math.max(1, math.min(columns - 2, math.floor(columns * 0.88)))
  local height = math.max(1, math.min(lines - 2, math.floor(lines * 0.82)))
  return {
    relative = "editor",
    row = math.max(0, math.floor((lines - height - 2) / 2)),
    col = math.max(0, math.floor((columns - width - 2) / 2)),
    width = width,
    height = height,
    border = "rounded",
    title = " " .. provider.name .. " ",
    title_pos = "center",
    footer = width >= 30 and " Ctrl-H code · Space Ctrl-L layout " or " Ctrl-H code ",
    footer_pos = "center",
    style = "minimal",
  }
end

local function notify(message)
  vim.notify(message, vim.log.levels.WARN, { title = "AI-NVIM" })
end

local function visible()
  for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
    local buf = api.nvim_win_get_buf(win)
    local project = sessions[vim.b[buf].ainvim_root]
    local session = project and project[vim.b[buf].ainvim_provider]
    if session and session.win == win then
      return session
    end
  end
end

local function is_editor(win)
  local buf = api.nvim_win_get_buf(win)
  return vim.bo[buf].buftype == "" or vim.bo[buf].filetype == "ainvim-dashboard"
end

local function remember_editor()
  local win = api.nvim_get_current_win()
  if is_editor(win) then
    vim.t.ainvim_editor = win
  end
end

local function focus_editor()
  local win = vim.t.ainvim_editor
  if not win or not api.nvim_win_is_valid(win) or api.nvim_win_get_tabpage(win) ~= api.nvim_get_current_tabpage()
    or not is_editor(win)
  then
    win = nil
    for _, candidate in ipairs(api.nvim_tabpage_list_wins(0)) do
      if is_editor(candidate) then
        win = candidate
        break
      end
    end
  end
  if win then
    vim.cmd.stopinsert()
    api.nvim_set_current_win(win)
  else
    notify("No editor window is open in this tab")
  end
end

local function paste_draft(session)
  if not session.draft then
    notify("No code draft is queued")
    return
  end
  if session.exited or vim.fn.chansend(session.job, session.draft) == 0 then
    notify("The AI terminal exited before the draft could be pasted")
    return
  end
  session.draft = nil
end

local function hide(session)
  local win = session.win
  session.win = nil
  if not win or not api.nvim_win_is_valid(win) or api.nvim_win_get_buf(win) ~= session.buf then
    return
  end
  local ok = pcall(api.nvim_win_close, win, false)
  if not ok then
    api.nvim_win_set_buf(win, api.nvim_create_buf(true, false))
    vim.wo[win].winbar = ""
  end
end

local function open_window(session, placement)
  local split = placement == "right"
    and { split = "right", win = -1, width = math.max(1, math.floor(vim.o.columns * 0.42)) }
    or { split = "below", win = -1, height = math.max(1, math.floor(vim.o.lines * 0.35)) }
  local opened = false
  if placement ~= "float" then
    opened, session.win = pcall(api.nvim_open_win, session.buf, true, split)
  end
  if not opened then
    session.win = api.nvim_open_win(session.buf, true, layout(session.provider))
  end
  local options = vim.wo[session.win][0]
  options.number = false
  options.relativenumber = false
  options.signcolumn = "no"
  options.cursorline = false
  if opened then
    options.winbar = " %#FloatTitle# " .. session.provider.name .. " %=%<%#Comment# Ctrl-H code "
  end
end

local function change_layout(placement)
  vim.t.ainvim_layout = placement
  local session = visible()
  if session then
    local focused = session.win == api.nvim_get_current_win()
    local editor = api.nvim_get_current_win()
    hide(session)
    open_window(session, placement)
    if focused and not session.exited then
      vim.cmd.startinsert()
    elseif not focused and api.nvim_win_is_valid(editor) then
      api.nvim_set_current_win(editor)
    end
  end
end

local function cycle_layout()
  change_layout(layouts[vim.t.ainvim_layout or "right"])
end

local function show(provider, root, keep_open)
  remember_editor()
  local project = sessions[root] or {}
  sessions[root] = project
  local session = project[provider.id]
  local active = visible()
  if session and active == session and not (keep_open and session.exited) then
    if not keep_open then
      hide(session)
      return
    end
    api.nvim_set_current_win(session.win)
    vim.cmd.startinsert()
    return session, false
  end

  if session and session.exited and api.nvim_buf_is_valid(session.buf) then
    api.nvim_buf_delete(session.buf, { force = true })
    session = nil
  end

  local fresh = not session or not api.nvim_buf_is_valid(session.buf)
  if fresh then
    if vim.fn.executable(provider.cmd[1]) ~= 1 then
      notify(provider.cmd[1] .. " is unavailable on PATH. Run :AIStatus for details.")
      return
    end
    local buf = api.nvim_create_buf(false, false)
    vim.bo[buf].bufhidden = "hide"
    vim.bo[buf].swapfile = false
    vim.b[buf].ainvim_root = root
    vim.b[buf].ainvim_provider = provider.id
    session = { buf = buf, provider = provider }
    project[provider.id] = session
  end

  if active then
    hide(active)
  end
  hide(session)
  open_window(session, vim.t.ainvim_layout or "right")
  vim.t.ainvim_provider = provider.id
  if fresh then
    local ok, job = pcall(vim.fn.jobstart, provider.cmd, {
      term = true,
      cwd = root,
      on_exit = function(_, code)
        session.exited = true
        local level = code == 0 and vim.log.levels.INFO or vim.log.levels.WARN
        vim.notify(("%s exited (%d)"):format(provider.name, code), level, { title = "AI-NVIM" })
      end,
    })
    if not ok or job <= 0 then
      project[provider.id] = nil
      hide(session)
      api.nvim_buf_delete(session.buf, { force = true })
      notify("Could not start " .. provider.name .. ": " .. tostring(job))
      return
    end
    session.job = job
    local function hide_panel() hide(session) end
    vim.keymap.set("t", "<C-]>", hide_panel, { buffer = session.buf, desc = "Hide AI terminal" })
    vim.keymap.set("n", "q", hide_panel, { buffer = session.buf, desc = "Hide AI terminal" })
    vim.keymap.set("t", "<leader><C-l>", cycle_layout, { buffer = session.buf, desc = "Cycle AI layout" })
    vim.keymap.set("t", "<leader><C-g>", focus_editor, { buffer = session.buf, desc = "Jump to editor" })
    vim.keymap.set("t", "<C-h>", focus_editor, { buffer = session.buf, desc = "Focus code window" })
    local function paste()
      paste_draft(session)
    end
    vim.keymap.set("t", "<leader><C-v>", paste, { buffer = session.buf, desc = "Paste queued code draft" })
    vim.keymap.set("n", "<leader>av", paste, { buffer = session.buf, desc = "Paste queued code draft" })
  end
  vim.cmd.startinsert()
  return session, fresh
end

local function choose_provider(callback)
  vim.ui.select(providers, {
    prompt = "AI assistant",
    format_item = function(item)
      return item.name .. (vim.fn.executable(item.cmd[1]) == 1 and "" or " (unavailable)")
    end,
  }, function(item)
    if item then
      callback(item)
    end
  end)
end

local function focus_ai()
  local session = visible()
  if session then
    remember_editor()
    api.nvim_set_current_win(session.win)
    if not session.exited then
      vim.cmd.startinsert()
    end
    return
  end
  local root = project_root()
  local project = sessions[root]
  local previous = project and project[vim.t.ainvim_provider]
  if previous then
    show(previous.provider, root, true)
  else
    choose_provider(function(provider) show(provider, root, true) end)
  end
end

local function focus_ai_or_editor()
  local session = visible()
  if session and session.win == api.nvim_get_current_win() then
    focus_editor()
  else
    focus_ai()
  end
end

local function send_selection()
  local path = api.nvim_buf_get_name(0)
  if vim.bo.buftype ~= "" or path == "" or vim.bo.modified or vim.fn.filereadable(path) ~= 1 then
    notify("Save the file before sending a line reference to AI")
    return
  end
  local spans = vim.fn.getregionpos(vim.fn.getpos("v"), vim.fn.getpos("."), {
    type = api.nvim_get_mode().mode,
  })
  if #spans == 0 then
    return
  end
  local first, last = spans[1][1][2], spans[#spans][2][2]
  local root = project_root()
  local name = vim.fs.relpath(root, path) or path
  local draft = name .. ":" .. first .. (last > first and "-" .. last or "")
  if name:find('[%s%c"\\]') then
    draft = vim.json.encode(draft)
  end
  vim.cmd.normal({ args = { vim.keycode("<Esc>") }, bang = true })

  local function deliver(provider, target_root)
    local session, fresh = show(provider, target_root, true)
    if not session then
      return
    end
    session.draft = draft
    if fresh then
      notify("Line reference queued. Press Space Ctrl-V when the AI prompt is ready.")
    else
      paste_draft(session)
    end
  end

  local active = visible()
  local project = sessions[root]
  local previous = project and project[vim.t.ainvim_provider]
  local target = active and project and project[active.provider.id] == active and active or previous
  if target then
    deliver(target.provider, root)
  else
    choose_provider(function(provider) deliver(provider, root) end)
  end
end

function M.status()
  local lines = {}
  for _, provider in ipairs(providers) do
    local found = vim.fn.exepath(provider.cmd[1])
    lines[#lines + 1] = provider.name .. "   " .. (found ~= "" and found or "Unavailable on PATH")
  end
  vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO, { title = "AI-NVIM" })
end

function M.setup()
  for _, provider in ipairs(providers) do
    local open = function()
      show(provider, project_root())
    end
    api.nvim_create_user_command(command_name(provider), open, {
      desc = "Toggle " .. provider.name,
    })
    vim.keymap.set("n", "<leader>a" .. provider.key, open, { desc = "Toggle " .. provider.name })
  end

  api.nvim_create_user_command("AI", function()
    local root = project_root()
    choose_provider(function(provider) show(provider, root) end)
  end, { desc = "Select an AI assistant" })

  api.nvim_create_user_command("AIStatus", M.status, { desc = "Check AI CLI paths" })
  api.nvim_create_user_command("AILayout", function(opts)
    if opts.args == "" then
      cycle_layout()
    elseif layouts[opts.args] then
      change_layout(opts.args)
    else
      notify("Use :AILayout right, bottom, or float")
    end
  end, { nargs = "?", complete = function()
    return { "right", "bottom", "float" }
  end, desc = "Set or cycle AI layout" })
  vim.keymap.set("n", "<leader>ap", cycle_layout, { desc = "Cycle AI layout" })
  vim.keymap.set("n", "<leader>aj", focus_ai_or_editor, { desc = "Jump between code and AI" })
  vim.keymap.set("n", "<C-h>", function()
    if not is_editor(api.nvim_get_current_win()) then
      focus_editor()
    end
  end, { desc = "Focus code window" })
  vim.keymap.set("n", "<C-l>", focus_ai, { desc = "Focus AI window" })
  vim.keymap.set("x", "<leader>ax", send_selection, { desc = "Draft file and line reference in AI" })
  vim.keymap.set("n", "<leader>ar", "<cmd>AILayout right<cr>", { desc = "AI on the right" })
  vim.keymap.set("n", "<leader>ab", "<cmd>AILayout bottom<cr>", { desc = "AI at the bottom" })
  vim.keymap.set("n", "<leader>af", "<cmd>AILayout float<cr>", { desc = "AI floating window" })
  vim.keymap.set("n", "<leader>aa", "<cmd>AI<cr>", { desc = "Select AI assistant" })
  vim.keymap.set("n", "<leader>as", M.status, { desc = "AI CLI status" })
  api.nvim_create_autocmd("VimResized", {
    group = api.nvim_create_augroup("AiNvimTerminal", { clear = true }),
    callback = function()
      for _, project in pairs(sessions) do
        for _, session in pairs(project) do
          if session.win and api.nvim_win_is_valid(session.win)
            and api.nvim_win_get_buf(session.win) == session.buf
            and api.nvim_win_get_config(session.win).relative ~= "" then
            api.nvim_win_set_config(session.win, layout(session.provider))
          end
        end
      end
    end,
  })
end

return M
