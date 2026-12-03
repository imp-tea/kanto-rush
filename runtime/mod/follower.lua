-- Kanto owns its lead companion; the optional PMD follower addon is unnecessary.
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
  if dex==386 then return byName.deoxys_attack end
  if dex==201 then return byName[unownKey(mon.personality)] end
  return byDex[dex]
 end
 local function spriteFor(entry,shiny)
  local dex=entry.sprite.dexNumber
  local metadata=assert(mod.packs:metadata('pmd_red','sprites',entry.id))
  if dex==50 or dex==51 then
   local east=metadata.animations[1][3]
   metadata=setmetatable({animations={{east,east,east,east,east,east,east,east}}},{__index=metadata})
  end
  local sprite=Sprite.new(entry,metadata)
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
  if not save or not player or (save.map and save.map:match('^FR_SAFARI_ZONE_'))
   or save.onBike or player.biking or player.surfing
   or player.visible==false or player.hidden or player.fishing then return false end
  local mon=save.party and save.party[1]
  if not mon or (tonumber(mon.hp) or 0)<=0 then return false end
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
   renderer:step(npc.moving or moved,Player.running and 1.5 or 1)
   lastNpc,lastX,lastY=npc,npc.px,npc.py
  else lastNpc,lastX,lastY=nil,nil,nil end
  return result
 end,1000)
end
