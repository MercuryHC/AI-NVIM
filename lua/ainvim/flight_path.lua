local M = {}
local routes = {
  left = {
    { entry = 0.14, bend = -0.36 }, { entry = 0.39, bend = 0.20 }, { entry = 0.65, bend = 0.46 },
  },
  top = {
    { entry = 0.43, bend = -0.34 }, { entry = 0.65, bend = 0.26 }, { entry = 0.86, bend = -0.12 },
  },
  right = {
    { entry = 0.10, bend = -0.40 }, { entry = 0.36, bend = 0.24 }, { entry = 0.68, bend = 0.44 },
  },
}

local edges = { "left", "top", "right" }
local modulus = 2147483647
local session_random

local function default_seed()
  local configured = tonumber(vim.env.AINVIM_FLIGHT_SEED)
  if configured and configured == configured and math.abs(configured) < math.huge then
    return configured
  end
  local bytes = vim.uv.random(4)
  if not bytes then return vim.uv.hrtime() % modulus end
  local a, b, c, d = bytes:byte(1, 4)
  return ((a * 256 + b) * 256 + c) * 256 + d
end

function M.generator(seed)
  local state = math.floor(seed) % (modulus - 1) + 1
  return function(count)
    state = (state * 48271) % modulus
    return (state - 1) % count + 1
  end
end

function M.plan(previous, random)
  if not random then
    session_random = session_random or M.generator(default_seed())
    random = session_random
  end
  local outbound_edges, inbound_edges = {}, {}
  for _, edge in ipairs(edges) do
    if not previous or edge ~= previous.outbound.edge then
      outbound_edges[#outbound_edges + 1] = edge
    end
  end
  local exit_edge = outbound_edges[random(#outbound_edges)]
  for _, edge in ipairs(edges) do
    if edge ~= exit_edge and (not previous or edge ~= previous.inbound.edge) then
      inbound_edges[#inbound_edges + 1] = edge
    end
  end
  local function leg(edge)
    local variants = routes[edge]
    local variant = variants[random(#variants)]
    return { edge = edge, entry = variant.entry, bend = variant.bend }
  end
  return { outbound = leg(exit_edge), inbound = leg(inbound_edges[random(#inbound_edges)]) }
end

function M.destination(route, start, viewport)
  if route.edge == "top" then
    return { row = viewport.offscreen_top, column = math.floor(viewport.columns * route.entry) }
  end
  local column = route.edge == "left" and viewport.offscreen_left or viewport.offscreen_right
  return { row = math.floor(start.row * route.entry), column = column }
end

function M.position(progress, start, destination, curvature, inbound)
  local straight = 0.10
  local bend = math.max(0, (progress - straight) / (1 - straight))
  local run = destination.column - start.column
  local rise = destination.row - start.row
  -- Keep the same vertical curve across the handoff. The horizontal
  -- displacement and its slope are both zero when the turn starts.
  local column = start.column + run * bend ^ 2
  local row = start.row + rise * progress + curvature * progress * (1 - progress)
  local dx = 2 * run * bend / (1 - straight)
  local dy = rise + curvature * (1 - 2 * progress)
  local tangent = math.deg(math.atan2(math.abs(dx), math.max(1, 2 * math.abs(dy))))
  local direction = (run < 0 and -1 or 1) * (inbound and -1 or 1)
  local angle = math.min(55, math.floor(tangent / 5 + 0.5) * 5) * direction
  return row, column, angle
end

return M
