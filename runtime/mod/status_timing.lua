-- Q: battle-owned timing, volley modifiers and timed status fields.
return function(K)
 local S,B,Shapes=K.sim,K.behaviors,K.combat_shapes
 local Q={}
 local function active(w,a)return a and a.hp>0 and not a.withdrawn and w.actors[a.id]==a end
 function Q.damaging(w,r,c)
  local copied=c and (c.echoKey or c.mirror and c.mirror.key)
  if copied then r=w.library.moves[copied] or r end
  local t=B.config(r);return not t.no_damage and (t.damage or 0)>0 and t.kind~='self'
 end
 function Q.addStartup(a,c,r,seconds,id)
  assert(type(id)=='string' and type(seconds)=='number' and seconds>=0)
  c.qStartupModifiers=c.qStartupModifiers or {}
  if c.qStartupModifiers[id]then return false end
  c.qStartupModifiers[id]=seconds;c.qStartupDelay=(c.qStartupDelay or 0)+seconds
  c.release=c.release+seconds;c.bodyStart=(c.bodyStart or 0)+seconds
  c.bodyEnd=(c.bodyEnd or 0)+seconds
  return true
 end
 function Q.addDirection(c,id,degrees)
  assert(type(id)=='string' and type(degrees)=='number')
  c.qDirectionModifiers=c.qDirectionModifiers or {}
  if c.qDirectionModifiers[id]then return false end
  c.qDirectionModifiers[id]=degrees;c.qVolleyDegrees=(c.qVolleyDegrees or 0)+degrees
  return true
 end
 function Q.leave(w,a)
  if not a then return end
  for _,key in ipairs({'q_attract','q_kinesis','yawn'})do a.statuses[key]=nil end
  -- Fang's toxin is a battle ailment, never a persistent native condition.
  if a.statuses.toxic and a.statuses.toxic.qFang then a.statuses.toxic=nil end
  for i=#(w.qSporePatches or {}),1,-1 do
   local p=w.qSporePatches[i]
   if p.owner==a then table.remove(w.qSporePatches,i)else p.exposure[a]=nil;p.attempted[a]=nil end
  end
 end
 function Q.clear(s)
  local w=s.world
  for _,a in pairs(s.fighters or {})do Q.leave(w,a)end
  for _,a in ipairs(w.actors)do Q.leave(w,a)end
  w.qSporePatches={}
 end
 local function lane(w,a,c,r)
  local t=B.config(r);local x,y=a.x+a.emitterX,a.y+a.emitterY
  local wall=S.wallTime(w,x,y,c.dx*t.range,c.dy*t.range,t.radius,-a.emitterY)
  for _,b in ipairs(w.actors)do if b~=a and active(w,b)and B.trackable(b)then
   local tx,ty=b.x+b.hurtX,b.y+b.hurtY
   local hit=S.circleSweep(x,y,c.dx*t.range,c.dy*t.range,tx,ty,t.radius+b.hurtRadius)
   if hit and(not wall or hit<wall)then S.hit(w,a,b,r,tx,ty,c)end
  end end
 end
 function Q.attach(s)
  local w=s.world;w.qSporePatches={}
  w.addCastStartupDelay=Q.addStartup;w.addVolleyDirection=Q.addDirection
  w.humanManualAim=function(a)
   if a.id~=1 or a.aiControlled then return false end
   local keys=s.keys or {};local x=(s.rx or 0)+(keys.l and 1 or 0)-(keys.j and 1 or 0)
   local y=(s.ry or 0)+(keys.k and 1 or 0)-(keys.i and 1 or 0)
   return x*x+y*y>.18^2
  end
  local function volley(a,c,r)
   if c.qVolleyPrepared then return end
   c.qVolleyPrepared=true
   local t=B.config(r)
   if t.kind~='projectile' and t.revision~='hydro'then return end
   local mark=a.statuses.q_kinesis
   if mark then
    Q.addDirection(c,'q:kinesis',mark.sign*20);a.statuses.q_kinesis=nil
   end
  end
  local direction=w.projectileDirection
  w.projectileDirection=function(a,c,r,shot,dx,dy)
   if w.commitProjectileAim then dx,dy=w.commitProjectileAim(a,c,r,shot,dx,dy)end
   if direction then dx,dy=direction(a,c,r,shot,dx,dy)end
   -- Prepared even without a mark: later pellets cannot consume a newly
   -- applied mark. Rotate output, never mutate the channel's base aim.
   if not c.qVolleyPrepared then volley(a,c,r)end
   return Shapes.rotate(dx,dy,math.rad(c.qVolleyDegrees or 0))
  end
  local before=w.beforeAttack
  w.beforeAttack=function(a,key,...)
   local previous=a.chargingHydro
   local result=before and before(a,key,...)
   local charge=a.chargingHydro
   if result and charge and charge~=previous and a.statuses.q_attract then
    -- Stored charge accepts before a Sim cast exists. Hold its native first
    -- pose and defer upkeep/tap firing for exactly one hesitation interval.
    charge.qStartupDelay=.4;charge.age=charge.age-.4;a.statuses.q_attract=nil
   end
   return result
  end
  local start=w.onAttackStarted
  w.onAttackStarted=function(a,c,r)
   if start then start(a,c,r)end
   local t=B.config(r)
   if t.revision=='q_glare'then
    c.qBodyCue=r.release_events[c.facing+1].ticks*w.library.timebase.seconds_per_tick
    c.qTellSeconds=.35
    c.bodyEnd=math.max(.35+t.recovery,(c.bodyEnd or 0)+.35-c.release)
    c.release=.35;c.bodyStart=0;c.assistTarget=nil
   end
   if a.statuses.q_attract and Q.damaging(w,r,c)then
    Q.addStartup(a,c,r,.4,'q:attract');a.statuses.q_attract=nil
   end
  end
  local releaseEvent=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
   -- This hook is called after the first successful channel payment, and
   -- after the ordinary paid cast. Instant beams never prepare a volley.
   if releaseEvent then releaseEvent(a,c,r)end
   local t=B.config(r)
   if t.kind=='projectile' or t.revision=='hydro'then volley(a,c,r)end
  end
  local release=w.releaseRevision
  w.releaseRevision=function(a,c,r)
   local t=B.config(r)
   if t.revision=='q_glare' or t.revision=='q_kinesis'then
    lane(w,a,c,r);return true
   elseif t.revision=='q_spore'then
    w.qSporePatches[#w.qSporePatches+1]={owner=a,cast=c,recipe=r,x=a.x,y=a.y,age=0,
     radius=40,duration=4,effect=t.area_effect,facing=c.facing,exposure={},attempted={}}
    return true
   end
   return release and release(a,c,r)
  end
  local melee=w.customMelee
  w.customMelee=function(a,c,r)
   local rev=B.config(r).revision
   if rev=='q_glare' or rev=='q_kinesis'then return true end
   return melee and melee(a,c,r)
  end
  local decoyUtility=w.decoyUtilityContact
  w.decoyUtilityContact=function(a,b,r,c)
   local rev=B.config(r).revision
   if rev and rev:match('^q_')and rev~='q_fang'then return true end
   return decoyUtility and decoyUtility(a,b,r,c)or false
  end
  local allowStatus=w.allowContactStatus
  w.allowContactStatus=function(a,b,r,c,amount,shot)
   if allowStatus and allowStatus(a,b,r,c,amount,shot)==false then return false end
   if B.config(r).revision=='q_fang'then return amount>0 end
   return true
  end
  local hit=w.afterHit
  w.afterHit=function(a,b,r,c,amount,...)
   if hit then hit(a,b,r,c,amount,...)end
   if B.config(r).revision=='q_fang'then c.qOldToxic={target=b,status=b.statuses.toxic}end
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
   if status then status(a,b,r,c,applied)end
   if not applied then return end
   local rev=B.config(r).revision
   if rev=='q_flatter' and b.statuses.confuse then
    assert(w.mistyStats,'Q Flatter requires R mistyStats interface')
    w.mistyStats.set(b,'q:flatter',5,{stages={spAtk=1},label='SP.ATK +1'})
   elseif rev=='q_attract' and b.statuses.q_attract then b.statuses.q_attract.sourceActor=a
   elseif rev=='q_kinesis' and b.statuses.q_kinesis then
    b.statuses.q_kinesis.sign=B.random(w)<.5 and -1 or 1;b.statuses.q_kinesis.sourceActor=a
   elseif rev=='q_yawn' and b.statuses.yawn then
    b.statuses.yawn.sleepDuration=2.75;b.statuses.yawn.sourceActor=a;b.statuses.yawn.qOwned=true
   elseif rev=='q_fang' and b.statuses.toxic then
    local v=b.statuses.toxic;local old=c.qOldToxic and c.qOldToxic.target==b and c.qOldToxic.status
    if old then
     local ticks=old.ticks or 0
     -- Preserve an imported legacy ramp as far as the new7% cap permits.
     v.ticks=old.tickProfile and ticks or math.max(ticks,math.min(6,2*ticks-1))
     v.elapsed=old.elapsed or 0
    end
    v.tickProfile={2,3,4,5,6,7};v.qFang=true;v.sourceActor=a
   end
  end
  local valid=w.validateStatus
  w.validateStatus=function(a,key,v)
   if key=='q_attract' or key=='q_kinesis' or(key=='yawn'and v.qOwned)then
    if not active(w,a) or not active(w,v.sourceActor)then return false end
   elseif key=='toxic' and v.qFang and not active(w,a)then return false end
   return not valid or valid(a,key,v)
  end
  local step=w.stepRevisions
  w.stepRevisions=function(dt)
   if step then step(dt)end
   for i=#w.qSporePatches,1,-1 do
    local p=w.qSporePatches[i];local used=math.min(dt,math.max(0,p.duration-p.age));p.age=p.age+dt
    if w.winner or not active(w,p.owner)then table.remove(w.qSporePatches,i)
    else
     for _,b in ipairs(w.actors)do if b~=p.owner and active(w,b)and not p.attempted[b]then
      local x,y=b.x-p.x,b.y-p.y
      local exposed=x*x+y*y<=p.radius*p.radius and B.trackable(b) and not S.dodgeInvulnerable(w,b)
       and not S.wallTime(w,p.x,p.y,x,y,0)
      if exposed then
       p.exposure[b]=(p.exposure[b]or 0)+used
       if p.exposure[b]+1e-8>=.45 then
        p.attempted[b]=true -- Record admission attempt even under protection.
        S.hit(w,p.owner,b,p.recipe,b.x+b.hurtX,b.y+b.hurtY,p.cast)
       end
      else p.exposure[b]=nil end
     end end
     if p.age+1e-8>=p.duration then table.remove(w.qSporePatches,i)end
    end
   end
  end
 end
 function Q.drawActor(w,a,x,y,fx)
  local g=love.graphics;local c=a.attack
  if c and not c.released and (not fx and B.config(w.library.moves[c.key]).revision=='q_glare' or B.config(w.library.moves[c.key]).revision=='q_kinesis')then
   local t=B.config(w.library.moves[c.key]);local stop=S.wallTime(w,a.x+a.emitterX,a.y+a.emitterY,c.dx*t.range,c.dy*t.range,t.radius,-a.emitterY)
   local length=t.range*(stop or 1);local px,py=x+a.emitterX,y;local nx,ny=-c.dy*t.radius,c.dx*t.radius
   g.setColor(1,.7,.95,.35);g.polygon('line',px+nx,py+ny,px+c.dx*length+nx,py+c.dy*length+ny,px+c.dx*length-nx,py+c.dy*length-ny,px-nx,py-ny)
   if B.config(w.library.moves[c.key]).revision=='q_glare'then
    g.setColor(1,1,.6,.9);g.line(x-3,y+a.hurtY,x+3,y+a.hurtY);g.line(x,y+a.hurtY-3,x,y+a.hurtY+3)
   end
  end
  if a.statuses.mud_blind then
   g.setColor(.54,.32,.12,math.min(1,a.statuses.mud_blind.remaining*3))
   g.rectangle('fill',x-2,y+a.hurtY-11,3,2)
   g.rectangle('fill',x+1,y+a.hurtY-9,2,1)
  end
  local m=not fx and a.statuses.q_attract
  if m then
   local size=2+2*math.min(1,m.remaining/5);local py=y+a.hurtY-12
   g.setColor(1,.4,.65,.85);g.circle('fill',x-size*.4,py,size*.6);g.circle('fill',x+size*.4,py,size*.6);g.polygon('fill',x-size,py,x+size,py,x,py+size)
  end
  m=a.statuses.q_kinesis
  if m then
   local sign=m.sign or 1;g.setColor(1,.75,1,.9)
   g.line(x-4*sign,y+a.hurtY-12,x+3*sign,y+a.hurtY-17,x+7*sign,y+a.hurtY-15)
   g.circle('line',x-5*sign,y+a.hurtY-11,2)
  end
  m=not fx and a.statuses.yawn
  if m and m.qOwned then g.setColor(.8,.8,1,.8);g.circle('line',x+4,y+a.hurtY-12+math.sin(w.time*4)*2,3)end
 end
 function Q.drawPatch(p,x,y)
  local g=love.graphics;g.setColor(.75,.65,1,.22*(1-p.age/p.duration))
  g.circle('line',x,y,p.radius)
  for i=1,24 do local r=math.sqrt(i/24)*p.radius;local angle=i*2.39996
   g.rectangle('fill',math.floor(x+math.cos(angle)*r),math.floor(y+math.sin(angle)*r),1,1)
  end
 end
 return Q
end
