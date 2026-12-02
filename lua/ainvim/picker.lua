local M = {}

local function root()
  local cwd = vim.fn.getcwd()
  local git_root = vim.fs.root(0, ".git") or vim.fs.root(cwd, ".git")
  if git_root then
    local marker = vim.fs.joinpath(git_root, ".git")
    if vim.fn.filereadable(marker) == 1 or vim.fn.filereadable(vim.fs.joinpath(marker, "HEAD")) == 1 then
      return git_root
    end
  end
  return cwd
end

local function prefill(command)
  vim.api.nvim_feedkeys(command, "n", false)
end

local function choose(items, prompt, pick)
  if #items == 0 then
    vim.notify("No matches", vim.log.levels.INFO, { title = "AI-NVIM" })
    return
  end
  vim.ui.select(items, { prompt = prompt, format_item = vim.fn.strtrans }, function(item)
    if item then
      pick(item)
    end
  end)
end

local function edit(path)
  vim.cmd.edit({ args = { path } })
end

local function indexed_files(cwd, query)
  local command
  if vim.fn.executable("rg") == 1 then
    command = { "rg", "--files", "--null", "--hidden", "--glob", "!.git" }
  elseif vim.fs.root(cwd, ".git") and vim.fn.executable("git") == 1 then
    command = { "git", "ls-files", "--cached", "--others", "--exclude-standard", "-z" }
  else
    prefill(":find " .. vim.fn.fnameescape(query))
    return
  end

  vim.system(command, { cwd = cwd, timeout = 10000 }, vim.schedule_wrap(function(result)
    if result.code ~= 0 and not (command[1] == "rg" and result.code == 1) then
      prefill(":find " .. vim.fn.fnameescape(query))
      return
    end
    local paths = vim.split(result.stdout or "", "\0", { plain = true, trimempty = true })
    if query ~= "" then
      paths = vim.fn.matchfuzzy(paths, query)
    end
    choose(vim.list_slice(paths, 1, 40), "Files", function(path)
      edit(vim.fs.joinpath(cwd, path))
    end)
  end))
end

function M.files()
  local cwd = root()
  if require("ainvim.plugins").has("snacks.nvim") then
    require("snacks").picker.files({ cwd = cwd })
  else
    vim.ui.input({ prompt = "Find file (fuzzy): " }, function(query)
      if query ~= nil then
        indexed_files(cwd, query)
      end
    end)
  end
end

function M.grep()
  if require("ainvim.plugins").has("snacks.nvim") and vim.fn.executable("rg") == 1 then
    require("snacks").picker.grep({ cwd = root() })
  else
    prefill(":grep ")
  end
end

function M.recent()
  local cwd = root()
  if require("ainvim.plugins").has("snacks.nvim") then
    require("snacks").picker.recent({ cwd = cwd, filter = { cwd = true } })
    return
  end
  local items = {}
  for _, path in ipairs(vim.v.oldfiles) do
    local relative = vim.fs.relpath(cwd, path)
    if relative and vim.fn.filereadable(path) == 1 then
      items[#items + 1] = relative
    end
  end
  choose(items, "Recent files", function(path)
    edit(vim.fs.joinpath(cwd, path))
  end)
end

function M.setup()
  local entries = {
    { "AIFiles", "<leader>ff", M.files, "Find file" },
    { "AIGrep", "<leader>fg", M.grep, "Search project text" },
    { "AIRecent", "<leader>fr", M.recent, "Recent project files" },
  }
  for _, entry in ipairs(entries) do
    vim.api.nvim_create_user_command(entry[1], entry[3], { desc = entry[4] })
    vim.keymap.set("n", entry[2], entry[3], { desc = entry[4] })
  end
end

return M
