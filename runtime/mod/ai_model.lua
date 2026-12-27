-- Read-only tactical estimates. Opponent information comes ONLY from a delayed
-- observation; the live world supplies own action legality and public geometry.
-- Estimates use authored damage units, not hidden native stats or exact KO rolls.
return function(K, Ground, moveCost, Effects, Actions, Fields, Control, Zones, Copying, Survival, Conditions, Strikes, Mobility, Areas, Reactive, Team, Groups, Passives)
 local S,B=K.sim,K.behaviors
 local Types=require('src.core.game3.battle.types')
 local M={}
 M.budgets={fields=16,zones=24,areas=16,shots=24,beams=12,lines=12,passiveFields=32,allies=8,others=8,
  sites=16,siteWork=192,sharedThreats=32,routeNodes=256}
 M.threatLists={'shots','beams','lines','areas','zones','fields','passiveFields'}
 local function clamp(n,a,b)return math.max(a,math.min(b,n))end
 function M.distance(x,y,tx,ty)return math.sqrt((tx-x)^2+(ty-y)^2)end
 local function attentionDistance(a,f,key)
  local x,y=f.x or a.x,f.y or a.y;local radius=f.radius or f.r or 0
  if (key=='shots' or key=='beams' or key=='lines') and f.dx and f.dy then
   local reach=key=='shots' and math.min(f.remaining or 0,(f.speed or 0)*2.8) or f.range or 0
   local along=math.max(0,math.min(reach,(a.x-x)*f.dx+(a.y-y)*f.dy))
   x,y=x+f.dx*along,y+f.dy*along
  elseif key=='zones' or key=='areas' or key=='others' then
   radius=math.max(radius,f.range or 0,f.length or 0,f.strike and f.strike.range or 0)
  end
  return math.max(0,M.distance(a.x,a.y,x,y)-radius)
 end
 -- Retain nearby/intersecting public footprints, including a distant beam
 -- aimed through the actor. Storage and subsequent forecasts stay bounded;
 -- this pass scans the native lists once and never consults hidden intent.
 function M.limitObservation(a,o)
  o.attention={}
  for key,limit in pairs(M.budgets)do
   local list=o[key]
   if type(list)=='table' and #list>limit then
    local ranked={}
    for index,f in ipairs(list)do
     local score=attentionDistance(a,f,key)
     local at=#ranked+1
     while at>1 and ranked[at-1].score>score do at=at-1 end
     if at<=limit then table.insert(ranked,at,{value=f,score=score,index=index});if #ranked>limit then table.remove(ranked)end end
    end
    -- Keep source order among retained entries so finite shared shields and
    -- simultaneous contacts do not change order merely due to attention.
    table.sort(ranked,function(x,y)return x.index<y.index end)
    local kept={};for _,entry in ipairs(ranked)do kept[#kept+1]=entry.value end
    o.attention[key]=#list-#kept;o[key]=kept
   end
  end
  local total=0;for _,key in ipairs(M.threatLists)do total=total+#(o[key] or {})end
  if total>M.budgets.sharedThreats then
   local selected,rest,kept={},{},0
   local function order(x,y)
    if x.score~=y.score then return x.score<y.score end
    if x.kind~=y.kind then return x.kind<y.kind end
    return x.index<y.index
   end
   for kind,key in ipairs(M.threatLists)do
    selected[key]={};local ranked={}
    for index,f in ipairs(o[key] or {})do ranked[#ranked+1]={key=key,kind=kind,index=index,score=attentionDistance(a,f,key)}end
    table.sort(ranked,order)
    for i,entry in ipairs(ranked)do
     -- Preserve nearby representatives of every present hazard family. A
     -- large volley must not erase all awareness of a field or ground trap.
     if i<=2 then selected[key][entry.index]=true;kept=kept+1 else rest[#rest+1]=entry end
    end
   end
   table.sort(rest,order)
   for i=1,M.budgets.sharedThreats-kept do if rest[i]then selected[rest[i].key][rest[i].index]=true end end
   for _,key in ipairs(M.threatLists)do
    local list=o[key] or {};local out={}
    for index,f in ipairs(list)do if selected[key][index]then out[#out+1]=f end end
    if #out<#list then o.attention[key]=(o.attention[key] or 0)+#list-#out end
    o[key]=out
   end
  end
 end
 function M.remaining(a,key,elapsed)
  local value=key=='sleep' and a.sleep or key=='weaken' and a.weaken
  local entry=a.statuses and a.statuses[key]
  if entry and a.bindLink and (key=='bound' or key=='binding') then value=a.bindLink.remaining end
  return math.max(0,(value or entry and entry.remaining or 0)-(elapsed or 0))
 end
 function M.passive(a)return a.battler and a.battler.customPassive end
 M.effects=Effects(K,M)
 M.actions=Actions(K,M)
 M.fields=Fields(K,M)
 M.control=Control(K,M)
 M.zones=Zones(K,M)
 M.copying=Copying(K,M)
 M.survival=Survival(K,M)
 M.conditions=Conditions(K,M)
 M.strikes=Strikes(K,M)
 M.mobility=Mobility(K,M)
 M.areas=Areas(K,M)
 M.reactive=Reactive(K,M)
 M.team=Team(K,M)
 M.groups=Groups(K,M)
 M.passives=Passives(K,M)
 function M.describe(w,a,key)
  local r=w.library.moves[key];if not r then return nil end
  local t=M.passives.tune(a,r,S.config(r))
  local cue=r.release_events and r.release_events[(a.facing or 0)+1]
  local startup=math.max(0,(cue and cue.ticks or 0)*w.library.timebase.seconds_per_tick/(t.body_speed or 1)+(t.release_delay or 0))+(t.charge_seconds or 0)
  if t.channel then startup=math.min(startup,t.channel_windup or startup)end
  local recovery=t.recovery or .25
  if t.finish_body or t.post_release_speed then
   for _,clip in ipairs(w.library.bodies[tostring(a.species)].clips)do
    if clip.id==r.body_clip then
     local duration=clip.directions[(a.facing or 0)+1].duration_ticks*w.library.timebase.seconds_per_tick
     local speed=t.body_speed or 1
     local after=math.max(0,duration-(startup-(t.charge_seconds or 0))*speed)/speed
     recovery=math.max(recovery,after/(t.post_release_speed or 1)+((t.hit_count or 1)-1)*(t.hit_interval or 0))
     break
    end
   end
  end
  local base=t.channel and t.pulse_cost*math.max(1,math.ceil(.5/t.pulse_interval)) or moveCost(key)
  local cost=w.actionCost and w.actionCost(a,key,base) or base
  local reach=(w.oContactMoves and w.oContactMoves.reach(t) or t.range or 0)+(t.lunge_distance or 0)
  local passive=M.passive(a)
  local rate=passive=='quick_charge' and a.quickChargeReady and 1.5 or passive=='hot_blood' and a.hp<a.maxHP*.5 and 1.2 or 1
  local d={key=key,name=r.name,kind=t.kind,type=r.move_type,category=r.category,tune=t,
   reach=reach,min=t.min_range or 0,startup=startup/rate+(t.vine_extend or 0),startupRate=rate,recovery=recovery,
   cost=cost,damage=not t.no_damage and (t.damage or 0) or 0,status=t.status,duration=t.status_duration or 0,
   heal=t.heal_fraction or t.regen_fraction or (t.rest and .5),self=t.kind=='self',
   ranged=t.kind=='projectile' or t.kind=='ground' or t.kind=='beam' or t.kind=='electric' or t.kind=='strike',
   channel=t.channel,createsCover=t.obstacle_radius~=nil}
  M.actions.describe(d,w,a);M.fields.describe(d);M.control.describe(d);M.zones.describe(d);M.copying.describe(d,w,a,r);M.survival.describe(d,w,a);M.conditions.describe(d);M.strikes.describe(d,w,a);M.mobility.describe(d,w,a);M.areas.describe(d,w,a);M.reactive.describe(d,w,a);M.team.describe(d);M.effects.describe(d,w,a);M.conditions.timing(a,d)
  return d
 end
 function M.available(w,a,d,execute)
  if not d or not d.supported then return false,d and d.unsupported or 'Needs effect adapter' end
  if B.blocked(a,'attack',d.key)then return false,'Condition blocks move' end
  local ownOnly=not execute and (d.control=='imprison' or d.targeting=='missile_lock' or d.dynamic~=nil or d.reactive~=nil or d.teamPolicy~=nil)
  if w.moveUnavailable then local why=w.moveUnavailable(a,d.key,ownOnly);if why then return false,why end end
  if w.canAttack and not w.canAttack(a,d.key,ownOnly)then return false,'Move unavailable' end
  return true
 end
 function M.legal(w,a,d,reserve,execute)
  local ok,why=M.available(w,a,d,execute);if not ok then return false,why end
  if (a.cooldowns[d.key] or 0)>0 then return false,'Cooling down' end
  if a.stamina<d.cost+(d.cost>0 and (math.max(reserve or 0,d.extraReserve or 0)+(d.crash or 0)) or 0)then return false,'Save stamina' end
  return true
 end
 function M.matchup(d,o,a,future,now)
  if not o.type1 then return 1 end
  local value=Types.effectiveness(Types.ID[d.type],o.type1,o.type2)
  if a and M.control.neutralized(a,o,future or 0,(now or o.at)-o.at)then value=math.max(1,value)end
  return value
 end
 function M.clear(w,a,x,y)
  local dx,dy=x-a.x,y-a.y
  if S.wallTime(w,a.x,a.y,dx,dy,math.max(0,a.r-.1))then return false end
  for _,body in ipairs(w.solidBodies or {})do
   local t=S.circleSweep(a.x,a.y,dx,dy,body.x,body.y,a.r+body.r)
   if not body.trainerCrossing and t and (t>0 or (a.x-body.x)*dx+(a.y-body.y)*dy<0)then return false end
  end
  return true
 end
 function M.lane(w,a,o,x,y,d)
  local ox,oy=x+(a.emitterX or 0),y+(a.emitterY or 0)
  local tx,ty=o.x+(o.hurtX or 0),o.y+(o.hurtY or 0)
  if S.wallTime(w,ox,oy,tx-ox,ty-oy,0,-(a.emitterY or 0))then return false end
  return M.groups.lane(w,a,o,x,y,d,w.time-o.at+(d and d.startup or 0))
 end
 function M.inRange(a,o,d,x,y)
  if d.self then return true end
  if d.footRange then return M.distance(x,y,o.x,o.y)<=d.footRange end
  local distance=M.distance(x+(a.emitterX or 0),y+(a.emitterY or 0),o.x+(o.hurtX or 0),o.y+(o.hurtY or 0))
  if d.tune.strict_range then return distance>=d.min and distance<=d.reach end
  return distance>=d.min and distance<=d.reach+(o.hurtRadius or 8)-2
 end
 function M.tile(s,o,x,y)
  local g=s.surfaces;if not g then return nil,false end
  local index=g:index(x,y)
  return index and o.cells and o.cells[index],index and g:baseAt(index)=='water'
 end
 function M.position(s,a,o,x,y,future,route)
  local w=s.world;local benefit,hazard,why=0,0,nil
  local passive=M.passive(a);local cell,water=M.tile(s,o,x,y)
  local b=a.battler or {};local function is(kind)return b.type1==Types.ID[kind] or b.type2==Types.ID[kind]end
  if cell then
   if cell.burn and not is('FIRE')then hazard=hazard+4 end
   if cell.sludge and not cell.ice and not is('POISON') and not is('STEEL') then
    local armor=a.statuses and a.statuses.acid_armor
    if not armor or armor.remaining<=(future or 0) then hazard=hazard+3 end
   end
   if cell.web and not is('BUG')then hazard=hazard+.5 end
   if cell.ice and not is('ICE')then hazard=hazard+.25 end
  end
  if passive=='water_skin' and a.hp<a.maxHP and (not w.waterSkinRemaining or w.waterSkinRemaining(a)>0)
   and (water or cell and cell.wet) and not (cell and cell.ice)then
   benefit=benefit+1.7*math.min(1,(1-a.hp/a.maxHP)*3);why='Recover on wet ground'
  end
  if passive=='wall_shelter' and w.wallShelterAt and w.wallShelterAt(a,x,y)then
   benefit=benefit+.65+(1-a.stamina/a.maxStamina)*.9;why='Use Wall Shelter'
  end
  local clearance=math.min(x-a.r,y-a.r,w.w-x-a.r,w.h-y-a.r)
  -- Preserve room to leave cover; the passive bonus does not erase corner risk.
  if clearance<4 then hazard=hazard+.45 end
  hazard=hazard+M.groups.spacing(a,o,x,y,w.time-o.at+(future or 0))
  local gain,risk,site=M.fields.position(s,a,o,x,y,future or 0)
  benefit=benefit+gain;hazard=hazard+risk;if site then why=site end
  local cover=M.survival.coverValue(s,a,o,x,y,future or 0)
  if cover>0 then benefit=benefit+cover;why='Keep the substitute between you and the threat' end
  benefit=benefit+M.mobility.position(a,o,x,y,w.time-o.at+(future or 0))
  -- Routes account for individual zone contacts below, not a continuous disk.
  if not route then hazard=hazard+M.zones.position(s,a,o,x,y,future or 0)end
  return benefit,hazard,why
 end
 -- Threats are evaluated over the route and the time spent at its end. Sweeps
 -- between samples prevent fast projectiles tunnelling through an estimate.
 function M.risk(s,a,o,x,y,travel,hold,dodge,startupGuard,phase,guard,motion)
  local w=s.world;local horizon=math.min(2.8,math.max(.25,travel+hold));local elapsed=w.time-o.at
  local steps=math.ceil(horizon/.10);local total=0;local counted={};local contacts={};local zoneState={};local fieldState={};local gazeState={};local areaState={};local passiveState={}
  fieldState.bounds={minX=math.min(a.x,x),maxX=math.max(a.x,x),minY=math.min(a.y,y),maxY=math.max(a.y,y)}
  for _,leg in pairs({phase=phase,motion=motion})do
   if type(leg)=='table' and leg.x and leg.y then local box=fieldState.bounds
    box.minX=math.min(box.minX,leg.x);box.maxX=math.max(box.maxX,leg.x)
    box.minY=math.min(box.minY,leg.y);box.maxY=math.max(box.maxY,leg.y)
   end
  end
  local sources={o};for _,other in ipairs(o.others or {})do sources[#sources+1]=other end
  local function contact(at,weight,threat)
   contacts[#contacts+1]={at=at,weight=weight,category=threat.category,damaging=threat.damaging,delivery=threat.delivery,
    x=threat.sourceX,y=threat.sourceY,snapshot=threat,friendly=threat.friendly,sourceId=threat.sourceId}
  end
  local function pos(t,before)
   if before and motion and motion.instant and math.abs(t-motion.start)<1e-8 then t=t-1e-7 end
   local moving=M.conditions.motion(a,t)
   if phase and t>=travel then
    local f=phase.travel>0 and clamp((moving-M.conditions.motion(a,travel)-phase.start)/phase.travel,0,1) or 1
    return x+(phase.x-x)*f,y+(phase.y-y)*f
   end
   if motion and t>=travel then
    local since=M.conditions.commitTime(a,t,motion.start)-motion.start
    local f=since<0 and 0 or motion.seconds>0 and math.min(1,since/motion.seconds) or 1
    if motion.returnSeconds and since>motion.turnAt then f=math.max(0,1-(since-motion.turnAt)/motion.returnSeconds)end
    return x+(motion.x-x)*f,y+(motion.y-y)*f
   end
   if not dodge then moving=M.mobility.routeTime(a,t)end
   local f=travel>0 and math.min(1,moving/math.max(.001,dodge and travel or M.mobility.routeTime(a,travel))) or 1;return a.x+(x-a.x)*f,a.y+(y-a.y)*f
  end
  local function phased(t)return phase and not M.conditions.sleeping(a,t) and t>=travel+phase.start and t<=travel+phase.finish end
  local function guarding(t)return M.remaining(a,'protect',t)>0 or guard and (not guard.kind or guard.kind=='protect') and t>=guard.start and t<=guard.finish end
  local function movedGuard(t)return motion and motion.invulnerable and t>=motion.start and t<motion.start+motion.invulnerable end
  local function invulnerable(t)return (a.invulnerable or 0)>t or phased(t) or guarding(t) or movedGuard(t) or dodge and not M.conditions.sleeping(a,t) and t>=w.rules.dodge.invulnerable_start and t<=w.rules.dodge.invulnerable_end end
  local function passiveImmune(t)return phased(t) or guarding(t)end
  local function zoneImmune(kind,t)
   if kind=='spikes' then return phased(t)end
   if guarding(t)then return true end
   if kind=='sand_tomb' then
    return dodge and t<=w.rules.dodge.duration or phase and t>travel and t<travel+phase.finish+phase.start
   end
   return invulnerable(t)
  end
  local function incoming(t,projectile,damaging)
   if not damaging then return 1 end
   local duration=type(startupGuard)=='table' and startupGuard.duration or startupGuard
   local reduction=type(startupGuard)=='table' and startupGuard.scale or .7
   local scale=duration and t>=travel and t<travel+duration and reduction or 1
   if projectile and not dodge and t<travel and M.passive(a)=='glancing_flight' then scale=scale*.8 end
   return scale
  end
  local cut=motion and motion.instant and motion.start>0 and motion.start<horizon and motion.start
  local times={};for i=0,steps do
   local at=i*horizon/steps;times[#times+1]=at
   if cut and math.abs(at-cut)<1e-8 then cut=nil end
  end
  if cut then times[#times+1]=cut;table.sort(times)end
  for i=2,#times do
   local t0,t1=times[i-1],times[i]
   local sample=motion and motion.instant and math.abs(t1-motion.start)<1e-8 and t1-1e-7 or t1
   local ax,ay=pos(t0);local bx,by=pos(t1,true);local body=M.survival.body(a,t1)
   local _,hazard=M.position(s,a,o,bx,by,t1,true);if not phased((t0+t1)/2)then total=total+hazard*(t1-t0)end
   total=total+M.zones.risk(s,body,o,zoneState,ax,ay,bx,by,t0,t1,zoneImmune,contact)
   total=total+M.areas.risk(s,body,o,areaState,ax,ay,bx,by,t0,t1,
    function(t,statusOnly)
     if not statusOnly then return invulnerable(t)end
     return phased(t) or guarding(t) or dodge and not M.conditions.sleeping(a,t) and t>=w.rules.dodge.invulnerable_start and t<=w.rules.dodge.invulnerable_end
    end,function(t)return phase and t>travel and t<travel+phase.finish+phase.start and not M.conditions.sleeping(a,t)end,contact)
   total=total+M.fields.risk(s,a,o,fieldState,ax,ay,bx,by,t0,t1,
    function(t)return phased(t) or dodge and not M.conditions.sleeping(a,t) and t>=w.rules.dodge.invulnerable_start and t<=w.rules.dodge.invulnerable_end end,guarding,contact)
   for index,source in ipairs(sources)do
    gazeState[index]=gazeState[index] or {}
    total=total+M.conditions.gazeRisk(s,a,source,gazeState[index],ax,ay,bx,by,t0,t1,
     function(t)return phased(t) or dodge and not M.conditions.sleeping(a,t) and t>=w.rules.dodge.invulnerable_start and t<=w.rules.dodge.invulnerable_end end,guarding,contact)
   end
   total=total+M.fields.weatherHazard(w,a,o,t1)*(t1-t0)
   total=total+M.passives.fieldRisk(s,a,o,passiveState,bx,by,t1,passiveImmune)
   for _,p in ipairs(o.shots or {})do
    local identity=p.threat or p
    local begin=math.max(t0,(p.delay or 0)-elapsed)
    local age=elapsed+begin-(p.delay or 0);local speed=p.speed or 0
    if begin<t1 and not counted[identity] and (p.grounded or speed*age<=(p.remaining or 0))then
     local px,py=p.x+p.dx*speed*age,p.y+p.dy*speed*age
     local dt=math.min(t1-begin,speed>0 and math.max(0,p.remaining-speed*age)/speed or t1-begin)
     -- Most visible projectiles span this whole sample. Reuse the route's
     -- already-resolved endpoints, including sleep/phase/instant movement;
     -- only delayed spawns and range expiry need an extra motion query.
     local sx,sy=ax,ay;local ex,ey=bx,by
     if begin~=t0 then sx,sy=pos(begin)end
     if dt~=t1-begin then ex,ey=pos(begin+dt,true)end
     local hit=S.circleSweep(sx+(body.hurtX or 0),sy+(body.hurtY or 0),(ex-sx)-p.dx*speed*dt,(ey-sy)-p.dy*speed*dt,px,py,body.hurtRadius+p.radius)
     local at=begin+(hit or 0)*dt
     local flight=math.max(0,elapsed+at-(p.delay or 0))
     local weight=p.predicted and 1.7 or 2.6
     local useful=p.damaging or not p.status or M.effects.statusUseful(a,{status=p.status,status_duration=p.statusDuration},at)
     if hit and useful and M.groups.susceptible(a,p,elapsed+at) and not invulnerable(at)
      and (p.throughWalls or not S.wallTime(w,p.x,p.y,p.dx*speed*flight,p.dy*speed*flight,0,p.groundOffset))then
      weight=weight*incoming(at,true,p.damaging);total=total+weight;counted[identity]=true;contact(at,weight,p)
     end
    end
   end
   for _,beam in ipairs(o.beams or {})do
    if not counted[beam] and beam.remaining>elapsed+sample and M.groups.susceptible(a,beam,elapsed+sample) and not invulnerable(sample) then
     local dx,dy=bx+(body.hurtX or 0)-beam.x,by+(body.hurtY or 0)-beam.y
     local age=(beam.age or 0)+elapsed+sample
     local reach=beam.range*(beam.growTime and math.min(1,math.max(0,age)/beam.growTime) or 1)
     if age>=0 and not beam.attempted and K.combat_shapes.touchesSector(dx,dy,beam.dx,beam.dy,reach,beam.halfAngle or 0,body.hurtRadius+beam.radius)
      and not S.wallTime(w,beam.x,beam.y,dx,dy,0,beam.groundOffset)then
      local weight=2*incoming(sample,false,beam.damaging);total=total+weight;counted[beam]=true;contact(sample,weight,beam)
     end
    end
   end
  end
  for _,source in ipairs(sources)do
   local strike=source.strike
   if strike then
    local at=strike.contact-elapsed
    if at>=-(strike.duration or .06) and at<=horizon and not invulnerable(math.max(0,at)) and M.groups.susceptible(a,strike,elapsed+math.max(0,at)) and M.mobility.strikeUseful(w,a,source,strike,math.max(0,at))then
     local px,py=pos(math.max(0,at));local dx,dy=px-source.x,py-source.y;local body=M.survival.body(a,math.max(0,at))
     local distance=M.distance(px,py,source.x,source.y)
     local inside=distance<strike.range+body.hurtRadius+strike.radius and (strike.radial or dx*strike.dx+dy*strike.dy>distance*.35)
     if strike.halfAngle then
      dx,dy=px+(body.hurtX or 0)-strike.x,py+(body.hurtY or 0)-strike.y
      inside=K.combat_shapes.touchesSector(dx,dy,strike.dx,strike.dy,strike.range,strike.halfAngle,body.hurtRadius+strike.radius)
     end
     if inside and not S.wallTime(w,strike.x or source.x,strike.y or source.y,dx,dy,0,strike.groundOffset)then local weight=2.4*incoming(math.max(0,at),false,strike.damaging);total=total+weight;contact(math.max(0,at),weight,strike)end
    end
   end
  end
  for _,line in ipairs(o.lines or {})do
   local at=line.at-elapsed
   if line.speed then
    local along=(a.x+a.hurtX-line.x)*line.dx+(a.y+a.hurtY-line.y)*line.dy
    at=at+clamp(along-line.radius-a.hurtRadius,0,line.range)/line.speed
   end
   if at>=0 and at<=horizon and not invulnerable(at)then
    local px,py=pos(at);local body=M.survival.body(a,at)
    local hit=S.circleSweep(line.x,line.y,line.dx*line.range,line.dy*line.range,px+(body.hurtX or 0),py+(body.hurtY or 0),body.hurtRadius+line.radius)
    local wall=hit and S.wallTime(w,line.x,line.y,line.dx*line.range,line.dy*line.range,line.radius,line.groundOffset)
    local useful=line.damaging or not line.status or M.effects.statusUseful(a,{status=line.status,status_duration=line.statusDuration},at)
    if hit and useful and M.groups.susceptible(a,line,elapsed+at) and (not wall or hit<wall)then local weight=1.9*incoming(at,false,line.damaging);total=total+weight;contact(at,weight,line)end
   end
  end
  for _,source in ipairs(sources)do total=total+M.conditions.flashRisk(s,a,source,pos,horizon,contact)end
  table.sort(contacts,function(a,b)return a.at<b.at end)
  local budget={}
  for _,hit in ipairs(contacts)do
   local px,py=pos(hit.at)
   local scale=M.survival.scale(a,hit,budget,guard,elapsed,px,py)
   scale=scale*M.passives.defense(w,a,hit,budget,scale)
   -- Acute attacks use the actor's committed read, with a shorter defensive
   -- prediction window than its offensive planning horizon. Distant contact
   -- is a caution, not a precise promise to dodge several seconds in advance.
   local read=o.threatReads and hit.snapshot.threat and o.threatReads[hit.snapshot.threat]
   if read then
    scale=scale*read
    if o.foresight and hit.at>o.foresight then scale=scale*.25 end
   end
   total=total-hit.weight*(1-scale);hit.weight=hit.weight*scale
  end
  return total,contacts
 end
 function M.observe(s,a,target,o,actorOnly)
  local w=s.world
  if target.battler and o.visible then o.type1,o.type2=target.battler.type1,target.battler.type2 end
  o.recovering=o.visible and w.oContactMoves and w.oContactMoves.recovering(w,target) or false
  o.recoveryLeft=0
  if o.recovering and target.statuses.recharging then
   -- An incoming hit can cancel the pose while the recharge continues.
   o.recoveryLeft=target.statuses.recharging.remaining
  elseif o.recovering then
   local c=target.attack;local t=S.config(w.library.moves[c.key])
   o.recoveryLeft=math.max(0,c.bodyEnd-c.age)
   if t.revision=='cannon' then
    local active=K.combat_shapes.contactTiming(w,c,t)
    o.recoveryLeft=math.max(0,math.max(c.bodyEnd or 0,c.release+active+t.recovery)-c.age)
   end
  end
  o.cells={};o.allies={};o.beams={};o.lines={}
  if o.visible and target.attack and not target.attack.released then
   local c=target.attack;local r=w.library.moves[c.key];local t=S.config(r)
   if t.revision=='p_hyper' or t.revision=='cannon' then
    o.lines[1]={threat=c,x=target.x+target.emitterX,y=target.y+target.emitterY,dx=c.dx,dy=c.dy,range=t.range,radius=t.radius,
     at=math.max(0,c.release-c.age)/(c.startupRate or 1),groundOffset=-target.emitterY,
     speed=t.revision=='p_hyper' and t.speed or nil,
     type=r.move_type,category=r.category,damaging=true,delivery='beam',sourceX=target.x,sourceY=target.y}
   elseif t.kind=='beam' and not t.channel and (not t.revision or t.stream_seconds or t.cone_degrees) then
    local starts=math.max(0,c.release-c.age)/(c.startupRate or 1)
    local duration=K.combat_shapes.contactTiming(w,c,t)
    if t.stream_seconds then duration=t.stream_seconds elseif t.cone_degrees then duration=.24/(t.release_speed or 1)end
    o.beams[1]={threat=c,x=target.x+target.emitterX,y=target.y+target.emitterY,dx=c.dx,dy=c.dy,range=t.range,
     radius=t.radius or 0,halfAngle=math.rad(t.cone_degrees or 0),age=-starts,growTime=t.stream_seconds and t.stream_seconds*.65,
     remaining=starts+duration,predicted=true,groundOffset=-target.emitterY,type=r.move_type,category=r.category,
     damaging=not t.no_damage and (t.damage or 0)>0,delivery='beam',sourceX=target.x,sourceY=target.y}
   end
  end
  if not actorOnly then
  if s.surfaces then
   -- Query the native grid locally: remote painted cells must not make every
   -- observer scan the entire battlefield. Preserve the exact sight radius.
   s.surfaces:each(a.x,a.y,160,function(index,x,y)
    local c=s.surfaces.cells[index]
    if c and (x-a.x)^2+(y-a.y)^2<160^2 then
     o.cells[index]={wet=not not c.wet,ice=not not c.ice,burn=not not c.burn,sludge=not not c.sludge,web=not not c.web,sand=not not c.sand,
      sludgeSlow=c.sludgeSkin and c.sludgeSkin.team~=(a.team or a.id) and c.sludgeSkin.expires-w.time or 0,
      frostSlow=c.frostTeam and c.frostTeam~=(a.team or a.id) and (c.frostUntil or 0)-w.time or 0}
    end
   end)
  end
  for _,ally in ipairs(w.actors)do
   if ally~=a and not S.hostile(a,ally) and ally.hp>0 and not ally.withdrawn and B.trackable(ally) then
    o.allies[#o.allies+1]={id=ally.id,bodyRadius=ally.r,vx=ally.moving and ally.moveVX or 0,vy=ally.moving and ally.moveVY or 0,x=ally.x+(ally.hurtX or 0),y=ally.y+(ally.hurtY or 0),r=ally.hurtRadius,footX=ally.x,footY=ally.y,hurtX=ally.hurtX,hurtY=ally.hurtY,hurtRadius=ally.hurtRadius,
     type1=ally.battler and ally.battler.type1,type2=ally.battler and ally.battler.type2}
   end
  end
  for _,beam in ipairs(w.beams or {})do
   if beam.owner~=a.id then
    local r=w.library.moves[beam.key];local t=S.config(r);local source=w.actors[beam.owner]
    local visible=source and B.trackable(source) and not source.withdrawn
    if beam.advancing and not beam.hits[a.id] then
     o.lines[#o.lines+1]={threat=beam.attack,at=0,speed=t.speed,range=t.range-beam.length,radius=t.radius,
      x=beam.x+beam.dx*beam.length,y=beam.y+beam.dy*beam.length,dx=beam.dx,dy=beam.dy,groundOffset=beam.groundOffset,
      type=r.move_type,category=r.category,damaging=true,delivery='beam',sourceId=beam.owner,
      friendly=source and not S.hostile(a,source),sourceX=visible and source.x,sourceY=visible and source.y,
      neutralFor=visible and M.groups.neutral(a,source) or 0}
    elseif t.revision~='p_hyper' and t.revision~='cannon' then
     local remaining=beam.duration-beam.age
     if not t.stream_seconds and not t.cone_degrees and beam.attack then
      local active,count,interval=K.combat_shapes.contactTiming(w,beam.attack,t)
      remaining=math.min(remaining,beam.attack.release+active+(count-1)*interval-beam.attack.age)
     end
     o.beams[#o.beams+1]={threat=beam.attack or beam,x=beam.x,y=beam.y,dx=beam.dx,dy=beam.dy,range=t.range or 0,
     radius=t.radius or 4,remaining=remaining,groundOffset=beam.groundOffset,
     age=beam.age,growTime=t.stream_seconds and t.stream_seconds*.65,halfAngle=math.rad(t.cone_degrees or 0),
     attempted=beam.hits and beam.hits[a.id],delivery='beam',
     type=r.move_type,category=r.category,damaging=not t.no_damage and (t.damage or 0)>0,sourceX=visible and source.x,sourceY=visible and source.y,
     friendly=source and not S.hostile(a,source),sourceId=beam.owner,neutralFor=visible and M.groups.neutral(a,source) or 0}end
   end
  end
  end
  if o.strike then
   o.strike.radial=o.attackDelivery=='area' or o.attackDelivery=='ground'
   o.strike.type=o.attackType;o.strike.category=o.attackCategory;o.strike.damaging=o.attackDamaging;o.strike.sourceX=o.x;o.strike.sourceY=o.y;o.strike.delivery=o.attackDelivery
   if target.attack and (o.attackDelivery=='melee' or o.attackDelivery=='vines')then
    local t=S.config(w.library.moves[target.attack.key])
    local active,count,interval=K.combat_shapes.contactTiming(w,target.attack,t)
    o.strike.duration=active+(count-1)*interval
   end
  end
  if not actorOnly then M.fields.observe(s,a,target,o)end
  M.control.observe(s,a,target,o)
  M.zones.observe(s,a,target,o,actorOnly)
  if not actorOnly then M.survival.observe(s,a,target,o)end
  M.conditions.observe(s,a,target,o)
  M.strikes.observe(s,a,target,o)
  M.mobility.observe(s,a,target,o)
  M.passives.observe(s,a,target,o,actorOnly)
  M.areas.observe(s,a,target,o,actorOnly)
  if not actorOnly then
   M.reactive.observe(s,a,target,o)
   M.groups.label(a,target,o,w)
   M.groups.observe(s,a,target,o)
   M.limitObservation(a,o)
  end
 end
 function M.points(s,a,o,preferred,descs)
  local points={{x=a.x,y=a.y}};local w=s.world
  local function add(x,y,routeProgress)
   if x<a.r+1 or y<a.r+1 or x>w.w-a.r-1 or y>w.h-a.r-1 then return end
   if M.distance(x,y,o.x,o.y)<a.r+(o.r or 8)+2 then return end
   if M.clear(w,a,x,y) and M.mobility.allowed(a,o,x,y)then points[#points+1]={x=x,y=y,routeProgress=routeProgress}end
  end
  for _,r in ipairs({24,56,96})do for i=0,7 do local angle=i*math.pi/4;add(a.x+math.cos(angle)*r,a.y+math.sin(angle)*r)end end
  local nx,ny=S.normalize(a.x-o.x,a.y-o.y)
  for _,angle in ipairs({0,.6,-.6})do
   local dx,dy=K.combat_shapes.rotate(nx,ny,angle);add(o.x+dx*preferred,o.y+dy*preferred)
  end
  -- The preferred ranged band must not erase a mixed toolkit's close range.
  -- Fixed 24/56/96-pixel offsets can all skip the small legal melee opening
  -- when a player walks inside a skirmisher's minimum projectile range.
  local radii,seen={},{}
  for _,d in ipairs(descs or {})do
   if d.damage>0 and not d.self and not d.phase and not d.mobility and d.reach>0 then
    local radius=math.max(a.r+(o.r or 8)+3,d.min+4,d.reach*.65+(o.hurtRadius or 8))
    local bucket=math.floor(radius/8)
    if not seen[bucket]then seen[bucket]=true;radii[#radii+1]=radius end
   end
  end
  table.sort(radii)
  for i=1,math.min(4,#radii)do add(o.x+nx*radii[i],o.y+ny*radii[i])end
  if s.ground and s.ground.passable and Ground.walkBlocked(w,a.x,a.y,o.x-a.x,o.y-a.y,a.r,S)then
   a.aiNavigation=a.aiNavigation or {budget=M.budgets.routeNodes,lookahead=3}
   local x,y,advances=Ground.waypoint(s.ground,a,o,w,S,a.aiNavigation)
   -- A detour can initially increase straight-line distance. The native
   -- footprint-aware route supplies progress toward the copied target, so
   -- standing against cover does not beat its first useful sideways step.
   if advances then
    -- Stay inside even a slow fighter's planning horizon.
    local length=M.distance(a.x,a.y,x,y)
    local fraction=math.min(1,math.max(12,a.speed*.75)/math.max(1,length))
    add(a.x+(x-a.x)*fraction,a.y+(y-a.y)*fraction,length*fraction)
   end
  else a.aiNavigation=nil
  end
  M.strikes.points(s,a,o,add,descs);M.areas.points(s,a,o,add,descs)
  M.groups.points(s,a,o,add,preferred)
  M.fields.points(s,a,o,add)
  M.zones.points(s,a,o,add,descs)
  return points
 end
 M.clamp=clamp
 return M
end
