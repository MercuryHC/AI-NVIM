if vim.fn.has("nvim-0.11") == 0 then
  vim.notify("AI-NVIM requires Neovim 0.11+", vim.log.levels.ERROR)
  return
end

vim.g.mapleader = " "
vim.g.maplocalleader = " "

require("ainvim.editor").setup()
require("ainvim.ai").setup()
require("ainvim.ui").setup()
require("ainvim.plugins").setup()
require("ainvim.editor").setup_lsp()
require("ainvim.picker").setup()
require("ainvim.git_tools").setup()
require("ainvim.dashboard").setup()
require("ainvim.keys").setup()
