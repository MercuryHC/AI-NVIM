local M = {}
local departures = {
  { height = 0.03, bend = -0.35 }, { height = 0.17, bend = 0.38 },
  { height = 0.31, bend = -0.30 }, { height = 0.46, bend = 0.42 },
  { height = 0.61, bend = -0.28 }, { height = 0.76, bend = 0.32 },
}
local arrivals = {
  { column = 0.25, bend = 0.06 }, { column = 0.38, bend = 0.66 },
  { column = 0.51, bend = 0.18 }, { column = 0.64, bend = 0.74 },
  { column = 0.77, bend = 0.32 }, { column = 0.90, bend = 0.48 },
}

local function choose(list, previous)
  local total = #list - (previous and 1 or 0)
  local random = vim.uv.random(1)
  local index = random and (random:byte() % total + 1) or math.random(total)
  if previous and index >= previous then index = index + 1 end
  return index
end

function M.plan(previous)
  previous = previous or {}
  local departure = choose(departures, previous.departure)
  local arrival = choose(arrivals, previous.arrival)
  return { departure = departure, arrival = arrival, outbound = departures[departure], inbound = arrivals[arrival] }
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
  local angle = math.min(55, math.floor(tangent / 5 + 0.5) * 5) * (inbound and -1 or 1)
  return row, column, angle
end

return M
