-- A trainer's finite resources, scored from own state and witnessed attacks.
-- Item payloads and inventory admission remain in the native item/runtime layer.
return function(K,M)
 local I={};local S=K.sim
 -- These tune willingness, not item potency, cooldowns or access to information.
 I.skills={wild={healAt=.38,conserve=.8,delay=.65},trainer={healAt=.50,conserve=.55,delay=.4},gym={healAt=.58,conserve=.4,delay=.25}}
 local severity={sleep=1.5,freeze=1.6,confuse=.9,numb=.85,paralyze=.85,burn=.65,poison=.6,toxic=.9,q_attract=.65}
 local function witness(w,b,o)
  if o and o.visible and o.action then return o.action end
  local t=b and b.tactics;local last=t and t.memory and t.memory.last
  return last and w.time-last.releaseAt<=(t.settings.memory or 8) and last or nil
 end
 function I.context(s,a,b)
  local w=s.world;local t=b.tactics;local o=b.observed
  local c={s=s,a=a,brain=b,observation=o,skill=I.skills[t.skill] or I.skills.wild,
   health=a.hp/a.maxHP,attacks={},ready=false,physical=false,special=false,cheapest=math.huge,
   reserve=t.profile.reserve,ownHeal=0,ownBoost={},ownCures={},seen=witness(w,b,o),danger=0}
  for _,key in pairs(a.moves)do
   local d=M.describe(w,a,key)
   local available=d and d.supported and M.available(w,a,d)
   if available and (a.cooldowns[key] or 0)==0 and a.stamina>=d.cost+c.reserve then
    if d.heal and not d.tune.rest and not d.survival then c.ownHeal=math.max(c.ownHeal,d.heal*a.maxHP)end
    if d.setup and d.setup.category then c.ownBoost[d.setup.category]=true end
    if d.self and not d.tune.rest then
     if d.tune.cleanse then c.ownCleanse=true end
     for _,status in ipairs(d.tune.cleanse_statuses or {})do c.ownCures[status]=true end
    end
   end
   if available and (d.damage>0 or d.hpDamage) and d.teamPolicy~='sacrifice' then
    c.attacks[#c.attacks+1]=d;c.cheapest=math.min(c.cheapest,d.cost)
    c.physical=c.physical or d.category=='physical';c.special=c.special or d.category=='special'
    c.facade=c.facade or d.afflictedPower
    if (a.cooldowns[key] or 0)<1.2 then c.ready=true end
   end
  end
  if a.attack and not a.attack.released then local cast=M.describe(w,a,a.attack.key);if cast and cast.heal and not cast.tune.rest then c.ownHeal=math.max(c.ownHeal,cast.heal*a.maxHP)end end
  if o and o.visible and w.time-o.at<1.2 then c.danger=M.risk(s,a,o,a.x,a.y,0,.65)end
  return c
 end
 local function cures(c,d)
  local a=c.a;local best,extra=0,0;local used={}
  for _,key in ipairs(d.cures)do
   local left=M.remaining(a,key)
   if left>.8 then
    local group=(key=='toxic' or key=='poison') and 'poison' or key=='paralyze' and 'numb' or key
    local score=(severity[key] or .5)*math.min(1,left/3)
    if c.health>.25 and c.danger<.8 and (c.ownCleanse or c.ownCures[key])then score=0 end
    if c.facade and (group=='poison' or key=='burn' or group=='numb')then score=score*.55 end
    -- Awakening cancels the pending Rest heal in the native rules.
    if key=='sleep' and a.restPending and c.health<.75 and (d.heal or 0)<a.maxHP*.25 then score=0 end
    if score>(used[group] or 0)then used[group]=score end
   end
  end
  for _,score in pairs(used)do extra=extra+score;best=math.max(best,score)end
  return best+(extra-best)*.25
 end
 function I.value(c,d,bench)
  local a,w=c.a,c.s.world;local skill=c.skill
  if d.kind=='revive' then
   if not bench or not bench.dead or bench.healthy>0 or c.health<.4 or c.danger>2 then return end
   return 1.25+d.fraction*.2-skill.conserve*.2,'Restore a reserve',bench.dead
  elseif d.kind=='flute' then
   local value=cures(c,d);local o=c.observation
   -- Its global wake-up also helps the visible opponent; hidden status is not read.
   if o and M.remaining(o,'sleep',w.time-o.at)>.5 then value=value-1.2 end
   return value>.55 and value or nil,'Wake the sleeping fighter'
  elseif d.kind=='medicine' then
   local value=cures(c,d);local missing=a.maxHP-a.hp;local healed=math.min(missing,d.heal or 0)
   if healed>0 and c.health<skill.healAt then
    local pending=w.wishRemaining and w.wishRemaining(a) or 0
    if not (c.health>.25 and (pending>0 and pending<1.2 or c.ownHeal>0 and c.health+c.ownHeal/a.maxHP>=skill.healAt and c.danger<.8)) then
     local urgency=c.health<.25 and 1.5 or 1
     value=value+healed/a.maxHP*5*urgency
     -- Prefer the smaller sufficient medicine; retain stronger stock for later.
     value=value-skill.conserve*math.max(0,(d.heal-healed)/math.max(1,d.heal))
    end
   end
   if value>.6 then return value,healed>0 and c.health<skill.healAt and 'Recover useful HP' or 'Cure a lasting condition' end
  elseif d.kind=='stamina' then
   if not c.ready or a.stamina>=math.min(30,c.cheapest+c.reserve) then return end
   local gain=math.min(a.maxStamina-a.stamina,d.stamina)
   local value=gain/a.maxStamina*2+(a.stamina<c.cheapest and .6 or 0)-skill.conserve*math.max(0,(d.stamina-gain)/d.stamina)
   if value>.6 then return value,'Restore an affordable attack budget' end
  elseif d.kind=='stat' then
   if c.health<.3 or not c.ready or a.stamina<c.cheapest or w.mistyStats.stage(a,d.stat)>=1 then return end
   local category=d.stat=='attack' and 'physical' or d.stat=='spAtk' and 'special'
   if category and c.ownBoost[category] and c.danger<.8 then return end
   if d.stat=='attack' and c.physical or d.stat=='spAtk' and c.special then return .95-skill.conserve*.25,'Strengthen equipped attacks' end
   if d.stat=='defense' and c.seen and c.seen.category=='physical' and c.seen.damaging then return .9,'Guard against witnessed physical attacks' end
  elseif d.kind=='status' then
   if M.remaining(a,d.status)>0 or c.health<.3 or not c.ready or a.stamina<c.cheapest then return end
   if d.status=='sure_shot' and M.passive(a)~='electrostatic' and c.observation and c.observation.visible then
    for _,move in ipairs(c.attacks)do if M.control.accuracy(w,a,c.observation,move,0)<.8 then return 1,'Improve uncertain contact' end end
   elseif d.status=='haste' and not K.behaviors.blocked(a,'move') then
    local o=c.observation
    if o and o.visible and (M.distance(a.x,a.y,o.x,o.y)>70 or M.remaining(a,'slow')>1 or M.remaining(a,'numb')>1)then return .85,'Improve useful footwork' end
   elseif d.status=='dire_hit' and #c.attacks>0 then return .85-skill.conserve*.2,'Prepare an attacking window'
   elseif d.status=='mist' and c.seen then
    local status=c.seen.status
    if status=='exposed' or status=='special_exposed' or status=='weaken' then return .9,'Guard against witnessed stat loss' end
   end
  end
 end
 return I
end
