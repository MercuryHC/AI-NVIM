local M = {}
local api = vim.api

local function notify(message)
  vim.notify(message, vim.log.levels.WARN, { title = "AI-NVIM Git" })
end

local function root()
  if vim.fn.executable("git") ~= 1 then
    notify("Git is not available on PATH")
    return
  end
  local path = api.nvim_buf_get_name(0)
  local cwd = vim.bo.buftype == "" and path ~= "" and vim.fs.dirname(path) or vim.fn.getcwd()
  local result = vim.system({ "git", "-C", cwd, "rev-parse", "--show-toplevel" }, { text = true }):wait(1500)
  if result.code ~= 0 then
    notify("No Git repository found for this window")
    return
  end
  return (result.stdout:gsub("[\r\n]+$", ""))
end

function M.lazygit()
  if vim.fn.executable("lazygit") ~= 1 then
    notify("LazyGit is not available on PATH")
    return
  end
  local cwd = root()
  if not cwd then return end

  local width = math.max(1, math.min(vim.o.columns - 2, math.floor(vim.o.columns * 0.92)))
  local available = vim.o.lines - vim.o.cmdheight - 1
  local height = math.max(1, math.min(available - 2, math.floor(available * 0.90)))
  local buf = api.nvim_create_buf(false, false)
  vim.bo[buf].bufhidden = "wipe"
  local win = api.nvim_open_win(buf, true, {
    relative = "editor", width = width, height = height, style = "minimal", border = "rounded",
    row = math.max(0, math.floor((available - height - 2) / 2)),
    col = math.max(0, math.floor((vim.o.columns - width - 2) / 2)),
    title = " LazyGit ",
  })

  local function close()
    if api.nvim_win_is_valid(win) then api.nvim_win_close(win, true) end
  end
  local ok, job = pcall(vim.fn.jobstart, { "lazygit" }, {
    cwd = cwd, term = true,
    on_exit = vim.schedule_wrap(function(_, code)
      if code == 0 then
        close()
      elseif api.nvim_win_is_valid(win) then
        notify("LazyGit exited with code " .. code)
      end
    end),
  })
  if not ok or job <= 0 then
    close()
    notify("Could not start LazyGit: " .. tostring(job))
    return
  end
  vim.keymap.set("t", "<C-]>", close, { buffer = buf, desc = "Close LazyGit" })
  vim.keymap.set("n", "q", close, { buffer = buf, desc = "Close LazyGit" })
  vim.cmd.startinsert()
end

local function report(cwd, title, args)
  local cmd = { "git", "-C", cwd }
  vim.list_extend(cmd, args)
  vim.system(cmd, { text = true }, vim.schedule_wrap(function(result)
    if result.code ~= 0 then
      notify(vim.trim(result.stderr or "") ~= "" and vim.trim(result.stderr) or "Git could not read this repository")
      return
    end
    local body = (result.stdout or ""):gsub("\n$", "")
    local lines = { title, vim.fn.fnamemodify(cwd, ":~"), "" }
    vim.list_extend(lines, body == "" and { "No entries" } or vim.split(body, "\n", { plain = true }))
    local buf = api.nvim_create_buf(false, true)
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].modifiable = false
    vim.cmd.tabnew()
    api.nvim_win_set_buf(0, buf)
    vim.wo[0][0].number = false
    vim.wo[0][0].relativenumber = false
    vim.wo[0][0].wrap = false
    vim.keymap.set("n", "q", "<cmd>tabclose<cr>", { buffer = buf, desc = "Close Git report" })
  end))
end

function M.graph()
  local cwd = root()
  if not cwd then return end
  if require("ainvim.plugins").has("gitgraph.nvim") then
    vim.cmd.tabnew()
    vim.cmd.lcd({ args = { cwd } })
    local ok = pcall(require("gitgraph").draw, {}, { all = true, max_count = 300 })
    if ok then
      vim.keymap.set("n", "q", "<cmd>tabclose<cr>", { buffer = true, desc = "Close Git graph" })
      return
    end
    vim.cmd.tabclose()
  end
  report(cwd, "Git graph", { "log", "--graph", "--oneline", "--decorate", "--all", "--color=never", "-n", "300" })
end

function M.status()
  local cwd = root()
  if cwd then report(cwd, "Git status", { "status", "--short", "--branch" }) end
end

function M.setup()
  local actions = {
    { "AILazyGit", "gg", M.lazygit, "Open LazyGit" },
    { "AIGitGraph", "gl", M.graph, "Show Git commit graph" },
    { "AIGitStatus", "gs", M.status, "Show Git status" },
  }
  for _, item in ipairs(actions) do
    api.nvim_create_user_command(item[1], item[3], { desc = item[4] })
    vim.keymap.set("n", "<leader>" .. item[2], item[3], { desc = item[4] })
  end
end

return M
