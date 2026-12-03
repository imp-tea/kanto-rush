-- Per-encounter behavior. The same pilot runs for natural sightings and practice.
local Rng=require("src.core.game3.rng")
local P={throwCooldown=2,maxRange=84}
local itemFor={leftshoulder="bait",rightshoulder="rock",triggerright="ball"}
local directions={down={0,1},up={0,-1},left={-1,0},right={1,0}}
-- Meter units are 0..100. Decays and feeding gains are points per second.
local profiles={
  [128]={catchBase=32,fleeBase=26,rockAnger=76,angerDecay=2.6,mealGain=17,interestDecay=1.6,chargeChance=.72},
  [113]={catchBase=24,fleeBase=30,rockAnger=51,angerDecay=5,mealGain=23,interestDecay=1.1,chargeChance=.30},
}
local rageAt,calmAt,mealSeconds=65,52,3
local function clamp(value,low,high) return math.max(low,math.min(high,value)) end
-- Percentages are rounded once and used for both the HUD and the actual rolls.
function P.catchPercent(p)
  return clamp(math.floor(p.profile.catchBase+.50*p.anger-.30*(p.interest-35)+.5),5,95)
end
function P.fleePercent(p)
  return clamp(math.floor(p.profile.fleeBase+.22*p.anger-.26*p.interest+.5),3,75)
end
local function distance(x,y) return math.sqrt(x*x+y*y) end
local function state(p,phase,seconds)
  p.phase,p.remaining=phase,seconds
  p.waypoint=nil
end
local function hint(s,message)
  s.notice,s.noticeUntil=message,s.age+1.6
end
local function resetClock(p)
  p.checkInterval=5+5*Rng.Random()/65535
  p.checkIn=p.checkInterval
end
function P.new(species)
  if not profiles[species] then return end
  return {profile=profiles[species],phase="grazing",anger=0,interest=35,baits={},
    decisionIn=.8,roamIn=1.2,roamX=0,roamY=0,dodgeReady=0,readyAt={},throws={},stealthDistance=0,alerted=false}
end

-- Bake shore boundaries into this land encounter's collision grid before
-- choosing a spawn. Its path and the subsequent trainer/foe use the same walls.
function P.dryGround(stage,world)
  for id in pairs(stage.water) do
    stage.passable[id]=nil
    world.walls[#world.walls+1]={x=(id%stage.columns)*16,y=math.floor(id/stage.columns)*16,w=16,h=16}
  end
end

-- A visible lane with runout behind Red gives the first charge room to pass.
function P.landing(s,sim)
  local w=s.world
  local red,foe=w.actors[1],w.actors[2]
  return function(x,y)
    local dx,dy=red.x-x,red.y-y
    local gap=distance(dx,dy)
    if gap<40 or gap>105 or sim.wallTime(w,x,y,dx,dy,foe.r) then return end
    local ux,uy=dx/gap,dy/gap
    local runout=sim.wallTime(w,red.x,red.y,ux*34,uy*34,foe.r) or 1
    local left=sim.wallTime(w,red.x,red.y,-uy*34,ux*34,red.r) or 1
    local right=sim.wallTime(w,red.x,red.y,uy*34,-ux*34,red.r) or 1
    return math.abs(gap-78)+50*(1-runout)+25*(1-math.max(left,right))
  end
end

-- The cursor lives on the map. Centering the stick leaves it in place.
local function moveCursor(s,sim,dx,dy)
  local a,t=s.world.actors[1],s.safari.pilot.aim
  local vx,vy=t.x+dx-a.x,t.y+dy-a.y
  local length=distance(vx,vy)
  local reach=math.min(length,P.maxRange)
  if length>0 then
    vx,vy=vx/length,vy/length
    local hit=sim.wallTime(s.world,a.x,a.y,vx*reach,vy*reach,1)
    if hit then reach=math.max(0,reach*hit-1) end
  end
  t.x,t.y=a.x+vx*reach,a.y+vy*reach
end

function P.press(s,button,sim)
  local w,p=s.world,s.safari.pilot
  if p.knockedDown or p.pendingCatch or s.hitLag>0 then return end
  local dir=directions[s.safari.facing] or directions.down
  if button=="a" and not p.dash and w.time>=p.dodgeReady then
    local dx,dy=sim.normalize(p.moveX or 0,p.moveY or 0)
    if dx==0 and dy==0 then dx,dy=dir[1],dir[2] end
    p.dash={x=dx,y=dy,left=.20}
    p.dodgeReady=w.time+.75
    p.aim=nil
    return
  end
  local kind=itemFor[button]
  if not kind or p.aim or p.dash or w.time<(p.readyAt[kind] or 0) then return end
  local a=w.actors[1]
  p.aim={button=button,kind=kind,x=a.x+dir[1]*24,y=a.y+dir[2]*24}
  moveCursor(s,sim,0,0)
end

local function alert(s,sim)
  local w,p=s.world,s.safari.pilot
  if p.alerted then return end
  p.alerted=true
  p.alertAt=w.time
  local a,b=w.actors[1],w.actors[2]
  b.facing=sim.facing(a.x-b.x,a.y-b.y,b.facing)
  resetClock(p)
end

local function stealth(s,sim,travel)
  local w,p=s.world,s.safari.pilot
  local a,b=w.actors[1],w.actors[2]
  p.stealthDistance=p.stealthDistance+travel
  while p.stealthDistance>=16 and not p.alerted do
    p.stealthDistance=p.stealthDistance-16
    local dx,dy=a.x-b.x,a.y-b.y
    local gap=distance(dx,dy)
    local near=clamp(1-gap/128,0,1)
    local facing=sim.dirs[b.facing+1]
    local front=gap<1 and 1 or (1+(dx*facing[1]+dy*facing[2])/gap)/2
    local chance=near*(.20+.75*front)
    if p.sneaking then chance=chance*.32 end
    if p.phase=="seeking" or p.phase=="eating" then chance=chance*.35 end
    if chance>0 and not sim.wallTime(w,b.x,b.y,dx,dy,0) and Rng.Random()<chance*65536 then alert(s,sim) end
  end
end

local function flee(s,knockedDown)
  local p=s.safari.pilot
  state(p,"fleeing")
  p.meal=nil
  if knockedDown then
    p.knockedDown=.75
    p.aim,p.dash=nil,nil
    s.world.actors[1].moving=false
    hint(s,"Red was knocked down!")
  end
end

local function checkFlee(s)
  local p=s.safari.pilot
  if not p.alerted or p.phase=="fleeing" then return end
  resetClock(p)
  if Rng.Random()<65536*P.fleePercent(p)/100 then flee(s) end
end

local function release(s,t,reserveBall)
  local w,p=s.world,s.safari.pilot
  local a=w.actors[1]
  p.aim=nil
  if t.kind=="ball" then
    if not reserveBall(s,5) then return end
    checkFlee(s)
  end
  t.fromX,t.fromY,t.age=a.x,a.y,0
  t.duration=.16+distance(t.x-a.x,t.y-a.y)/380
  p.throws[#p.throws+1]=t
  p.readyAt[t.kind]=w.time+P.throwCooldown
  s.audio:cue("capture_throw",a,{gain=.24})
end

function P.release(s,button,reserveBall)
  local p=s.safari.pilot
  local t=p.aim
  if not t or t.button~=button then return end
  if s.clock.rate==0 or s.returnPan or s.outcome then p.aim=nil;return end
  if s.hitLag>0 then t.released=true;return end
  release(s,t,reserveBall)
end

local function move(s,actor,x,y,speed,dt,sim)
  local dx,dy=sim.normalize(x,y)
  actor.moving=(dx~=0 or dy~=0) and speed>0
  if not actor.moving then return 0 end
  actor.facing=sim.facing(dx,dy,actor.facing)
  local ox,oy=actor.x,actor.y
  sim.move(s.world,actor,dx*speed*dt,dy*speed*dt)
  return distance(actor.x-ox,actor.y-oy)
end
local function approach(s,b,goal,speed,stop,dt,sim,ground)
  local dx,dy=goal.x-b.x,goal.y-b.y
  local gap=distance(dx,dy)
  if gap<=stop+.15 then return true end
  local p=s.safari.pilot
  if ground.walkBlocked(s.world,b.x,b.y,dx,dy,b.r,sim) then
    if not p.waypoint or s.world.time>=p.waypoint.at then
      local x,y=ground.waypoint(s.ground,b,goal,s.world,sim)
      p.waypoint={x=x,y=y,at=s.world.time+.24}
    end
    dx,dy=p.waypoint.x-b.x,p.waypoint.y-b.y
  end
  move(s,b,dx,dy,math.min(speed,(gap-stop)/dt),dt,sim)
end
local function affect(s,toss,sim,spent)
  local p=s.safari.pilot
  local b=s.world.actors[2]
  local gap=distance(toss.x-b.x,toss.y-b.y)
  local direct=gap<=b.r+(toss.kind=="ball" and 3 or 0)
  local wasAlert=p.alerted
  if direct then alert(s,sim) end
  if direct and toss.kind~="bait" then
    local rock=toss.kind=="rock"
    local hold=rock and .16 or .14
    s.hitLag=hold
    s.hitFeedback={age=0,duration=hold,power=1,flash=.045}
    s.audio:cue(rock and "safari_rock_hit" or "safari_ball_hit",b,{gain=.46,priority=4})
    p.contact={x=toss.x,y=toss.y,kind=toss.kind,at=s.world.time}
  end
  if toss.kind=="ball" then
    if direct then
      if not wasAlert then checkFlee(s) end
      p.pendingCatch=P.catchPercent(p)/100
      p.aim=nil
    else
      hint(s,"The ball missed!")
      spent(s)
    end
    return
  end
  if toss.kind=="bait" then
    -- A fresh toss does not teleport or restart the meal already being eaten.
    p.baits[#p.baits+1]={x=toss.x,y=toss.y,food=mealSeconds,expires=s.world.time+12}
    if direct then checkFlee(s) end
    return
  end
  local near=clamp(1-(gap-b.r)/60,0,1)
  if near<=0 then return end
  local gain=p.profile.rockAnger*(direct and 1 or .68*near)
  p.anger=math.min(100,p.anger+gain)
  if direct then hint(s,"Direct hit!") end
  if p.anger>=rageAt and not p.raging then
    p.raging=true
    p.decisionIn=.20
    p.meal=nil
    if p.phase=="seeking" or p.phase=="eating" then state(p,"pacing") end
  end
  if direct then checkFlee(s) end
end

local function findMeal(s)
  local p=s.safari.pilot
  local b=s.world.actors[2]
  local nearest,best=nil,math.huge
  for i=#p.baits,1,-1 do
    local bait=p.baits[i]
    if bait.food<=0 or (s.world.time>=bait.expires and not (p.meal==bait and p.phase=="eating")) then
      if p.meal==bait then p.meal=nil end
      table.remove(p.baits,i)
    else
      local d=(b.x-bait.x)^2+(b.y-bait.y)^2
      if d<best then nearest,best=bait,d end
    end
  end
  if p.raging then return end
  if p.phase=="eating" and p.meal then return p.meal end
  return nearest
end

local function roam(s,dt,sim)
  local p=s.safari.pilot
  local b=s.world.actors[2]
  p.roamIn=p.roamIn-dt
  if p.roamIn<=0 then
    local angle=Rng.Random()*2*math.pi/65536
    local idle=not p.raging and Rng.Random()<24000
    p.roamX,p.roamY=0,0
    if not idle then p.roamX,p.roamY=math.cos(angle),math.sin(angle) end
    p.roamIn=.55+Rng.Random()/65536*.8
  end
  local speed=8+.44*p.anger
  local moved=move(s,b,p.roamX,p.roamY,speed,dt,sim)
  if b.moving and moved<speed*dt*.4 then p.roamIn=math.min(p.roamIn,.08) end
end

local function wildBehavior(s,dt,sim,ground)
  local w,p=s.world,s.safari.pilot
  local a,b=w.actors[1],w.actors[2]
  local meal=findMeal(s)
  if p.phase=="pawing" then
    if p.remaining>.25 then
      p.chargeX,p.chargeY=sim.normalize(a.x-b.x,a.y-b.y)
      b.facing=sim.facing(p.chargeX,p.chargeY,b.facing)
    end
    if p.remaining<=0 then
      state(p,"charging",math.min(1.05,(distance(a.x-b.x,a.y-b.y)+36)/158))
    end
    return
  elseif p.phase=="charging" then
    local ox,oy=b.x,b.y
    local traveled=move(s,b,p.chargeX,p.chargeY,158,dt,sim)
    if not p.dash and sim.circleSweep(ox,oy,b.x-ox,b.y-oy,a.x,a.y,b.r+a.r) then
      sim.move(w,a,p.chargeX*7,p.chargeY*7)
      flee(s,true)
    elseif traveled<158*dt*.45 or p.remaining<=0 then
      state(p,"winded",1.2)
      p.decisionIn=1.4
    end
    return
  elseif p.phase=="winded" and p.remaining>0 then
    return
  end

  if meal then
    if p.meal~=meal or (p.phase~="eating" and p.phase~="seeking") then
      p.meal=meal
      state(p,"seeking")
    end
    if p.phase=="seeking" and approach(s,b,meal,33,5,dt,sim,ground) then
      state(p,"eating")
    end
    if p.phase=="eating" then
      local bite=math.min(meal.food,dt)
      meal.food=meal.food-bite
      p.interest=math.min(100,p.interest+p.profile.mealGain*bite)
    end
    return
  end

  local phase=p.raging and "pacing" or "grazing"
  if p.phase~=phase then state(p,phase) end
  if p.raging and p.alerted then
    p.decisionIn=p.decisionIn-dt
    if p.decisionIn<=0 then
      p.decisionIn=1.1+Rng.Random()/65536
      local dx,dy=a.x-b.x,a.y-b.y
      if distance(dx,dy)<=140 and not ground.walkBlocked(w,b.x,b.y,dx,dy,b.r,sim)
          and Rng.Random()<65536*p.profile.chargeChance then
        p.chargeX,p.chargeY=sim.normalize(dx,dy)
        state(p,"pawing",.85)
        return
      end
    end
  end
  roam(s,dt,sim)
end

local function stepEscape(s,dt,sim,ground)
  local p,w=s.safari.pilot,s.world
  local a,b=w.actors[1],w.actors[2]
  local camera=s.lastCamera
  if not camera then return end
  local body=w.library.bodies[tostring(b.species)]
  local left,top=camera.x-s.ground.ox,camera.y-s.ground.oy
  local function offscreen(x,y)
    return x+body.idle_width/2+3<left or x-body.idle_width/2-3>left+camera.width
      or y+5<top or y-body.idle_height-3>top+camera.height
  end
  local function escaped()
    p.escaped=true
    s.outcome=s.safari.balls==0 and "no_safari_balls" or "run"
    s.resultText=s.enemyName.." fled!"
  end
  if offscreen(b.x,b.y) then escaped();return end
  if not p.escapePath or (w.time>=p.planAfter and
      (#p.escapePath==0 or distance(a.x-p.planX,a.y-p.planY)>32
      or p.planWidth~=camera.width or p.planHeight~=camera.height)) then
    p.escapePath=ground.escapePath(s.ground,w,b,a,sim,offscreen)
    p.planAfter,p.planX,p.planY=w.time+1,a.x,a.y
    p.planWidth,p.planHeight=camera.width,camera.height
  end
  local path=p.escapePath
  local nextTile=path[#path]
  if nextTile then
    local dx,dy=nextTile.x-b.x,nextTile.y-b.y
    local gap=distance(dx,dy)
    local travel=math.min(79*dt,gap)
    local moved=move(s,b,dx,dy,travel/dt,dt,sim)
    if gap-moved<.1 then path[#path]=nil
    elseif moved<travel*.45 then p.escapePath={} end
    if offscreen(b.x,b.y) then escaped() end
  end
end

function P.update(s,input,dt,sim,ground,resolve,spent)
  local p,w=s.safari.pilot,s.world
  local a,b=w.actors[1],w.actors[2]
  if p.pendingCatch then
    local chance=p.pendingCatch
    p.pendingCatch,p.contact=nil,nil
    resolve(s,5,chance)
    return
  end
  w.time=w.time+dt
  a.age,b.age=a.age+dt,b.age+dt
  p.moveX,p.moveY=input.mx,input.my
  if p.alerted and p.phase~="fleeing" then p.checkIn=p.checkIn-dt end
  local x,y=a.x,a.y
  p.sneaking=s.held.triggerleft and not p.dash and not p.knockedDown
  if p.knockedDown then
    p.knockedDown=p.knockedDown-dt
    if p.knockedDown<=0 then p.knockedDown=nil end
  elseif p.dash then
    local dash=p.dash
    move(s,a,dash.x,dash.y,178,math.min(dt,dash.left),sim)
    dash.left=dash.left-dt
    if dash.left<=0 then p.dash=nil end
  else
    move(s,a,input.mx,input.my,a.speed*(p.sneaking and .45 or 1),dt,sim)
  end
  if not p.alerted then stealth(s,sim,distance(a.x-x,a.y-y)) end
  local fx,fy=a.x-x,a.y-y
  if p.aim then
    local t=p.aim
    local stick=distance(input.cursorX,input.cursorY)
    local speed=140*clamp((stick-.18)/.82,0,1)
    local scale=stick>0 and speed*dt/stick or 0
    if not t.released and s.held[t.button] then moveCursor(s,sim,input.cursorX*scale,input.cursorY*scale) end
    fx,fy=t.x-a.x,t.y-a.y
    if t.released or not s.held[t.button] then release(s,t,resolve) end
  end
  s.safari.facing=ground.facing(fx,fy,s.safari.facing)
  p.anger=math.max(0,p.anger-p.profile.angerDecay*dt)
  if p.raging and p.anger<=calmAt then p.raging=false end
  if p.phase~="eating" then p.interest=math.max(0,p.interest-p.profile.interestDecay*dt) end
  local i=1
  while i<=#p.throws do
    local t=p.throws[i]
    t.age=t.age+dt
    if t.age>=t.duration then
      table.remove(p.throws,i)
      affect(s,t,sim,spent)
      if s.hitLag>0 or s.outcome then return end
    else
      i=i+1
    end
  end
  b.moving=false
  if p.phase=="fleeing" then stepEscape(s,dt,sim,ground);return end
  if p.alertAt and w.time-p.alertAt<.35 then return end
  if p.remaining then p.remaining=p.remaining-dt end
  wildBehavior(s,dt,sim,ground)
  if p.alerted and p.phase~="fleeing" and p.checkIn<=1e-8 then checkFlee(s) end
end
-- Four independent shake checks preserve the requested overall catch chance.
function P.roll(chance,random)
  local threshold=65536*chance^.25
  for i=0,3 do if random()>=threshold then return false,i end end
  return true,4
end
return P
