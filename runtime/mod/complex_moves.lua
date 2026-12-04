-- Stateful move payloads. Temporary recipes are battle-owned; persistent
-- loadouts and the extracted recipe catalog are never rewritten.
local Types=require('src.core.game3.battle.types')
local Moves=require('src.core.game3.battle.moves')
return function(K,Finishers,Loadout,nativeMove)
 local S,B=K.sim,K.behaviors
 local N={}
 local function clone(t)
  if type(t)~='table'then return t end
  local out={};for k,v in pairs(t)do if k~='_arena'then out[k]=clone(v)end end;return out
 end
 local function active(w,a)return a and a.hp>0 and not a.withdrawn and w.actors[a.id]==a end
 function N.ghost(a)return a.battler and (a.battler.type1==Types.ID.GHOST or a.battler.type2==Types.ID.GHOST)end
 function N.target(w,a,range)
  local b=S.lockedTarget(w,a)or S.target(w,a)
  if not active(w,b)or not B.trackable(b)then return end
  local dx,dy=b.x+b.hurtX-a.x-a.emitterX,b.y+b.hurtY-a.y-a.emitterY
  if dx*dx+dy*dy<=range*range and not S.wallTime(w,a.x+a.emitterX,a.y+a.emitterY,dx,dy,0,-a.emitterY)then return b end
 end
 function N.copyable(r)return r and not r.borrowedFrom and Finishers.copyable(r)end
 -- The expanded species catalog is immutable between encounters. Temporary Mimic
 -- aliases never qualify, so each library needs only one Metronome scan.
 local pools=setmetatable({}, {__mode='k'})
 function N.pool(w)
  if pools[w.library] then return pools[w.library] end
  local unique={}
  local keys={};for key in pairs(w.library.moves)do keys[#keys+1]=key end;table.sort(keys)
  for _,key in ipairs(keys)do
   local r=w.library.moves[key]
   if not r.labOnly and N.copyable(r)then
    local power=Moves.get(nativeMove(r)).power or 0
    local name=r.id:match(':([^:]+)$')
    if power>=40 and power<=80 and not unique[name]then unique[name]=key end
   end
  end
  local pool={};for _,key in pairs(unique)do pool[#pool+1]=key end;table.sort(pool);pools[w.library]=pool;return pool
 end
 function N.restore(a)
  local m=a.mimic
  if m then for _,slot in ipairs(m.slots)do if a.moves[slot]==m.alias then a.moves[slot]=m.original end end end
  a.mimic=nil
 end
 function N.leave(a)
  a.teleportTurn=nil;a.teleportLockUntil=nil;a.suspendedLock=nil
  N.restore(a);a.stockpile=0;a.teleport=nil;a.statuses.curse_boost=nil;a.statuses.haunted=nil
 end
 function N.clear(s)
  local w=s.world
  for _,a in pairs(s.fighters or {})do N.leave(a)end
  for _,a in ipairs(w.actors)do N.leave(a)end
  for key in pairs(w.borrowedRecipes or {})do w.library.moves[key]=nil end
  w.borrowedRecipes={};w.futureStrikes={}
 end
 function N.reason(w,a,key,ownOnly)
  local r=w.library.moves[key];local t=B.config(r);local rev=t.revision
  if r.borrowedFrom then
   if not a.mimic or a.mimic.alias~=key then return 'Copy expired' end
  elseif rev=='stock_store'then
   if (a.stockpile or 0)>=3 then return 'Stockpile is full' end
  elseif rev=='stock_spit' or rev=='stock_heal'then
   if (a.stockpile or 0)==0 then return 'Stockpile first' end
   if rev=='stock_heal'and a.hp>=a.maxHP then return 'HP is full' end
  elseif rev=='teleport'then
   if B.blocked(a,'move')or a.statuses.bound or a.statuses.binding then return 'Cannot teleport while bound' end
  elseif rev=='mimic'then
   if a.mimic then return 'Already borrowing a move' end
   if not ownOnly then
    local b=N.target(w,a,96)
    if not b or not N.copyable(w.library.moves[b.lastReleasedMove])then return 'No direct attack to copy' end
   end
  elseif rev=='curse'and N.ghost(a)then
   if a.hp<=math.ceil(a.maxHP*.2)then return 'Not enough HP to curse' end
   if ownOnly then return end
   local b=N.target(w,a,42)
   if not b then return 'No foe in curse range' end
   if b.statuses.haunted then return 'Foe is already cursed' end
  elseif rev=='metronome'and #w.metronomePool==0 then return 'No supported attacks' end
 end
 local function borrow(w,a,c,source)
  local original=w.library.moves[c.key];local r=clone(source)
  w.nextBorrow=(w.nextBorrow or 0)+1
  local alias=string.format('%03d:MOVE_MIMIC_COPY_%d',a.species,w.nextBorrow)
  r.borrowedFrom=source.id;r.body_clip=original.body_clip;r.charge_body_clip=nil;r.sprite_fit=nil
  r.release_events=clone(original.release_events);r.field_description='Temporary Mimic: '..source.name
  for _,scope in ipairs({'adaptation','tuning','behavior','presentation'})do
   r[scope]=r[scope]or {};r[scope].species=nil;r[scope].body_speed=nil;r[scope].charge_seconds=nil
   r[scope].release_delay=nil;r[scope].body_stationary=nil;r[scope].precast=nil
  end
  r.adaptation.species=a.species;r.tuning.species=a.species
  r.adaptation.body_stationary=true;r.tuning.body_stationary=true
  w.library.moves[alias]=r;w.borrowedRecipes[alias]=true
  local slots={}
  for slot,key in pairs(a.moves)do if key==c.key then slots[1]=slot;break end end
  if not slots[1]then w.library.moves[alias]=nil;w.borrowedRecipes[alias]=nil;return end
  a.mimic={alias=alias,original=c.key,source=source.id,remaining=8,slots=slots}
  a.moves[slots[1]]=alias;a.cooldowns[alias]=0
 end
 function N.launch(w,a,c,key)
  local r=w.library.moves[key];local t=B.config(r)
  local copy={id=c.id,key=key,age=0,release=0,facing=c.facing,dx=c.dx,dy=c.dy,mirrored=true,hit={}}
  c.copyCast=copy
  B.release(w,a,copy,r,S)
  if t.kind=='beam'then
   local x,y=a.x+a.emitterX,a.y+a.emitterY
   local wall=S.wallTime(w,x,y,c.dx*t.range,c.dy*t.range,t.radius,-a.emitterY)
   for _,b in ipairs(w.actors)do if b.id~=a.id and active(w,b)then
    local hit=S.circleSweep(x,y,c.dx*t.range,c.dy*t.range,b.x+b.hurtX,b.y+b.hurtY,b.hurtRadius+t.radius)
    if hit and(not wall or hit<wall)then S.hit(w,a,b,r,b.x+b.hurtX,b.y+b.hurtY,copy)end
   end end
  elseif (t.hit_count or 1)>1 then
   w.mirrorVolleys[#w.mirrorVolleys+1]={owner=a,cast=copy,recipe=r,age=0,shots=1}
  end
 end
 function N.attach(s,ground)
  local w=s.world;w.futureStrikes={};w.borrowedRecipes={};w.metronomePool=N.pool(w)
  w.copyableMove=N.copyable;w.ghostActor=N.ghost
  w.moveUnavailable=function(a,key,ownOnly)return N.reason(w,a,key,ownOnly)end
  local can=w.canAttack
  w.canAttack=function(a,key,ownOnly)
   local reason=N.reason(w,a,key,ownOnly)
   if reason then
    if a.id==1 then s.notice,s.noticeUntil=reason,s.age+1.5 end
    return false
   end
   return not can or can(a,key,ownOnly)
  end
  local start=w.onAttackStarted
  w.onAttackStarted=function(a,c,r)
   if start then start(a,c,r)end
   local t=B.config(r)
   if r.borrowedFrom then c.damageScale=.8 end
   if t.revision=='teleport' then w.oContactMoves.retell(w,a,c,r,.08) end
   if t.revision=='metronome'then
    c.echoKey=w.metronomePool[math.min(#w.metronomePool,math.floor(B.random(w)*#w.metronomePool)+1)]
    c.release=math.max(c.release,.5);c.bodyEnd=math.max(c.bodyEnd,c.release+t.recovery)
   elseif t.revision=='mimic'then
    local b=N.target(w,a,96);c.mimicTarget=b;c.mimicSource=b and b.lastReleasedMove
   elseif t.revision=='future'then
    local x,y=a.x+a.emitterX,a.y+a.emitterY
    local gx,gy=c.groundX+a.emitterX,c.groundY+a.emitterY
    local wall=S.wallTime(w,x,y,gx-x,gy-y,0,-a.emitterY)
    if wall then gx,gy=x+(gx-x)*math.max(0,wall-.001),y+(gy-y)*math.max(0,wall-.001)end
    c.futureX,c.futureY=gx,gy
   end
  end
  local before=w.beforeActorStep
  w.beforeActorStep=function(a,input,dt)
   if before then before(a,input,dt)end
   local c=a.attack
   if c and c.echoKey and not c.released then
    local b=not a.tacticalControlled and S.lockedTarget(w,a);local dx,dy
    if not a.tacticalControlled and not a.manualAim and b then dx,dy=b.x+b.hurtX-a.x-a.emitterX,b.y+b.hurtY-a.y-a.emitterY
    elseif input.aimx then dx,dy=input.aimx-a.x-a.emitterX,input.aimy-a.y-a.emitterY end
    if dx and(dx~=0 or dy~=0)then c.dx,c.dy=S.aimDirection(a,dx,dy);c.facing=S.facing(c.dx,c.dy);a.facing=c.facing end
   end
  end
  local release=w.releaseRevision
  w.releaseRevision=function(a,c,r)
   local t=B.config(r);local rev=t.revision
   if rev=='metronome'then
    S.effect(w,t.impact,a.x+a.hurtX,a.y+a.hurtY,c.facing);N.launch(w,a,c,c.echoKey);return true
   elseif rev=='mimic'then
    local b=N.target(w,a,96);local source=w.library.moves[c.mimicSource]
    if b==c.mimicTarget and N.copyable(source)then borrow(w,a,c,source);S.effect(w,t.impact,a.x+a.hurtX,a.y+a.hurtY,c.facing)end
    return true
   elseif rev=='future'then
    w.futureStrikes[#w.futureStrikes+1]={owner=a,cast=c,recipe=r,x=c.futureX,y=c.futureY,emitterY=a.emitterY,age=0,delay=1.2,radius=t.radius}
    return true
   elseif rev=='teleport'then
    if not B.blocked(a,'move')and not a.statuses.bound and not a.statuses.binding then
     local oldX,oldY=a.x,a.y
     if c.blinkDX~=0 or c.blinkDY~=0 then
      S.sweepBody(w,a,45*c.blinkDX,45*c.blinkDY,true)
     else
      a.x,a.y=ground.teleportLanding(s.ground,w,a,S.target(w,a),S,s.lastCamera,B.random)
     end
     if (a.x-oldX)^2+(a.y-oldY)^2>.01 then
      S.effect(w,t.impact,oldX,oldY,c.facing)
      a.teleport={remaining=.10,effect=t.impact,facing=c.facing}
      a.invulnerable=math.max(a.invulnerable,.10)
      a.teleportLockUntil=w.time+.50
      for _,observer in ipairs(w.actors) do
       if S.hostile(observer,a) and observer.hp>0 and not observer.withdrawn then
        S.lockedTarget(w,observer)
        if observer.id~=1 and a.id==1 then
         observer.teleportTurn={target=a,battler=a.battler,start=w.time,x=oldX+a.hurtX,y=oldY+a.hurtY}
        end
       end
      end
     end
     c.bodyEnd=c.age+t.recovery
    end
    return true
   elseif rev=='curse'then
    if N.ghost(a)then
     local b=N.target(w,a,42);local hp=math.ceil(a.maxHP*.2)
     if b and S.castCanHit(b,c.id) and a.hp>hp and B.status(b,{status='haunted',status_duration=4},w,a)then
      b.statuses.haunted.sourceActor=a;a.hp=a.hp-hp
      if a.onHealthChange then a.onHealthChange(a,-hp)end
      S.effect(w,22,b.x+b.hurtX,b.y+b.hurtY,c.facing,b)
     end
    else B.status(a,{status='curse_boost',status_duration=8,status_multiplier=.75},w,a);S.effect(w,22,a.x,a.y,c.facing)end
    return true
   elseif rev=='stock_store'then
    a.stockpile=math.min(3,(a.stockpile or 0)+1);S.effect(w,t.impact,a.x+a.hurtX,a.y+a.hurtY,c.facing);return true
   elseif rev=='stock_heal'then
    local n=a.stockpile or 0
    if n>0 and a.hp<a.maxHP then
     a.stockpile=0;B.heal(a,a.maxHP*({.12,.24,.4})[n]);S.effect(w,t.impact,a.x+a.hurtX,a.y+a.hurtY,c.facing)
    end
    return true
   elseif rev=='stock_spit'then
    c.stockCount=a.stockpile or 0
    if c.stockCount==0 then return true end
    a.stockpile=0 -- Generic projectile delivery below; spend even on a miss.
   end
   return release and release(a,c,r)
  end
  local step=w.stepRevisions
  w.stepRevisions=function(dt)
   if step then step(dt)end
   for _,a in ipairs(w.actors)do
    if a.mimic then
     a.mimic.remaining=a.mimic.remaining-dt
     if a.mimic.remaining<=0 or not active(w,a)then N.restore(a)end
    end
    if a.teleport then
     local v=a.teleport;v.remaining=v.remaining-dt
     if v.remaining<=0 then a.teleport=nil;S.effect(w,v.effect,a.x,a.y,v.facing)end
    end
   end
   for i=#w.futureStrikes,1,-1 do
    local f=w.futureStrikes[i];f.age=f.age+dt
    if w.winner or not active(w,f.owner)or f.age>f.delay+.2 then table.remove(w.futureStrikes,i)
    elseif f.age>=f.delay and not f.resolved then
     f.resolved=true;S.effect(w,B.config(f.recipe).impact,f.x,f.y,f.cast.facing)
     for _,b in ipairs(w.actors)do if b.id~=f.owner.id and active(w,b)then
      local x,y=b.x+b.hurtX,b.y+b.hurtY
      if (x-f.x)^2+(y-f.y)^2<=(f.radius+b.hurtRadius)^2 and not S.wallTime(w,f.x,f.y,x-f.x,y-f.y,0,-f.emitterY)then
       S.hit(w,f.owner,b,f.recipe,x,y,f.cast)
      end
     end end
    end
   end
  end
 end
 local colors={FIRE={1,.48,.18},WATER={.3,.75,1},GRASS={.5,1,.35},ELECTRIC={1,1,.3},PSYCHIC={1,.4,.85},
  GHOST={.7,.5,1},ICE={.65,1,1},ROCK={.8,.65,.4},POISON={.8,.4,1}}
 function N.drawActor(w,a,x,y)
  local g=love.graphics;local c=a.attack
  if c and c.echoKey and not c.released then
   local color=colors[w.library.moves[c.echoKey].move_type]or{1,.95,.7}
   g.setColor(color[1],color[2],color[3],.8);g.circle('line',x,y+a.hurtY,8+2*math.sin(c.age*18))
  end
  for i=1,a.stockpile or 0 do
   local angle=w.time*2+(i-1)*math.pi*2/3
   local px,py=math.floor(x+math.cos(angle)*11),math.floor(y+a.hurtY+math.sin(angle)*5)
   g.setColor(.9,.7,.25,.95);g.rectangle('fill',px-2,py-1,5,3);g.rectangle('fill',px-1,py-2,3,5)
   g.setColor(1,1,.8,1);g.rectangle('fill',px,py,1,1)
  end
  if a.statuses.haunted then
   g.setColor(.7,.35,1,.65);g.ellipse('line',x,y,9+math.sin(w.time*6),3)
  end
 end
 function N.drawFuture(f,x,y)
  local g=love.graphics;local fraction=math.min(1,f.age/f.delay)
  g.setColor(.8,.45,1,f.resolved and .85*(1-(f.age-f.delay)/.2)or .3+.25*fraction)
  g.setLineWidth(f.resolved and 2 or 1);g.circle('line',x,y,f.radius)
  if f.resolved then g.circle('line',x,y,f.radius*(f.age-f.delay)/.2)
  else
   g.circle('line',x,y,3+(f.radius-3)*(1-fraction))
   g.line(x-3,y,x+3,y);g.line(x,y-3,x,y+3)
  end
 end
 function N.orb(p,x,y)
  local g=love.graphics;local n=p.attack.stockCount or 1;local radius=2+n
  g.setColor(.7,.5,.85,.4);g.circle('fill',x,y,radius+1)
  g.setColor(1,.85,.5,1);g.circle('fill',x,y,radius)
  g.setColor(1,1,.85,1);g.rectangle('fill',math.floor(x)-1,math.floor(y)-1,2,2)
 end
 return N
end
