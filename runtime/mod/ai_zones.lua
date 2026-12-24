-- Spatial hazards: copied public geometry, swept contacts and cast placement.
-- Keep the native distinction between a rim, an expanding front and a trap.
return function(K,M)
 local Z={};local S=K.sim;local Types=require('src.core.game3.battle.types')
 local kinds={fire_ring=true,sand_tomb=true,heat_ring=true,spikes=true,blast_rings=true,frenzy=true}
 local function scheduled(f)return f.kind=='blast_band' or f.kind=='root_burst' end
 function Z.describe(d)
  if not kinds[d.tune.revision]then return end
  d.zone=d.tune.revision;d.self=true
  d.ranged=d.zone=='fire_ring' or d.zone=='sand_tomb'
  d.reach=d.tune.range+(d.zone=='fire_ring' and d.tune.radius or 0)
 end
 -- Earliest contact with a moving annulus. Solving its two radial boundaries
 -- catches a fast crossing even when both endpoints lie in safe space.
 function Z.ringContact(x,y,ex,ey,r0,r1,margin)
  local function inside(px,py,r)return math.abs(math.sqrt(px*px+py*py)-r)<=margin+1e-7 end
  if inside(x,y,r0)then return 0 end
  local dx,dy,dr=ex-x,ey-y,r1-r0;local best
  local function accept(t,r)
   if t>=0 and t<=1 and r+dr*t>=0 and (not best or t<best)then best=t end
  end
  for _,r in ipairs({r0+margin,r0-margin})do
   local aa=dx*dx+dy*dy-dr*dr;local bb=2*(x*dx+y*dy-r*dr);local cc=x*x+y*y-r*r
   if math.abs(aa)<1e-9 then
    if math.abs(bb)>1e-9 then accept(-cc/bb,r)end
   else
    local disc=bb*bb-4*aa*cc
    if disc>=0 then local root=math.sqrt(disc);accept((-bb-root)/(2*aa),r);accept((-bb+root)/(2*aa),r)end
   end
  end
  if not best and inside(ex,ey,r1)then return 1 end
  return best
 end
 local function visible(w,f,a,x,y)
  local ox,oy=f.originX or f.x,f.originY or f.y
  return f.kind=='spikes' or not S.wallTime(w,ox,oy,x+(a.hurtX or 0)-ox,y+(a.hurtY or 0)-oy,0,-f.emitterY)
 end
 local function susceptible(a,f,elapsed)
  if f.kind=='spikes' then return true end
  local b=a.battler or a
  return Types.effectiveness(Types.ID[f.type],b.type1,b.type2)>0 or (f.neutralFor or 0)>(elapsed or 0)
 end
 local function age(w,o,f,t)return f.age+math.max(0,w.time-o.at)+(t or 0)end
 local function radius(f,t)return f.kind=='heat_ring' and math.min(f.range,math.max(0,t)*f.speed) or f.radius end
 function Z.observe(s,a,target,o,actorOnly)
  local w=s.world;o.zones={}
  if o.strike and target.attack and kinds[S.config(w.library.moves[target.attack.key]).revision]then o.strike=nil end
  if actorOnly then return end
  for _,f in ipairs(w.combatZones or {})do if kinds[f.kind]then
   local owner=f.owner;local seen=owner and (owner==a or owner==target and o.visible) and K.behaviors.trackable(owner) and not owner.withdrawn
   local mark=a.statuses.identified;local source=owner and owner.battler and owner.battler.mon or owner
   local neutralFor=math.max(seen and M.remaining(owner,'odor_sleuth') or 0,mark and mark.sources and mark.sources[source] or 0)
   o.zones[#o.zones+1]={kind=f.kind,x=f.x,y=f.y,emitterY=f.emitterY or 0,radius=f.radius,
    range=f.tune.range,speed=f.tune.wave_speed,age=f.age,duration=f.duration,
    type=f.recipe.move_type,category=f.recipe.category,damaging=true,own=owner==a,friendly=owner and not S.hostile(a,owner),sourceId=owner and owner.id,hostile=owner~=a,neutralFor=neutralFor,
    hit=not not f.hit[a],inside=not not f.inside[a],nextIn=math.max(0,(f.last[a] or 0)-w.time),
    admitted=not not (f.cast.sandVictims and f.cast.sandVictims[a]),
    sourceX=seen and owner.x,sourceY=seen and owner.y}
  end end
  for _,f in ipairs(w.rosterSpikes or {})do
   o.zones[#o.zones+1]={kind='spikes',x=f.x,y=f.y,emitterY=0,radius=8,age=0,
    duration=f.expiresAt and math.max(0,f.expiresAt-w.time) or math.huge,
    own=f.owner==a,hostile=S.hostile(f.owner,a)}
  end
  for _,f in ipairs(w.finishers or {})do
   local parts=Z.finisherParts(w,f.kind,f.tune,f.x,f.y,f.emitterY,f.cast.dx,f.cast.dy,f.tickSeconds,f.roots)
   local owner=f.owner;local seen=owner and (owner==a or owner==target and o.visible) and K.behaviors.trackable(owner) and not owner.withdrawn
   local mark=a.statuses.identified;local source=owner and owner.battler and owner.battler.mon or owner
   for _,p in ipairs(parts)do
    p.age=f.age;p.group=f.cast;p.hit=not not f.hit[a.id..':'..p.stage]
    p.own=owner==a;p.hostile=owner~=a;p.friendly=owner and not S.hostile(a,owner);p.sourceId=owner and owner.id;p.type=f.recipe.move_type;p.category=f.recipe.category;p.damaging=true
    p.neutralFor=math.max(seen and M.remaining(owner,'odor_sleuth') or 0,mark and mark.sources and mark.sources[source] or 0)
    p.sourceX=seen and owner.x;p.sourceY=seen and owner.y
    if p.duration>f.age then o.zones[#o.zones+1]=p end
   end
  end
  table.sort(o.zones,function(f,g)
   local fd,gd=M.distance(a.x,a.y,f.x,f.y-f.emitterY),M.distance(a.x,a.y,g.x,g.y-g.emitterY)
   if fd~=gd then return fd<gd end
   if f.kind~=g.kind then return f.kind<g.kind end
   if f.x~=g.x then return f.x<g.x end
   if f.y~=g.y then return f.y<g.y end
   return f.age>g.age
  end)
  -- These casts release persistent geometry, not an instantaneous full disk.
  if o.strike and target.attack and kinds[S.config(w.library.moves[target.attack.key]).revision]then o.strike=nil end
 end
 local function touch(f,a,x,y,ex,ey,t0,t1)
  if scheduled(f)then
   local begin,finish=math.max(t0,f.starts),math.min(t1,f.duration)
   if begin>finish or t0>=f.duration then return end
   local span=t1-t0;local first=span>0 and (begin-t0)/span or 0;local last=span>0 and (finish-t0)/span or 0
   local sx,sy=x+(ex-x)*first+(a.hurtX or 0)-f.x,y+(ey-y)*first+(a.hurtY or 0)-f.y
   local fx,fy=x+(ex-x)*last+(a.hurtX or 0)-f.x,y+(ey-y)*last+(a.hurtY or 0)-f.y
   local hit
   if f.kind=='blast_band' then hit=Z.ringContact(sx,sy,fx,fy,(f.inner+f.radius)/2,(f.inner+f.radius)/2,(f.radius-f.inner)/2+a.hurtRadius)
   else hit=S.circleSweep(sx,sy,fx-sx,fy-sy,0,0,f.radius+a.hurtRadius)end
   return hit and first+(last-first)*hit
  end
  if f.kind=='spikes' or f.kind=='sand_tomb' then
   return S.circleSweep(x,y,ex-x,ey-y,f.x,f.y-f.emitterY,f.radius+(f.kind=='spikes' and a.r or a.hurtRadius))
  end
  return Z.ringContact(x+(a.hurtX or 0)-f.x,y+(a.hurtY or 0)-f.y,
   ex+(a.hurtX or 0)-f.x,ey+(a.hurtY or 0)-f.y,radius(f,t0),radius(f,t1),
   (f.kind=='fire_ring' and 2.5 or f.radius)+a.hurtRadius)
 end
 function Z.risk(s,a,o,state,x,y,ex,ey,t0,t1,immune,contact)
  local w=s.world;local total=0
  for i,f in ipairs(o.zones or {})do
   local start=age(w,o,f,t0)
   if f.hostile and start<f.duration and susceptible(a,f,math.max(0,w.time-o.at)+t0)then
    local dt=math.min(t1-t0,f.duration-start);local fraction=dt/(t1-t0)
    local fx,fy=x+(ex-x)*fraction,y+(ey-y)*fraction
    local v=state[i]
    if not v then v={hit=f.hit,inside=f.inside,next=(f.nextIn or 0)-math.max(0,w.time-o.at),admitted=f.admitted};state[i]=v end
    if scheduled(f)then
     state.groups=state.groups or {};local group=state.groups[f.group]
     if not group then group={};state.groups[f.group]=group end
     v.hit=v.hit or group[f.stage]
    end
    local hit=touch(f,a,x,y,fx,fy,start,start+dt)
    local at=t0+(hit or 0)*dt;local hx,hy=x+(fx-x)*(hit or 0),y+(fy-y)*(hit or 0)
    local clear=hit and visible(w,f,a,hx,hy)
    local protected=f.kind~='spikes' and M.remaining(a,'protect',at)>0
    if f.kind=='sand_tomb' then
     if clear and not immune(f.kind,at) and not protected then
      if not v.hit then total=total+2.2;v.hit=true;v.admitted=true;contact(at,2.2,f)end
      if v.admitted then
       total=total+.7*dt
       if M.distance(fx,fy,f.x,f.y-f.emitterY)<5 then total=total+.7*dt end
      end
     end
    elseif f.kind=='fire_ring' then
     if clear and not v.inside and at>=v.next then
      v.next=at+1
      if not immune(f.kind,at) and not protected then total=total+2.4;contact(at,2.4,f)end
     end
     v.inside=touch(f,a,fx,fy,fx,fy,start+dt,start+dt)~=nil
    elseif clear and not v.hit then
     -- A wave consumes its attempt even on a dodge/shield; a phased trap
     -- remains waiting, and neither dodge invulnerability nor Protect saves it.
     local safe=immune(f.kind,at)
     if f.kind~='spikes' or not safe then v.hit=true end
     if scheduled(f)then state.groups[f.group][f.stage]=true end
     if not safe and not protected then
      local weight=f.kind=='spikes' and 3.8 or scheduled(f) and 3*(f.weight or 1) or 2.8;total=total+weight
      if f.kind~='spikes' then contact(at,weight,f)end
     end
    end
   end
  end
  return total
 end
 function Z.position(s,a,o,x,y,future)
  local hazard=0
  for _,f in ipairs(o.zones or {})do
   local at=age(s.world,o,f,future)
   if f.hostile and at<f.duration and susceptible(a,f,math.max(0,s.world.time-o.at)+(future or 0)) and visible(s.world,f,a,x,y) and touch(f,a,x,y,x,y,at,at)then
    if f.kind=='spikes' then hazard=hazard+3.8
    elseif f.kind=='sand_tomb' then hazard=hazard+.7
    elseif f.kind=='fire_ring' and not f.inside then hazard=hazard+.5 end
   end
  end
  return hazard
 end
 local function aim(w,a,o,x,y)
  local lead=math.min(.22,math.max(0,w.time-o.at)+.06)
  local vx,vy=(o.vx or 0)*lead,(o.vy or 0)*lead;local length=math.sqrt(vx*vx+vy*vy)
  if length>12 then vx,vy=vx*12/length,vy*12/length end
  return o.x+(o.hurtX or 0)+vx,o.y+(o.hurtY or 0)+vy
 end
 function Z.finisherParts(w,kind,t,x,y,emitterY,dx,dy,tick,roots)
  local parts={};tick=tick or w.library.timebase.seconds_per_tick/(t.release_speed or 1)
  if kind=='blast_rings' then
   for stage=1,3 do
    local outer=t.range*(.4+.2*stage)
    parts[#parts+1]={kind='blast_band',x=x,y=y,emitterY=emitterY,originX=x,originY=y,
     radius=outer,inner=math.max(0,outer-t.range*.17),starts=(stage-1)*17*tick,duration=((stage-1)*17+9)*tick,
     age=0,stage=stage,weight=({.47,.32,.21})[stage]}
   end
  else
   for i=1,4 do
    local reach=t.range*i/4;local p=roots and roots[i]
    if roots and not p or not roots and S.wallTime(w,x,y,dx*reach,dy*reach,0,-emitterY)then break end
    local at=p and p.at or .25+(i-1)*.12
    if not p or not p.erupted then
     parts[#parts+1]={kind='root_burst',x=p and p.x or x+dx*reach,y=p and p.y or y+dy*reach,
      originX=x,originY=y,emitterY=emitterY,radius=t.radius,starts=at,duration=at+1/120,age=0,stage=1,weight=1}
    end
   end
  end
  return parts
 end
 function Z.placement(w,a,o,d,x,y)
  local t=d.tune;local ox,oy=x+(a.emitterX or 0),y+(a.emitterY or 0)
  if d.zone=='spikes' then return {kind=d.zone,x=x,y=y,emitterY=0,radius=8,age=0,duration=math.huge}end
  local tx,ty=aim(w,a,o,x,y);local dx,dy=S.normalize(tx-ox,ty-oy)
  if d.zone=='blast_rings' or d.zone=='frenzy' then
   return {kind=d.zone,x=ox,y=oy,parts=Z.finisherParts(w,d.zone,t,ox,oy,a.emitterY or 0,dx,dy)}
  end
  local reach=d.zone=='heat_ring' and 0 or d.zone=='sand_tomb' and math.min(t.range,M.distance(ox,oy,tx,ty)) or t.range
  local wall=S.wallTime(w,ox,oy,dx*reach,dy*reach,0,-(a.emitterY or 0))
  if wall then reach=math.max(0,reach*wall-1)end
  return {kind=d.zone,x=ox+dx*reach,y=oy+dy*reach,emitterY=a.emitterY or 0,radius=t.radius,
   age=0,range=t.range,speed=t.wave_speed,duration=d.zone=='heat_ring' and t.range/t.wave_speed or t.status_duration}
 end
 function Z.collateral(w,a,o,d,x,y)
  local f=Z.placement(w,a,o,d,x,y)
  for _,ally in ipairs(o.allies or {})do
   local body={r=ally.r or 8,hurtRadius=ally.r or 8,hurtX=ally.hurtX or 0,hurtY=ally.hurtY or 0}
   local ax,ay=ally.footX or ally.x,ally.footY or ally.y
   if Types.effectiveness(Types.ID[d.type],ally.type1,ally.type2)>0 then
    for _,part in ipairs(f.parts or {f})do
     if touch(part,body,ax,ay,ax,ay,part.starts or 0,part.duration) and visible(w,part,body,ax,ay)then return 'Zone would hit a teammate' end
    end
   end
  end
 end
 function Z.points(s,a,o,add,descs)
  local count=0
  for _,f in ipairs(o.zones or {})do if f.hostile and age(s.world,o,f)<f.duration then
   count=count+1;if count>6 then break end
   local liftX,liftY=0,0
   if f.kind=='fire_ring' or f.kind=='heat_ring' or scheduled(f) then liftX,liftY=a.hurtX or 0,a.hurtY or 0 else liftY=f.emitterY end
   local cx,cy=f.x-liftX,f.y-liftY
   local nx,ny=S.normalize(a.x-cx,a.y-cy);if nx==0 and ny==0 then nx=1 end
   if f.kind=='fire_ring' or f.kind=='heat_ring' or f.kind=='blast_band' then add(cx,cy)end
   local r=(f.kind=='heat_ring' and f.range or f.radius)+a.hurtRadius+7
   for _,angle in ipairs({0,.8,-.8,1.5,-1.5})do local dx,dy=K.combat_shapes.rotate(nx,ny,angle);add(cx+dx*r,cy+dy*r)end
  end end
  for _,d in ipairs(descs or {})do if d.zone=='fire_ring' or d.zone=='blast_rings' or d.zone=='frenzy' then
   local nx,ny=S.normalize(a.x-o.x,a.y-o.y)
   local ranges=d.zone=='blast_rings' and {d.tune.range*.5,d.tune.range*.7} or d.zone=='frenzy' and {d.tune.range*.5,d.tune.range*.75} or {d.tune.range-d.tune.radius,d.tune.range+d.tune.radius}
   for _,r in ipairs(ranges)do
    for _,angle in ipairs({0,.6,-.6})do
     local dx,dy=K.combat_shapes.rotate(nx,ny,angle)
     add(o.x+(o.hurtX or 0)-(a.emitterX or 0)+dx*r,o.y+(o.hurtY or 0)-(a.emitterY or 0)+dy*r)
    end
   end
  end end
 end
 local function predict(o,seconds)
  local dx,dy=(o.vx or 0)*math.max(0,seconds),(o.vy or 0)*math.max(0,seconds)
  local length=math.sqrt(dx*dx+dy*dy);if length>24 then dx,dy=dx*24/length,dy*24/length end
  return o.x+dx,o.y+dy
 end
 function Z.value(w,a,o,d,descs,travel,reserve,settings,distance,site)
  local x,y=site and site.x or a.x,site and site.y or a.y
  local f=Z.placement(w,a,o,d,x,y);local elapsed=w.time-o.at+travel+d.startup
  if f.parts then
   local value,used=0,{}
   for _,p in ipairs(f.parts)do
    local sx,sy=predict(o,elapsed+p.starts);local ex,ey=predict(o,elapsed+p.duration)
    local hit=touch(p,o,sx,sy,ex,ey,p.starts,p.duration)
    local at=p.starts+(p.duration-p.starts)*(hit or 0);local future=travel+d.startup+at
    if hit and not used[p.stage] and visible(w,p,o,sx+(ex-sx)*hit,sy+(ey-sy)*hit)then
     -- Native roots spend their shared attempt even against a shield or immunity.
     used[p.stage]=true
     local matchup=M.matchup(d,o,a,future,w.time)
     if matchup>0 and M.remaining(o,'protect',w.time-o.at+future)==0 then
      value=value+d.damage/10*p.weight*math.min(2,matchup)*.8*M.control.accuracy(w,a,o,d,future)*M.fields.damageScale(w,a,o,d,future,x,y)
      if d.zone=='frenzy' and M.remaining(o,'root',w.time-o.at+future)==0 then value=value+.25 end
     end
    end
   end
   if value<=0 then return nil,'No exposed target in the scheduled footprint' end
   return value-M.actions.cost(w,a,o,d,descs,value,.8,travel+d.startup)
  end
  if d.zone=='spikes' then
   local count=0
   for _,old in ipairs(o.zones or {})do if old.own and old.kind=='spikes' then
    count=count+1;if M.distance(old.x,old.y,x,y)<20 then return nil,'Existing trap covers this ground' end
   end end
   if count>=3 then return nil,'Three traps already waiting' end
   local px,py=predict(o,elapsed);local ex,ey=predict(o,elapsed+1.2)
   if S.circleSweep(px,py,ex-px,ey-py,x,y,8+(o.r or 8)) then return 2.8 end
   return nil,'No observed approach through the trap'
  end
  if M.matchup(d,o,a,travel+d.startup,w.time)==0 then return nil,'Observed zone immunity' end
  if d.zone~='heat_ring' then
   for _,old in ipairs(o.zones or {})do
    if old.own and old.kind==d.zone and old.duration-age(w,o,old,travel+d.startup)>1
     and M.distance(f.x,f.y,old.x,old.y)<12 then return nil,'Existing zone covers this placement' end
   end
  end
  local px,py=predict(o,elapsed);local window=d.zone=='heat_ring' and f.duration or .65
  local ex,ey=predict(o,elapsed+window)
  local hit=touch(f,o,px,py,ex,ey,0,window)
  if not hit or not visible(w,f,o,px+(ex-px)*hit,py+(ey-py)*hit)then return nil,'No observed contact with the zone' end
  if M.remaining(o,'protect',elapsed+hit*window)>0 then return nil,'Observed protection at zone contact' end
  local matchup=M.matchup(d,o,a,travel+d.startup+hit*window,w.time)
  if matchup==0 then return nil,'Observed immunity at zone contact' end
  local confidence=hit==0 and .9 or d.zone=='heat_ring' and .82 or .65
  local value=d.damage/10*math.min(2,matchup)*confidence
   *M.fields.damageScale(w,a,o,d,travel+d.startup+hit*window,x,y)
  if d.zone=='sand_tomb' then value=value+.6
  elseif d.zone=='fire_ring' then value=value+.25 end
  return value
 end
 return Z
end
