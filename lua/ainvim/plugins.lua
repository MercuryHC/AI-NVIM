local M = {}
local preferences = require("ainvim.preferences")
local tree_icons = require("ainvim.tree_icons")
local loaded = {}
local active = {}
local errors = {}
local installing = false
local specs = {
  {
    package = "snacks.nvim",
    repo = "folke/snacks.nvim",
    setup = function()
      local glyphs = tree_icons.glyphs()
      require("snacks").setup({
        picker = {
          enabled = true,
          icons = { files = { enabled = false } },
          layout = { preset = "default" },
          sources = {
            explorer = {
              follow_file = true,
              diagnostics = true,
              git_status = true,
              git_untracked = true,
              hidden = true,
              exclude = { ".git", "node_modules" },
              icons = { files = {
                enabled = true, file = glyphs.file .. " ", dir = glyphs.folder .. " ", dir_open = glyphs.opened .. " ",
              } },
              layout = { preset = "sidebar", preview = false },
            },
          },
        },
        explorer = { enabled = true, replace_netrw = false },
      })
    end,
  },
  {
    package = "blink.cmp",
    repo = "saghen/blink.cmp",
    ref = "v1.10.2",
    setup = function()
      local blink = require("blink.cmp")
      blink.setup({
        keymap = { preset = "default" },
        completion = {
          documentation = { auto_show = true, window = { border = "rounded" } },
          menu = { border = "rounded", draw = { columns = { { "label", "label_description", gap = 1 } } } },
        },
        fuzzy = { implementation = "lua" },
      })
      require("ainvim.editor").use_blink(blink.get_lsp_capabilities())
    end,
  },
  {
    package = "conform.nvim",
    repo = "stevearc/conform.nvim",
    setup = function()
      require("conform").setup({
        default_format_opts = { lsp_format = "fallback" },
        formatters_by_ft = {
          lua = { "stylua" },
          python = { "ruff_format", "black", stop_after_first = true },
          c = { "clang-format" },
          cpp = { "clang-format" },
          go = { "gofmt" },
          rust = { "rustfmt" },
          javascript = { "prettierd", "prettier", stop_after_first = true },
          javascriptreact = { "prettierd", "prettier", stop_after_first = true },
          typescript = { "prettierd", "prettier", stop_after_first = true },
          typescriptreact = { "prettierd", "prettier", stop_after_first = true },
          json = { "prettierd", "prettier", stop_after_first = true },
          markdown = { "prettierd", "prettier", stop_after_first = true },
        },
      })
    end,
  },
  {
    package = "nvim-web-devicons",
    repo = "nvim-tree/nvim-web-devicons",
    setup = function() require("nvim-web-devicons").setup({}) end,
  },
  {
    package = "nvim-tree.lua",
    repo = "nvim-tree/nvim-tree.lua",
    setup = function()
      local glyphs = tree_icons.glyphs()
      require("nvim-tree").setup({
        disable_netrw = false,
        hijack_netrw = false,
        view = { side = "left", width = 32 },
        update_focused_file = { enable = true },
        diagnostics = { enable = true, show_on_dirs = true },
        renderer = {
          icons = {
            show = { file = true, folder = true, folder_arrow = true, git = true },
            web_devicons = { file = { enable = preferences.get("nerd_icons") } },
            glyphs = { default = glyphs.file,
              folder = { default = glyphs.folder, open = glyphs.opened, empty = glyphs.folder, empty_open = glyphs.opened },
              git = { unstaged = "M", staged = "S", unmerged = "U", renamed = "R",
              untracked = "?", deleted = "D", ignored = "·" } },
          },
        },
      })
    end,
  },
  {
    package = "which-key.nvim",
    repo = "folke/which-key.nvim",
    setup = function()
      local function icon(name)
        return function()
          return { icon = preferences.icon(name), hl = preferences.icon_highlight(name) }
        end
      end
      require("which-key").setup({
        preset = "helix",
        win = { width = { max = 54 }, no_overlap = false, wo = { winblend = 0 } },
        icons = {
          breadcrumb = "›",
          separator = "→",
          mappings = true,
          rules = false,
          keys = { Space = "Space ", C = "Ctrl-", M = "Alt-", S = "Shift-", CR = "Enter ", Esc = "Esc ", Tab = "Tab " },
        },
        spec = vim.list_extend({
          { "<leader>a", group = "AI", mode = { "n", "x" }, icon = icon("ai") },
          { "<leader>f", group = "Files", icon = icon("files") },
          { "<leader>g", group = "Git", icon = icon("git") },
          { "<leader>h", group = "Git hunks", icon = icon("git") },
          { "<leader>l", group = "Language tools", icon = icon("language") },
          { "<leader>m", group = "Markdown", icon = icon("markdown") },
          { "<leader>u", group = "UI", icon = icon("settings") },
          { "<leader>s", icon = icon("settings") },
          { "<leader>t", icon = icon("theme") },
          { "<leader>?", icon = icon("keys") },
          { "<leader>e", icon = icon("files") },
          { "<leader>E", icon = icon("files") },
          { "<leader>w", icon = icon("save") },
        }, require("ainvim.ui").toggle_specs()),
      })
    end,
  },
  {
    package = "gitgraph.nvim",
    repo = "isakbm/gitgraph.nvim",
    setup = function()
      require("gitgraph").setup({ format = { fields = { "hash", "branch_name", "author", "message" } } })
    end,
  },
  {
    package = "gitsigns.nvim",
    repo = "lewis6991/gitsigns.nvim",
    setup = function()
      require("gitsigns").setup({
        current_line_blame = preferences.get("git_blame"),
        current_line_blame_opts = { delay = 350, virt_text_pos = "eol" },
        current_line_blame_formatter = "  <abbrev_sha> · <author> · <author_time:%Y-%m-%d> · <summary>",
        current_line_blame_formatter_nc = "  Uncommitted changes",
        on_attach = function(buf)
          local gs = require("gitsigns")
          vim.keymap.set("n", "<leader>gb", require("ainvim.ui").toggle_git_blame, {
            buffer = buf,
            desc = "Toggle current-line Git blame",
          })
          vim.keymap.set("n", "<leader>gB", function()
            gs.blame_line({ full = true })
          end, { buffer = buf, desc = "Show current-line commit details" })
          vim.keymap.set("n", "<leader>hp", gs.preview_hunk, { buffer = buf, desc = "Preview Git hunk" })
        end,
      })
    end,
  },
  {
    package = "render-markdown.nvim",
    repo = "MeanderingProgrammer/render-markdown.nvim",
    filetype = "markdown",
    setup = function()
      require("render-markdown").setup({
        sign = { enabled = false },
        heading = { icons = { "● ", "◉ ", "○ ", "· " } },
        code = { language_icon = false },
      })
    end,
  },
}

local function notify(message, level)
  vim.notify(message, level or vim.log.levels.INFO, { title = "AI-NVIM plugins" })
end

local function changed()
  vim.api.nvim_exec_autocmds("User", { pattern = "AiNvimPluginsChanged" })
end

local function native_path(name)
  return vim.fs.joinpath(vim.fn.stdpath("data"), "site", "pack", "core", "opt", name)
end

local function native_spec(spec)
  return { name = spec.package, src = "https://github.com/" .. spec.repo .. ".git", version = spec.ref }
end

local function available(name)
  return vim.fn.globpath(vim.o.packpath, "pack/*/opt/" .. name, false, true)[1] ~= nil
end

local function load(spec)
  if loaded[spec.package] then
    return true
  end
  if not available(spec.package) then
    return false
  end
  local ok, err = pcall(function()
    if vim.pack and vim.fn.isdirectory(native_path(spec.package)) == 1 then
      local plugin = vim.pack.get({ spec.package }, { info = false })[1]
      if not plugin or not plugin.active then
        local desired = native_spec(spec)
        if plugin and plugin.spec.src ~= desired.src then
          error("vim.pack has a different source for " .. spec.package)
        end
        vim.pack.add({ desired }, { confirm = false, load = false })
      end
    end
    vim.cmd.packadd(spec.package)
    if spec.package == "which-key.nvim" then
      require("ainvim.keys").disable()
    end
    spec.setup()
  end)
  if ok then
    loaded[spec.package] = true
    errors[spec.package] = nil
  else
    errors[spec.package] = tostring(err)
    notify(spec.package .. ": " .. tostring(err), vim.log.levels.WARN)
    if spec.package == "which-key.nvim" then
      require("ainvim.keys").setup()
    end
  end
  return ok
end

function M.install(requested)
  if installing then
    notify("Plugin installation is already running")
    return
  end
  if vim.fn.executable("git") ~= 1 then
    notify("Git is required to install plugins", vim.log.levels.WARN)
    return
  end
  local selected = specs
  if requested then
    selected = vim.tbl_filter(function(spec) return spec.package == requested end, specs)
    if #selected == 0 then
      notify("Unknown plugin: " .. requested, vim.log.levels.WARN)
      return
    end
  end
  local missing = {}
  local failed = {}
  for _, spec in ipairs(selected) do
    if not load(spec) then
      if vim.fn.isdirectory(native_path(spec.package)) == 1 then
        failed[#failed + 1] = spec.package
      else
        missing[#missing + 1] = spec
      end
    end
  end
  if #missing == 0 then
    if #failed > 0 then
      notify("Could not load " .. table.concat(failed, ", ") .. ". See plugin details.", vim.log.levels.ERROR)
    else
      notify(requested and requested .. " is ready" or "All plugins are ready")
    end
    changed()
    return
  end
  if not vim.pack then
    notify("Installing plugins requires Neovim 0.12+ (vim.pack)", vim.log.levels.WARN)
    return
  end
  installing = true
  for _, spec in ipairs(missing) do
    active[spec.package], errors[spec.package] = true, nil
  end
  changed()
  vim.schedule(function()
    local candidates = vim.tbl_map(native_spec, missing)
    local ok, err = pcall(vim.pack.add, candidates, { confirm = false, load = false })
    local failures = failed
    for _, spec in ipairs(missing) do
      local name = spec.package
      active[name] = nil
      if not load(spec) then
        errors[name] = errors[name] or (not ok and tostring(err) or "vim.pack did not install this plugin")
        failures[#failures + 1] = name
      end
    end
    installing = false
    changed()
    if #failures > 0 then
      notify("Could not install " .. table.concat(failures, ", ") .. ". See plugin details.", vim.log.levels.ERROR)
    else
      notify("Plugins installed and loaded")
    end
  end)
end

function M.update(name, options)
  if installing or not vim.pack then
    notify(installing and "Plugin installation is running" or "This action requires Neovim 0.12+ (vim.pack)",
      vim.log.levels.WARN)
    return
  end
  local names = {}
  for _, spec in ipairs(specs) do
    if (not name or spec.package == name) and vim.fn.isdirectory(native_path(spec.package)) == 1 then
      names[#names + 1] = spec.package
    end
  end
  if #names == 0 then
    notify("No matching plugins are managed by vim.pack", vim.log.levels.WARN)
    return
  end
  local ok, err = pcall(vim.pack.update, names, options)
  if not ok then notify(tostring(err), vim.log.levels.ERROR) end
end

function M.list()
  return vim.tbl_map(function(spec)
    local name = spec.package
    local installed = loaded[name] or (spec.filetype and available(name))
    return {
      name = name,
      repo = spec.repo,
      ref = spec.ref,
      status = active[name] and "Installing" or (errors[name] and "Failed" or (installed and "Installed" or "Missing")),
      error = errors[name],
      backend = installed and (vim.fn.isdirectory(native_path(name)) == 1 and "vim.pack" or "legacy package") or nil,
      deferred = spec.filetype and not loaded[name] and spec.filetype or nil,
    }
  end, specs)
end

function M.revision(name)
  if not vim.pack or vim.fn.isdirectory(native_path(name)) == 0 then return end
  local ok, result = pcall(vim.pack.get, { name }, { info = false })
  return ok and result[1] and result[1].rev or nil
end

function M.refresh()
  for _, spec in ipairs(specs) do
    if not active[spec.package] and not spec.filetype then
      load(spec)
    end
  end
  changed()
end

function M.has(package)
  return loaded[package] == true
end

function M.format()
  if loaded["conform.nvim"] then
    require("conform").format({ async = true, bufnr = vim.api.nvim_get_current_buf() })
  else
    vim.lsp.buf.format({ async = true })
  end
end

function M.tree()
  if loaded["snacks.nvim"] then
    local snacks = require("snacks")
    local explorer = snacks.picker.get({ source = "explorer", tab = true })[1]
    if explorer then
      explorer:close()
    else
      local glyphs = tree_icons.glyphs()
      snacks.explorer.open({
        icons = { files = {
          enabled = true, file = glyphs.file .. " ", dir = glyphs.folder .. " ", dir_open = glyphs.opened .. " ",
        } },
      })
    end
  elseif loaded["nvim-tree.lua"] then
    vim.cmd.NvimTreeToggle()
  else
    vim.cmd.Lexplore()
  end
end

local function reveal_file()
  if loaded["snacks.nvim"] then
    require("snacks").explorer.reveal()
  elseif loaded["nvim-tree.lua"] then
    vim.cmd.NvimTreeFindFile()
  else
    local name = vim.api.nvim_buf_get_name(0)
    local dir = vim.bo.buftype == "" and name ~= "" and vim.fs.dirname(name) or vim.fn.getcwd()
    vim.cmd("Lexplore " .. vim.fn.fnameescape(dir))
  end
end

local function markdown()
  if vim.bo.filetype ~= "markdown" then
    notify("Open a Markdown file first")
  elseif loaded["render-markdown.nvim"] then
    vim.cmd.RenderMarkdown("buf_toggle")
  else
    vim.b.ainvim_markdown_source = not vim.b.ainvim_markdown_source
    vim.wo[0][0].conceallevel = vim.b.ainvim_markdown_source and 0 or 2
  end
end

function M.setup()
  vim.g.netrw_liststyle = vim.g.netrw_liststyle or 3
  vim.g.netrw_winsize = vim.g.netrw_winsize or 28
  tree_icons.setup()
  for _, spec in ipairs(specs) do
    if spec.filetype then
      vim.api.nvim_create_autocmd("FileType", {
        pattern = spec.filetype,
        callback = function()
          if load(spec) then
            changed()
          end
        end,
      })
    else
      load(spec)
    end
  end
  vim.api.nvim_create_user_command("AIPlugins", function(opts)
    if opts.args ~= "" then
      M.install(opts.args)
    elseif opts.bang then
      M.install()
    else
      require("ainvim.plugin_ui").open()
    end
  end, {
    nargs = "?",
    bang = true,
    complete = function(prefix)
      local names = {}
      for _, spec in ipairs(specs) do
        if vim.startswith(spec.package, prefix) then
          names[#names + 1] = spec.package
        end
      end
      return names
    end,
    desc = "Manage AI-NVIM plugins",
  })
  vim.api.nvim_create_user_command("AIPlugin", function()
    require("ainvim.plugin_ui").open()
  end, { desc = "Open the AI-NVIM plugin manager" })
  vim.api.nvim_create_user_command("AIPluginsSync", function()
    M.update(nil, { offline = true, target = "lockfile" })
  end, { desc = "Restore installed plugins to their lockfile revisions" })
  if vim.pack then
    vim.api.nvim_create_autocmd("PackChanged", {
      callback = function() vim.schedule(changed) end,
    })
  end
  vim.api.nvim_create_user_command("AITree", M.tree, { desc = "Toggle file explorer" })
  vim.api.nvim_create_user_command("AITreeFind", reveal_file, { desc = "Reveal current file in the tree" })
  vim.api.nvim_create_user_command("AIMarkdown", markdown, { desc = "Toggle Markdown rendering" })
  vim.api.nvim_create_autocmd({ "BufWinEnter", "VimEnter" }, {
    callback = function(event)
      if vim.bo[event.buf].filetype ~= "markdown" then
        return
      end
      local options = vim.wo[0][0]
      options.wrap = true
      options.linebreak = true
      if not loaded["render-markdown.nvim"] then
        options.conceallevel = vim.b[event.buf].ainvim_markdown_source and 0 or 2
      end
    end,
  })
  vim.keymap.set("n", "<leader>mm", "<cmd>AIMarkdown<cr>", { desc = "Toggle Markdown rendering" })
  vim.keymap.set("n", "<leader>E", "<cmd>AITreeFind<cr>", { desc = "Reveal current file in the tree" })
end

return M
