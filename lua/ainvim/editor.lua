local M = {}
local blink_capabilities
local preferences = require("ainvim.preferences")

local function clangd_command()
  local configured = vim.env.AINVIM_CLANGD
  if configured and configured ~= "" then
    return configured
  end
  if vim.fn.executable("clangd") == 1 then
    return "clangd"
  end
  local data = vim.env.XDG_DATA_HOME or vim.fs.joinpath(vim.uv.os_homedir(), ".local", "share")
  local directory = vim.fs.joinpath(data, "zed", "languages", "clangd")
  local path, version
  for _, candidate in ipairs(vim.fn.globpath(directory, "clangd_*/bin/clangd", false, true)) do
    local suffix = candidate:match("/clangd_([^/]+)/bin/clangd$")
    local parsed = suffix and vim.version.parse(suffix)
    if parsed and vim.fn.executable(candidate) == 1 and (not version or vim.version.gt(parsed, version)) then
      path, version = candidate, parsed
    end
  end
  return path or "clangd"
end

function M.use_blink(capabilities)
  blink_capabilities = capabilities
  vim.lsp.config("*", { capabilities = capabilities })
  for _, client in ipairs(vim.lsp.get_clients()) do
    for buf in pairs(client.attached_buffers) do
      vim.lsp.completion.enable(false, client.id, buf)
      for _, mapping in ipairs(vim.api.nvim_buf_get_keymap(buf, "i")) do
        if mapping.lhs == "<C-Space>" and mapping.desc == "LSP completion" then
          vim.keymap.del("i", "<C-Space>", { buffer = buf })
        end
      end
    end
  end
end

function M.setup_lsp()
  local servers = {
    lua_ls = {
      cmd = { "lua-language-server" },
      filetypes = { "lua" },
      root_markers = { ".luarc.json", ".luarc.jsonc", ".git" },
    },
    pyright = {
      cmd = { "pyright-langserver", "--stdio" },
      filetypes = { "python" },
      root_markers = { "pyrightconfig.json", "pyproject.toml", ".git" },
    },
    clangd = {
      cmd = { clangd_command() },
      filetypes = { "c", "cpp", "objc", "objcpp", "cuda" },
      root_markers = { ".clangd", "compile_commands.json", "compile_flags.txt", ".git" },
    },
    ts_ls = {
      cmd = { "typescript-language-server", "--stdio" },
      filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact" },
      root_markers = { "tsconfig.json", "jsconfig.json", "package.json", ".git" },
    },
    gopls = {
      cmd = { "gopls" },
      filetypes = { "go", "gomod", "gowork" },
      root_markers = { "go.work", "go.mod", ".git" },
    },
    rust_analyzer = {
      cmd = { "rust-analyzer" },
      filetypes = { "rust" },
      root_markers = { "Cargo.toml", "rust-project.json", ".git" },
    },
    marksman = {
      cmd = { "marksman", "server" },
      filetypes = { "markdown" },
      root_markers = { ".marksman.toml", ".git" },
    },
  }

  for name, config in pairs(servers) do
    vim.lsp.config(name, config)
    if vim.fn.executable(config.cmd[1]) == 1 then
      vim.lsp.enable(name)
    end
  end

  vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("AiNvimLsp", { clear = true }),
    callback = function(event)
      local client = vim.lsp.get_client_by_id(event.data.client_id)
      local function map(lhs, rhs, desc)
        vim.keymap.set("n", lhs, rhs, { buffer = event.buf, desc = desc })
      end
      map("gd", vim.lsp.buf.definition, "Go to definition")
      map("gD", vim.lsp.buf.declaration, "Go to declaration")
      map("grr", vim.lsp.buf.references, "Find references")
      map("gri", vim.lsp.buf.implementation, "Go to implementation")
      map("grt", vim.lsp.buf.type_definition, "Go to type definition")
      if not blink_capabilities and client and client:supports_method("textDocument/completion") then
        vim.lsp.completion.enable(true, client.id, event.buf, { autotrigger = true })
        vim.keymap.set("i", "<C-Space>", "<C-x><C-o>", {
          buffer = event.buf, desc = "LSP completion",
        })
      end
    end,
  })
end

function M.setup()
  local opt = vim.opt
  opt.termguicolors = true
  opt.number = true
  opt.relativenumber = preferences.get("relative_numbers")
  opt.cursorline = preferences.get("cursor_line")
  opt.signcolumn = "yes"
  opt.splitright = true
  opt.splitbelow = true
  opt.ignorecase = true
  opt.smartcase = true
  opt.undofile = true
  opt.scrolloff = 5
  opt.expandtab = true
  opt.shiftwidth = 2
  opt.tabstop = 2
  opt.completeopt = { "menu", "menuone", "noselect" }
  opt.laststatus = 3
  opt.showmode = false
  opt.winborder = "rounded"
  opt.path:append("**")
  opt.wildignore:append({ "*/.git/*", "*/node_modules/*", "*/.venv/*" })
  opt.wildmenu = true
  opt.wildoptions = { "pum", "fuzzy" }
  vim.cmd.colorscheme("ai-night")
  require("ainvim.statusline").setup()
  require("ainvim.editor_halo").setup()
  vim.g.python_highlight_all = 1
  vim.cmd.syntax("enable")
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("AiNvimSyntax", { clear = true }),
    callback = function(event)
      if vim.bo[event.buf].buftype == "" then
        pcall(vim.treesitter.start, event.buf)
      end
    end,
  })

  vim.diagnostic.config({
    severity_sort = true,
    virtual_text = preferences.get("inline_diagnostics") and { spacing = 2 } or false,
    float = { source = "if_many", border = "rounded" },
  })
  if vim.fn.executable("rg") == 1 then
    opt.grepprg = "rg --vimgrep --smart-case"
    opt.grepformat = "%f:%l:%c:%m"
  end

  local map = vim.keymap.set
  map("n", "<leader>fq", "<cmd>copen<cr>", { desc = "Quickfix results" })
  map("n", "<leader>e", "<cmd>AITree<cr>", { desc = "Toggle left file tree" })
  map("n", "<leader>w", "<cmd>write<cr>", { desc = "Save file" })
  map("n", "<leader>ld", vim.diagnostic.open_float, { desc = "Line diagnostics" })
  map("n", "<leader>lf", require("ainvim.plugins").format, { desc = "Format buffer" })
end

return M
