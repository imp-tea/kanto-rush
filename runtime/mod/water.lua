-- Battle-only water: the avatar's Surf permissions and the world map stay native.
local Types=require('src.core.game3.battle.types')
local Water={fraction=1/3,bobPeriod=2.8,transition=.25}

-- A stable idle silhouette avoids pumping up/down when an attack stretches
-- its animation bounds. Size-changing moves scale the immersion as well.
function Water.depth(body,scale,facing)
  local pose=body.water_idle and body.water_idle[(facing or 0)+1]
  return math.max(1,math.floor((pose and pose.height or body.idle_height)*(scale or 1)*Water.fraction+.5))
end

function Water.dip(body,scale,amount,time,species,facing)
  if amount<=0 then return 0 end
  local pose=body.water_idle and body.water_idle[(facing or 0)+1]
  local shift=math.floor(Water.depth(body,scale,facing)-(pose and pose.bottom or 0)*(scale or 1)+.5)
  -- Exactly one native pixel between the two resting heights. Use simulation
  -- time so pause/hitlag freeze the bob; species phases avoid lockstep motion.
  local phase=(time or 0)/Water.bobPeriod+(species or 0)*.381966
  local bob=math.sin(phase*2*math.pi)>0 and -1 or 0
  return (shift+bob)*amount
end

-- Move the clipping plane too: clipping immediately at ground level would
-- pop off any pixels below the native anchor as soon as the blend starts.
function Water.surface(body,scale,amount,facing)
  local pose=body.water_idle and body.water_idle[(facing or 0)+1]
  return (pose and pose.bottom or 0)*(scale or 1)*(1-amount)
end

function Water.isWaterType(actor)
  local b=actor.battler
  return b and (b.type1==Types.ID.WATER or b.type2==Types.ID.WATER) or false
end

function Water.amount(stage,actor,ground)
  if actor.waterBlend~=nil then return actor.waterBlend end
  return ground.inWater(stage,actor.x,actor.y) and 1 or 0
end

function Water.sync(actor,wet)
  local target=wet and 1 or 0
  if actor.waterBlend==nil or actor.waterTerrain==nil then
    -- Initial spawns, recalls and replacements settle directly on their
    -- destination terrain. Only an actual crossing pays the shoreline cost.
    actor.waterBlend,actor.waterTerrain=target,target
    actor.waterTransition,actor.waterHold=nil,false
  elseif actor.waterTerrain~=target then
    actor.waterTerrain=target
    actor.waterTransition={age=0,from=actor.waterBlend,to=target}
    actor.waterHold=true
  end
end

function Water.advance(actor,dt)
  local t=actor.waterTransition
  actor.waterHold=t~=nil
  if not t then return end
  t.age=math.min(Water.transition,t.age+dt)
  local p=t.age/Water.transition
  local ease=p*p*(3-2*p)
  actor.waterBlend=t.from+(t.to-t.from)*ease
  if t.age>=Water.transition-1e-9 then
    actor.waterBlend=t.to;actor.waterTransition=nil
  end
end

function Water.attach(s,ground)
  local w=s.world
  local function sync(a)Water.sync(a,ground.inWater(s.ground,a.x,a.y))end
  for _,a in ipairs(w.actors)do sync(a)end
  local previous=w.movementScale
  w.movementScale=function(a)
    if a.waterHold then return 0 end
    local scale=previous and previous(a)or 1
    if ground.inWater(s.ground,a.x,a.y)and not Water.isWaterType(a)then scale=scale*.5 end
    return scale
  end
  local before=w.beforeActorStep
  w.beforeActorStep=function(a,input,dt)
    if before then before(a,input,dt)end
    sync(a)
    Water.advance(a,dt)
  end
  local dodge=w.canDodge
  w.canDodge=function(a)return not a.waterHold and (not dodge or dodge(a))end
  -- Detect the crossing after collision-resolved walking, dodges, lunges or
  -- knockback, so the very first rendered shoreline frame is continuous.
  local after=w.afterStep
  w.afterStep=function(dt)
    if after then after(dt)end
    for _,a in ipairs(w.actors)do sync(a)end
  end
end

-- The waterline stays on the ground plane while the artwork dips below it.
-- Scissor coordinates use the current canvas transform, so
-- zoom/fullscreen and hit-flash shaders don't change the cut or its density.
function Water.clip(x,y)
  local g=love.graphics
  local _,sy=g.transformPoint(x,y)
  local canvas=g.getCanvas()
  local width=canvas and canvas:getWidth()or g.getWidth()
  g.intersectScissor(0,0,width,math.max(0,math.floor(sy+.5)))
end

function Water.wave(x,y,width,time,alpha)
  if alpha<=0 then return end
  local g=love.graphics
  local radius=math.max(5,math.min(18,math.floor(width*.4)))
  x,y=math.floor(x+.5),math.floor(y+.5)
  local phase=math.floor(time*7)%4
  -- Broken, stepped arcs: native-pixel ripples, rather than a smooth ellipse.
  for side=-1,1,2 do
    g.setColor(.24,.60,.85,.65*alpha)
    g.rectangle('fill',x+side*radius-(side<0 and 2 or 0),y-1,2,2)
    g.setColor(.75,.94,1,.9*alpha)
    g.rectangle('fill',x+side*(radius-2)-(side<0 and 3 or 0),y+1,3,1)
    g.rectangle('fill',x+side*(radius-5)-(side<0 and 3 or 0),y+2,3,1)
  end
  g.setColor(.86,.98,1,.85*alpha)
  g.rectangle('fill',x-radius+2+phase,y,math.max(2,radius-4),1)
  g.rectangle('fill',x+2-phase,y+1,math.max(2,radius-4),1)
end

return Water
