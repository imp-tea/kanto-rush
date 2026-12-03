-- Disruption and counterplay use remembered public releases and projected
-- contacts. No enemy move slots, cooldown tables, items or native damage rolls.
return function(K,M)
 local C={};local S=K.sim;local Types=require('src.core.game3.battle.types')
 local restrictions={disabled=true,encore=true,taunt=true,torment=true,imprison=true}
 local counters={counter_ready='physical',mirror_coat='special',vital_throw='physical'}
 local targeting={identified=true,odor_sleuth=true,missile_lock=true,sure_shot=true}
 function C.describe(d)
  if restrictions[d.status] and not d.tune.revision then d.control=d.status end
  if counters[d.status] and d.self then d.counter=counters[d.status] end
  if targeting[d.status] then d.targeting=d.status end
  if d.tune.revision=='revenge' then d.brace=true;d.startup=.55/d.startupRate end
 end
 local function copy(t)local out={};for k,v in pairs(t)do out[k]=v end;return out end
 function C.observe(s,a,target,o)
  if not o.visible then return end
  -- Identity tokens are compared only; no stats/loadouts are read through them.
  o.targetToken=target.battler or target
  local mark=target.statuses.identified
  local source=a.battler and a.battler.mon or a
  local left=mark and mark.sources and mark.sources[source]
  o.markSource=left and source or nil
  o.statuses.identified=left and {remaining=left} or nil
  if target.statuses.evasion and o.statuses.evasion then o.statuses.evasion.multiplier=target.statuses.evasion.multiplier end
  local c=target.attack
  if c then
   local r=s.world.library.moves[c.key];local t=S.config(r)
   o.action={id=c.id,key=c.key,category=r.category,type=r.move_type,kind=t.kind,status=t.status,revision=t.revision,
    damaging=not t.no_damage and (t.damage or 0)>0,range=t.range or 0,heal=t.heal_fraction or t.regen_fraction,
    started=o.at-math.min(c.age,c.release)/(c.startupRate or 1)-math.max(0,c.age-c.release),
    releaseAt=o.at+(c.release-c.age)/(c.released and 1 or c.startupRate or 1),released=not not c.released,cooldown=t.cooldown or 0}
   o.action.mirrorWitness=(target.x-a.x)^2+(target.y-a.y)^2<=120^2
    and not S.wallTime(s.world,a.x,a.y,target.x-a.x,target.y-a.y,0,0)
   -- A visible projectile windup can be anticipated, with less confidence than
   -- a released shot. Keep its observed aim; never substitute later live aim.
   if not c.released and t.kind=='projectile' and t.speed and not t.channel and (o.action.damaging or t.status)then
    local dx,dy=c.dx,c.dy;local bend=target.statuses.q_kinesis
    local delay=math.max(0,c.release-c.age)/(c.startupRate or 1)
    if bend and bend.remaining>delay and not c.qVolleyPrepared then dx,dy=K.combat_shapes.rotate(dx,dy,math.rad((bend.sign or 1)*20))end
    o.shots[#o.shots+1]={x=target.x+target.emitterX,y=target.y+target.emitterY,dx=dx,dy=dy,
     speed=t.speed,remaining=t.range,radius=t.radius or 3,delay=delay,
     threat=c,predicted=true,type=r.move_type,category=r.category,damaging=o.action.damaging,status=t.status,statusDuration=t.status_duration,utilityDecoy=t.revision and t.revision:match('^q_')~=nil,delivery=t.kind,sourceX=target.x,sourceY=target.y,
     groundOffset=-target.emitterY,throughWalls=t.through_walls}
   end
  end
  for _,key in ipairs({'disabled','encore'})do
   local st=target.statuses[key]
   if st and o.statuses and o.statuses[key]then o.statuses[key].markedMove=st.markedMove end
  end
 end
 function C.identified(a,o,future,elapsed)
  return o.markSource==(a.battler and a.battler.mon or a) and M.remaining(o,'identified',(elapsed or 0)+(future or 0))>0
 end
 function C.neutralized(a,o,future,elapsed)
  return M.remaining(a,'odor_sleuth',future)>0 or C.identified(a,o,future,elapsed)
 end
 local function guidable(d)return d.kind=='projectile' or d.tune.revision=='hydro' or d.tune.revision=='comet' end
 function C.guided(a,o,d,future)
  local mark=a.statuses.missile_lock
  return guidable(d) and mark and mark.battler==o.targetToken and M.remaining(a,'missile_lock',future)>0
 end
 local function bendScale(a,o,d,release,lock)
  return d.tune.kind=='projectile' and M.remaining(a,'q_kinesis',release)>0 and ((lock or C.guided(a,o,d,release)) and .9 or .65) or 1
 end
 function C.accuracy(w,a,o,d,future,release)
  local bend=bendScale(a,o,d,release or future)
  if d.tune.sure_hit or M.passive(a)=='electrostatic' or M.remaining(a,'sure_shot',future)>0 or C.guided(a,o,d,release or future)then return bend end
  local own=1
  for _,key in ipairs({'inaccurate','sand_wake','mud_blind'})do
   if M.remaining(a,key,future)>0 then own=math.min(own,key=='mud_blind' and .5 or a.statuses[key].multiplier or .7)end
  end
  local evasion=0;local elapsed=w.time-o.at+future
  if not C.identified(a,o,future,w.time-o.at) and M.remaining(o,'scented',elapsed)==0 and M.remaining(o,'evasion',elapsed)>0 then
   evasion=o.statuses.evasion.multiplier or .25
  end
  return bend*own*(1-math.min(.9,math.max(0,evasion)))
 end
 function C.targetingValue(w,a,o,d,descs,travel,reserve,settings,distance,site)
  local future=travel+d.startup;local elapsed=w.time-o.at+future
  if d.targeting=='identified' then
   if not M.effects.statusUseful(o,d.tune,elapsed)then return nil,'Mark active or protected' end
  elseif M.remaining(a,d.status,future)>.5 and (d.targeting~='missile_lock' or a.statuses.missile_lock.battler==o.targetToken)then
   return nil,'Targeting effect already active'
  end
  local x,y=site and site.x or a.x,site and site.y or a.y
  distance=distance or M.distance(x,y,o.x,o.y)
  if d.targeting=='missile_lock' and distance>90 then return nil,'Observed target outside reliable lock range' end
  local best,key=0,nil
  for _,f in ipairs(descs)do
   if f.damage>0 and f.action~='charge' and M.available(w,a,f) and a.stamina>=d.cost+f.cost+reserve
    and (d.targeting~='missile_lock' or guidable(f)) and (not f.ranged or M.lane(w,a,o,x,y,f))then
    local gap=math.max(0,distance-f.reach-(o.hurtRadius or 8)+2)/math.max(1,a.speed)
    local wait=math.max(gap,(a.cooldowns[f.key] or 0)-future-d.recovery)
    local release=future+d.recovery+wait+f.startup
    local contact=release+(f.kind=='projectile' and distance/math.max(1,f.tune.speed or 120) or 0)
    local required=d.targeting=='missile_lock' and release or contact
    if required-future<d.duration-.2 and M.remaining(o,'protect',w.time-o.at+contact)==0 then
     local before=M.matchup(f,o,a,contact,w.time)
     local after=(d.targeting=='identified' or d.targeting=='odor_sleuth') and math.max(1,before) or before
     local accuracy=C.accuracy(w,a,o,f,contact,release);local improved=accuracy
     if d.targeting=='sure_shot' or d.targeting=='missile_lock' then improved=bendScale(a,o,f,release,d.targeting=='missile_lock')
     elseif d.targeting=='identified' and not C.identified(a,o,contact,w.time-o.at)
      and M.remaining(o,'scented',w.time-o.at+contact)==0 and M.remaining(o,'evasion',w.time-o.at+contact)>0 then
      improved=math.min(1,accuracy/math.max(.1,1-(o.statuses.evasion.multiplier or .25)))
     end
     local gain=math.min(2,after)*improved-math.min(2,before)*accuracy
     if d.targeting=='missile_lock' and (o.vx or 0)^2+(o.vy or 0)^2>100 then gain=gain+.3*math.min(2,after)end
     local value=f.damage/10*gain
     if value>best then best,key=value,f.key end
    end
   end
  end
  if best>.15 then return .5+best*1.4*settings.follow,nil,key end
  return nil,'No affordable follow-up gains from targeting'
 end
 function C.braceValue(s,a,o,d,travel,x,y)
  if a.hp/a.maxHP<.4 then return 0 end
  local _,contacts=M.risk(s,a,o,x,y,travel,d.startup)
  for _,hit in ipairs(contacts)do
   if not hit.friendly and hit.damaging and hit.at>travel+.02 and hit.at<travel+d.startup-.02 then
    return d.damage/10*.8*math.min(1,hit.weight/2.6)
   end
  end
  return 0
 end
 function C.context(w,b,o)
  if not o then return o end
  local t=b.tactics;t.memory=t.memory or {moves={},order={}}
  local m=t.memory;local action=o.visible and o.action;local span=t.settings.memory or 8
  -- Only releases actually seen in delayed snapshots count. A last-used field
  -- on the live actor would reveal moves performed while out of sight.
  if action and action.released and m.serial~=action.id then
   m.serial=action.id
   local previous=m.moves[action.key];local entry=copy(action)
   entry.count=(previous and w.time-previous.releaseAt<=span and previous.count or 0)+1
   entry.streak=m.last and w.time-m.last.releaseAt<=span and m.last.key==entry.key and m.last.streak+1 or 1
   for i,key in ipairs(m.order)do if key==entry.key then table.remove(m.order,i);break end end
   m.order[#m.order+1]=entry.key
   m.moves[entry.key]=entry;m.last=entry
   if #m.order>8 then m.moves[table.remove(m.order,1)]=nil end
  end
  local knowledge={moves={}}
  for _,key in ipairs(m.order)do
   local entry=m.moves[key]
   if w.time-entry.releaseAt<=span then knowledge.moves[#knowledge.moves+1]=copy(entry)end
  end
  if m.last and w.time-m.last.releaseAt<=span then knowledge.last=copy(m.last)end
  local out=copy(o);out.knowledge=knowledge;return out
 end
 function C.counterValue(s,a,o,d,travel,x,y,active)
  local w=s.world
  if not active and M.remaining(a,d.status)>0 then return nil,'Counter stance already active' end
  local throwing=d.status=='vital_throw'
  if a.hp/a.maxHP<(throwing and .3 or d.counter=='physical' and .4 or .2)then return nil,'Too little HP to invite a hit' end
  if M.matchup(d,o,a,travel+d.startup,w.time)==0 then return nil,'Observed immunity to the return' end
  local start=travel+d.startup
  local duration=active or d.duration
  local _,contacts=M.risk(s,a,o,x,y,travel,d.startup+duration)
  for _,hit in ipairs(contacts)do
   if not hit.friendly and hit.weight>.05 and hit.category==d.counter and hit.damaging and hit.at>=start+(active and 0 or .03) and hit.at<start+duration-.04
    and hit.x and hit.y and M.remaining(o,'protect',w.time-o.at+hit.at)<=0 and M.matchup(d,o,a,hit.at,w.time)>0 then
    local distance=M.distance(x,y,hit.x,hit.y)
    local reach=throwing and 24 or d.counter=='physical' and 30+a.r+(o.r or 8)+2 or d.tune.range
    if (not throwing or hit.delivery=='melee' or hit.delivery=='vines') and distance<=reach
     and not S.wallTime(w,x,y,hit.x-x,hit.y-y,d.counter=='physical' and a.r or 0)then
     return hit.weight*(d.counter=='physical' and 1.55 or 1.7)
    end
   end
  end
  return nil,'No matching contact inside the counter window'
 end
 function C.value(w,a,o,d,descs,travel,reserve,settings,distance,site)
  if d.targeting then return C.targetingValue(w,a,o,d,descs,travel,reserve,settings,distance,site)end
  if d.counter then
   if not site then return nil,'Counter needs a contact forecast' end
   return C.counterValue(site.s,a,o,d,travel,site.x,site.y)
  end
  local elapsed=w.time-o.at+travel+d.startup
  if not M.effects.statusUseful(o,d.tune,elapsed)then return nil,'Restriction active or protected' end
  local known=o.knowledge or {};local last=known.last
  if d.control=='imprison' then
   local own={};local function canonical(key)
    local r=w.library.moves[key];return (r and (r.borrowedFrom or r.id) or key):match('[^:]+$')
   end
   for _,key in pairs(a.moves)do own[canonical(key)]=true end
   local common,free,seen=0,false,{}
   for _,move in ipairs(known.moves or {})do
    local name=canonical(move.key)
    if not seen[name]then
     seen[name]=true
     if own[name]then common=common+1 else free=true end
    end
   end
   -- A fully overlapping native loadout keeps one slot. Seeing a second
   -- shared move or a non-shared alternative proves a seal can be useful.
   if common>0 and (free or common>1)then return 1.5+math.min(2,common)*.4 end
   return nil,'No observed sealable move overlap'
  end
  if d.control=='taunt' then
   local utility=o.action and o.action.category=='status'
   for _,move in ipairs(known.moves or {})do if move.category=='status' then utility=true;break end end
   return utility and 1.9 or nil,'No observed utility move to deny'
  end
  if not last then return nil,'No observed release to restrict' end
  if d.control=='disabled' then
   local wait=last.started+last.cooldown-w.time-travel-d.startup
   if wait>=d.duration-.5 then return nil,'Observed move is still recovering through the disable window' end
   return 1.35+math.min(3,last.streak)*.3+(last.damaging and .25 or 0)
  elseif d.control=='torment' then
   if last.streak<2 then return nil,'No observed repeated release' end
   local disabled=o.statuses and o.statuses.disabled
   if disabled and disabled.markedMove==last.key and M.remaining(o,'disabled',elapsed)>1 then return nil,'Repeated move already disabled' end
   return 1.25+math.min(3,last.streak)*.3
  elseif d.control=='encore' then
   local wasteful=last.kind=='self' and (last.status and M.remaining(o,last.status,elapsed)>1
    or last.heal and o.hp and o.hp>=o.maxHP*.85)
   if last.damaging then
    local b=a.battler or {}
    local matchup=Types.effectiveness(Types.ID[last.type],b.type1,b.type2)
    wasteful=matchup==0 or (distance or M.distance(a.x,a.y,o.x,o.y))>last.range+a.hurtRadius+18
   end
   if not wasteful then return nil,'Encore would discount a useful enemy move' end
   return 1.7
  end
 end
 function C.attackScale(w,a,o,d,elapsed,distance)
  if d.tune.kind=='projectile' then elapsed=elapsed+(distance or M.distance(a.x,a.y,o.x,o.y))/math.max(1,d.tune.speed or 120)end
  if d.category=='special' and M.remaining(o,'mirror_coat',elapsed)>0 then return .3 end
  if d.category=='physical' and (d.kind=='melee' or d.kind=='vines') and M.remaining(o,'vital_throw',elapsed)>0
   and (distance or M.distance(a.x,a.y,o.x,o.y))<=24 then return .25 end
  if o.action and o.action.revision=='revenge' and not o.action.released and o.action.releaseAt>o.at+elapsed then return .6 end
  if d.category=='physical' and M.remaining(o,'counter_ready',elapsed)>0
   and (distance or M.distance(a.x,a.y,o.x,o.y))<=30+a.r+(o.r or 8)+2 then return .3 end
  return 1
 end
 function C.hold(s,a,b,o)
  for _,key in ipairs(a.moves)do
   local d=M.describe(s.world,a,key)
   if d.counter and M.remaining(a,d.status)>0 then
    d.startup=0
    if C.counterValue(s,a,o,d,0,a.x,a.y,M.remaining(a,d.status))then
     b.phase='counter';b.reason='Hold for the observed '..d.counter..' contact';return true
    end
   end
  end
  return false
 end
 return C
end
