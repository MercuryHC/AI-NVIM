local M = {}
local api = vim.api
local modes = {
  n = { "NORMAL", "AiMode" }, i = { "INSERT", "AiStatusInsert" },
  v = { "VISUAL", "AiStatusVisual" }, V = { "V-LINE", "AiStatusVisual" },
  ["\22"] = { "V-BLOCK", "AiStatusVisual" }, c = { "COMMAND", "AiStatusCommand" },
  R = { "REPLACE", "AiStatusCommand" }, t = { "TERMINAL", "AiStatusInsert" },
}

local function text(value)
  return (vim.fn.strtrans(value):gsub("%%", "%%%%"))
end

local function segment(group, value)
  return "%#" .. group .. "# " .. value .. " %#StatusLine#"
end

local function branch(buf)
  local name = vim.b[buf].gitsigns_head or vim.b[buf].ainvim_git_head
  return name and name ~= "" and segment("AiStatusContext", "git " .. text(name)) or ""
end

local function refresh_branch(buf)
  if vim.bo[buf].buftype ~= "" then
    return
  end
  local root = vim.fs.root(buf, ".git")
  local head
  if root then
    local git = vim.fs.joinpath(root, ".git")
    if vim.fn.filereadable(git) == 1 then
      local path = vim.fn.readfile(git, "", 1)[1]
      path = path and path:match("^gitdir: (.+)$")
      if path then
        git = path:sub(1, 1) == "/" and path or vim.fs.joinpath(root, path)
      end
    end
    local path = vim.fs.joinpath(git, "HEAD")
    if vim.fn.filereadable(path) == 1 then
      head = vim.fn.readfile(path, "", 1)[1]
    end
  end
  vim.b[buf].ainvim_git_head = head and (head:match("^ref: refs/heads/(.+)$") or head:sub(1, 7)) or nil
end

function M.render()
  local win = tonumber(vim.g.statusline_winid) or api.nvim_get_current_win()
  local buf = api.nvim_win_get_buf(win)
  local columns = vim.o.columns
  if vim.bo[buf].filetype == "ainvim-dashboard" then
    local cwd = vim.fn.fnamemodify(vim.fn.getcwd(-1, api.nvim_tabpage_get_number(api.nvim_win_get_tabpage(win))), ":~")
    local hints = columns >= 68 and segment("AiStatusContext", "Space s Settings  ·  Space ? Shortcuts") or ""
    return segment("AiMode", "HOME") .. " %<" .. text(cwd) .. "%=" .. hints .. segment("AiStatusPosition", "AI-NVIM")
  end

  local mode = api.nvim_get_mode().mode:sub(1, 1)
  local label = modes[mode] or { mode:upper(), "AiMode" }
  local left = segment(label[2], label[1]) .. branch(buf) .. " %<%f %m%r"
  local right = {}
  if columns >= 64 then
    local counts = vim.diagnostic.count(buf)
    for _, item in ipairs({ { "ERROR", "E", "DiagnosticError" }, { "WARN", "W", "DiagnosticWarn" } }) do
      local count = counts[vim.diagnostic.severity[item[1]]]
      if count and count > 0 then
        right[#right + 1] = segment(item[3], item[2] .. " " .. count)
      end
    end
    local filetype = vim.bo[buf].filetype
    if filetype ~= "" then right[#right + 1] = segment("AiStatusContext", text(filetype)) end
  end
  right[#right + 1] = segment("AiStatusPosition", "%l:%c")
  if columns >= 42 then right[#right + 1] = segment("AiStatusContext", "%p%%") end
  return left .. "%=" .. table.concat(right)
end

function M.setup()
  vim.o.statusline = "%!v:lua.require'ainvim.statusline'.render()"
  api.nvim_create_autocmd({ "BufEnter", "FocusGained" }, {
    group = api.nvim_create_augroup("AiNvimStatusline", { clear = true }),
    callback = function(event) refresh_branch(event.buf) end,
  })
end

return M
