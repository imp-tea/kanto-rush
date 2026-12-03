-- Flight uses the same persistent milestones as the ground scripts. Coordinates
-- below are native, zero-based metatiles, measured from each playable map.
local Flags = require("src.core.game3.scripting.flags")
local Space = require("src.core.game3.scripting.space")
local Moves = require("src.core.game3.field_moves")
local Bag = require("src.core.game3.bag")
local MapIds = require("src.core.game3.map_ids")
local Player = require("src.core.game3.player")
local items = require("src.core.game3.constants.firered.items").byName
local trainers = require("src.core.game3.constants.firered.trainers").byName

local function flag(name) return Flags.getFlag(Space.store,nil,assert(Flags.IDS[name],name)) end
local function var(name) return Flags.getVar(Space.store,nil,assert(Flags.VAR_IDS[name],name)) end

-- Playable Saffron includes scenery copied from all four approach maps.
local function inSaffron(x,y) return x>=8 and x<=58 and y>=5 and y<=46 end
local function rearPlant(x,y) return x<=3 and y>=36 and y<=39 end

local function pastVictoryRoad(x,y)
  return y<=19 or (x>=16 and y<=32)
end

local function upperEmber(x,y)
  return y<=18 or (y<=25 and x>=25 and x<=42)
end

return function(game,mod,routeTrainers)
  local trainerAccess=routeTrainers.build(game,mod)
  local visitFlags={}
  for _,name in ipairs({"PALLET_TOWN","VIRIDIAN_CITY","PEWTER_CITY","CERULEAN_CITY","VERMILION_CITY",
      "LAVENDER_TOWN","CELADON_CITY","SAFFRON_CITY","FUCHSIA_CITY","CINNABAR_ISLAND","INDIGO_PLATEAU_EXTERIOR",
      "ONE_ISLAND","TWO_ISLAND","THREE_ISLAND","FOUR_ISLAND","FIVE_ISLAND","SIX_ISLAND","SEVEN_ISLAND"}) do
    visitFlags[assert(MapIds.forConst("MAP_"..name))]=assert(Flags.IDS["WORLD_MAP_"..name])
  end
  local rules = {}
  local function id(name) return assert(MapIds.forConst("MAP_"..name),name) end
  local function rule(name,fn) rules[id(name)] = fn end
  local function bike()
    return flag("GOT_BICYCLE") or Bag.has(game.session.bag,items.ITEM_BICYCLE)
  end
  local function fieldHM(move,gift,item)
    if not Flags.getFlag(Space.store,nil,Moves.badgeFlag(move)) then return false end
    return flag(gift) or Bag.has(game.session.bag,item)
      or Moves.partyMoveUser(game.session.party,move,{session=game.session,game=game})~=nil
  end
  local function surf() return fieldHM("SURF","GOT_HM03",items.ITEM_HM03) end
  local function south()
    return flag("HIDE_ROUTE_12_SNORLAX") or (flag("HIDE_ROUTE_16_SNORLAX") and bike()) or surf()
  end
  local function cycling() return bike() and south() end
  local function tea() return var("MAP_SCENE_ROUTE5_ROUTE6_ROUTE7_ROUTE8_GATES")>=1 end
  local function easternKanto()
    -- Also handles a traded flyer immediately after Surge, before Rock Tunnel.
    return flag("GOT_HM02") or flag("WORLD_MAP_LAVENDER_TOWN") or flag("WORLD_MAP_CELADON_CITY")
      or game.session.modData.kantoRockTunnelCrossed or tea() or south()
  end
  local function ceruleanRival() return var("MAP_SCENE_CERULEAN_CITY_RIVAL")>=1 or flag("GOT_SS_TICKET") end
  local function bridgeCleared() return var("MAP_SCENE_ROUTE24")>=1 or flag("GOT_SS_TICKET") end
  local function rivalCleared() return var("MAP_SCENE_ROUTE22")~=3 end
  local function plateau()
    return flag("WORLD_MAP_INDIGO_PLATEAU_EXTERIOR") or game.session.modData.kantoVictoryRoadCrossed
  end

  -- These passages have two outdoor ends. Record the actual outbound warp so
  -- the player can take off immediately after emerging, before visiting a town.
  local route10,rock = id("ROUTE10"),id("ROCK_TUNNEL_1F")
  local plant=id("POWER_PLANT")
  local route23,victory = id("ROUTE23"),id("VICTORY_ROAD_2F")
  local ember,summit = id("MT_EMBER_EXTERIOR"),id("MT_EMBER_SUMMIT_PATH_3F")
  -- Older saves standing at one of these exits also prove ground access at
  -- takeoff. New saves remember the crossing even if the player walks away.
  local function recordPassage(map,x,y,from)
    local data=game.session.modData
    if map==route10 then
      if y>=51 and (not from or from==rock) then data.kantoRockTunnelCrossed=true end
      if rearPlant(x,y) and (not from or from==plant) then data.kantoPowerPlantExited=true end
    elseif map==route23 and pastVictoryRoad(x,y) and (not from or from==victory) and var("MAP_SCENE_ROUTE23")>=8 then
      data.kantoVictoryRoadCrossed=true
    elseif map==ember and upperEmber(x,y) and (not from or from==summit) then
      data.kantoEmberSummitPathCrossed=true
    end
  end
  mod.events:on("map.entered",function(ev)
    if ev.via=="warp" then recordPassage(ev.mapId,Player.cellX,Player.cellY,ev.fromMapId) end
  end)

  rule("ROUTE22",function(x,y) return x>33 or y>15 or rivalCleared() end)
  -- Each guard has staggered trigger tiles across the path. Extend the
  -- southernmost trigger across the flanks to cover entry from the backdrop.
  local checkpoints={}
  for _,ev in ipairs(game.data.maps[route23].coordEvents) do
    if ev.var==Flags.VAR_IDS.MAP_SCENE_ROUTE23 then
      local line=checkpoints[ev.value] or {edge=0}
      line[ev.x]=math.max(line[ev.x] or 0,ev.y)
      line.edge=math.max(line.edge,ev.y)
      checkpoints[ev.value]=line
    end
  end
  rule("ROUTE23",function(x,y)
    local cleared = var("MAP_SCENE_ROUTE23")
    if cleared==0 or not rivalCleared() then return false end -- Boulder guard is indoors
    local line=checkpoints[cleared]
    if line and y<=(line[x] or line.edge) then return false end
    if y<=117 and not surf() then return false end
    return not pastVictoryRoad(x,y) or plateau()
  end)
  rule("INDIGO_PLATEAU_EXTERIOR",function()
    return rivalCleared() and var("MAP_SCENE_ROUTE23")>=8 and plateau()
  end)

  rule("SAFFRON_CITY",function(x,y)
    if not inSaffron(x,y) then return true end
    if not tea() then return false end
    if x==33 and y>=30 and y<=31 then return flag("RESCUED_MR_FUJI") or flag("HIDE_SAFFRON_ROCKETS") end
    if (x==46 and y>=12 and y<=13) or (x==22 and y>=14 and y<=15) or (x==27 and y>=21 and y<=22) then
      return flag("HIDE_SAFFRON_ROCKETS")
    end
    return true
  end)
  rule("VIRIDIAN_CITY",function(x,y)
    if x~=36 or y<10 or y>11 or var("MAP_SCENE_VIRIDIAN_CITY_GYM_DOOR")>=1 then return true end
    for badge=2,7 do if not flag("BADGE0"..badge.."_GET") then return false end end
    return true
  end)
  rule("VERMILION_CITY",function(x,y)
    if x<22 or x>24 or y<33 or y>34 then return true end
    -- After departure the sailor's dialogue is the only way to board a ferry.
    return var("MAP_SCENE_VERMILION_CITY")<3 and var("VERMILION_CITY_TICKET_CHECK_TRIGGER")==1
  end)
  rule("CERULEAN_CITY",function(x,y)
    if x==30 and y>=11 and y<=12 and not flag("GOT_SS_TICKET") then return false end
    if x>=22 and x<=24 and y<=6 then return ceruleanRival() end -- bridge entrance
    if x>=26 and x<=28 and y<=4 then return bridgeCleared() end -- return path from Bill’s cape
    if x<=3 and y>=12 and y<=15 then
      return surf() and (x~=1 or y>13 or flag("HIDE_CERULEAN_CAVE_GUARD"))
    end
    return true
  end)
  local bridgeTrainers={
    {31,trainers.TRAINER_BUG_CATCHER_CALE},{28,trainers.TRAINER_LASS_ALI},
    {25,trainers.TRAINER_YOUNGSTER_TIMMY},{22,trainers.TRAINER_LASS_RELI},{19,trainers.TRAINER_CAMPER_ETHAN},
  }
  rule("ROUTE24",function(x,y)
    if not ceruleanRival() then return false end
    if bridgeCleared() then return true end
    if x<8 or x>13 or y<=15 then return false end
    for _,row in ipairs(bridgeTrainers) do
      if y<=row[1] and not Flags.isTrainerDefeated(Space.store,nil,row[2]) then return false end
    end
    return true
  end)
  rule("ROUTE25",bridgeCleared)
  rule("ROUTE4",function(x,y) return x<72 or y>5 or surf() end) -- Crissy's riverside ridge
  for _,name in ipairs({"LAVENDER_TOWN","ROUTE7","ROUTE8"}) do rule(name,easternKanto) end
  rule("CELADON_CITY",function(x,y)
    if x>=24 and x<=29 and y>=19 and y<=20 then return surf() end -- Soft-Boiled tutor's bank
    return easternKanto()
  end)
  rule("ROUTE10",function(x,y)
    if rearPlant(x,y) then return surf() and (game.session.modData.kantoPowerPlantExited or flag("FOUGHT_ZAPDOS")) end
    if y>=51 then return easternKanto() end
    return y<30 or surf()
  end)
  rule("ROUTE12",function(x,y)
    if x>=18 and x<=19 and y>=35 and y<=39 then return surf() end -- TM48 island
    if y>=69 and y<=71 and x<=13 then return true end -- Route 11 spur
    if y>70 or (y==70 and x>=14) then return south() end
    return easternKanto()
  end)
  for _,name in ipairs({"ROUTE13","ROUTE14","ROUTE15","FUCHSIA_CITY"}) do rule(name,south) end
  rule("ROUTE16",function(x,y)
    if y>=11 and x<=26 then return cycling() end
    if y>=11 and x<=31 then return cycling() or flag("HIDE_ROUTE_16_SNORLAX") end
    return easternKanto() -- includes the northern path to the Fly house
  end)
  rule("ROUTE17",cycling)
  rule("ROUTE18",function(x,y)
    if x<=41 and y<=10 then return cycling() end
    return south()
  end)
  rule("ROUTE19",function(x,y)
    if routeTrainers.route19Beach(x,y) then return south() end
    return surf()
  end)
  for _,name in ipairs({"ROUTE20","ROUTE21_NORTH","ROUTE21_SOUTH"}) do rule(name,surf) end
  rule("CINNABAR_ISLAND",function(x,y)
    return surf() and (x~=20 or y<4 or y>5 or flag("HIDE_POKEMON_MANSION_B1F_SECRET_KEY"))
  end)

  local function bikersGone() return var("MAP_SCENE_THREE_ISLAND")>=4 end
  rule("THREE_ISLAND",function(x,y) return y>27 or (y==27 and x>=12) or bikersGone() end)
  rule("THREE_ISLAND_BOND_BRIDGE",bikersGone)
  rule("THREE_ISLAND_PORT",function(x) return x<26 or require("src.core.game3.pokedex_data").isNationalUnlocked(game.session,game.session.dex) end)
  rule("ONE_ISLAND_TREASURE_BEACH",surf)
  rule("ONE_ISLAND_KINDLE_ROAD",function(x,y) return routeTrainers.kindleShore(x,y) or surf() end)
  rule("MT_EMBER_EXTERIOR",function(x,y)
    if upperEmber(x,y) then return game.session.modData.kantoEmberSummitPathCrossed or flag("FOUGHT_MOLTRES") end
    local atBase=routeTrainers.emberBase(x,y)
    if not atBase and not fieldHM("STRENGTH","GOT_HM04",items.ITEM_HM04) then return false end
    if x>=37 and x<=43 and y>=39 and y<=43 and var("MAP_SCENE_MT_EMBER_EXTERIOR")==1 then return false end
    if x>=41 and x<=42 and y>=39 and y<=40 then
      return var("MAP_SCENE_ONE_ISLAND_POKEMON_CENTER_1F")>=4
        and (flag("HIDE_MT_EMBER_EXTERIOR_ROCKETS") or
          (Flags.isTrainerDefeated(Space.store,nil,trainers.TRAINER_TEAM_ROCKET_GRUNT_43) and
           Flags.isTrainerDefeated(Space.store,nil,trainers.TRAINER_TEAM_ROCKET_GRUNT_44)))
    end
    return true
  end)
  rule("FIVE_ISLAND_MEADOW",function(x,y) return x~=12 or y<21 or y>22 or flag("UNLOCKED_ROCKET_WAREHOUSE") end)
  rule("SIX_ISLAND_RUIN_VALLEY",function(x,y) return x~=24 or y<24 or y>25 or flag("USED_CUT_ON_RUIN_VALLEY_BRAILLE") end)

  rule("BIRTH_ISLAND_EXTERIOR",function()
    return var("DEOXYS_INTERACTION_NUM")==0 or flag("SYS_DEOXYS_AWAKENED") or flag("FOUGHT_DEOXYS") or flag("DEOXYS_FLEW_AWAY")
  end)

  local function landingMap(area,cx,cy)
    local first
    for _,p in ipairs(area.maps) do
      local x,y=cx-p.ox,cy-p.oy
      if x>=0 and x<p.w and y>=0 and y<p.h then
        if p.id=="FR_SAFFRON_CITY" then
          if inSaffron(x,y) then return p end
        elseif not first then
          first=p
        end
      end
    end
    return first
  end

  -- Evaluate every overlapping real map, including playable Saffron where the
  -- connection-only crop meets adjacent routes. Backdrop has no landing surface.
  local function allowed(area,cx,cy,chartCache)
    local owner=landingMap(area,cx,cy)
    if owner then
      local visit=visitFlags[owner.id]
      if visit and not Flags.getFlag(Space.store,nil,visit) then return false end
      if not trainerAccess(owner.id,cx-owner.ox,cy-owner.oy,chartCache) then return false end
    end
    for _,p in ipairs(area.maps) do
      local check=rules[p.id]
      if check then
        local x,y=cx-p.ox,cy-p.oy
        if x>=0 and x<p.w and y>=0 and y<p.h and not check(x,y) then return false end
      end
    end
    return true
  end

  return {allowed=allowed,takeoff=recordPassage,landingMap=landingMap}
end
