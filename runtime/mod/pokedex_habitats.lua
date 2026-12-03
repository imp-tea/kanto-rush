-- The Dex and the surveyor share the same map index, including the mod's slot additions.
local Encounters = require("src.core.game3.encounters")
local Catalog = require("src.import.gba.map_catalog")
local Sections = require("src.import.gba.map_sections_extract")
local Pokemon = require("src.core.game3.pokemon")
local Data = require("src.core.game3.pokedex_data")
local Space = require("src.core.game3.scripting.space")
local Flags = require("src.core.game3.scripting.flags")
local caveSetting = Flags.VAR_IDS.VAR_ALTERING_CAVE_WILD_SET

local methods = {
  {"land", "land", 1, {20,20,10,10,10,10,5,5,4,4,1,1}},
  {"water", "water", 1, {60,30,5,4,1}},
  {"rocks", "rockSmash", 1, {60,30,5,4,1}},
  {"fishing", "rod0", 1, {70,30}},
  {"fishing", "rod1", 3, {60,20,20}},
  {"fishing", "rod2", 6, {40,40,15,4,1}},
}

return function(game, policy)
  local bySpecies, lastVariant, source
  local function build()
    local variant = Space.store and Flags.getVar(Space.store,nil,caveSetting) or 0
    if bySpecies and source == Encounters._tables and variant == lastVariant then return end
    Encounters.ensureLoaded()
    bySpecies, lastVariant, source = {}, variant, Encounters._tables
    Data.init()
    local locations = {}
    local function add(map, species)
      if not locations[map] then
        local def = game.data.maps[map]
        local section = Sections.getInfo(def and def.regionMapSectionId, map)
        local area = section.resolved and Data._areaData.mapsecToArea[section.id]
        local name = map:gsub("^FR_", ""):gsub("_", " "):gsub("(%a)(%d+)$", "%1 %2")
        name = name:gsub("SSANNE", "S.S. ANNE"):gsub("^POKEMON ", "POKéMON ")
        locations[map] = {map=map, name=name, area=area}
      end
      local entry = bySpecies[species]
      if not entry then
        entry = {maps={}, locations={}, areas={}}
        bySpecies[species] = entry
      end
      if entry.maps[map] then return end
      local location = locations[map]
      entry.maps[map] = true
      table.insert(entry.locations, location)
      if location.area then
        for _, area in ipairs(entry.areas) do if area == location.area then return end end
        table.insert(entry.areas, location.area)
      end
    end
    -- ROM headers have multiple aliases. Only index the actual numbered header once.
    for key, raw in pairs(source) do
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
              policy.addHabitats(pool)
              for i, slot in ipairs(pool.slots) do
                if pool.weights[i] > 0 then add(map, slot.species) end
              end
            end
          end
        end
      end
    end
    for map, species in pairs(policy.stationary) do
      for national in pairs(species) do add(map, Pokemon.speciesFromNational(national)) end
    end
    add("FR_POWER_PLANT", 137) -- Thunderstone terminal
    for _, entry in pairs(bySpecies) do
      table.sort(entry.locations, function(a,b) return a.map < b.map end)
      table.sort(entry.areas)
    end
  end
  return function(species)
    build()
    if species then return bySpecies[species] end
    return bySpecies
  end
end
