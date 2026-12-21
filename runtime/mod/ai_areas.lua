-- Delayed footprints, moving fields and charged radial attacks. Forecasts use
-- copied tells and public geometry, never an opponent's future input or RNG.
return function(K,M)
 local A={};local S,B=K.sim,K.behaviors;local Types=require('src.core.game3.battle.types')
 local policies={s_quake='quake',s_magnitude='magnitude',s_petals='petals',s_psychic='psychic',
  s_secret='secret',future='future',fissure='fissure',flow_twister='twister',scent_patch='scent'}
 local function copy(t)local out={};for k,v in pairs(t)do out[k]=v end;return out end
 local function clamp(n,lo,hi)return math.max(lo,math.min(hi,n))end
 function A.describe(d,w,a)
  d.areaPolicy=policies[d.tune.revision];local kind=d.areaPolicy
  if not kind then return end
  if kind=='petals' then
   d.damage=d.damage*(1+.65+.4);d.commitment=true;d.disorients=1
   d.recovery=math.max(d.recovery,.56+.15+(d.tune.recovery or .22))
  elseif kind=='magnitude' then
   d.areaCharge=true;d.chargeGoal=1;d.baseDamage=d.damage;d.nativeStartup=d.startup
   d.startup=math.max(d.nativeStartup,.8/d.startupRate)+.01;d.reach=64;d.self=true;d.ranged=true;d.commitment=true
  elseif kind=='fissure' then d.startup=.75/d.startupRate;d.self=true;d.ranged=true
  elseif kind=='quake' or kind=='future' or kind=='twister' or kind=='scent' then
   d.self=true;d.ranged=true
   if kind=='twister' then d.reach=60 end
  end
 end
 function A.variants(d)
  local out={}
  for _,goal in ipairs({0,.55,1})do
   local v=copy(d);v.chargeGoal=goal
   -- Releasing before the native body cue produces the uncharged pulse.
   local fraction=.8*goal<d.nativeStartup*d.startupRate and 0 or goal
   v.startup=math.max(d.nativeStartup,.8*goal/d.startupRate)+.01+(d.hesitation or 0)
   v.damage=d.baseDamage*(45+50*fraction)/95;v.reach=38+26*fraction
   out[#out+1]=v
  end
  return out
 end
 function A.hold(s,a,b,o)
  local c=a.attack
  if not c or not c.sMagnitude or c.released then a.aiAreaHeld=nil;a.aiAreaGoal=nil;return end
  local t=b.tactics
  if s.world.time<(t.areaThink or 0)then return end
  t.areaThink=s.world.time+t.settings.think
  local visible=o and o.visible and s.world.time-o.at<1.2
  a.aiAreaHeld=visible and c.sChargeFraction<(a.aiAreaGoal or 1)-1e-8 and M.risk(s,a,o,a.x,a.y,0,.4)<1.3
  b.reason=a.aiAreaHeld and 'Hold the planned tremor' or 'Release the visible tremor'
 end
 function A.aim(w,a,o,x,y)
  local lead=math.min(.22,math.max(0,w.time-o.at)+.06)
  local vx,vy=(o.vx or 0)*lead,(o.vy or 0)*lead;local length=math.sqrt(vx*vx+vy*vy)
  if length>12 then vx,vy=vx*12/length,vy*12/length end
  return o.x+(o.hurtX or 0)+vx,o.y+(o.hurtY or 0)+vy
 end
 function A.placement(w,a,o,d,x,y)
  local kind=d.areaPolicy;local ox,oy=x+(a.emitterX or 0),y+(a.emitterY or 0)
  local tx,ty=A.aim(w,a,o,x,y);local dx,dy=S.normalize(tx-ox,ty-oy)
  if kind=='future' or kind=='scent' then
   local reach=kind=='future' and math.min(d.tune.range,M.distance(ox,oy,tx,ty)) or d.tune.range
   local wall=S.wallTime(w,ox,oy,dx*reach,dy*reach,0,-(a.emitterY or 0))
   if wall then reach=kind=='future' and reach*math.max(0,wall-.001) or math.max(0,reach*wall-1)end
   return {kind=kind,x=ox+dx*reach,y=oy+dy*reach,emitterY=a.emitterY or 0,radius=d.tune.radius,
    starts=kind=='future' and d.tune.warning_seconds or 0,
    duration=kind=='future' and d.tune.warning_seconds+d.tune.ground_seconds or 7}
  elseif kind=='fissure' then
   local wall=S.wallTime(w,x,y,dx*d.tune.range,dy*d.tune.range,0)
   return {kind=kind,x=x,y=y,dx=dx,dy=dy,length=d.tune.range*(wall or 1),radius=d.tune.radius,starts=0,duration=math.huge}
  elseif kind=='twister' then
   return {kind=kind,x=x,y=y,dx=dx,dy=dy,radius=24,speed=36/.7,starts=0,duration=.7}
  end
  return {kind='pulse',x=x,y=y,radius=d.reach,starts=0,duration=0}
 end
 -- Earliest moving circle/capsule contact, including a route across the seam
 -- whose endpoints both lie outside. The radius is measured at the feet.
 function A.seamContact(f,x,y,ex,ey,radius)
  local ux,uy=x-f.x,y-f.y;local vx,vy=ex-x,ey-y;local r=f.radius+radius
  local along=ux*f.dx+uy*f.dy;local side=ux*(-f.dy)+uy*f.dx
  local alongV=vx*f.dx+vy*f.dy;local sideV=vx*(-f.dy)+vy*f.dx
  local first,last=0,1
  for _,part in ipairs({{along,alongV,0,f.length},{side,sideV,-r,r}})do
   if math.abs(part[2])<1e-10 then if part[1]<part[3] or part[1]>part[4]then first=2 end
   else
    local a,b=(part[3]-part[1])/part[2],(part[4]-part[1])/part[2]
    first=math.max(first,math.min(a,b));last=math.min(last,math.max(a,b))
   end
  end
  local hit=first<=last and first<=1 and first or nil
  for _,length in ipairs({0,f.length})do
   local at=S.circleSweep(x,y,vx,vy,f.x+f.dx*length,f.y+f.dy*length,r)
   if at and (not hit or at<hit)then hit=at end
  end
  return hit
 end
 function A.center(w,f,time)
  if f.kind=='future' and f.vx then
   -- Extrapolate a short stretch of visible drift, never the next random turn.
   local dt=clamp(time,0,.35)
   local stop=S.wallTime(w,f.x,f.y,f.vx*dt,f.vy*dt,0,-f.emitterY)
   if stop then dt=dt*math.max(0,stop-.001) end
   return f.x+f.vx*dt,f.y+f.vy*dt
  end
  if f.kind~='twister' then return f.x,f.y end
  local distance=(f.speed or 36/.7)*clamp(time-(f.starts or 0),0,f.duration-(f.starts or 0))
  local stop=S.wallTime(w,f.x,f.y,f.dx*distance,f.dy*distance,0)
  if stop then distance=math.max(0,distance*stop-.05)end
  return f.x+f.dx*distance,f.y+f.dy*distance
 end
 local function visible(w,f,x,y,body)
  if f.kind=='future' or f.kind=='scent' or f.kind=='petals' then
   return not S.wallTime(w,f.x,f.y,x+(body.hurtX or 0)-f.x,y+(body.hurtY or 0)-f.y,0,-(f.emitterY or 0))
  end
  return not S.wallTime(w,f.x,f.y,x-f.x,y-f.y,0)
 end
 function A.touch(w,f,body,x,y,ex,ey,t0,t1)
  if f.kind=='fissure' then return A.seamContact(f,x,y,ex,ey,body.r)end
  if f.kind=='petals' then
   for _,at in ipairs({0,.5,1})do
    if K.combat_shapes.touchesSector(x+(ex-x)*at+(body.hurtX or 0)-f.x,y+(ey-y)*at+(body.hurtY or 0)-f.y,
     f.dx,f.dy,f.range,f.halfAngle,f.radius+body.hurtRadius)then return at end
   end
   return
  end
  local fx,fy=A.center(w,f,t0);local gx,gy=A.center(w,f,t1)
  if f.kind=='future' then x,y,ex,ey=x+(body.hurtX or 0),y+(body.hurtY or 0),ex+(body.hurtX or 0),ey+(body.hurtY or 0)
  elseif f.kind=='scent' then fy,gy=fy-(f.emitterY or 0),gy-(f.emitterY or 0)end
  return S.circleSweep(x,y,(ex-x)-(gx-fx),(ey-y)-(gy-fy),fx,fy,f.radius+(f.kind=='scent' and 0 or body.hurtRadius))
 end
 function A.observe(s,a,target,o,actorOnly)
  local w=s.world;o.areas={}
  local function add(f,kind,extra)
   local owner=f.owner;local seen=owner==a or owner==target and o.visible
   local mark=a.statuses.identified;local source=owner.battler and owner.battler.mon or owner
   local r=f.recipe
   local out={kind=kind,x=f.x,y=f.y,dx=f.dx,dy=f.dy,radius=f.radius,emitterY=f.emitterY or 0,
    own=owner==a,friendly=not S.hostile(a,owner),sourceId=owner.id,hostile=kind=='fissure' and S.hostile(owner,a) or kind~='fissure' and owner~=a,
    type=r.move_type,category=r.category,damaging=kind~='scent',delivery='area',
    neutralFor=math.max(seen and M.remaining(owner,'odor_sleuth') or 0,mark and mark.sources and mark.sources[source] or 0),
    sourceX=seen and owner.x,sourceY=seen and owner.y}
   for k,v in pairs(extra)do out[k]=v end
   o.areas[#o.areas+1]=out
  end
  if not actorOnly then
  for _,f in ipairs(w.futureStrikes or {})do if not f.resolved then
   if f.focus then
    local at=math.max(0,f.focus.start+f.capture-f.age)
    add(f,'future',{x=f.focus.x,y=f.focus.y,starts=at,duration=at,hostile=S.hostile(a,f.owner)})
   else
    add(f,'future',{starts=math.max(0,f.delay-f.age),duration=f.delay+f.duration-f.age,
     vx=f.vx,vy=f.vy,hostile=S.hostile(a,f.owner)})
   end
  end end
  for _,f in ipairs(w.fissures or {})do if not f.openAge then add(f,'fissure',{length=f.length,starts=0,duration=math.huge})end end
  for _,f in ipairs(w.tFlow and w.tFlow.vortices or {})do
   add(f,'twister',{radius=24,speed=36/.7,starts=0,duration=math.max(0,.7-f.age),attempted=not not f.seen[a],admitted=not not f.admitted[a]})
  end
  for _,f in ipairs(w.combatZones or {})do if f.kind=='scent_patch' then add(f,'scent',{starts=0,duration=f.duration-f.age})end end
  end
  if not o.visible or not target.attack then return end
  local c=target.attack;local r=w.library.moves[c.key];local t=S.config(r);local kind=policies[t.revision]
  if kind=='future' or kind=='scent' or kind=='twister' or kind=='fissure' or kind=='quake' or kind=='magnitude' or kind=='petals' then o.strike=nil end
  if kind=='petals' then
   local active,count,interval=K.combat_shapes.contactTiming(w,c,t)
   local release=(c.release-c.age)/(c.released and 1 or c.startupRate or 1)
   for pulse=0,count-1 do if release+pulse*interval+active>=0 then
    add({owner=target,recipe=r,x=target.x+target.emitterX,y=target.y+target.emitterY,dx=c.dx,dy=c.dy,radius=t.radius,emitterY=target.emitterY},kind,
     {starts=math.max(0,release+pulse*interval),duration=release+pulse*interval+active,
      range=t.range,halfAngle=math.rad(t.contact_half_angle or 20),attempted=c.pulse==pulse and not not c.hit[a.id]})
   end end
  end
  if c.released then return end
  local starts=math.max(0,c.release-c.age)/(c.startupRate or 1)
  if kind=='fissure' and c.seam then add(c.seam,kind,{length=c.seam.length,starts=starts,duration=math.huge})
  elseif kind=='quake' or kind=='magnitude' then
   local radius=kind=='quake' and 100 or 38+26*(c.sChargeFraction or 0)
   local finish=starts
   if kind=='magnitude' and not c.sMagnitudeRequested then
    -- The expanding tell exposes charge so far, not when the opponent will let go.
    starts=math.max(.05,(c.sNativeRelease-c.age)/(c.startupRate or 1));finish=math.max(starts,(.8+(c.sChargeDelay or 0)-c.age)/(c.startupRate or 1))
   end
   add({owner=target,recipe=r,x=target.x,y=target.y,radius=radius},'pulse',{starts=starts,duration=finish,
    growing=kind=='magnitude' and not c.sMagnitudeRequested,rate=(c.startupRate or 1)*26/.8})
  end
 end
 function A.risk(s,a,o,state,x,y,ex,ey,t0,t1,immune,phased,contact)
  local w=s.world;local elapsed=w.time-o.at;local total=0
  for i,f in ipairs(o.areas or {})do if f.hostile then
   local begin,finish=math.max(t0,f.starts-elapsed),math.min(t1,f.duration-elapsed)
   if finish>=begin and finish>=0 then
    local v=state[i];if not v then v={attempted=f.attempted,admitted=f.admitted};state[i]=v end
    local span=t1-t0;local lo,hi=(begin-t0)/span,(finish-t0)/span
    local sx,sy=x+(ex-x)*lo,y+(ey-y)*lo;local fx,fy=x+(ex-x)*hi,y+(ey-y)*hi
    local field=f
    if f.growing then field=copy(f);field.radius=math.min(64,f.radius+math.max(0,elapsed+finish)*f.rate)end
    local at=A.touch(w,field,a,sx,sy,fx,fy,elapsed+begin,elapsed+finish)
    local when=begin+(finish-begin)*(at or 0);local px,py=sx+(fx-sx)*(at or 0),sy+(fy-sy)*(at or 0)
    local cx,cy=A.center(w,f,elapsed+when);local sight=copy(f);sight.x,sight.y=cx,cy
    if at and visible(w,sight,px,py,a)then
     local partial=phased(when)
     -- Traps wait through an intangible phase. Shields and dodges can set them off.
     local suspended=(f.kind=='fissure' or f.kind=='future') and (partial or a.toss and a.toss.duration-a.toss.age>when)
     if not v.attempted and not suspended then
      if f.kind~='scent' then v.attempted=true end
      local susceptible=f.kind=='scent' or (f.neutralFor or 0)>elapsed+when or Types.effectiveness(Types.ID[f.type],a.battler.type1,a.battler.type2)>0
      local safe=f.kind=='scent' and immune(when,true) or f.kind~='scent' and immune(when)
      if susceptible and not safe and (f.kind~='scent' or M.effects.statusUseful(a,{status='scented',status_duration=1},when))then
       local weight=f.kind=='scent' and (M.remaining(a,'camouflage',when)>0 or M.remaining(a,'evasion',when)>0) and 1.1 or f.kind=='scent' and 0 or f.kind=='fissure' and 3.4 or 2.8
       if weight>0 then total=total+weight;contact(when,weight,f)end
       v.admitted=true
       if f.kind=='scent' then v.attempted=true end
      end
     end
     if f.kind=='twister' and v.admitted and not immune(when) and not partial then total=total+.45*(finish-begin)end
    end
   end
  end end
  return total
 end
 local function confidence(o,elapsed,delay,radius)
  local held=math.max(M.remaining(o,'sleep',elapsed),M.remaining(o,'freeze',elapsed),M.remaining(o,'root',elapsed),M.remaining(o,'stun',elapsed))
  local motion=math.sqrt((o.vx or 0)^2+(o.vy or 0)^2)*math.max(0,delay-held)
  return clamp(.92-motion/math.max(30,2*radius),.25,.96)
 end
 function A.value(w,a,o,d,descs,travel,reserve,settings,distance,site)
  local kind=d.areaPolicy;local x,y=site and site.x or a.x,site and site.y or a.y
  if kind=='petals' or kind=='psychic' or kind=='secret' then
   local ordinary=copy(d);ordinary.areaPolicy=nil
   local value,why=M.effects.value(w,a,o,ordinary,descs,travel,reserve,settings,distance,site)
   if not value then return nil,why end
   local elapsed=w.time-o.at+travel+d.startup
   if kind=='psychic' and M.effects.statusUseful(o,{status='s_psychic',status_duration=5},elapsed)then
    local effect=copy(d);effect.status='special_exposed';effect.duration=5
    value=value+math.min(.7,M.effects.followup(w,a,o,descs,effect,travel,reserve,distance)*.3)*settings.follow
   elseif kind=='secret' and w.groundTerrainAt then
    local terrain=w.groundTerrainAt(x,y).kind
    if terrain=='grass' and M.effects.statusUseful(o,{status='slow',status_duration=4},elapsed)then value=value+.35
    elseif terrain=='water' then value=value+.15
    elseif (o.spatialArmor or 0)<=elapsed then value=value+.2 end
   end
   return value
  end
  local f=A.placement(w,a,o,d,x,y);local future=travel+d.startup+f.starts
  local elapsed=w.time-o.at+future
  if kind~='scent' and M.matchup(d,o,a,future,w.time)==0 then return nil,'Observed area immunity' end
  local target={x=o.x,y=o.y,r=o.r or 8,hurtRadius=o.hurtRadius or 8,hurtX=o.hurtX or 0,hurtY=o.hurtY or 0}
  local hit=A.touch(w,f,target,o.x,o.y,o.x,o.y,f.starts,math.min(f.duration,f.starts+.7))
  if not hit or not visible(w,f,o.x,o.y,target)then return nil,'Observed target outside the useful footprint' end
  if M.remaining(o,'protect',elapsed)>0 then return nil,'Observed protection at area contact' end
  if kind=='scent' then
   local evade=M.remaining(o,'evasion',elapsed)>0 and (o.statuses.evasion.multiplier or .25) or 0
   if not o.searching and evade==0 and M.remaining(o,'camouflage',elapsed)==0 then return nil,'No observed evasion or concealment to reveal' end
   if not M.effects.statusUseful(o,{status='scented',status_duration=1},elapsed)then return nil,'Scent active or protected' end
   for _,old in ipairs(o.areas or {})do if old.own and old.kind=='scent' and old.duration>elapsed+1 and M.distance(old.x,old.y,f.x,f.y)<old.radius then return nil,'Useful scent patch still active' end end
   local best,key=0,nil
   for _,next in ipairs(descs)do if next.damage>0 and M.available(w,a,next) and a.stamina>=d.cost+next.cost+reserve then
    local gap=math.max(0,M.distance(x,y,o.x,o.y)-next.reach)/math.max(1,M.actions.speed(a))
    if math.max(gap,a.cooldowns[next.key] or 0)+next.startup+d.recovery<6 then
     local score=next.damage/10*math.min(2,M.matchup(next,o,a,future,w.time));if score>best then best,key=score,next.key end
    end
   end end
   if best==0 and not o.searching then return nil,'No affordable attack to benefit from scent' end
   return (o.searching and 1.1 or .45)+math.min(1.5,best*(evade+.15))*settings.follow,nil,key
  end
  if kind=='fissure' or kind=='future' then
   for _,old in ipairs(o.areas or {})do if old.own and old.kind==kind and old.duration>elapsed then
    if A.touch(w,old,target,o.x,o.y,o.x,o.y,old.starts,old.starts)then return nil,'Existing delayed footprint already covers this opening' end
   end end
  end
  local chance=confidence(o,w.time-o.at+travel,d.startup+f.starts,f.radius)
  chance=chance*M.control.accuracy(w,a,o,d,future,travel+d.startup)
  local amount=d.damage/10*math.min(2,M.matchup(d,o,a,future,w.time))
  if kind=='quake' or kind=='magnitude' then amount=amount/(1+math.min(1,M.distance(x,y,o.x,o.y)/d.reach))end
  local value=amount*chance*M.fields.damageScale(w,a,o,d,future,x,y)*M.survival.attackScale(o,d,elapsed)
  value=value+M.effects.passiveValue(w,a,o,d,chance,elapsed)-M.actions.cost(w,a,o,d,descs,amount,chance,future)
  if kind=='twister' then value=value+.25*chance end
  return value
 end
 function A.points(s,a,o,add,descs)
  local count=0
  for _,f in ipairs(o.areas or {})do if f.hostile and f.duration>s.world.time-o.at then
   count=count+1;if count>6 then break end
   local cx,cy=A.center(s.world,f,math.max(0,s.world.time-o.at)+.3)
   if f.kind=='future' then cx,cy=cx-(a.hurtX or 0),cy-(a.hurtY or 0)
   elseif f.kind=='scent' then cy=cy-f.emitterY end
   local radius=f.radius+a.hurtRadius+7
   if f.kind=='fissure' then
    local along=clamp((a.x-cx)*f.dx+(a.y-cy)*f.dy,0,f.length);cx,cy=cx+f.dx*along,cy+f.dy*along
    add(cx-f.dy*radius,cy+f.dx*radius);add(cx+f.dy*radius,cy-f.dx*radius)
   else for i=0,3 do local angle=i*math.pi/2;add(cx+math.cos(angle)*radius,cy+math.sin(angle)*radius)end end
  end end
  for _,d in ipairs(descs or {})do if d.areaPolicy=='scent' then
   local dx,dy=S.normalize(a.x-o.x,a.y-o.y);add(o.x+dx*d.tune.range,o.y+dy*d.tune.range)
  end end
 end
 function A.search(s,a,b,o,input)
  local t=b.tactics;local seen=t.lastVisible
  if not seen or s.world.time-seen.at>1.2 or a.attack or a.dodge or a.hurt>0 or s.world.time<(t.nextSetup or 0)then return false end
  local remembered=copy(seen);remembered.searching=true
  local descs={};for _,key in ipairs(a.moves)do descs[#descs+1]=M.describe(s.world,a,key)end
  for _,d in ipairs(descs)do if d.areaPolicy=='scent' and M.legal(s.world,a,d,b.reserve,true) and M.conditions.fits(a,d,0)
   and A.value(s.world,a,remembered,d,descs,0,b.reserve or 18,t.settings,nil,{s=s,x=a.x,y=a.y})then
   local x,y=A.aim(s.world,a,remembered,a.x,a.y)
   local dx,dy=K.combat_shapes.rotate(x-a.x-a.emitterX,y-a.y-a.emitterY,t.aimError or 0)
   input.aimx,input.aimy=a.x+a.emitterX+dx,a.y+a.emitterY+dy;input.attack=d.key
   a.aiAim={x=input.aimx,y=input.aimy}
   t.pending={kind='attack',key=d.key,desc=d,x=a.x,y=a.y,travel=0,reason='Search the last observed opening with scent'}
   a.aiPendingPlan=t.pending;b.lastRequest=s.world.time;b.reason=t.pending.reason;return true
  end end
  return false
 end
 return A
end
