local M = {}
local limit = 30

local function root(path)
  local directory = vim.fs.root(path, ".git")
  if not directory then return end
  local dotgit = vim.fs.joinpath(directory, ".git")
  local worktree = vim.fn.filereadable(dotgit) == 1 and vim.fn.readfile(dotgit, "", 1)[1]
  if vim.fn.filereadable(vim.fs.joinpath(dotgit, "HEAD")) == 1
    or (worktree and worktree:match("^gitdir:%s+%S"))
  then
    return vim.uv.fs_realpath(directory) or vim.fs.normalize(directory)
  end
end

local function state_path()
  return vim.fs.joinpath(vim.fn.stdpath("state"), "recent-projects.json")
end

local function history()
  local ok, result = pcall(function()
    local path = state_path()
    if vim.fn.filereadable(path) == 1 then
      return vim.json.decode(table.concat(vim.fn.readfile(path), "\n"))
    end
  end)
  return ok and type(result) == "table" and result or {}
end

function M.remember(path)
  local project = root(path)
  if not project then return end
  local existing = history()
  if existing[1] == project then return end
  local updated = { project }
  for _, item in ipairs(existing) do
    if type(item) == "string" and item ~= project then
      updated[#updated + 1] = item
      if #updated >= limit then break end
    end
  end
  local path = state_path()
  local temporary = path .. "." .. vim.fn.getpid()
  local ok = pcall(function()
    vim.fn.mkdir(vim.fs.dirname(path), "p")
    if vim.fn.writefile({ vim.json.encode(updated) }, temporary) == 0 then
      assert(vim.uv.fs_rename(temporary, path))
    end
  end)
  if not ok then vim.fn.delete(temporary) end
end

function M.recent(count)
  local seen, result = {}, {}
  local function add(path)
    if type(path) == "string" then
      local project = root(path)
      if project and not seen[project] then
        seen[project] = true
        result[#result + 1] = project
      end
    end
    return #result >= count
  end
  for _, path in ipairs(history()) do
    if type(path) == "string" and vim.fn.isdirectory(path) == 1 and add(path) then return result end
  end
  for _, path in ipairs(vim.v.oldfiles) do
    if add(path) then break end
  end
  return result
end

function M.setup()
  local group = vim.api.nvim_create_augroup("AiNvimRecentProjects", { clear = true })
  vim.api.nvim_create_autocmd("BufEnter", {
    group = group,
    callback = function(event)
      local path = vim.api.nvim_buf_get_name(event.buf)
      if vim.bo[event.buf].buftype == "" and path ~= "" and vim.fn.filereadable(path) == 1 then
        M.remember(path)
      end
    end,
  })
  vim.api.nvim_create_autocmd({ "DirChanged", "VimEnter" }, {
    group = group,
    callback = function()
      if vim.fn.argc() == 0 or vim.v.event.cwd then
        M.remember(vim.v.event.cwd or vim.fn.getcwd())
      end
    end,
  })
end

return M
