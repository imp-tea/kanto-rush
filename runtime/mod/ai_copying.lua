-- Changing capabilities and uncertain payloads. Opposing moves come from
-- remembered visible releases; native combat alone selects or copies a move.
return function(K,M)
 local D={}
 local kinds={mirror=true,mimic=true,metronome=true,transform=true,sleep_talk=true}
 local function copy(t)local out={};for k,v in pairs(t)do out[k]=v end;return out end
 function D.describe(d,w,a,r)
  if r.borrowedFrom then d.borrowScale=.8;d.damage=d.damage*d.borrowScale end
  if not kinds[d.tune.revision]then return end
  d.dynamic=d.tune.revision
  if d.dynamic=='mimic' then d.self=false;d.reach=96;d.kind='strike'
  elseif d.dynamic=='metronome' then
   d.self=false;d.ranged=true;d.kind='projectile';d.startup=math.max(d.startup,.5/d.startupRate)
  end
 end
 local function latest(o,damaging,mirror)
  local last
  for _,entry in ipairs(o.knowledge and o.knowledge.moves or {})do
   if (not damaging or entry.damaging) and (not mirror or entry.mirrorWitness) and (not last or entry.releaseAt>last.releaseAt)then last=entry end
  end
  return last
 end
 local function payload(w,a,d,key,scale)
  local r=w.library.moves[key]
  local allowed=d.dynamic=='mirror' and w.mirrorCopyableMove or w.copyableMove
  if not r or not allowed or not allowed(r)then return end
  local p=M.describe(w,a,key)
  if not p.supported then return end
  p.key=d.key;p.name=d.name;p.cost=d.cost;p.startup=d.startup;p.recovery=d.recovery
  -- A replay has its own native multiplier. A borrowed source's 80% modifier
  -- belongs to that user's ordinary cast, not to a later Mirror Move replay.
  p.dynamic=d.dynamic;p.resolved=true;p.copyKey=key;p.damage=p.damage/(p.borrowScale or 1)*scale
  p.hesitation=nil;M.conditions.timing(a,p)
  return p
 end
 function D.resolve(w,a,o,d)
  if not d.dynamic or not o then return d end
  if d.dynamic=='mirror' then
   local seen=latest(o,true,true)
   if seen and w.time-seen.releaseAt<=5 then
    local p=payload(w,a,d,seen.key,.7)
    if p then p.copyExpires=seen.releaseAt+5;return p end
   end
  elseif d.dynamic=='metronome' or d.dynamic=='sleep_talk' then
   d=copy(d);d.options={};d.damage=0;d.reach=0
   -- Use the public pool or own ready attacks, never the next RNG result.
   local pool=d.dynamic=='sleep_talk' and w.sleepTalkOptions(a,true) or w.metronomePool or {}
   local count=#pool;d.optionCount=count;local startup=d.startup
   local own=copy(a);own.quickChargeReady=false
   for _,key in ipairs(pool)do
    local p
    if d.dynamic=='sleep_talk' then
     p=M.describe(w,own,key)
     if p.supported then
      p.key=d.key;p.name=d.name;p.cost=d.cost;p.startup=d.startup+p.startup;p.resolved=true;p.dynamic=d.dynamic
     else p=nil end
    else p=payload(w,a,d,key,1)end
    if p then
     if d.dynamic=='sleep_talk' then d.recovery=math.max(d.recovery,p.startup+p.recovery-d.startup)end
     startup=math.max(startup,p.startup)
     d.options[#d.options+1]=p;d.damage=d.damage+p.damage/math.max(1,count);d.reach=math.max(d.reach,p.reach)
    end
   end
   if d.dynamic=='metronome' then d.startup=startup end
   if d.dynamic=='sleep_talk' then d.self=false;d.kind='strike';d.ranged=false end
  end
  return d
 end
 local function bestOwn(w,a,o,descs,travel,reserve,settings,distance,site)
  local best=0
  for _,p in ipairs(descs)do
   if not p.dynamic and p.damage>0 and (a.cooldowns[p.key] or 0)<=travel+p.startup
    and M.legal(w,a,p,reserve) and M.inRange(a,o,p,site.x,site.y)then
    local v=M.effects.value(w,a,o,p,descs,travel,reserve,settings,distance,site)
    best=math.max(best,v or 0)
   end
  end
  return best
 end
 function D.value(w,a,o,d,descs,travel,reserve,settings,distance,site)
  site=site or {x=a.x,y=a.y}
  if d.dynamic=='mirror' then return nil,'No recent observed attack to mirror' end
  if d.dynamic=='metronome' or d.dynamic=='sleep_talk' then
   if not d.options or d.optionCount==0 then return nil,'No callable attacks' end
   local total=0
   for _,p in ipairs(d.options)do
    if M.inRange(a,o,p,site.x,site.y)then
     total=total+math.max(0,M.effects.value(w,a,o,p,descs,travel,reserve,settings,distance,site) or 0)
    end
   end
   return total>0 and total/d.optionCount*.9 or nil,'No useful chance of contact'
  end
  if d.dynamic=='mimic' then
   if a.mimic then return nil,'Already borrowing a move' end
   local seen=latest(o,false)
   local p=seen and payload(w,a,d,seen.key,.8)
   if not p then return nil,'No observed direct attack to borrow' end
   local own=M.describe(w,a,seen.key)
   if a.stamina<d.cost+own.cost+reserve then return nil,'Cannot afford copying and a follow-up' end
   -- A borrowed attack keeps Mimic's pose, but pays the source move's cost.
   p.dynamic=nil;p.cost=own.cost
   local follow=travel+d.startup+d.recovery
   if follow+p.startup>=8 or not M.inRange(a,o,p,site.x,site.y)then return nil,'Borrowed attack has no timely follow-up' end
   local gain=M.effects.value(w,a,o,p,descs,follow,reserve,settings,distance,site) or 0
   local current=bestOwn(w,a,o,descs,travel,reserve,settings,distance,site)
   if gain<=current+.1 then return nil,'Existing moves already cover this opening' end
   return .5+math.min(2,gain-current)*settings.follow
  end
  if d.dynamic=='transform' then
   if a.rosterForm then return nil,'Already transformed' end
   local best=0
   for _,seen in ipairs(o.knowledge and o.knowledge.moves or {})do
    local r=w.library.moves[seen.key]
    if seen.damaging and r and not r.borrowedFrom then
     local p=M.describe(w,a,seen.key)
     if p.supported and not p.dynamic and a.stamina>=d.cost+p.cost+reserve then
      best=math.max(best,p.damage/10*math.min(2,M.matchup(p,o,a,travel+d.startup,w.time)))
     end
    end
   end
   local current=bestOwn(w,a,o,descs,travel,reserve,settings,distance,site)
   if best<=current+.2 then return nil,'No observed improvement from changing form' end
   return .7+math.min(2,best-current)*settings.follow
  end
 end
 return D
end
