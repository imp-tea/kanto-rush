-- Decoys, throws, weather and committed combinations use the shared combat clock.
return function(K)
 local S,B,Shapes=K.sim,K.behaviors,K.combat_shapes
 local T={}
 local function active(w,a)return a.hp>0 and not a.withdrawn and w.actors[a.id]==a end
 local function fx(w,t)t.age=0;w.trickFX[#w.trickFX+1]=t end
 function T.clear(w)
  for _,t in ipairs(w.tosses or {})do if t.target.toss==t then t.target.toss=nil end end
  w.tosses={};w.trickFX={};w.thrashCasts={};w.weather=nil
  for _,a in ipairs(w.actors)do a.statuses.decoy=nil;a.statuses.swagger=nil;a.decoyHistory=nil end
 end
 function T.copies(w,a)
  if not a.statuses.decoy then return {}end
  local result={};local history=a.decoyHistory or {}
  for i=1,(a.statuses.decoy.copies or 2) do
   local chosen=history[1]
   for _,p in ipairs(history)do if p.time<=w.time-i*.15 then chosen=p else break end end
   local p=chosen or {x=a.x,y=a.y,facing=a.facing,age=0,moving=false}
   local x,y=p.x,p.y
   if (x-a.x)^2+(y-a.y)^2<9 then
    local dir=S.dirs[a.facing+1];local side=i==1 and -1 or 1
    x,y=a.x-dir[2]*side*12,a.y+dir[1]*side*12
   end
   result[i]={x=x,y=y,facing=p.facing,age=p.age,moving=p.moving,species=a.species}
  end
  return result
 end
 function T.attach(s)
  local w=s.world;w.tosses={};w.trickFX={};w.thrashCasts={}
  local start=w.onAttackStarted
  w.onAttackStarted=function(a,c,r)
   if start then start(a,c,r)end
   if B.config(r).revision=='thrash' then w.thrashCasts[a]=c;c.thrashTurn=0 end
  end
  local release=w.releaseRevision
  w.releaseRevision=function(a,c,r)
   local t=B.config(r)
   if t.revision=='rain' then
    w.weather={name='rain',remaining=10,duration=10};S.event(w,'self',a,'Rain Dance');return true
   elseif t.revision=='decoy' then
    B.status(a,t,w,a);a.statuses.decoy.copies=2;a.decoyHistory={};S.event(w,'self',a,'Double Team');return true
   elseif t.revision=='silver' then
    fx(w,{kind='silver',x=a.x+a.emitterX,y=a.y,range=t.range,duration=.4})
   end
   return release and release(a,c,r)
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,ok)
   if status then status(a,b,r,c,ok)end
   if ok and B.config(r).revision=='swagger' and b.statuses.confuse then
    b.statuses.swagger={remaining=b.statuses.confuse.remaining,elapsed=0,ticks=0}
   end
  end
  local validate=w.validateStatus
  w.validateStatus=function(a,key,value)
   if key=='swagger' then return active(w,a) and a.statuses.confuse~=nil end
   return not validate or validate(a,key,value)
  end
  local damage=w.contactDamage
  w.contactDamage=function(a,b,r,c,shot,count,contact)
   local hp=damage(a,b,r,c,shot,count,contact)
   if not r.adaptation then r=w.library.moves[r.id] or r end
   local t=B.config(r)
   if hp and hp>0 and w.weather and w.weather.name=='rain' and not t.damage_mode then
    if r.move_type=='WATER' then hp=math.max(1,math.floor(hp*1.25))
    elseif r.move_type=='FIRE' then hp=math.max(1,math.floor(hp*.8))end
   end
   return hp
  end
  local after=w.afterHit
  w.afterHit=function(a,b,r,c,amount,shot)
   if after then after(a,b,r,c,amount,shot)end
   local t=B.config(r)
   if t.revision=='silver' and amount>0 and not c.silverBoost then
    local dx,dy=b.x+b.hurtX-a.x-a.emitterX,b.y+b.hurtY-a.y-a.emitterY
    if dx*dx+dy*dy>=(t.range*.5)^2 then
     c.silverBoost=true;B.status(a,{status='haste',status_duration=6,status_multiplier=1.2},w,a)
     fx(w,{kind='silver_return',x=b.x+b.hurtX,y=b.y+b.hurtY,target=a,duration=.35})
    end
   end
  end
  local defer=w.deferHit
  w.deferHit=function(a,b,r,c,amount)
   local decoy=b.statuses.decoy
   local utility=amount==0 and w.decoyUtilityContact and w.decoyUtilityContact(a,b,r,c)
   if (amount>0 or utility) and decoy then
    local copies=decoy.copies or 2
    if B.roll(w,copies/(copies+1)) then
     local copy=T.copies(w,b)[copies]
     decoy.copies=copies-1
     if decoy.copies==0 then b.statuses.decoy=nil;b.decoyHistory=nil end
     -- Hydro's fan is one logical hit, even when a copy takes it. Its
     -- remaining cosmetic particles must not reroll against the real body.
     if B.config(r).revision=='hydro' then c.hydroHits=c.hydroHits or {};c.hydroHits[b]=true end
     fx(w,{kind='decoy',x=copy.x,y=copy.y+b.hurtY,duration=.25})
     S.event(w,'blocked',b,'Decoy!',copy.x,copy.y)
     return true
    end
   end
   local tune=B.config(r)
   if (tune.revision~='toss' and not c.vitalThrowDistance) or S.startupArmored(w,b) or (b.attack and b.statuses.withdraw and b.attack==b.statuses.withdraw.cast) then return defer and defer(a,b,r,c,amount)end
   if b.toss then return true end
   local t={owner=a,target=b,recipe=r,cast=c,damage=amount,age=0,duration=tune.throw_seconds or .22,dx=c.dx,dy=c.dy,distance=c.vitalThrowDistance or B.pushDistance(45)}
   if w.physicalPush then t.distance=w.physicalPush(a,r,c,t.distance) end
   b.toss=t;B.interrupt(b);b.dodge=nil;b.knockback=nil
   w.tosses[#w.tosses+1]=t;return true
  end
  local before=w.beforeActorStep
  w.beforeActorStep=function(a,input,dt)
   if before then before(a,input,dt)end
   if a.toss then a.knockback=nil end
   local c=a.attack
   if c and B.config(w.library.moves[c.key]).revision=='thrash' then
    local pulse=math.floor((c.age+dt-c.release)/.28)
    if pulse>0 and pulse<3 and pulse>(c.thrashTurn or 0) then
     c.thrashTurn=pulse
     local foe=not a.tacticalControlled and S.target(w,a);local x,y
     if a.tacticalControlled or a.manualAim or a.id==1 and not a.lockTarget then
      if input.aimx then x,y=input.aimx-a.x-a.emitterX,input.aimy-a.y-a.emitterY end
     elseif B.trackable(foe)then x,y=foe.x+foe.hurtX-a.x-a.emitterX,foe.y+foe.hurtY-a.y-a.emitterY end
     if x then x,y=S.aimDirection(a,x,y);c.dx,c.dy=Shapes.turn(c.dx,c.dy,x,y,math.rad(B.config(w.library.moves[c.key]).turn_degrees or 20));c.facing=S.facing(c.dx,c.dy);a.facing=c.facing end
    end
   end
  end
  local step=w.stepRevisions
  w.stepRevisions=function(dt)
   if step then step(dt)end
   if w.winner then return end
   for _,a in ipairs(w.actors)do
    if a.statuses.decoy then
     local h=a.decoyHistory or {};a.decoyHistory=h
     h[#h+1]={time=w.time,x=a.x,y=a.y,facing=a.facing,age=a.age,moving=a.moving}
     while #h>1 and h[2].time<w.time-.32 do table.remove(h,1)end
    else a.decoyHistory=nil end
   end
   for a,c in pairs(w.thrashCasts)do
    if not active(w,a)then w.thrashCasts[a]=nil
    elseif a.attack~=c or c.age>=c.release+.56+.15 then
     B.status(a,{status='confuse',status_duration=B.config(w.library.moves[c.key]).status_duration or 1.25},w,a);w.thrashCasts[a]=nil
    end
   end
   for i=#w.tosses,1,-1 do
    local t=w.tosses[i];local b=t.target
    if not active(w,b) or not S.castCanHit(b,t.cast.id) or b.toss~=t then if b.toss==t then b.toss=nil end;table.remove(w.tosses,i)
    else
     local used=math.min(dt,t.duration-t.age);t.age=t.age+used
     if not t.stopped then t.stopped=S.sweepBody(w,b,t.dx*t.distance*used/t.duration,t.dy*t.distance*used/t.duration,false)end
     if t.age>=t.duration-1e-8 then
      b.toss=nil;table.remove(w.tosses,i)
      local amount=math.min(b.hp,t.damage)
      if w.revivalProtected and w.revivalProtected(b) then amount=0 end
      if b.statuses.endure then amount=math.min(amount,math.max(0,b.hp-1))end
      if amount>0 and w.guardDirectDamage then amount=math.min(amount,w.guardDirectDamage(b,t.damage,t.owner,t.recipe,t.cast)) end
      if amount>0 and w.heldSurvival then amount=w.heldSurvival(b,t.cast,amount) end
      if amount>0 then
       local tune=B.config(t.recipe)
       b.hp=b.hp-amount;b.hurt=math.max(w.rules.combat.hurt_seconds,tune.hit_stun or 0)
       if t.stopped=="wall" and tune.wall_stun then
        b.hurt=b.hurt+tune.wall_stun
        t.cast.wallLanding=true
       end
       b.invulnerable=w.rules.combat.invulnerability_seconds
       -- Resolve the slam at the collision-limited landing point. Only the
       -- thrown fighter takes damage, even when several bodies are nearby.
       if tune.landing_radius and w.hitAreaObstacles then
        w.hitAreaObstacles(b.x,b.y,tune.landing_radius,t.recipe,t.cast)
       end
       b.age=0;B.wakeOnHit(b);b.statuses.freeze=nil
       B.confusionHit(b,t.cast,b.statuses.confuse)
       if b.onHealthChange then b.onHealthChange(b,-amount,t.cast)end
       if w.onDamageHit then w.onDamageHit(b,t.cast,amount,t.recipe,false)end
       if w.afterHit then w.afterHit(t.owner,b,t.recipe,t.cast,amount,1)end
       if w.checkHeldItems then w.checkHeldItems(b);w.checkHeldItems(t.owner) end
      end
      local effect=S.effect(w,237,b.x+b.hurtX,b.y+b.hurtY,t.cast.facing)
      if effect then effect.impactKey=t.cast.key end
      S.event(w,'hit',t.owner,t.recipe.name..'  -'..amount,b.x,b.y-20);S.finishRound(w)
     end
    end
   end
   for i=#w.trickFX,1,-1 do local f=w.trickFX[i];f.age=f.age+dt;if f.age>=f.duration then table.remove(w.trickFX,i)end end
  end
 end
 function T.drawFX(f,x,y)
  local g=love.graphics;local t=f.age/f.duration
  if f.kind=='silver_return' then
   local dx,dy=f.target.x+f.target.hurtX-f.x,f.target.y+f.target.hurtY-f.y
   for side=-1,1,2 do g.setColor(.85,1,1,1-t*.5);g.rectangle('fill',math.floor(x+dx*t-side*3*math.sin(t*math.pi)),math.floor(y+dy*t),2,2)end
  else
   local radius=f.kind=='silver' and f.range*(.3+.7*t) or 3+8*t
   g.setColor(.72,.91,1,(1-t)*.8);g.setLineWidth(1);g.circle('line',x,y,radius)
   if f.kind=='silver' then for n=1,18 do local angle=n*math.pi/9+t*2
    g.setColor(.9,1,1,1-t);g.rectangle('fill',math.floor(x+math.cos(angle)*radius),math.floor(y+math.sin(angle)*radius),2,1)
   end end
  end
 end
 function T.rain(w,x,y,left,top,width,height)
  local g=love.graphics;local weather=w.weather;if not weather or weather.name~='rain' then return end
  local time=weather.duration-weather.remaining
  left,top,width,height=left or 0,top or 0,width or w.w,height or w.h
  for i=1,75 do
   local px=(i*79-time*24-left)%width;local py=(i*47+time*150-top)%height;local alpha=.38
   for _,a in ipairs(w.actors)do if (px+left-a.x)^2+(py+top-a.y-a.hurtY)^2<20^2 then alpha=.15 end end
   g.setColor(.65,.85,1,alpha);g.line(math.floor(x+px),math.floor(y+py),math.floor(x+px-2),math.floor(y+py+5))
  end
 end
 function T.solar(beam,x,y)
  local g=love.graphics;local power=beam.attack.solarPower or 0
  local alpha=math.min(1,(beam.duration-beam.age)/.1);local dx,dy=beam.dx*beam.length,beam.dy*beam.length
  g.setColor(.3,1,.35,.45*alpha);g.setLineWidth(8+4*power);g.line(x,y,x+dx,y+dy)
  g.setColor(.8,1,.45,.85*alpha);g.setLineWidth(4+2*power);g.line(x,y,x+dx,y+dy)
  g.setColor(1,1,.9,alpha);g.setLineWidth(1+2*power);g.line(x,y,x+dx,y+dy)
 end
 return T
end
