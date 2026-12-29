-- The Dex and the surveyor share the same map index, including the mod's slot additions.
local Encounters = require("src.core.game3.encounters")
local Sections = require("src.import.gba.map_sections_extract")
local Pokemon = require("src.core.game3.pokemon")
local Data = require("src.core.game3.pokedex_data")
local Space = require("src.core.game3.scripting.space")
local Flags = require("src.core.game3.scripting.flags")
local caveSetting = Flags.VAR_IDS.VAR_ALTERING_CAVE_WILD_SET

return function(game, policy)
  local bySpecies, lastVariant, source, lastShuffle, lastRoamerMap, lastRoamerSpecies
  local function build()
    local variant = Space.store and Flags.getVar(Space.store,nil,caveSetting) or 0
    local shuffle = game.session and game.session.modData and game.session.modData.kantoWildShuffle
    local beast = game.session and game.session.roamer
    local roamerMap = beast and beast.active and beast.map or nil
    local roamerSpecies = roamerMap and beast.species
    if bySpecies and source == Encounters._tables and variant == lastVariant and shuffle == lastShuffle
      and roamerMap == lastRoamerMap and roamerSpecies == lastRoamerSpecies then return end
    Encounters.ensureLoaded()
    bySpecies, lastVariant, source = {}, variant, Encounters._tables
    lastShuffle, lastRoamerMap, lastRoamerSpecies = shuffle, roamerMap, roamerSpecies
    Data.init()
    local locations = {}
    local function add(map, species, method)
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
        entry = {maps={}, locations={}, areas={}, methods={}}
        bySpecies[species] = entry
      end
      -- A species can use multiple rods or terrain types on one map.
      entry.methods[map] = entry.methods[map] or {}
      entry.methods[map][method or "stationary"] = true
      if entry.maps[map] then return end
      local location = locations[map]
      local period = policy.period[species]
      if period then
        location = {map=map, area=location.area, name=location.name.." - "..period}
      end
      entry.maps[map] = true
      table.insert(entry.locations, location)
      if location.area then
        for _, area in ipairs(entry.areas) do if area == location.area then return end end
        table.insert(entry.areas, location.area)
      end
    end
    policy.eachWildPool(function(pool)
      -- Both Route 21 headers contain grass slots. Only the north map has grass tiles.
      if pool.map == "FR_ROUTE_21_SOUTH" and pool.method == "land" then return end
      policy.resolvePool(pool, game.session)
      for i, slot in ipairs(pool.slots) do
        if pool.weights[i] > 0 then add(pool.map, slot.species, pool.method) end
      end
    end)
    for map, species in pairs(policy.stationary) do
      for national in pairs(species) do add(map, Pokemon.speciesFromNational(national)) end
    end
    add("FR_POWER_PLANT", 137) -- Thunderstone terminal
    if roamerSpecies and game.data.maps[roamerMap] then add(roamerMap, roamerSpecies) end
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
