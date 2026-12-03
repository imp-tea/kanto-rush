-- Tactical payload adapters. These are estimates, never simulated combat: no
-- hit hooks, RNG rolls, hidden opponent items, or native damage calculations.
return function(K,M)
 local E={};local B=K.behaviors
 local function set(words)local t={};for word in words:gmatch('%S+')do t[word]=true end;return t end
 local direct=set('volley bubbles poison sleep_powder spore leech_seed screech feather drain aurora p_air p_ray p_water p_icicles p_rock shock_wave bonemerang pay_day karate drill slam comet hyperfang extreme_speed knock_off fury_cutter fake_out slash pursuit o_body o_megahorn o_meteor tri_attack silver snore ancient_ward psychic_pulse o_thief q_fang')
 local statuses=set('exposed special_exposed weaken inaccurate mud_blind slow numb sleep poison toxic burn seed root confuse freeze stun recovery_lock defense_up light_screen safeguard protect haste growth focus power regenerate acid_armor charged item_suppressed')
 local debuffs=set('exposed special_exposed weaken inaccurate mud_blind slow q_kinesis p_acid s_psychic sticky_contact frostbite sand_wake')
 local controls=set('slow numb sleep root freeze stun confuse recovery_lock')
 local dots=set('poison toxic burn seed')
 local shapes=set('melee projectile self ground vines beam electric strike area')
 local setups={
  amnesia={source='amnesia',defense='special',duration=8},
  bulk_up={source='bulk_up',category='physical',defense='physical',duration=8},
  belly_drum={source='belly_drum',category='physical',duration=7},
  swords_dance={source='swords_dance',category='physical',duration=8},
  meditate={source='meditate',category='physical',duration=8},
  r_calm={source='r:calm_mind',category='special',duration=8},
  r_dance={source='r:dragon_dance',category='physical',duration=7},
  r_cosmic={source='r:cosmic_power',defense='any',duration=8},
  r_reflect={status='reflect',defense='physical',duration=7},
 }
 local revisions=set('growth focus light_screen stock_store stock_heal stock_spit r_haze')
 function E.describe(d,w,a)
  local t=d.tune;local rev=t.revision
  d.setup=rev and setups[rev]
  if d.setup then d.duration=d.setup.duration;d.status=d.setup.status;d.source=d.setup.source end
  if rev=='swords_dance' then d.startup=.5/d.startupRate end
  if rev and rev:match('^r_') then d.startup=.4/d.startupRate end
  if rev=='stock_heal' then d.heal=({.12,.24,.4})[a.stockpile or 0] or 0 end
  if rev=='stock_spit' then d.damage=d.damage*(1+.65*math.max(0,(a.stockpile or 1)-1)) end
  local payload=d.damage>0 or d.status or d.setup or d.heal or t.cleanse or t.cleanse_statuses or revisions[rev]
  d.supported=not not (shapes[d.kind] and payload and (not rev or direct[rev] or revisions[rev] or d.setup or d.stored)
   and (not t.status or statuses[t.status]) and (not t.phase_kind or d.phase) and not t.damage_mode and not t.weather
   and not t.stockpile and not t.forecast_seconds)
  if d.teamPolicy or d.reactive or d.areaPolicy or d.spatial or d.strikePolicy or d.field or d.control or d.counter or d.zone or d.targeting or d.brace or d.commitment or d.hpPower or d.hpDamage or d.dynamic or d.survival or d.condition or rev=='fast' and t.cleanse_statuses then d.supported=true end
  d.unsupported=not d.supported and ('Needs adapter: '..(rev or t.phase_kind or t.damage_mode or t.status or d.kind)) or nil
 end
 -- Uses the same public admission rules as Behaviors.status. Hidden item and
 -- ability immunities remain unknown; they are deliberately not probed here.
 function E.statusUseful(o,t,elapsed)
  local status=t.status;if not status then return false end
  local function left(k)return M.remaining(o,k,elapsed)end
  if not t.unblockable_status and (left('protect')>0 or left('safeguard')>0 or debuffs[status] and left('mist')>0)then return false end
  if status=='slow' and t.freeze_slowed_seconds and left('slow')>0 then return left('freeze')==0 end
  if left(status)>math.max(.5,math.min(1.2,(t.status_duration or 5)*.2)) then return false end
  if status=='confuse' and left(status)>0 or status=='sleep' and left('sleepless')>0 then return false end
  return true
 end
 function E.active(a,d)
  if d.source then local v=(a.mistyStatContributions or {})[d.source];return v and v.remaining or 0 end
  return M.remaining(a,d.status)
 end
 local function compatible(d,f)
  if d.setup and d.setup.category then return f.category==d.setup.category end
  if d.status=='exposed' then return f.category=='physical' end
  if d.status=='special_exposed' or d.status=='growth' then return f.category=='special' end
  if d.status=='charged' then return f.type=='ELECTRIC' end
  return controls[d.status] or d.status=='focus' or d.status=='power'
 end
 function E.followup(w,a,o,descs,d,travel,reserve,distance)
  local best,key=0,nil
  distance=distance or M.distance(a.x,a.y,o.x,o.y)
  for _,f in ipairs(descs)do
   if M.available(w,a,f) and f.damage>0 and a.stamina>=d.cost+f.cost+reserve and compatible(d,f) then
    local gap=math.max(0,distance-f.reach-(o.hurtRadius or 8)+2)/math.max(1,a.speed)
    local wait=math.max(gap,(a.cooldowns[f.key] or 0)-travel-d.startup-d.recovery)
    local useful=d.duration-wait-f.startup-d.recovery
    if useful>.3 then
     local contact=travel+d.startup+d.recovery+wait+f.startup+(f.kind=='projectile' and distance/math.max(1,f.tune.speed or 120) or 0)
     local value=f.damage/10*M.matchup(f,o,a,contact,w.time)*math.min(1,useful/3)
     if value>best then best,key=value,f.key end
    end
   end
  end
  return best,key
 end
 local function ready(w,a,id)return not w.passiveChecks or not w.passiveChecks[id] or w.passiveChecks[id](a)=='ready' end
 function E.passiveValue(w,a,o,d,hit,elapsed)
  return M.passives.attack(w,a,o,d,hit,elapsed)
 end
 function E.value(w,a,o,d,descs,travel,reserve,settings,distance,site)
  if not M.conditions.fits(a,d,travel) then return nil,'Drowsiness would interrupt this commitment' end
  if d.copyExpires and w.time+travel>d.copyExpires then return nil,'Observed copy window expires before release' end
  if d.dynamic and not d.resolved then return M.copying.value(w,a,o,d,descs,travel,reserve,settings,distance,site)end
  local collateral=M.team.collateral(w,a,o,d,site and site.x or a.x,site and site.y or a.y)
  if collateral then return nil,collateral end
  local t=d.tune;local elapsed=w.time-o.at+travel+d.startup
  local rejected=M.reactive.reject(w,a,o,d,travel,distance,site)
  if rejected then return nil,rejected end
  if d.teamPolicy then return M.team.value(w,a,o,d,descs,travel,reserve,settings,distance,site)end
  if d.reactive then return M.reactive.value(w,a,o,d,descs,travel,reserve,settings,distance,site)end
  if d.areaPolicy then return M.areas.value(w,a,o,d,descs,travel,reserve,settings,distance,site)end
  if d.spatial then return M.mobility.value(w,a,o,d,descs,travel,reserve,settings,distance,site)end
  if d.strikeSetup then return M.strikes.utility(w,a,o,d,descs,travel,reserve,settings,distance)end
  if d.condition then return M.conditions.value(w,a,o,d,descs,travel,reserve,settings,distance,site)end
  if d.field then return M.fields.value(w,a,o,d,descs,travel,reserve,settings,distance,site)end
  if d.zone then return M.zones.value(w,a,o,d,descs,travel,reserve,settings,distance,site)end
  if d.control or d.counter or d.targeting then return M.control.value(w,a,o,d,descs,travel,reserve,settings,distance,site)end
  if not d.self and M.remaining(o,'protect',elapsed)>0 then return nil,'Observed protection' end
  if t.requires_sleep and M.remaining(o,'sleep',elapsed)<=0 then return nil,'Requires a sleeping target' end
  if d.survival then return M.survival.value(w,a,o,d,descs,travel,reserve,settings,distance,site)end
  if d.heal then
   if 1-a.hp/a.maxHP<.18 or t.regen_fraction and M.remaining(a,'regenerate')>1 then return nil,'Healing not needed' end
   return math.min(1-a.hp/a.maxHP,d.heal)*5-(t.rest and .65 or 0)
  end
  if t.cleanse or t.cleanse_statuses then return B.useful(a,o,t) and 1.7 or nil,'No removable condition' end
  if t.revision=='stock_store' then
   if (a.stockpile or 0)>=3 then return nil,'Stockpile full' end
   for _,f in ipairs(descs)do
    if (f.tune.revision=='stock_spit' or f.tune.revision=='stock_heal' and a.hp/a.maxHP<.75)
     and a.stamina>=d.cost+f.cost+reserve then return (a.stockpile or 0)==0 and 1.8 or .85 end
   end
   return nil,'No affordable use for stored charges'
  end
  if t.revision=='r_haze' then
   for _,stat in ipairs({'attack','defense','spAtk','spDef'})do
    if (o.mistyStages or {})[stat] and o.mistyStages[stat]>0 or w.mistyStats and w.mistyStats.stage(a,stat)<0 then return 1.6 end
   end
   return o.mistyRawBoost and 1.6 or nil,'No observed stat advantage to clear'
  end
  if d.damage>0 then
   local flight=d.kind=='projectile' and (distance or M.distance(site and site.x or a.x,site and site.y or a.y,o.x,o.y))/math.max(1,t.speed or 120) or 0
   local contact=travel+d.startup+flight
   local matchup=M.matchup(d,o,a,contact,w.time);if matchup==0 then return nil,'Observed immunity' end
   local hit=d.ranged and .82 or .92
   if d.ranged and (o.vx or 0)^2+(o.vy or 0)^2>100 then hit=hit-.16 end
   if M.remaining(o,'sleep',elapsed)>0 or M.remaining(o,'root',elapsed)>0 or M.remaining(o,'freeze',elapsed)>0 then hit=.98 end
   if M.control.guided(a,o,d,travel+d.startup)then hit=.96 end
   hit=hit*M.control.accuracy(w,a,o,d,contact,travel+d.startup)
   local damage=M.actions.damage(a,o,d,w)
   if damage<=0 then return nil,'No observed HP advantage to exploit' end
   -- Fixed HP effects test immunity but do not multiply their loss by weakness.
   local scaled=damage*(d.hpDamage and 1 or math.min(2,matchup))
   local value=scaled*hit*(d.hpDamage and 1 or M.fields.damageScale(w,a,o,d,travel+d.startup,site and site.x,site and site.y))
   if t.status~='item_suppressed' and E.statusUseful(o,t,elapsed) then value=value+.3*(t.status_chance or 1) end
   value=value*M.strikes.attackScale(w,a,o,d,contact,distance)
   local bonus,why=M.strikes.bonus(w,a,o,d,descs,travel,reserve,settings,distance,hit)
   if not bonus then return nil,why end
   value=value+bonus
   value=value+M.conditions.bonus(a,o,d)*hit
   if t.additional_status and E.statusUseful(o,t.additional_status,elapsed) then value=value+.2*(t.additional_status.status_chance or 1) end
   if (t.drain_fraction or 0)>0 then value=value+math.min(1-a.hp/a.maxHP,t.drain_fraction)*1.5 end
   -- The hit, not just its release, must fit the observed recovery window.
   if o.recovering and o.recoveryLeft>w.time-o.at+contact then value=value+.5+(M.passive(a)=='opportunist' and .3 or 0) end
   if d.wardBonus and M.remaining(a,'ancient_ward')==0 and o.attackCategory then value=value+.45*hit end
   value=value+E.passiveValue(w,a,o,d,hit,elapsed)
   if d.brace and site then value=value+M.control.braceValue(site.s,a,o,d,travel,site.x,site.y)*math.min(2,matchup)*hit end
   value=value-M.actions.cost(w,a,o,d,descs,scaled,hit,contact)
   return value*(d.channel and .8 or 1)*M.control.attackScale(w,a,o,d,elapsed,distance)*M.survival.attackScale(o,d,elapsed+flight)
  end
  if d.self and E.active(a,d)>1 then return nil,'Effect already active' end
  if not d.self and d.status and not E.statusUseful(o,t,elapsed)then return nil,'Condition active or protected' end
  if not d.self and d.key:match(':MOVE_THUNDER_WAVE$') and M.matchup(d,o,a,travel+d.startup,w.time)==0 then return nil,'Observed immunity' end
  local followValue,follow=E.followup(w,a,o,descs,d,travel,reserve,distance)
  if follow then
   local bonus=M.passive(a)=='interrogator' and d.status=='confuse' and .2 or 0
   return (.4+followValue*settings.follow+bonus)*(t.status_chance or 1),nil,follow
  end
  if d.self then
   local defense=d.setup and d.setup.defense or (d.status=='defense_up' or d.status=='acid_armor') and 'physical' or d.status=='light_screen' and 'special'
   if defense then return o.attackDamaging~=false and o.attackCategory and (defense=='any' or o.attackCategory==defense) and 1.15 or nil,'No observed matching threat' end
   if d.status=='safeguard' then return o.attackStatus and 1.1 or nil,'No observed status threat' end
   if d.status=='haste' then return .75 end
   if d.status=='protect' or d.status=='detect' then return nil,'Defense evaluated as a reaction' end
  elseif dots[d.status] then
   local value=math.min(1.5,d.duration*.18)
   if d.status=='seed' then value=value+math.min(.5,1-a.hp/a.maxHP) end
   if M.passive(a)=='toxic_hunger' and (d.status=='poison' or d.status=='toxic') and a.hp<a.maxHP and ready(w,a,'toxic_hunger') then value=value+.4 end
   return value*(t.status_chance or 1)
  elseif d.status=='inaccurate' or d.status=='mud_blind' or d.status=='weaken' then return .7 end
  return nil,'No useful follow-up'
 end
 return E
end
