local M = {}
local api = vim.api
local preferences = require("ainvim.preferences")
local namespace = api.nvim_create_namespace("AiNvimNetrwIcons")
local attached = {}
local types = {
  cpp = { "◆", "󰙲", "Type" }, cc = { "◆", "󰙲", "Type" },
  hpp = { "◆", "󰙲", "Type" }, c = { "◆", "", "Type" }, h = { "◆", "", "Type" },
  py = { "◇", "", "Function" }, lua = { "◇", "", "Function" },
  md = { "¶", "󰍔", "Special" }, json = { "≡", "", "Special" },
}
local file = { "·", "󰈔", "AiPopupMuted" }
local folder = { "▣", "󰉋", "Directory" }

function M.glyphs()
  local nerd = preferences.get("nerd_icons")
  return {
    file = file[nerd and 2 or 1],
    folder = folder[nerd and 2 or 1],
    opened = nerd and "󰝰" or "▤",
  }
end

local function render(buf)
  if not api.nvim_buf_is_loaded(buf) or vim.bo[buf].filetype ~= "netrw" or vim.g.netrw_liststyle ~= 3 then
    return
  end
  api.nvim_buf_clear_namespace(buf, namespace, 0, -1)
  local variant = preferences.get("nerd_icons") and 2 or 1
  for row, line in ipairs(api.nvim_buf_get_lines(buf, 0, -1, false)) do
    local prefix, name = line:match("^([ |]*)([^ ].*)$")
    if name and name:sub(1, 2) ~= '" ' then
      local extension = name:match("%.([%w]+)%*?$")
      local glyph = name:sub(-1) == "/" and folder or (types[extension] or file)
      api.nvim_buf_set_extmark(buf, namespace, row - 1, #prefix, {
        virt_text = { { glyph[variant] .. " ", glyph[3] } },
        virt_text_pos = "inline",
      })
    end
  end
end

function M.setup()
  api.nvim_create_autocmd({ "BufWinEnter", "FileType" }, {
    group = api.nvim_create_augroup("AiNvimTreeIcons", { clear = true }),
    callback = function(event)
      local buf = event.buf
      if vim.bo[buf].filetype ~= "netrw" then
        return
      end
      if not attached[buf] then
        local pending = false
        attached[buf] = api.nvim_buf_attach(buf, false, {
          on_lines = function()
            if not pending then
              pending = true
              vim.schedule(function()
                pending = false
                render(buf)
              end)
            end
          end,
          on_detach = function() attached[buf] = nil end,
        })
      end
      vim.schedule(function() render(buf) end)
    end,
  })
end

return M
