local Encounters = require("src.core.game3.encounters")
local Catalog = require("src.import.gba.map_catalog")

local methods = {
  {"land", "land", 1, {20,20,10,10,10,10,5,5,4,4,1,1}},
  {"water", "water", 1, {60,30,5,4,1}},
  {"rocks", "rockSmash", 1, {60,30,5,4,1}},
  {"fishing", "rod0", 1, {70,30}},
  {"fishing", "rod1", 3, {60,20,20}},
  {"fishing", "rod2", 6, {40,40,15,4,1}},
}

-- Numbered ROM headers are unique. The remaining keys alias the same maps.
return function(visit)
  Encounters.ensureLoaded()
  for key, raw in pairs(Encounters._tables) do
    if type(key) == "string" and key:match("^%d+:%d+$") then
      local map = Catalog.mapIdFor(raw.mapGroup, raw.mapNum)
      local header = map and (raw.variants and Encounters.tableFor(map) or raw)
      if header then
        for _, spec in ipairs(methods) do
          local section = header[spec[1]]
          if section and section.rate > 0 then
            local pool = {map=map, method=spec[2], slots={}, weights={}}
            for i, weight in ipairs(spec[4]) do
              local slot = section.slots[spec[3]+i-1]
              if slot then pool.slots[i], pool.weights[i] = slot, weight end
            end
            visit(pool, raw.variants ~= nil)
          end
        end
      end
    end
  end
end
