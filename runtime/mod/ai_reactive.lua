-- Reactive exchanges and changing stats/types. Native execution owns results;
-- planning sees public tells, copied status clocks and the user's own outcome.
return function(K,M)
 local R={};local S=K.sim;local Types=require('src.core.game3.battle.types')
 local policies={grudge=true,destiny_bond=true,snatch=true,conversion=true,curse=true,
  psych_up=true,pain_split=true,r_role_play=true,skill_swap=true}
 local function copy(t)local out={};for k,v in pairs(t)do out[k]=v end;return out end
 local function typed(a,id)return a.battler.type1==id or a.battler.type2==id end
 function R.describe(d,w,a)
  local kind=d.tune.revision or d.status
  if not policies[kind]then return end
  d.reactive=kind
  if kind=='conversion' then d.newType=R.conversion(a,d.key);d.reaction=true
  elseif kind=='curse' then
   d.ghostCurse=typed(a,Types.ID.GHOST);d.self=not d.ghostCurse;d.duration=d.ghostCurse and 4 or 8
   d.footRange=d.ghostCurse and 42 or nil
   d.status=d.ghostCurse and 'haunted' or 'curse_boost'
   if not d.ghostCurse then d.setup={category='physical'}end
  elseif kind=='psych_up' then d.self=false;d.reach=80;d.footRange=80;d.duration=7
  elseif kind=='r_role_play' then d.self=false;d.reach=72;d.footRange=72;d.duration=7
  elseif kind=='skill_swap' then d.duration=6
  elseif kind=='pain_split' then d.heal=.25
  else d.reaction=true end
 end
 function R.conversion(a,key)
  if not key:match(':MOVE_CONVERSION_2$')then return a.lastDamageType end
  if a.lastIncomingType then for id=Types.ID.NORMAL,Types.ID.DARK do
   if id~=Types.ID.MYSTERY and Types.effectiveness(a.lastIncomingType,id)==.5 then return id end
  end end
 end
 function R.observe(s,a,target,o)
  if not o.visible then return end
  -- Stage icons/source timers are public; raw native stat values are not.
  o.boostGroups={};o.mistyStages={}
  for _,stat in ipairs({'attack','defense','spAtk','spDef'})do o.mistyStages[stat]=s.world.mistyStats.stage(target,stat)end
  local function add(name,left,stages)
   if left<=0 then return end
   local positive={};for stat,n in pairs(stages)do if n>0 then positive[stat]=n end end
   if next(positive)then o.boostGroups[#o.boostGroups+1]={name=name,remaining=left,stages=positive}end
  end
  for name,e in pairs(target.mistyStatContributions or {})do add(name,s.world.mistyStats.remaining(target,name),e.stages)end
  local st=target.statuses
  for name,stages in pairs({growth={spAtk=1,attack=st.growth and st.growth.sun and 1 or 0},
   rage={attack=st.rage and st.rage.stacks or 0},swagger={attack=1},curse_boost={attack=1,defense=1},
   defense_up={defense=st.defense_up and st.defense_up.stages or 1}})do
   if st[name] and not st[name].statsSuppressed then add(name,st[name].remaining,stages)end
  end
  table.sort(o.boostGroups,function(a,b)if a.remaining==b.remaining then return a.name<b.name end;return a.remaining>b.remaining end)
 end
 function R.reject(w,a,o,d,travel,distance,site)
  local elapsed=w.time-o.at+travel+d.startup
  local x,y=site and site.x or a.x,site and site.y or a.y
  if w.snatchable and w.snatchable(w.library.moves[d.key]) and M.remaining(o,'snatch',elapsed)>0
   and (distance or M.distance(x,y,o.x,o.y))<=64
   and not S.wallTime(w,x,y,o.x-x,o.y-y,0)then return 'Observed Snatch would steal this support' end
 end
 function R.attackScale(w,a,o,d,travel,distance)
  if d.damage<=0 then return 1 end
  local elapsed=w.time-o.at+travel+d.startup+(d.areaPolicy=='future' and d.tune.warning_seconds+d.tune.capture_seconds or
   d.kind=='projectile' and (distance or M.distance(a.x,a.y,o.x,o.y))/math.max(1,d.tune.speed or 120) or 0)
  if M.remaining(o,'destiny_bond',elapsed)>0 and o.hp/o.maxHP<=.5 and a.hp/a.maxHP>.15 then return .08 end
  if M.remaining(o,'grudge',elapsed)>0 then return a.stamina<d.cost+25 and .35 or .7 end
  return 1
 end
 local function follow(w,a,o,descs,d,travel,reserve,category,duration,distance)
  local probe=copy(d);probe.setup={category=category};probe.duration=duration or d.duration
  return M.effects.followup(w,a,o,descs,probe,travel,reserve,distance)
 end
 local function lastAttack(o)
  if o.action and o.action.damaging then return o.action end
  local last
  for _,v in ipairs(o.knowledge and o.knowledge.moves or {})do
   if v.damaging and (not last or v.releaseAt>last.releaseAt)then last=v end
  end
  return last
 end
 function R.value(w,a,o,d,descs,travel,reserve,settings,distance,site)
  local kind=d.reactive;local future=travel+d.startup;local elapsed=w.time-o.at+future
  local x,y=site and site.x or a.x,site and site.y or a.y
  distance=distance or M.distance(x,y,o.x,o.y)
  if d.footRange and distance>d.footRange then return nil,'Observed target beyond the native utility radius' end
  if not d.self and kind~='psych_up' and M.remaining(o,'protect',elapsed)>0 then return nil,'Observed protection' end
  if kind=='pain_split' or kind=='skill_swap' or kind=='r_role_play' then
   if M.matchup(d,o,a,future,w.time)==0 then return nil,'Observed immunity to the utility contact' end
  end
  if kind=='conversion' then
   local id=d.newType;if not id then return nil,'No own type history to use' end
   if a.battler.type1==id and a.battler.type2==id then return nil,'Already using that type' end
   local gain,best,key=0,0,nil;local seen=lastAttack(o)
   if seen and Types.ID[seen.type]then
    local before=Types.effectiveness(Types.ID[seen.type],a.battler.type1,a.battler.type2)
    local after=Types.effectiveness(Types.ID[seen.type],id,id)
    gain=gain+(before-after)*1.1
   end
   for _,f in ipairs(descs)do if f.damage>0 and M.available(w,a,f) and a.stamina>=d.cost+f.cost+reserve then
    local gap=math.max(0,distance-f.reach)/math.max(1,M.actions.speed(a))
    local wait=math.max(gap,(a.cooldowns[f.key] or 0)-future-d.recovery)
    if wait+d.recovery+f.startup<d.duration-.2 then
     local matches=Types.ID[f.type]==id;local prior=typed(a,Types.ID[f.type])
     local delta=(matches and .5 or 0)-(prior and .5 or 0)
     local score=f.damage/10*M.matchup(f,o,a,future,w.time)*delta
     if score>best then best,key=score,f.key end
     if score<0 then gain=gain+score*.35 end
    end
   end end
   gain=gain+best*settings.follow
   return gain>.3 and .45+gain or nil,'No useful known type tradeoff',key
  elseif kind=='curse' then
   if d.ghostCurse then
    if a.hp-math.ceil(a.maxHP*.2)<a.maxHP*.3 then return nil,'Too little HP for the curse payment' end
    if not M.effects.statusUseful(o,{status='haunted',status_duration=4},elapsed)then return nil,'Curse active or protected' end
    local exchange=(o.maxHP*.08/a.maxHP)*7-.8
    return exchange>.1 and exchange+.4 or nil,'Curse HP trade is unfavorable'
   end
   if M.remaining(a,'curse_boost',future)>1 then return nil,'Curse boost already active' end
   local best,key=follow(w,a,o,descs,d,travel,reserve,'physical',8,distance)
   local seen=lastAttack(o);local defense=seen and seen.category=='physical' and .7 or 0
   return best>0 and .35+best*.55*settings.follow+defense or defense>.5 and defense or nil,'No compatible curse benefit',key
  elseif kind=='pain_split' then
   -- Enemy HP is a delayed quarter bar. Use its lower bound, not an exact roll.
   local lower=math.max(1,o.hp-o.maxHP*.25);local mean=math.floor((a.hp+lower)/2)
   local heal=math.max(0,math.min(a.maxHP,mean)-a.hp)/a.maxHP
   local loss=math.max(0,lower-mean)/o.maxHP
   return heal>.12 and heal*6+loss*3 or nil,'No reliable healing from the observed HP gap'
  elseif kind=='psych_up' then
   local totals,score,key={},0,nil
   for _,group in ipairs(o.boostGroups or {})do
    local duration=math.min(7,group.remaining-elapsed)
    if duration>d.recovery+.3 then for stat,n in pairs(group.stages)do
     totals[stat]=(totals[stat] or 0)+n
     local goal=math.min(totals[stat],(o.mistyStages or {})[stat] or 0)
     local gain=math.max(0,goal-w.mistyStats.stage(a,stat))
     if gain>0 then
      local category=stat=='attack' and 'physical' or stat=='spAtk' and 'special'
      if category then
       local best,next=follow(w,a,o,descs,d,travel,reserve,category,duration,distance)
       if best>0 then score=math.max(score,best*math.min(3,gain)*.45*settings.follow);key=next end
      else local seen=lastAttack(o)
       if seen and seen.category==(stat=='defense' and 'physical' or 'special')then score=math.max(score,.6*math.min(3,gain))end
      end
     end
    end end
   end
   return score>.1 and .65+score or nil,'No useful, lasting observed stages to copy',key
  elseif kind=='r_role_play' or kind=='skill_swap' then
   local source=kind=='r_role_play' and 'r:role_play' or kind
   if w.mistyStats.remaining(a,source)>1 then return nil,'Borrowed stats still active' end
   local seen=lastAttack(o)
   if not seen then return nil,'Observe an attack before testing the stat exchange' end
   local trials=a.aiReactiveTrials or {}
   local trial=trials[kind]
   if trial and trial.target==o.targetToken and trial.gain<=0 and w.time-trial.at<12 then return nil,'Recent stat exchange gave no useful gain' end
   local best,key=follow(w,a,o,descs,d,travel,reserve,seen.category,d.duration,distance)
   if trial and trial.target==o.targetToken and trial.raw then
    best,key=0,nil
    for stat,category in pairs({attack='physical',spAtk='special'})do if (trial.raw[stat] or 0)>0 then
     local value,next=follow(w,a,o,descs,d,travel,reserve,category,d.duration,distance)
     if value>best then best,key=value,next end
    end end
   end
   if best<=0 then return nil,'No affordable compatible attack after the stat exchange' end
   if kind=='skill_swap' and a.hp/a.maxHP>.7 and not o.mistyRawBoost then return nil,'No pressure to justify an uncertain stat swap' end
   -- The exact gain remains unknown until the user's own stats actually change.
   local learned=trial and trial.target==o.targetToken and trial.gain>0
   return .6+math.min(1.8,best*(learned and .65 or .38))*settings.follow,nil,key
  elseif kind=='snatch' then
   if M.remaining(a,'snatch',future)>.3 then return nil,'Snatch already waiting' end
   if distance>64 or S.wallTime(w,x,y,o.x-x,o.y-y,0)then return nil,'Outside the visible snatch window' end
   local seen=o.action and not o.action.released and o.action or o.knowledge and o.knowledge.last
   local recipe=seen and w.library.moves[seen.key]
   if not recipe or not w.snatchable(recipe)then return nil,'No observed support to intercept' end
   local delay=seen.releaseAt-w.time
   if not seen.released and (delay<future+.03 or delay>future+d.duration-.1)then return nil,'Support releases outside the snatch window' end
   if seen.released and w.time-seen.releaseAt>4 then return nil,'Support history too old' end
   local payload=M.describe(w,a,seen.key);local own=copy(o);own.statuses=copy(o.statuses);own.statuses.snatch=nil
   -- The original caster pays for the stolen payload. Our budget includes
   -- Snatch and the intended follow-up, without charging for the gift again.
   payload.cost=d.cost;payload.recovery=d.recovery
   payload.startup=math.max(d.startup,seen.released and d.startup or seen.releaseAt-w.time-travel)
   local value=M.effects.value(w,a,own,payload,descs,travel,reserve,settings,distance,site) or 0
   if value<=0 and (payload.heal and o.hp/o.maxHP>.85
    or payload.status and M.remaining(o,payload.status,elapsed)>1)then return nil,'Neither fighter benefits from that support' end
   local likelihood=seen.released and math.min(.7,.25+(seen.streak or 1)*.12) or .95
   return (1.5+math.min(2,value))*likelihood,nil
  elseif kind=='grudge' or kind=='destiny_bond' then
   if M.remaining(a,kind,future)>.2 then return nil,'Reaction already armed' end
   if kind=='destiny_bond' and (a.hp/a.maxHP>.25 or o.hp/o.maxHP<.25)then return nil,'No desperate exchange to cover' end
   if kind=='grudge' and a.hp/a.maxHP<.2 then return nil,'Too little HP to trade for cooldown pressure' end
   if not site then return nil,'Reaction needs an observed contact' end
   local _,contacts=M.risk(site.s,a,o,x,y,travel,math.min(2.8,d.startup+d.duration))
   for _,hit in ipairs(contacts)do
    local element=hit.snapshot and Types.ID[hit.snapshot.type]
    local admitted=not element or Types.effectiveness(element,a.battler.type1,a.battler.type2)>0
     or M.remaining(o,'odor_sleuth',w.time-o.at+hit.at)>0 or M.remaining(a,'identified',hit.at)>0
    if admitted and not hit.friendly and hit.damaging and hit.weight>.1 and hit.at>future+.03 and hit.at<future+d.duration-.03 then
    return kind=='grudge' and 1.7+math.min(1.5,hit.weight*.55) or 2.2+math.min(2,hit.weight*(.3-a.hp/a.maxHP)/.3)
   end end
   return nil,'No visible damaging contact in the reaction window'
  end
 end
 function R.feedback(s,a,b)
  local t=b.tactics;local pending=t.reactiveCast
  if not pending or a.attack==pending.cast then return end
  t.reactiveCast=nil
  if not pending.cast.released then return end
  local source=pending.kind=='r_role_play' and 'r:role_play' or pending.kind
  local entry=(a.mistyStatContributions or {})[source];local gain=0;local raw=entry and copy(entry.raw) or {}
  local categories={}
  for _,key in pairs(a.moves)do local r=s.world.library.moves[key];local d=M.describe(s.world,a,key)
   if d.damage>0 then categories[r.category]=true end
  end
  for stat,category in pairs({attack='physical',spAtk='special'})do
   if categories[category]then gain=gain+(raw[stat] or 0)/math.max(1,s.world.mistyStats.rawStat(a,stat))end
  end
  t.reactiveTrials=t.reactiveTrials or {}
  a.aiReactiveTrials=t.reactiveTrials
  t.reactiveTrials[pending.kind]={target=pending.target,gain=gain,raw=raw,at=s.world.time}
 end
 return R
end
