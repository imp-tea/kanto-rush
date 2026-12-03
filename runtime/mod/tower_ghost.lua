local Bag=require('src.core.game3.bag')
local Dex=require('src.core.game3.dex')
local Pokemon=require('src.core.game3.pokemon')
local Ghost={}

function Ghost.classify(session,enc)
 if enc.trainerId or enc.dojo or not session.map:match('^FR_POKEMON_TOWER_[1-7]F$') then return end
 local mother=session.map=='FR_POKEMON_TOWER_6F' and enc.foe.wildScripted and enc.foe.ghost and enc.foe.species==105
 if not Bag.has(session.bag,359,1) then return 'hidden' end
 if mother then return 'mother' end
end

function Ghost.intro(s)
 s.ghostOpacity=1
 s.introText='A ghost appeared!'
 if s.towerGhost=='hidden' then
  s.enemyName='Ghost'
  local data=s.game.session.modData
  if not data.kantoTowerGhostIntro then
   s.introText='A ghost appeared! Your Pokemon is too scared to fight!'
  end
 else
  s.introText='The Silph Scope is revealing the ghost!'
 end
end

function Ghost.advance(s)
 if s.towerGhost=='mother' and s.ghostOpacity then
  s.unveiling=true
  return true
 end
 if s.towerGhost=='hidden' and not s.game.session.modData.kantoTowerGhostIntro then
  s.game.session.modData.kantoTowerGhostIntro=true
  s.introText='Hold Back on the controller or R on the keyboard to run away.'
  return true
 end
end

function Ghost.reveal(s,dt)
 s.ghostOpacity=math.max(0,s.ghostOpacity-dt/.75)
 if s.ghostOpacity==0 then
  s.ghostOpacity,s.unveiling=nil,nil
  s.introText='The ghost was Marowak, the mother of Cubone!'
  Dex.registerEncounter(s.game.session.dex,s.foe.species,s.game.session)
  s.audio:cry(s.world.actors[2],'encounter')
 end
end

-- Fear encounters allow exploration and escape. Advancing only locomotion
-- keeps passive hazards, poison ticks and autonomous effects from resolving a KO.
function Ghost.walk(s,input,dt,sim)
 local w=s.world;local a=w.actors[1]
 local dx,dy=sim.normalize(input.mx,input.my)
 a.moving=a.speed>0 and (dx~=0 or dy~=0)
 if a.moving then
  a.facing=sim.facing(dx,dy)
  sim.move(w,a,dx*a.speed*dt,dy*a.speed*dt)
 end
 w.time=w.time+dt;a.age=a.age+dt
end

function Ghost.draw(s,x,y)
 local pic=Pokemon.ghostPic()
 if pic and pic.image then
  local g=love.graphics
  g.setColor(1,1,1,s.ghostOpacity)
  g.draw(pic.image,math.floor(x),math.floor(y-11+1.5*math.sin(s.age*3)),0,.5,.5,32,32)
 end
end
return Ghost
