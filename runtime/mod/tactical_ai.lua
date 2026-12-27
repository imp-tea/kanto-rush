-- Tactical controller: bounded candidate plans, common spatial/risk estimates,
-- and normal combat inputs. No live opponent reads in selection or execution.
return function(K,Model,dodgeCost,Behavior,Trial,Prediction)
 local S,B=K.sim,K.behaviors
 local T={model=Model}
 local Predict=Prediction(K,Model,dodgeCost);T.prediction=Predict
 function T.config(s)return s.dojo or Trial and Trial.config(s)end
 T.skills={
  wild={reaction=1.15,think=.20,commit=.40,horizon=1.6,error=.07,choice=.24,follow=.55,memory=6,initiative=.50,read=.45,foresight=.45,prediction=.45,anticipation=.20,mobility=.25},
  trainer={reaction=1,think=.18,commit=.45,horizon=2.1,error=.045,choice=.16,follow=.85,memory=9,initiative=.45,read=.60,foresight=.55,prediction=.60,anticipation=.40,mobility=.50},
  gym={reaction=.85,think=.16,commit=.50,horizon=2.6,error=.025,choice=.10,follow=1.1,memory=12,initiative=.40,read=.72,foresight=.65,prediction=.75,anticipation=.65,mobility=.80},
 }
 -- Actor-local difficulty settings. These affect decisions, never native
 -- stats or rolls. Positive lower bounds retain delayed, imperfect play.
 T.skillBounds={reaction={.4,2},think={.08,.5},commit={.2,1.2},horizon={.8,2.8},
  error={.005,.2},choice={.02,.6},follow={.2,1.5},memory={2,16},initiative={0,1},read={.1,.95},foresight={.25,1.2},
  prediction={0,.9},anticipation={0,.85},mobility={0,1}}
 function T.resolveSkill(name,overrides)
  name=T.skills[name] and name or 'wild'
  local settings={};for key,value in pairs(T.skills[name])do settings[key]=value end
  for key,value in pairs(overrides or {})do
   local limit=assert(T.skillBounds[key],'Unknown tactical difficulty setting '..tostring(key))
   assert(type(value)=='number' and value==value and math.abs(value)<math.huge,'Invalid tactical difficulty setting '..key)
   settings[key]=math.max(limit[1],math.min(limit[2],value))
  end
  return name,settings
 end
 T.behavior=Behavior(Model);T.profiles=T.behavior.profiles
 local function random(b,lo,hi)b.seed=b.seed*16807%2147483647;return lo+(hi-lo)*b.seed/2147483647 end
 local function trace(b,w,event,reason,plan)
  b.trace[#b.trace+1]={time=w.time,phase=event,reason=reason,move=plan and plan.key}
  if #b.trace>64 then table.remove(b.trace,1)end
  b.transitions=b.transitions+1
 end
 function T.supported(w,a)
  local count,missing=0,{}
  for _,key in pairs(a.moves)do
   count=count+1;local d=Model.describe(w,a,key)
   if not d or not d.supported then missing[#missing+1]=d and d.name or key end
  end
  local passive=Model.passive(a)
  if passive and not Model.passives.policies[passive]then missing[#missing+1]='Passive: '..passive end
  table.sort(missing)
  return count>0 and #missing==0,missing
 end
 local function capabilities(w,a)
  local parts={tostring(a.species),tostring(Model.passive(a)),tostring(a.battler.type1),tostring(a.battler.type2)}
  for _,stat in ipairs({'attack','defense','spAtk','spDef'})do
   parts[#parts+1]=stat..'='..w.mistyStats.rawValue(a,stat)..'/'..w.mistyStats.stage(a,stat)
  end
  local slots={};for slot in pairs(a.moves)do slots[#slots+1]=slot end;table.sort(slots)
  for _,slot in ipairs(slots)do parts[#parts+1]=slot..'='..a.moves[slot]end
  return table.concat(parts,'|')
 end
 function T.refresh(w,a,b)
  local t=b.tactics;if not t then return end
  local signature=capabilities(w,a)
  if t.capabilities and t.capabilities~=signature then
   t.plan=nil;t.follow=nil;t.refilling=false;t.nextSetup=nil;t.nextThink=w.time
   if not a.chargingHydro then t.charge=nil;a.aiChargePlan=nil end
   t.capabilityChanges=(t.capabilityChanges or 0)+1
   t.style,t.profile,t.identity=T.behavior.resolve(w,a,t.styleOverride)
   trace(b,w,'capabilities','Rebuild plans for changed moves, form, type or stats')
  end
  t.capabilities=signature
 end
 function T.configure(s,a,b)
  if not b.tactics then
   local config=assert(T.config(s),'Tactical controller requires an authorized encounter')
   local override=s.dojoStyles and s.dojoStyles[a.battler.mon]
   if override==nil then override=config.aiStyle end
   local style,profile,identity=T.behavior.resolve(s.world,a,override)
   local skill,settings=T.resolveSkill(a.labSkill or config.aiSkill,config.aiTuning)
   b.tactics={style=style,styleOverride=override,identity=identity,skill=skill,profile=profile,settings=settings,
    nextThink=s.world.time+.10,candidates={},accepted=0,failed=0,replans=0,stationary=0,
    temperament=random(b,.92,1.08),target=b.target}
   b.tactics.capabilities=capabilities(s.world,a)
  end
  return b.tactics.settings
 end
 function T.observe(s,a,target,o)Model.observe(s,a,target,o)end
 -- One read per observed cast, shared by its tell and every released shot.
 -- Weak opaque keys retain no completed casts; they are never dereferenced.
 -- A poor read remains poor for the whole volley, rather than rerolling on
 -- each frame until a slow projectile is inevitably avoided. Terrain hazards
 -- and native hit/accuracy rules are unchanged.
 function T.perceive(b,o)
  if not o then return o end
  local t=b.tactics;t.reads=t.reads or setmetatable({},{__mode='k'})
  t.readSeed=t.readSeed or b.seed
  local function read(p)
   local token=p and p.threat
   if token and t.reads[token]==nil then
    t.readSeed=t.readSeed*16807%2147483647
    t.reads[token]=t.readSeed/2147483647<t.settings.read and 1 or .12
   end
  end
  read(o.strike)
  for _,other in ipairs(o.others or {})do read(other.strike)end
  for _,key in ipairs({'shots','beams','lines'})do for _,p in ipairs(o[key] or {})do read(p)end end
  local out={};for key,value in pairs(o)do out[key]=value end
  out.threatReads=t.reads;out.foresight=t.settings.foresight
  return out
 end
 local function moves(w,a,o)
  local keys,descs={},{}
  for _,key in pairs(a.moves)do keys[#keys+1]=key end
  table.sort(keys)
  for _,key in ipairs(keys)do
   for _,d in ipairs(Model.actions.variants(Model.copying.resolve(w,a,o,Model.describe(w,a,key))))do descs[#descs+1]=d end
  end
  return descs
 end
 local function preferred(w,a,o,descs,profile)
  local reach,melee=0,math.huge
  for _,d in ipairs(descs)do if d.damage>0 and Model.available(w,a,d) and Model.matchup(d,o,a,0,w.time)>0 then
   if d.ranged then reach=math.max(reach,d.reach)else melee=math.min(melee,d.reach)end
  end end
  local pressured=Model.distance(a.x,a.y,o.x,o.y)<=a.r+(o.r or 8)+32
  if melee<math.huge and (profile.style=='pursuer' or reach==0 or pressured)then
   return math.max(a.r+(o.r or 8)+3,melee*.65+(o.hurtRadius or 8))
  end
  return math.max(a.r+(o.r or 8)+8,reach>0 and reach*profile.range or 60)
 end
 local effectValue=Model.effects.value
 local function rememberedThreat(w,b,o)
  local seen=b.seenAttack
  if seen and w.time-seen.at<8 and not o.attackCategory then
   local snapshot={};for key,value in pairs(o)do snapshot[key]=value end
   snapshot.attackDelivery=seen.delivery;snapshot.attackType=seen.kind;snapshot.attackCategory=seen.category;snapshot.attackStatus=seen.status;snapshot.attackDamaging=seen.damaging;o=snapshot
  end
  return o
 end
 local function sites(s,a,b,o,points,descs,band,speed,p,skill,reserve)
  local w=s.world;local ranked={};local fixed={};local current=Model.distance(a.x,a.y,o.x,o.y)
  local threats=0;for _,key in ipairs(Model.threatLists)do threats=threats+#(o[key] or {})end
  local budget=math.max(4,math.min(Model.budgets.sites,math.floor(Model.budgets.siteWork/math.max(1,threats))))
  local ready={};for _,d in ipairs(descs)do if Model.legal(w,a,d,reserve)then ready[#ready+1]=d end end
  for index,point in ipairs(points)do
   local travel=Model.passives.travel(s,a,o,point.x,point.y,speed)
   if travel<=skill.horizon and (not B.blocked(a,'move') or travel<.01)then
    local distance=Model.distance(point.x,point.y,o.x,o.y)
    local gain,hazard,reason=Model.position(s,a,o,point.x,point.y,travel)
    local spacing=-math.min(2,math.abs(distance-band)/70)
    local progress=(point.routeProgress or math.abs(current-band)-math.abs(distance-band))/70
    local score=gain-hazard*.8+spacing*.45+progress*.7-travel*.18;local opening=0
    for _,d in ipairs(ready)do
     local target=Predict.attack(w,a,b,o,d,point.x,point.y,travel) or o
     if Model.inRange(a,target,d,point.x,point.y) and (d.self or Model.lane(w,a,target,point.x,point.y,d))then
      local potential=d.damage>0 and math.min(4,d.damage/20)*Model.matchup(d,o,a,travel,w.time)
       +(d.ranged and p.ranged or p.melee) or .6
      opening=math.max(opening,potential-travel*.27)
     end
    end
    -- Spore has no continuous position damage. Its coarse endpoint penalty
    -- keeps exits in the shortlist; the full forecast still decides exposure,
    -- walls, guards, expiry and whether a moving/phase plan actually crosses it.
    if Model.remaining(a,'protect',travel+.45)<=0 and Model.remaining(a,'safeguard',travel+.45)<=0 and Model.remaining(a,'sleepless',travel+.45)<=0 then
     for _,f in ipairs(o.fields or {})do
      if f.kind=='spore' and not f.own and not f.attempted and f.remaining>w.time-o.at+travel+.45
       and Model.fields.contains(w,f,point.x,point.y,o.fieldGeometry)then score=score-2.4*p.risk;break end
     end
    end
    point.preview={travel=travel,distance=distance,gain=gain,hazard=hazard,site=reason,spacing=spacing,progress=progress}
    local entry={point=point,index=index,score=score+opening*.7}
    if index==1 or point.routeProgress then fixed[#fixed+1]=entry else ranked[#ranked+1]=entry end
   end
  end
  table.sort(ranked,function(x,y)if x.score==y.score then return x.index<y.index end;return x.score>y.score end)
  for i=1,math.max(0,budget-#fixed)do if ranked[i]then fixed[#fixed+1]=ranked[i]end end
  table.sort(fixed,function(x,y)return x.index<y.index end)
  local out={};for _,entry in ipairs(fixed)do out[#out+1]=entry.point end
  return out
 end
 function T.evaluate(s,a,b,o)
  local w,t=s.world,b.tactics;local p,skill=t.profile,t.settings
  o=Model.team.context(s,a,rememberedThreat(w,b,o))
  Predict.observe(w,a,b,o)
  Model.fields.prepare(w,o)
  local descs=moves(w,a,o);local band=preferred(w,a,o,descs,p);t.band=band
  t.unsupported={}
  for _,d in ipairs(descs)do if not d.supported then t.unsupported[#t.unsupported+1]=d.name end end
  local cheapest,damageCost=math.huge,math.huge
  for _,d in ipairs(descs)do if Model.available(w,a,d)then
   cheapest=math.min(cheapest,d.cost)
   if d.damage>0 and Model.matchup(d,o,a,0,w.time)>0 then damageCost=math.min(damageCost,d.cost+(d.crash or 0))end
  end end
  if damageCost<math.huge then cheapest=damageCost end
  local close=Model.distance(a.x,a.y,o.x,o.y)<=a.r+(o.r or 8)+32
  local reserve=close and math.floor(p.reserve*.5) or p.reserve
  -- Small reserves express personality; they cannot forbid the last useful
  -- affordable attack. Refill only when the next exchange actually needs it.
  if a.stamina<cheapest+reserve+4 then reserve=0 end
  b.reserve=reserve;a.aiReserve=reserve
  if a.stamina<cheapest then t.refilling=true end
  if a.stamina>=math.min(a.maxStamina,cheapest+2)then t.refilling=false end
  -- Recovery is a preference, not a refusal to defend an affordable opening.
  if close then for _,d in ipairs(descs)do
   if d.damage>0 and Model.legal(w,a,d,reserve) and Model.inRange(a,o,d,a.x,a.y)
    and Model.matchup(d,o,a,0,w.time)>0 and Model.lane(w,a,o,a.x,a.y,d)then t.refilling=false;break end
  end end
  local generated=Model.points(s,a,o,band,descs);local candidates={};local rejected={}
  Predict.points(s,a,b,o,band,generated)
  local speed=Model.passives.baseSpeed(a,b.walkSpeed)
  local points=sites(s,a,b,o,generated,descs,band,speed,p,skill,reserve)
  t.work={generated=#generated,sites=#points,attention=o.attention,routeNodes=a.aiNavigation and a.aiNavigation.visited or 0}
  local function add(c)c.id=c.kind..':'..(c.key or tostring(c.reserveSlot or ''))..':'..(c.desc and c.desc.chargeGoal or '')..':'..math.floor((c.moveX or c.x)/8)..':'..math.floor((c.moveY or c.y)/8);candidates[#candidates+1]=c end
  local immobile=B.blocked(a,'move')
  for _,point in ipairs(points)do
   local preview=point.preview;local travel=preview.travel
   if travel<=skill.horizon and (not immobile or travel<.01)then
    local distance=preview.distance
    local gain,hazard,site=preview.gain,preview.hazard,preview.site
    local spacing=preview.spacing
    -- Give every position a common forecast window, plus any needed arrival
    -- dwell. A short route must not hide the cost of staying in a hazard.
    local risk=Model.risk(s,a,o,point.x,point.y,travel,math.max(.6,skill.horizon-travel))
    local progress=preview.progress
    -- Reaching the far side opens attacks even when the first leg goes away
    -- from the preferred range. Hazards and immediate attacks still compete.
    if point.routeProgress and not t.refilling then progress=progress+2 end
    local value=gain-hazard*.2+spacing*.45+progress*.7-risk*p.risk-travel*.18
    value=value+Model.passives.moveValue(s,a,o,point.x,point.y,risk,false)
    local kind,reason='position',point.routeProgress and 'Follow a route around cover' or 'Find a useful attack position'
    if t.refilling then
     kind,reason='recover','Recover stamina with an exit'
     value=value+.7+math.min(1,distance/80)*.65
    end
    if site then reason=site end
    local passive=Model.passive(a)
    if travel<.01 and (passive=='take_root' and a.hp/a.maxHP<.85 and Model.remaining(a,'take_root')<2
     or passive=='composure' and Model.remaining(a,'composure')==0 and w.composureReady and w.composureReady(a))then
     value=value+1.1;reason=passive=='take_root' and 'Stand to activate Take Root' or 'Settle into Composure'
    end
    add{kind=kind,x=point.x,y=point.y,score=value,reason=reason,travel=travel,risk=risk,detour=point.routeProgress~=nil}
    for _,d in ipairs(descs)do
     local legal,why=Model.legal(w,a,d,reserve)
     if t.refilling and d.cost>0 then legal,why=false,'Refill before another exchange' end
     if d.action=='charge' and w.time<(t.bankUntil or 0)then legal,why=false,'Reposition after banking charge' end
     if d.damage==0 and not d.heal and not d.counter and not d.guard and not d.reaction and w.time<(t.nextSetup or 0)then legal,why=false,'Leave time for the follow-up' end
     local phase=d.phase and Model.actions.phaseGoal(s,a,o,d,point.x,point.y)
     local forecast=Predict.attack(w,a,b,o,d,point.x,point.y,travel);local target=forecast or o
     if d.mobility then legal,why=false,'Movement action evaluated with its destination' end
     if not legal then rejected[d.key]=why
     elseif d.action=='charge' or phase or not d.phase and Model.inRange(a,target,d,point.x,point.y) and (d.self or Model.lane(w,a,target,point.x,point.y,d))then
      local benefit,reasonNo,follow=effectValue(w,a,target,d,descs,travel,reserve,skill,Model.distance(point.x,point.y,target.x,target.y),{s=s,x=point.x,y=point.y})
      if benefit then
       benefit=benefit*Model.reactive.attackScale(w,a,o,d,travel,distance)
       local lock=d.startup+(d.counter and d.duration or d.recovery)+(d.channel and .5 or 0)
       local startupGuard=d.brace and {duration=d.startup,scale=.75} or Model.passive(a)=='braced' and d.category=='physical' and d.startup or nil
       local exposure=Model.risk(s,a,o,point.x,point.y,travel,lock,false,startupGuard,phase,Model.survival.guard(d,travel),Model.strikes.motion(s,a,o,d,point.x,point.y,travel))
       local spacingWeight=t.style=='skirmisher' and .65 or .25
       local score=benefit+gain+spacing*spacingWeight-exposure*p.risk-travel*.45-d.cost/100
       score=score+Model.passives.commitValue(w,a,o,d)
       if d.action=='charge' then score=score-d.startup*.3 end
       if d.damage>0 then score=score+(d.ranged and p.ranged or p.melee)*t.temperament+skill.initiative end
       if d.damage==0 and not d.heal and not d.guard and not d.counter and not d.teamPolicy then score=score+p.setup end
       if t.follow and t.follow.key==d.key and t.follow.expires>w.time
        and (t.follow.self and (t.follow.desc.field and Model.fields.active(w,a,o,t.follow.desc)>0
         or not t.follow.desc.field and Model.effects.active(a,t.follow.desc)>0)
         or not t.follow.self and Model.remaining(o,t.follow.status,w.time-o.at)>0) then score=score+.5 end
       local reason=forecast and 'Intercept observed movement' or d.action=='charge' and 'Build power for '..d.name or d.action=='release' and 'Spend stored power'
        or phase and 'Enter phase with a reachable emergence point'
        or d.counter and 'Counter the observed '..d.counter..' contact'
        or d.contactCharge and ('Charge '..d.name..' to '..math.floor(d.chargeGoal*100)..'%')
        or d.condition and ('Apply '..d.name..' when its condition is useful')
        or d.teamReason
        or d.reactive and ('Respond to observed conditions with '..d.name)
        or d.control and 'Disrupt an observed move with '..d.name
        or d.targeting and 'Prepare a useful '..d.name..' follow-up'
        or d.brace and 'Brace for a close exchange'
        or d.dynamic and ('Adapt with '..d.name)
        or d.guard and ('Prepare '..d.name..' for observed pressure')
        or d.survival and d.survival~='belly_drum' and ('Recover with '..d.name)
        or d.hpDamage and 'Exploit the observed HP gap'
        or d.commitment and 'Weigh the opening against '..d.name..' commitment'
        or d.zone and 'Place '..d.name..' across observed movement'
        or d.field and 'Create a useful '..d.name or follow and 'Set up '..(w.library.moves[follow].name) or d.heal and 'Restore missing HP'
        or o.recovering and 'Punish observed recovery' or site
        or d.ranged and 'Establish a firing lane' or 'Close for a committed strike'
       add{kind=d.action or 'attack',key=d.key,desc=d,x=point.x,y=point.y,score=score,reason=reason,follow=follow,travel=travel,risk=exposure,intercept=forecast~=nil,
        reserveToken=d.teamPolicy and o.team.best and o.team.best.token}
      else rejected[d.key]=reasonNo end
     end
    end
   end
  end
  Model.mobility.candidates(s,a,b,o,descs,band,reserve,add)
  Predict.dodges(s,a,b,o,descs,band,add)
  Model.team.candidates(s,a,b,o,add)
  local danger=Model.risk(s,a,o,a.x,a.y,0,.4)
  if danger>.6 then
   for _,d in ipairs(descs)do
    if d.status=='protect' and Model.legal(w,a,d,0) and Model.remaining(a,d.status)==0 and d.startup<.3 and Model.conditions.fits(a,d,0)then
     local risk=Model.risk(s,a,o,a.x,a.y,0,.4,false,nil,nil,{start=d.startup,finish=d.startup+d.duration})
     local prevented=danger-risk
     if prevented>.6 then
      add{kind='attack',key=d.key,desc=d,x=a.x,y=a.y,score=prevented*.6-risk*p.risk-d.cost/100,
       reason='Guard an observed threat',travel=0,risk=risk}
     end
    end
   end
   if not B.blocked(a,'dodge') and a.stamina>=dodgeCost and a.dodgeCooldown<=0 and a.dodgeRecovery<=0 then
    local length=w.rules.dodge.distance+(w.dodgeBonus and w.dodgeBonus(a) or 0)
    for i=0,7 do
     local angle=i*math.pi/4;local x,y=a.x+math.cos(angle)*length,a.y+math.sin(angle)*length
     if Model.clear(w,a,x,y) and Model.distance(x,y,o.x,o.y)>a.r+(o.r or 8)+2 then
      local risk=Model.risk(s,a,o,x,y,w.rules.dodge.duration,math.max(.3,skill.horizon-w.rules.dodge.duration),true)
      local gain,hazard=Model.position(s,a,o,x,y)
      -- Native Wrap is released by its caster's dodge even inside the leash.
      gain=gain-Model.mobility.position(a,o,x,y,w.time-o.at)
      gain=gain+Model.passives.moveValue(s,a,o,x,y,risk,true)
      add{kind='dodge',x=x,y=y,score=.25+gain-risk*p.risk-hazard*.2-dodgeCost/60,
       reason='Dodge through the observed opening',travel=w.rules.dodge.duration,risk=risk}
     end
    end
   end
  end
  table.sort(candidates,function(a,b)if a.score==b.score then return a.id<b.id end;return a.score>b.score end)
  t.candidates={};for i=1,math.min(5,#candidates)do t.candidates[i]=candidates[i]end
  t.rejected=rejected;b.decisions=b.decisions+1
  if #candidates==0 then return nil end
  local near={}
  for _,c in ipairs(candidates)do
   if c.score>=candidates[1].score-skill.choice then near[#near+1]=c else break end
  end
  return near[math.min(#near,1+math.floor(random(b,0,#near)))]
 end
 function T.attach(w)
  local started=w.onAttackStarted
  w.onAttackStarted=function(a,c,r)
   if started then started(a,c,r)end
   local plan=a.aiPendingPlan or a.aiChargePlan
   if a.tacticalControlled and plan and plan.key==c.key then
    plan.acceptedCast=c;a.aiPendingPlan=nil
   end
  end
  local charge=w.onStoredChargeStart
  w.onStoredChargeStart=function(a,c,r)
   if charge then charge(a,c,r)end
   if a.tacticalControlled and a.aiPendingPlan and a.aiPendingPlan.key==c.key then
    a.aiPendingPlan.acceptedCharge=c;c.tactical=true
   end
  end
 end
 local function setPlan(w,b,plan)
  local t=b.tactics;t.plan=plan;t.replans=t.replans+1
  if not plan then b.phase='watch';b.reason='No reachable useful plan';return end
  plan.started=w.time;plan.untilTime=w.time+math.min(2.8,plan.travel+t.settings.commit)
  plan.lastProgress=w.time;plan.lastDistance=math.huge
  t.aimError=random(b,-t.settings.error,t.settings.error)
  b.move=plan.key;b.phase=plan.kind;b.reason=plan.reason
  trace(b,w,plan.kind,plan.reason,plan)
 end
 function T.input(s,a,b,o)
  local w,t=s.world,b.tactics;local now=w.time;local input={}
  a.speed=b.walkSpeed
  if t.target~=b.target then t.target=b.target;t.plan=nil;t.lastSeen=nil;t.lastVisible=nil;t.follow=nil;t.memory=nil;t.reactiveCast=nil;t.reactiveTrials=nil;t.prediction=nil;t.predictedAim=nil;a.aiReactiveTrials=nil end
  o=T.perceive(b,Model.control.context(w,b,o))
  Predict.observe(w,a,b,o)
  Model.reactive.feedback(s,a,b)
  -- Resolve receipts even if sight was lost during the accepted action.
  if t.pending then
   local plan=t.pending;local accepted=plan.acceptedCast or (a.attack and a.attack.key==plan.key and a.attack)
   if accepted or plan.acceptedCharge then
    t.accepted=t.accepted+1
    if accepted then b.casts=b.casts+1;t.cast=accepted;a.aiChargePlan=nil
    else t.charge=plan;t.charges=(t.charges or 0)+1 end
    if accepted and plan.desc.teamPolicy=='follow' then t.redirectUntil=now+4;t.redirectCast=accepted end
    if accepted and (plan.desc.reactive=='r_role_play' or plan.desc.reactive=='skill_swap')then
     t.reactiveCast={cast=accepted,kind=plan.desc.reactive,target=o and o.targetToken}
    end
    if plan.desc.damage==0 and not plan.desc.heal and not plan.desc.counter and not plan.desc.mobility then t.nextSetup=now+3.5 end
    if plan.follow then t.follow={key=plan.follow,status=plan.desc.status,desc=plan.desc,self=plan.desc.self,
     expires=now+plan.desc.startup+plan.desc.duration}end
    trace(b,w,accepted and 'cast' or 'charge','Accepted '..plan.desc.name,plan)
   else t.failed=t.failed+1;t.follow=nil;t.predictedAim=nil;trace(b,w,'rejected','Action was not accepted',plan);a.aiChargePlan=nil end
   a.aiPendingPlan=nil;t.pending=nil;t.plan=nil;t.nextThink=now+.12
  end
  if t.charge and not a.chargingHydro then
   local plan=t.charge
   if plan.acceptedCast then t.cast=plan.acceptedCast;b.casts=b.casts+1;trace(b,w,'cast','Released stored power',plan)
   else
    local power=a[plan.desc.stored.field] or 0
    t.banks=(t.banks or 0)+1;trace(b,w,'bank',power>=1-1e-7 and 'Full charge stored' or 'Partial charge preserved',plan)
   end
   t.charge=nil;a.aiChargePlan=nil;t.plan=nil;t.nextThink=now+.06
  end
  if t.cast and not a.attack then
   Predict.finished(w,b);t.predictedAim=nil
   trace(b,w,'finished',t.cast.hadHit and 'Connected; reassess' or 'Cast ended; reassess')
   t.cast=nil;t.plan=nil;t.nextThink=now+.06
  end
  Model.strikes.hold(s,a,b,o)
  Model.areas.hold(s,a,b,o)
  Model.actions.holdCharge(s,a,b,o)
  if not a.chargingHydro then a.aiChargeHeld=nil end
  if not o or not o.visible then
   -- Preserve an already committed tap's aim, never replace it with live aim.
   if not a.chargingHydro then a.aiAim=a.attack and t.predictedAim or nil end
   a.aiChannelHeld=false
   if Model.areas.search(s,a,b,o,input)then return input end
   if Model.actions.phaseInput(s,a,b,nil,input) or a.chargingHydro then return input end
   if t.lastSeen and now-t.lastSeen.at<1.2 and not a.attack and not B.blocked(a,'move')then
    local x,y=t.lastSeen.x,t.lastSeen.y
    if Model.distance(a.x,a.y,x,y)>18 and Model.clear(w,a,x,y)then input.mx,input.my=S.normalize(x-a.x,y-a.y)end
    b.reason='Search last observed position'
   else b.reason='Wait for a visible target' end
   t.plan=nil;return input
  end
  t.lastSeen={x=o.x,y=o.y,at=o.at}
  t.lastVisible=o
  o=rememberedThreat(w,b,o)
  local lead=math.min(.22,now-o.at+.06);local vx,vy=(o.vx or 0)*lead,(o.vy or 0)*lead
  local length=math.sqrt(vx*vx+vy*vy);if length>12 then vx,vy=vx*12/length,vy*12/length end
  local dx,dy=o.x+(o.hurtX or 0)+vx-a.x-(a.emitterX or 0),o.y+(o.hurtY or 0)+vy-a.y-(a.emitterY or 0)
  dx,dy=K.combat_shapes.rotate(dx,dy,t.aimError or 0)
  input.aimx,input.aimy=a.x+(a.emitterX or 0)+dx,a.y+(a.emitterY or 0)+dy
  if a.attack and t.predictedAim then input.aimx,input.aimy=t.predictedAim.x,t.predictedAim.y end
  a.aiAim={x=input.aimx,y=input.aimy}
  if a.chargingHydro then return input end
  if Model.actions.phaseInput(s,a,b,o,input) then return input end
  if a.attack or a.chargingHydro then
   b.phase='cast'
   local d=a.attack and Model.describe(w,a,a.attack.key)
   a.aiChannelHeld=d and d.channel and Model.inRange(a,o,d,a.x,a.y) and Model.lane(w,a,o,a.x,a.y,d)
    and a.stamina>=(b.reserve or 18)+d.tune.pulse_cost and a.attack.age<a.attack.release+.8
    and Model.risk(s,a,o,a.x,a.y,0,.3)<1
   return input
  end
  a.aiChannelHeld=nil
  if a.dodge or a.dodgeRecovery>0 then return input end
  local sleepAction=false
  if a.sleep>0 then
   for _,key in pairs(a.moves)do
    if B.sleepMove(key) and Model.legal(w,a,Model.describe(w,a,key),0)then sleepAction=true;break end
   end
  end
  if a.hurt>0 or B.blocked(a,'attack') and not sleepAction then
   t.plan=nil;t.follow=nil;t.nextThink=now+t.settings.think;b.phase='interrupted';b.reason='Reassess after interruption';return input
  end
  if Model.control.hold(s,a,b,o)then t.plan=nil;return input end
  if now>=t.nextThink then
   t.nextThink=now+t.settings.think
   local plan=t.plan
   local emergency=Model.risk(s,a,o,a.x,a.y,0,.35)>1
   local opening=false
   if plan and (plan.kind=='position' or plan.kind=='recover')then
    for _,d in ipairs(moves(w,a,o))do
     if d.damage>0 and Model.legal(w,a,d,math.floor(t.profile.reserve*.5))
      and Model.inRange(a,o,d,a.x,a.y) and Model.matchup(d,o,a,0,now)>0
      and Model.lane(w,a,o,a.x,a.y,d)then opening=true;break end
    end
   end
   if not plan or now>=plan.untilTime or emergency or opening then setPlan(w,b,T.evaluate(s,a,b,o))end
  end
  local plan=t.plan;if not plan then return input end
  b.reason=plan.reason;b.phase=plan.kind
  if plan.kind=='switch' then
   if s.aiTeam and s.aiTeam.canSwitch(a) and s.aiTeam.valid(a,plan.reserveToken) then input.teamSwitch=plan.reserveToken end
   t.plan=nil;t.nextThink=now+.3
   return input
  end
  if plan.kind=='dodge' then
   if not Predict.canDodge(w,a) or not Model.clear(w,a,plan.x,plan.y)then t.plan=nil;t.nextThink=now;return input end
   input.mx,input.my=S.normalize(plan.x-a.x,plan.y-a.y);input.dodge=true
   b.dodges=b.dodges+1
   if plan.dodgePurpose=='approach' or plan.dodgePurpose=='disengage' then b.mobilityDodges=b.mobilityDodges+1
   else b.defensiveDodges=b.defensiveDodges+1 end
   if plan.dodgePurpose=='anticipate' then b.predictionDodges=(b.predictionDodges or 0)+1 end
   Predict.dodged(w,b,plan.dodgePurpose);t.plan=nil
   return input
  end
  if plan.kind=='mobility' then
   local d=Model.describe(w,a,plan.key)
   local fresh=Model.mobility.plan(s,a,b,o,d,plan.dx,plan.dy,t.band,b.reserve)
   if not fresh then t.plan=nil;t.nextThink=now;b.reason='Reassess the movement opening';return input end
   plan.desc=d;plan.moveX,plan.moveY=fresh.moveX,fresh.moveY
   input.mx,input.my=plan.dx,plan.dy;input.attack=plan.key
   t.pending=plan;a.aiPendingPlan=plan;b.lastRequest=now
   return input
  end
  local distance=Model.distance(a.x,a.y,plan.x,plan.y)
  if distance<plan.lastDistance-1 then plan.lastProgress=now;plan.lastDistance=distance end
  if now-plan.lastProgress>.65 then t.plan=nil;t.nextThink=now;b.reason='Route stalled; replan';return input end
  if plan.key then
   local d=Model.copying.resolve(w,a,o,Model.describe(w,a,plan.key))
   if plan.desc.contactCharge or plan.desc.areaCharge then
    for _,variant in ipairs(Model.actions.variants(d))do if variant.chargeGoal==plan.desc.chargeGoal then d=variant;break end end
   end
   if plan.desc.action=='release' then
    for _,variant in ipairs(Model.actions.variants(d))do if variant.action=='release' then d=variant;break end end
    if d.action~='release' then t.plan=nil;t.nextThink=now;return input end
   end
   local legal,why=Model.legal(w,a,d,b.reserve)
   if not legal then
    t.plan=nil;t.follow=nil;t.nextThink=now;b.reason='Replan: '..why
    trace(b,w,'invalidated',b.reason,plan);return input
   end
   local phase=d.phase and Model.actions.phaseGoal(s,a,o,d,a.x,a.y)
   local forecast=plan.intercept and Predict.attack(w,a,b,o,d,a.x,a.y,0);local target=forecast or o
   local inRange=not d.phase and Model.inRange(a,target,d,a.x,a.y) and (d.self or Model.lane(w,a,target,a.x,a.y,d))
   local arrived=distance<7 or plan.travel==0
   if not arrived and inRange and d.damage>0 and not d.self and not d.field and not d.zone and not d.areaPolicy
    and now>=(plan.nextOpening or 0)then
    plan.nextOpening=now+t.settings.think
    -- Take an affordable opening along the route instead of insisting on a
    -- precise firing spot while the opponent keeps walking into us.
    arrived=Model.risk(s,a,o,a.x,a.y,0,d.startup+d.recovery+(d.channel and .5 or 0),false,nil,nil,nil,
     Model.strikes.motion(s,a,o,d,a.x,a.y,0))<=math.max(.6,plan.risk+.25)
   end
   if arrived and (d.action=='charge' or phase or inRange)then
    -- Target-dependent native admission belongs at execution, after reaching
    -- the planned position. Probing it en route prevents short-range setups.
    local admitted,reason=Model.legal(w,a,d,b.reserve,true)
    if not admitted then
     t.plan=nil;t.follow=nil;t.nextThink=now+t.settings.think;b.reason='Replan: '..reason
     trace(b,w,'invalidated',b.reason,plan);return input
    end
    local descs=moves(w,a,o);o=Model.team.context(s,a,o)
    -- Execution refreshes own-party availability. Keep that context on the
    -- target used for revalidation, including a projected contact position.
    if forecast then forecast.team=o.team end
    target=forecast or o
    if not effectValue(w,a,target,d,descs,0,b.reserve,t.settings,nil,{s=s,x=a.x,y=a.y}) and d.status~='protect' then t.plan=nil;t.nextThink=now;return input end
    if d.teamPolicy=='help' or d.teamPolicy=='baton' then
     if not o.team.best or o.team.best.token~=plan.reserveToken or not s.aiTeam
      or not s.aiTeam.select(a,plan.reserveToken)then t.plan=nil;t.nextThink=now;return input end
    end
    plan.desc=d
    t.predictedAim=nil
    if forecast then
     local ox,oy=a.x+(a.emitterX or 0),a.y+(a.emitterY or 0)
     local fx,fy=K.combat_shapes.rotate(forecast.x+(forecast.hurtX or 0)-ox,forecast.y+(forecast.hurtY or 0)-oy,t.aimError or 0)
     t.predictedAim={x=ox+fx,y=oy+fy};input.aimx,input.aimy=ox+fx,oy+fy;a.aiAim=t.predictedAim
     b.predictedAttacks=(b.predictedAttacks or 0)+1
    end
    input.attack=plan.key;t.pending=plan;a.aiPendingPlan=plan;b.lastRequest=now
    if d.contactCharge then a.aiContactGoal=d.chargeGoal;a.aiContactHeld=true;t.contactThink=now end
    if d.areaCharge then a.aiAreaGoal=d.chargeGoal;a.aiAreaHeld=d.chargeGoal>0;t.areaThink=now end
    if d.stored then a.aiChargeHeld=d.action=='charge';a.aiChargePlan=plan end
    return input
   end
  end
  if distance>3 and not B.blocked(a,'move')then
   local nx,ny=S.normalize(plan.x-a.x,plan.y-a.y)
   if Model.clear(w,a,a.x+nx*math.min(8,distance),a.y+ny*math.min(8,distance))then input.mx,input.my=nx,ny
   else t.plan=nil;t.nextThink=now;b.reason='Route changed; replan' end
  elseif plan.detour and distance<=3 then
   t.plan=nil;t.nextThink=now
  else plan.lastProgress=now end
  return input
 end
 return T
end
