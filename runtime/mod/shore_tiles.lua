-- Native FireRed bank pieces. A few shapes, such as a one-cell stream, need
-- both banks in one metatile. Only these shapes are stored as paired halves.
local Shore = {pair="kanto_grass_water_v1", source="general__rom_082d4b3c", parts={}, ids={}}
local composite = {}
local function register(left, right)
  local id = 700 + #Shore.ids
  Shore.parts[id] = {left, right}
  Shore.ids[#Shore.ids+1] = id
  composite[left*1024+right] = id
end
register(290,292)
for _,left in ipairs({298,297,305}) do
  for _,right in ipairs({300,296,304}) do register(left,right) end
end
register(306,308)

local function join(left, right, straight)
  if left == straight then return right end
  if right == straight then return left end
  return assert(composite[left*1024+right])
end

function Shore.water(north, west, east, northwest, northeast)
  if north then return join(west and 290 or 291, east and 292 or 291, 291) end
  local left, right = 299, 299
  if west then left = northwest and 298 or 297
  elseif northwest then left = 305 end
  if east then right = northeast and 300 or 296
  elseif northeast then right = 304 end
  return join(left, right, 299)
end

function Shore.lowerBank(westEnd, eastEnd)
  return join(westEnd and 306 or 307, eastEnd and 308 or 307, 307)
end

return Shore
