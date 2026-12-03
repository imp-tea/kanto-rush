local Rules=require("src.core.game3.battle.rules").safari
local Safari=require("src.core.game3.safari")
local Pokemon=require("src.core.game3.pokemon")
local Rng=require("src.core.game3.rng")
local S={throwCooldown=1}

function S.start(session,foe)
  local meta=Pokemon.speciesMeta(foe.species)
  local sf=Rules.newState(meta.catchRate,meta.safariZoneFleeRate)
  sf.balls=Safari.balls(session)
  sf.ready=0
  return sf
end

function S.spendBall(s)
  local sf=s.safari
  local stock=Safari.state(s.game.session)
  if (stock.balls or 0)<1 then return false end
  stock.balls=stock.balls-1
  sf.balls=stock.balls
  return true
end

function S.react(s)
  local sf=s.safari
  if sf.balls==0 then
    s.outcome,s.resultText="no_safari_balls","You're out of Safari Balls!"
  elseif sf.pilot then
    return -- The pilot checked for flight when this ball was thrown.
  elseif Rng.Random()%100<Rules.fleeRate(sf) then
    s.outcome,s.resultText="run","The wild "..s.enemyName.." fled!"
  else
    sf.reaction=Rules.watchStep(sf)
  end
end

function S.press(s,button,throwBall)
  local sf=s.safari
  if s.age<sf.ready then return end
  if button=="x" then
    throwBall(s,5)
  elseif button=="leftshoulder" or button=="rightshoulder" then
    local bait=button=="leftshoulder"
    if bait then Rules.throwBait(sf,Rng.Random) else Rules.throwRock(sf,Rng.Random) end
    sf.toss={bait=bait,start=s.age}
    sf.ready=s.age+S.throwCooldown
    s.audio:cue("capture_throw",s.world.actors[1],{gain=.2})
  end
end

-- Only locomotion advances here. The native Safari game allows no attacks or damage.
function S.walk(s,input,dt,sim)
  local w=s.world
  local red,foe=w.actors[1],w.actors[2]
  local sf=s.safari
  if sf.toss and s.age-sf.toss.start>=.36 then sf.toss=nil;S.react(s) end
  local function walk(actor,dx,dy,speed)
    dx,dy=sim.normalize(dx,dy)
    actor.moving=(dx~=0 or dy~=0) and speed>0
    if actor.moving then
      actor.facing=sim.facing(dx,dy)
      sim.move(w,actor,dx*speed*dt,dy*speed*dt)
    end
    actor.age=actor.age+dt
  end
  walk(red,input.mx,input.my,red.speed)
  if red.moving then
    if math.abs(input.mx)>math.abs(input.my) then sf.facing=input.mx>0 and "right" or "left"
    else sf.facing=input.my>0 and "down" or "up" end
  end
  local angle=w.time*.85+foe.species
  local dx,dy=math.cos(angle),math.sin(angle)
  if sf.reaction=="angry" then dx,dy=foe.x-red.x,foe.y-red.y end
  walk(foe,dx,dy,sf.reaction=="eating" and 0 or 13)
  w.time=w.time+dt
end
return S
