-- Kanto owns its lead companion; the optional PMD follower addon is unnecessary.
-- These walk cycles show sustained flight, floating or drifting gas. Keep
-- their phase when Red stops. Several resting clips (notably Murkrow's)
-- fold the wings for nearly the entire loop.
local airborne={}
for _,dex in ipairs({
 12,15,22,41,42,49,142,144,145,146,164,165,166,169,193,198,227,250,251, -- wings
 81,82,92,93,109,110,187,188,189,200,201, -- hover
}) do airborne[dex]=true end

-- Use a separate resting loop where a walk would show a roll, a forward
-- lean or footfalls. Their flames, fins or vertical drift can still move.
local idle={}
for _,dex in ipairs({
 4,5,6,77,78,126,218,219, -- fire
 74,137,150,151,233,249, -- hover or perch
 72,73,116,117,118,119,129,170,171,211,223,226,230, -- fins and tentacles
}) do idle[dex]=true end

local function friendshipMessage(name,value)
 if value>=255 then return name.." adores you! It can't possibly love you any more!" end
 if value>=200 then return name.." seems to be very happy! It obviously loves you." end
 if value>=150 then return name.." likes you quite a lot!" end
 if value>=100 then return name.."'s getting used to you. It seems to believe in you." end
 if value>=50 then return name.."'s not very used to you yet. It neither loves nor hates you." end
 if value>=1 then return name.." is very wary. It doesn't like you much at all." end
 return name.." simply detests you. Doesn't that make you uncomfortable?"
end

-- Uses the engine's trail actor and the user's imported PMD sprite pack.
return function(mod,placement,library)
 local Follower=require('src.world.game3.Follower')
 local Player=require('src.core.game3.player')
 local Pokemon=require('src.core.game3.pokemon')
 local Sprite=require('src.import.pmd.Sprite')
 local byDex,byName={},{}
 for _,entry in ipairs(assert(mod.packs:entries('pmd_red','sprites')))do
  byName[entry.id]=entry
  local dex=entry.sprite and entry.sprite.dexNumber
  if dex and dex>0 and (not byDex[dex]or entry.sprite.monsterId<byDex[dex].sprite.monsterId)then byDex[dex]=entry end
 end
 local activeId,activeShiny,renderer,lastNpc,lastX,lastY
 if placement then
  mod.hooks:wrap('world.follower.place',function(next,game,world,npc,spawning)
   local result=placement(game,world,npc,spawning)
   if result~=nil then return result end
   return next(game,world,npc,spawning)
  end,1000)
 end
 local unownKey=assert(loadstring(assert(mod:read("unown_key.lua"))))()
 local function entryFor(mon)
  if not mon or mon.isEgg or mon.egg then return end
  local dex=Pokemon.national(mon.species or mon.speciesId)
  if dex==201 then return byName[unownKey(mon.personality)] end
  return byDex[dex]
 end
 local function followingLead(save,player)
  if not save or not player or (save.map and save.map:match('^FR_SAFARI_ZONE_'))
   or save.onBike or player.biking or player.surfing
   or player.visible==false or player.hidden or player.fishing then return end
  local mon=save.party and save.party[1]
  if not mon or (tonumber(mon.hp) or 0)<=0 then return end
  return mon
 end

 -- Keep the normal roll for every party slot so the RNG sequence stays intact.
 -- Only fill in a missed walking gain for the visible companion.
 mod.events:on("game.ready",function()
  local Field=require("src.core.game3.field")
  local items=require("src.core.game3.constants.firered.items").byName
  local adjust=Pokemon.adjustFriendship
  function Pokemon.adjustFriendship(mon,event,ctx)
   local gained=adjust(mon,event,ctx)
   if gained or event~=Pokemon.FRIENDSHIP_EVENT_WALKING then return gained end
   local npc=Follower.current()
   if not npc or npc.hidden or not mon or mon~=followingLead(Field.getSession(),Player)
    or not entryFor(mon) then return gained end
   local gain=1
   if tonumber(mon.pokeball or mon.ball)==items.ITEM_LUXURY_BALL then gain=gain+1 end
   local section=ctx and tonumber(ctx.mapSec)
   if section and section==tonumber(mon.metLocation) then gain=gain+1 end
   Pokemon.setFriendship(mon,Pokemon.friendshipOf(mon)+gain,event,"step")
   return true
  end
 end)

 -- Give NPCs, signs, items and field moves first refusal on the facing tile.
 mod.events:on("game.ready",function()
  local Field=require("src.core.game3.field")
  local Runtime=require("src.core.game3.runtime")
  local Space=require("src.core.game3.scripting.space")
  local Audio=require("src.core.game3.audio")
  local Message=require("src.ui.game3.message")
  local interact=Field.interact
  local directions={up={0,-1,"down"},down={0,1,"up"},left={-1,0,"right"},right={1,0,"left"}}
  function Field.interact(game)
   if interact(game) then return true end
   if not Field.running or Field.locked or Runtime.uiBusy() or not Space.active
    or (Space.vm and Space.vm:isRunning()) or Player.moving or Player.boulderPush then return false end
   local dir=directions[Player.facing]
   local npc=dir and Follower.at(nil,Player.cellX+dir[1],Player.cellY+dir[2])
   if not npc or npc.hidden then return false end
   local session=Field.getSession()
   local mon=session and session.party and session.party[1]
   if not entryFor(mon) or (mon.hp or 0)<=0 then return false end
   npc.facing=dir[3]
   Audio.playCry(mon.species)
   Message.show(friendshipMessage(Pokemon.displayName(mon),Pokemon.friendshipOf(mon)))
   return true
  end
 end)
 local function spriteFor(entry,shiny)
  local dex=entry.sprite.dexNumber
  local metadata=assert(mod.packs:metadata('pmd_red','sprites',entry.id))
  local walk,rest=metadata.animations[1],metadata.animations[8]
  if dex==51 then
   -- The burrowing walk is a wide pile of dirt. The directional idle
   -- shows all three heads and just the small mound under their feet.
   walk=rest
  elseif dex==50 then
   local east=walk[3]
   walk={east,east,east,east,east,east,east,east}
  end
  -- Keep the selected animation private to the follower. Draw and pose
  -- geometry both read the first group from this same table.
  local groups={walk}
  local sprite=Sprite.new(entry,{animations=groups,sequences=metadata.sequences})
  local step=sprite.step
  function sprite:follow(moving,running)
   local group=not moving and idle[dex] and rest or walk
   if groups[1]~=group then groups[1],self.pmdTicks=group,0 end
   step(self,moving or airborne[dex] or idle[dex] or dex==51,moving and running and 1.5 or 1)
  end
  if shiny then sprite.image=mod.assets:image((dex==201 and entry.id~="unown_a") and ("assets/shiny/"..entry.id..".png") or string.format("assets/shiny/%03d.png",dex)) end
  return sprite
 end
 local function usesShiny(mon,entry)
  local dex=entry.sprite.dexNumber
  return (dex<=151 or library.bodies[tostring(dex)]~=nil) and Pokemon.isShiny(mon)
 end
 local function attach(npc,player)
  if not npc or not renderer then return end
  npc.sprite=renderer
  local dx,dy=player.px-npc.px,player.py-npc.py
  local distance=math.max(16,math.sqrt(dx*dx+dy*dy))
  renderer.anchorX=renderer.def.anchorX+dx/distance*4
  renderer.anchorY=renderer.def.anchorY+dy/distance*4
 end
 -- Own the spawn decision even if the old optional addon is still enabled.
 mod.hooks:wrap('world.follower.spawn',function(_,game,world)
  local save=game and game.session;local player=world and world.player
  local mon=followingLead(save,player)
  local entry=entryFor(mon);if not entry then return false end
  local shiny=usesShiny(mon,entry)
  if activeId~=entry.id or activeShiny~=shiny then
   renderer=spriteFor(entry,shiny)
   activeId,activeShiny=entry.id,shiny
  end
  attach(Follower.current(),player)
  return true
 end,1000)
 mod.hooks:wrap('input.step',function(next,game,dt)
  local result=next(game,dt)
  local npc=Follower.current()
  if npc and renderer then
   attach(npc,Player)
   -- moving becomes false on the final frame of every tile, even though
   -- that frame still changes position. Keep the walk cycle across it.
   local moved=npc==lastNpc and (npc.px~=lastX or npc.py~=lastY)
   renderer:follow(npc.moving or moved,Player.running)
   lastNpc,lastX,lastY=npc,npc.px,npc.py
  else lastNpc,lastX,lastY=nil,nil,nil end
  return result
 end,1000)
end
