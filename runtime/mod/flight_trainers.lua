-- Build quotas from the installed maps after editor patches are applied.
local Sight = require("src.core.game3.trainer_sight")
local Flags = require("src.core.game3.scripting.flags")
local Space = require("src.core.game3.scripting.space")
local Moves = require("src.core.game3.field_moves")
local trainers = require("src.core.game3.constants.firered.trainers").byName
local M = {}

function M.route19Beach(x,y) return y<=13 and x>=7 and x<=16 end
function M.emberBase(x,y) return (y>=44 and x>=22) or (y>=39 and x>=37 and x<=43) end
function M.kindleShore(x,y) return x<=3 and y>=130 and y<=134 end

-- Earlier approaches exclude trainers beyond a later barrier. Each deeper
-- section includes the previous sections in its quota, sharing one allowance.
local sections = {
  FR_ROUTE_10=function(_,y)
    if y<30 then return 1 end
    if y<51 then return 3 end -- Power Plant, after Surf
    return 2 -- Lavender side of Rock Tunnel
  end,
  FR_ROUTE_12=function(x,y)
    if y>=69 and y<=71 and x<=13 then return 0 end -- Route 11 spur
    return y>=70 and 2 or 1
  end,
  FR_ROUTE_16=function(x,y) return x<=26 and y>=11 and 2 or 1 end,
  FR_ROUTE_19=function(x,y) return M.route19Beach(x,y) and 1 or 2 end,
  FR_ROUTE_20=function(x,y)
    -- Seafoam's eastern sea channel curls north of its western cave mouth.
    local channel=(y<=11 and x>=52) or (y==12 and x>=53 and x<=65) or (y==13 and x>=55 and x<=65)
    return (x>=80 or channel) and 2 or 1
  end,
  SEVII_ONE_ISLAND_KINDLE_ROAD=function(x,y) return M.kindleShore(x,y) and 1 or 2 end,
  FR_MT_EMBER_EXTERIOR=function(x,y) return M.emberBase(x,y) and 1 or 2 end,
}

function M.build(game,mod)
  local routes={FR_ROUTE_20={{},{}}}
  local function routeKey(id) return id=="FR_ROUTE_21_SOUTH" and "FR_ROUTE_21_NORTH" or id end
  local function section(id,x,y) return sections[id] and sections[id](x,y) or 1 end
  local function add(id,x,y,tid,hideFlag)
    local key,part=routeKey(id),section(id,x,y)
    routes[key]=routes[key] or {}
    local roster=routes[key][part] or {}
    routes[key][part]=roster
    -- Twin NPCs share a trainer ID and a single first-battle defeat flag.
    roster[tid]=hideFlag==Flags.IDS.HIDE_FIVE_ISLAND_ROCKETS and hideFlag or 0
  end
  for id,def in pairs(game.data.maps) do
    if def.mapType==Moves.MAP_TYPES.ROUTE or def.mapType==Moves.MAP_TYPES.OCEAN_ROUTE then
      for _,npc in ipairs(def.objects or {}) do
        if not npc.cloneTarget and Sight.isTrainerType(npc) then
          local tid=Sight.getTrainerId({def=npc})
          if tid then add(id,npc.x,npc.y,tid,npc.flag) end
        end
      end
    end
  end
  -- The bridge recruiter starts his battle through dialogue and a coordinate
  -- script. The Route 22 rival and Mt. Ember Ruby guards have separate story gates.
  add("FR_ROUTE_24",11,15,trainers.TRAINER_TEAM_ROCKET_GRUNT_6)
  local function merge(dest,source)
    for tid,hide in pairs(source or {}) do dest[tid]=hide end
  end
  local sea=routes.FR_ROUTE_20
  -- Either coast can be the first approach to Seafoam. Keep both individual
  -- rosters and a combined roster for the second side.
  sea.both={}
  merge(sea.both,sea[1]);merge(sea.both,sea[2])
  for id,parts in pairs(routes) do
    if id~="FR_ROUTE_20" then
      local previous=parts[1]
      for part=2,3 do
        if parts[part] then
          merge(parts[part],previous)
          previous=parts[part]
        elseif sections[id] then
          parts[part]=previous
        end
      end
    end
  end

  local function firstShore()
    local first=game.session.modData.kantoFirstRoute20Shore
    if first then return first end
    -- An older save may already have fought on one coast. Use the side with
    -- the greatest fraction of wins until the next grounded visit records it.
    local best,score=nil,0
    for side=1,2 do
      local beaten,total=0,0
      for tid in pairs(sea[side]) do
        total=total+1
        if Flags.isTrainerDefeated(Space.store,nil,tid) then beaten=beaten+1 end
      end
      if beaten>0 and beaten/total>score then best,score=side,beaten/total end
    end
    return best
  end
  mod.events:on("map.entered",function(ev)
    if ev.mapId=="FR_ROUTE_20" and not game.session.modData.kantoFirstRoute20Shore then
      local player=require("src.core.game3.player")
      game.session.modData.kantoFirstRoute20Shore=firstShore() or section(ev.mapId,player.cellX,player.cellY)
    end
  end)

  return function(id,x,y,cache)
    local route=routes[routeKey(id)]
    if not route then return true end
    local part=section(id,x,y)
    local roster=route[part]
    if id=="FR_ROUTE_20" then
      local first=cache and cache.firstShore
      if not first then
        first=firstShore() or 2 -- conventional first approach from Route 19
        if cache then cache.firstShore=first end
      end
      if part~=first then roster=sea.both end
    end
    if not roster then return true end
    if cache and cache[roster]~=nil then return cache[roster] end
    local missing=0
    for tid,hide in pairs(roster) do
      if not Flags.isTrainerDefeated(Space.store,nil,tid)
          and (hide==0 or not Flags.getFlag(Space.store,nil,hide)) then
        missing=missing+1
        if missing==2 then break end
      end
    end
    local open=missing<=1
    if cache then cache[roster]=open end
    return open
  end
end

return M
