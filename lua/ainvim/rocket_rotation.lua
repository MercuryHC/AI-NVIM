local M = { width = 35, height = 18, offset_x = 8, offset_y = 3 }
local strokes = {
  ["/"] = { { 0, 3, 2, 0 } },
  ["\\"] = { { 0, 0, 2, 3 } },
  ["|"] = { { 1, 0, 1, 4 } },
  ["_"] = { { 0, 3, 2, 3 } },
  ["("] = { { 1, 0, 0, 2 }, { 0, 2, 1, 3 } },
  [")"] = { { 0, 0, 1, 2 }, { 1, 2, 0, 3 } },
  ["."] = { { 1, 3, 1, 3 } },
  [":"] = { { 1, 1, 1, 1 }, { 1, 3, 1, 3 } },
  ["*"] = { { 0, 2, 2, 2 }, { 1, 0, 1, 3 } },
}
local dot = { { 1, 2, 4, 64 }, { 8, 16, 32, 128 } }

function M.render(parts, angle)
  local radians = math.rad(angle)
  local cos, sin = math.cos(radians), math.sin(radians)
  local center_x, center_y = 19, 17
  local pixels = {}
  for row, part in ipairs(parts) do
    for col = 1, #part[1] do
      local segments = strokes[part[1]:sub(col, col)] or {}
      for _, segment in ipairs(segments) do
        local dx, dy = segment[3] - segment[1], segment[4] - segment[2]
        local samples = math.max(1, math.ceil(math.sqrt(dx * dx + dy * dy) * 2))
        for step = 0, samples do
          local x = (col - 1) * 2 + segment[1] + dx * step / samples - center_x
          local y = (row - 1) * 4 + segment[2] + dy * step / samples - center_y
          local px = math.floor(x * cos - y * sin + center_x + M.offset_x * 2 + 0.5)
          local py = math.floor(x * sin + y * cos + center_y + M.offset_y * 4 + 0.5)
          if px >= 0 and py >= 0 and px < M.width * 2 and py < M.height * 4 then
            local yy, xx = math.floor(py / 4) + 1, math.floor(px / 2) + 1
            pixels[yy] = pixels[yy] or {}
            local cell = pixels[yy][xx] or { bits = 0, group = part[2] }
            if part[2] == "AiLaunchGlass" then cell.group = part[2] end
            cell.bits = bit.bor(cell.bits, dot[px % 2 + 1][py % 4 + 1])
            pixels[yy][xx] = cell
          end
        end
      end
    end
  end
  local rows = {}
  for y, row in pairs(pixels) do
    rows[y] = {}
    for x, cell in pairs(row) do
      rows[y][x] = { vim.fn.nr2char(0x2800 + cell.bits), cell.group }
    end
  end
  return rows
end

return M
