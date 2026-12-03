-- The editor and field renderer share this tile grid and its mainland coordinate system.
local Map = require("src.core.game3.map")
local Terrain = {width = 408, height = 400, id = "KANTO_MAINLAND_BACKDROP"}
Terrain.__index = Terrain

function Terrain.new(data, maps, ensure, shore)
  assert(data.schema == "kanto.regional-terrain" and data.version == 1 and
    data.width == Terrain.width and data.height == Terrain.height, "Unknown regional terrain format")
  assert(#data.pairs > 0 and #data.pairs <= 64 and #data.rows == data.height, "Invalid terrain grid")
  local self = setmetatable({shore = shore, cells = {}, pairs = data.pairs, byPair = {}, entries = {}, origins = {}}, Terrain)
  for i, pair in ipairs(self.pairs) do
    assert(type(pair) == "string" and not self.byPair[pair], "Invalid terrain tileset")
    self.byPair[pair] = i
  end
  for y, row in ipairs(data.rows) do
    assert(type(row) == "string" and #row == data.width * 4 and not row:find("[^%x]"), "Invalid terrain row " .. y)
    for token in row:gmatch("....") do
      local value = tonumber(token, 16)
      assert(value < #self.pairs * 1024, "Unknown terrain tileset in row " .. y)
      self.cells[#self.cells + 1] = value
    end
  end

  local root = "FR_PALLET_TOWN"
  local world = Map.computeWorld(maps, root, math.huge, nil, nil, ensure)
  table.insert(world, 1, {id = root, def = maps[root], ox = 0, oy = 0})
  local function place(entry, x, y)
    local layout = assert(entry.def.midLayout)
    local p = {id = entry.id, def = entry.def, x = x, y = y,
      w = layout.trueWidth or layout.width, h = layout.trueHeight or layout.height}
    self.origins[p.id] = p
    return p
  end
  for _, entry in ipairs(world) do
    local p = place(entry, entry.ox + 60, entry.oy + 260)
    if entry.id ~= "FR_SAFFRON_CITY_CONNECTION" then self.entries[#self.entries + 1] = p end
  end
  -- The connection map is an exact crop beginning at (10, 7) in playable Saffron.
  local proxy = assert(self.origins.FR_SAFFRON_CITY_CONNECTION)
  local id = "FR_SAFFRON_CITY"
  if ensure then ensure(id, maps[id]) end
  self.entries[#self.entries + 1] = place({id = id, def = maps[id]}, proxy.x - 10, proxy.y - 7)
  return self
end

function Terrain:neighbors(id, reachW, reachH)
  local p = self.origins[id]
  if not p then return nil end
  local result = {}
  for _, other in ipairs(self.entries) do
    local x, y = other.x - p.x, other.y - p.y
    if other ~= p and x + other.w > -reachW and x < p.w + reachW
      and y + other.h > -reachH and y < p.h + reachH then
      result[#result + 1] = {id = other.id, def = other.def, ox = x, oy = y}
    end
  end
  return result
end

function Terrain:sample(x, y)
  if x < 0 or y < 0 or x >= self.width or y >= self.height then return nil end
  local value = self.cells[y * self.width + x + 1]
  local mid, pair = value % 1024, self.pairs[math.floor(value / 1024) + 1]
  if self.shore and pair == self.shore.pair then
    local halves = assert(self.shore.parts[mid], "Unknown composite shoreline tile")
    return halves[1], self.shore.source, halves[2]
  end
  return mid, pair
end

function Terrain:encode()
  local rows = {}
  for y = 0, self.height - 1 do
    local row = {}
    for x = 1, self.width do row[x] = string.format("%04x", self.cells[y * self.width + x]) end
    rows[y + 1] = table.concat(row)
  end
  return {schema = "kanto.regional-terrain", version = 1, width = self.width, height = self.height,
    pairs = self.pairs, rows = rows}
end

return Terrain
