-- Temporary native stat contributions, shields, size, and the seven R moves.
-- Installed as misty_stats.lua. Pure stat/shield queries never consume effects.
return function(K,palettes)
 local S,B=K.sim,K.behaviors
 local M={source={calm='r:calm_mind',cosmic='r:cosmic_power',dance='r:dragon_dance',role='r:role_play'}}
 local statKeys={'attack','defense','spAtk','spDef'}
 local allowed={attack=true,defense=true,spAtk=true,spDef=true}
 local aliases={attack={'atk'},defense={'def'},spAtk={'spa','specialAttack'},spDef={'spd','specialDefense'}}
 local function finite(n)return type(n)=='number'and n==n and math.abs(n)<math.huge end
 local function active(w,a)return a and a.hp>0 and not a.withdrawn and w.actors[a.id]==a end
 local function status(duration,mult)return {remaining=duration,multiplier=mult or 1,elapsed=0,ticks=0}end
 local function config(r)return r.adaptation and B.config(r)or r.tuning or{}end
 local function sorted(t)local keys={};for k in pairs(t or{})do keys[#keys+1]=k end;table.sort(keys);return keys end
 local function live(a,e)
  return e and e.remaining>0 and(not e.statusKey or a.statuses[e.statusKey]==e.statusInstance)
 end
 function M.rawStat(a,key)
  assert(allowed[key],'Unsupported native stat '..tostring(key))
  local mon=assert(a.battler and a.battler.mon,'Missing native battler')
  if finite(mon[key])then return mon[key]end
  for _,alias in ipairs(aliases[key])do if finite(mon[alias])then return mon[alias]end end
  return 1
 end
 function M.set(a,source,duration,spec)
  assert(type(source)=='string'and source~=''and finite(duration)and duration>0,'Invalid temporary stat source/duration')
  local entry={remaining=duration,duration=duration,stages={},raw={},label=spec.label or source}
  if spec.statusKey then
   entry.statusKey=spec.statusKey;entry.statusInstance=assert(a.statuses[spec.statusKey],'Missing linked status')
  end
  for _,part in ipairs({'stages','raw'})do
   for key,value in pairs(spec[part]or{})do
    assert(allowed[key]and finite(value),'Invalid temporary '..part..' field')
    if part=='stages'then assert(value==math.floor(value),'Stages must be integers')end
    entry[part][key]=value
   end
  end
  if a.negativeDurationScale then
   local negative=false
   for _,part in ipairs({entry.stages,entry.raw})do for _,v in pairs(part)do if v<0 then negative=true end end end
   if negative then entry.duration=entry.statusInstance and entry.statusInstance.remaining or duration*a.negativeDurationScale;entry.remaining=entry.duration end
  end
  a.mistyStatContributions=a.mistyStatContributions or{}
  a.mistyStatContributions[source]=entry
  if a.onFieldStatChange then a:onFieldStatChange() end
  return entry -- Optional presentation metadata belongs to this new instance.
 end
 function M.remove(a,source)if a.mistyStatContributions then a.mistyStatContributions[source]=nil end end
 function M.remaining(a,source)local e=(a.mistyStatContributions or{})[source];return live(a,e)and e.remaining or 0 end
 local function legacy(a,key,positive)
  local st=a.statuses or{};local value=0
  local function add(n)if not positive or n<0 then value=value+n end end
  if key=='attack'then
   if(a.weaken or 0)>0 then add(-(a.weakenStages or 1))end
   if st.growth and not st.growth.statsSuppressed and st.growth.sun then add(1)end
   if st.rage then add(st.rage.stacks or 0)end
   if st.swagger and not st.swagger.statsSuppressed then add(1)end
   if st.curse_boost and not st.curse_boost.statsSuppressed then add(1)end
  elseif key=='spAtk'then
   -- Preserve the currently accepted Growth path, including its sun Attack
   -- component, rather than silently changing its standalone native budget.
   if st.growth and not st.growth.statsSuppressed then add(1)end
  elseif key=='defense'then
   if st.defense_up and not st.defense_up.statsSuppressed then add(st.defense_up.stages or 1)end
   if st.curse_boost and not st.curse_boost.statsSuppressed then add(1)end
   local brace=st.skull_guard
   if brace and not brace.statsSuppressed and a.attack==brace.cast and a.attack.age<a.attack.release then add(1)end
   if st.exposed then add(-(st.exposed.stages or 1))end
  elseif key=='spDef'and st.special_exposed then add(-(st.special_exposed.stages or 2))end
  return value
 end
 function M.stage(a,key,ignorePositive)
  assert(allowed[key],'Unsupported temporary stage')
  local n=legacy(a,key,ignorePositive)
  for _,source in ipairs(sorted(a.mistyStatContributions))do
   local e=a.mistyStatContributions[source];local v=live(a,e)and(e.stages[key]or 0)or 0
   if not ignorePositive or v<0 then n=n+v end
  end
  return math.max(-6,math.min(6,n))
 end
 function M.rawValue(a,key,ignorePositive)
  local value=M.rawStat(a,key)
  for _,source in ipairs(sorted(a.mistyStatContributions))do
   local e=a.mistyStatContributions[source];local v=live(a,e)and(e.raw[key]or 0)or 0
   if not ignorePositive or v<0 then value=value+v end
  end
  local st=a.statuses or{}
  if not ignorePositive and st.mist_power and not st.mist_power.statsSuppressed and(key=='spAtk'or key=='spDef')then value=math.floor(value*1.25)end
  if not ignorePositive and key=="defense" and a.hasWallShelter and a:hasWallShelter() then value=math.floor(value*1.2) end
  if not ignorePositive and st.composure and not st.composure.statsSuppressed and (key=="defense" or key=="spDef") then value=math.floor(value*1.2) end
  if not ignorePositive and st.moon_guard and not st.moon_guard.statsSuppressed and(key=='defense'or key=='spDef')then value=math.floor(value*1.3)end
  return math.max(1,math.floor(value))
 end
 -- Evaluates native damage with temporary raw stats, restoring all four
 -- canonical fields even if the native calculator raises an error.
 function M.withNative(a,b,ignorePhysicalDefense,calculate)
  local saved={};local seen={}
  for _,actor in ipairs({a,b})do if not seen[actor]then
   seen[actor]=true;local mon=actor.battler.mon;local old={mon=mon,values={}}
   for _,key in ipairs(statKeys)do old.values[key]=mon[key];mon[key]=M.rawValue(actor,key,actor==b and key=='defense'and ignorePhysicalDefense)end
   saved[#saved+1]=old
  end end
  local ok,value,info=pcall(calculate)
  for _,old in ipairs(saved)do for _,key in ipairs(statKeys)do old.mon[key]=old.values[key]end end
  if not ok then error(value,0)end
  return value,info
 end
 function M.bypassPhysical(recipe,cast)return cast and cast.mistyBypassPhysical==true or false end
 function M.hasStats(a)
  for _,e in pairs(a.mistyStatContributions or{})do
   if live(a,e)and(next(e.stages)or next(e.raw))then return true end
  end
  if(a.weaken or 0)>0 then return true end
  local st=a.statuses or{}
  for _,key in ipairs({'growth','swagger','defense_up','exposed','special_exposed','moon_guard','composure','mist_power'})do
   if st[key]and not st[key].statsSuppressed then return true end
  end
  return st.rage and(st.rage.stacks or 0)>0 or st.curse_boost and not st.curse_boost.statsSuppressed
   or st.skull_guard and not st.skull_guard.statsSuppressed or false
 end
 function M.haze(w,a)
  local changed=M.hasStats(a);a.mistyStatContributions={}
  a.weaken=0;a.weakenStages=nil
  for _,key in ipairs({'s_psychic','growth','swagger','defense_up','exposed','special_exposed','moon_guard','composure','mist_power','power','guard'})do a.statuses[key]=nil end
  if a.statuses.rage then a.statuses.rage.stacks=0 end
  for _,key in ipairs({'curse_boost','skull_guard'})do if a.statuses[key]then a.statuses[key].statsSuppressed=true end end
  -- Mist rewrites its .05 s stat marker each tick. Suppress the released
  -- source and not just the current marker, while its movement cloud survives.
  for _,f in ipairs(w.mistClouds or{})do if f.owner==a then f.statsSuppressed=true end end
  local emitter=(w.mistEmitters or{})[a.id]
  if emitter and emitter.owner==a then emitter.statsSuppressed=true end
  return changed
 end
 function M.addShieldProvider(w,id,provider)
  assert(type(id)=='string'and type(provider)=='function','Invalid shield provider')
  w.mistyShieldProviders=w.mistyShieldProviders or{};w.mistyShieldProviders[id]=provider
 end
 function M.managesShields(w,a,b,r,c)
  local t=config(r);if t.damage_mode then return false end
  if r.category=='physical' and(M.bypassPhysical(r,c)or b.statuses.reflect)then return true end
  for _,id in ipairs(sorted(w.mistyShieldProviders))do
   local value=w.mistyShieldProviders[id](a,b,r,c)
   if value~=nil then assert(finite(value)and value>0 and value<=1,'Invalid percentage shield factor');return true end
  end
  return false
 end
 function M.shieldFactor(w,a,b,r,c)
  local t=config(r);if t.damage_mode then return 1 end
  local isPhysical=r.category=='physical'
  local bypass=isPhysical and M.bypassPhysical(r,c)
  if bypass then return 1 end
  local st=b.statuses or{};local factor=1
  if isPhysical then
   if st.reflect then factor=factor*.5 end
  elseif r.category=='special' and st.light_screen then factor=factor*.5 end
  if r.move_type=='ELECTRIC'then
   for _,p in pairs(w.mudPatches or{})do
    if not w.winner and(b.x-p.x)^2+(b.y-p.y)^2<=p.radius*p.radius then factor=factor*.5;break end
   end
  end
  for _,id in ipairs(sorted(w.mistyShieldProviders))do
   local value=w.mistyShieldProviders[id](a,b,r,c)
   if value~=nil then assert(finite(value)and value>0 and value<=1,'Invalid percentage shield factor');factor=factor*value end
  end
  return math.max(.25,factor)
 end
 function M.applyShields(w,a,b,r,c,amount)
  if not amount or amount<=0 then return amount end
  -- Old-only combinations keep their original reducer positions/rounding.
  -- A new Reflect/provider/bypass opts the entire percentage group in once.
  if not M.managesShields(w,a,b,r,c)then return amount end
  return math.max(1,math.floor(amount*M.shieldFactor(w,a,b,r,c)))
 end
 function M.restoreSize(a)
  local v=a.mistyMinimize
  if v then
   a.hurtRadius,a.hurtX,a.hurtY=v.radius,v.hurtX,v.hurtY
   a.emitterX,a.emitterY,a.emitterForward=v.emitterX,v.emitterY,v.forward
  end
  a.mistyMinimize=nil;a.mistyScale=nil
  if a.statuses then a.statuses.minimize=nil end
 end
 function M.minimize(a,duration)
  local v=a.mistyMinimize or{radius=a.hurtRadius,hurtX=a.hurtX,hurtY=a.hurtY,
   emitterX=a.emitterX,emitterY=a.emitterY,forward=a.emitterForward}
  a.mistyMinimize=v;v.remaining=duration;v.returnAge=0
  a.statuses.minimize=status(duration)
  M.resize(a,.75)
 end
 function M.resize(a,scale)
  local v=a.mistyMinimize;if not v then return end
  a.mistyScale=scale;a.hurtRadius=v.radius*scale;a.hurtX=v.hurtX*scale;a.hurtY=v.hurtY*scale
  a.emitterX=v.emitterX*scale;a.emitterY=v.emitterY*scale;a.emitterForward=v.forward*scale
 end
 function M.visualScale(a)return a.mistyScale or 1 end
 function M.roleTint(a)
  local e=(a.mistyStatContributions or{})[M.source.role]
  return e and e.palette and e.remaining>0 and e.palette or nil
 end
 function M.leave(a)
  M.restoreSize(a);a.mistyStatContributions={}
  if a.statuses then a.statuses.dragon_dance=nil;a.statuses.reflect=nil end
 end
 function M.clear(s)
  local seen={}
  for _,a in pairs(s.fighters or{})do M.leave(a);seen[a]=true end
  for _,a in ipairs(s.world.actors or{})do if not seen[a]then M.leave(a)end end
  s.world.mistyStatFX={}
 end
 function M.tickActor(w,a,dt)
  if not active(w,a)then M.leave(a);return end
  if w.winner then return end -- A trainer replacement cinematic is not battle end.
  for source,e in pairs(a.mistyStatContributions or{})do
   e.remaining=e.remaining-dt;if e.remaining<=1e-8 or not live(a,e)then a.mistyStatContributions[source]=nil end
  end
  local v=a.mistyMinimize
  if v then
   local used=math.min(math.max(0,v.remaining),dt);v.remaining=v.remaining-used
   if v.remaining<=1e-8 then
    v.returnAge=v.returnAge+dt-used
    if v.returnAge>=.15-1e-8 then M.restoreSize(a)
    else M.resize(a,.75+.25*v.returnAge/.15)end
   else M.resize(a,.75)end
  end
  local screen=a.statuses.reflect;if screen then screen.pulse=math.max(0,(screen.pulse or 0)-dt)end
 end
 function M.target(w,a,range)
  local b=S.lockedTarget(w,a)or S.target(w,a)
  if not active(w,b)or not B.trackable(b)then return end
  local dx,dy=b.x-a.x,b.y-a.y
  if dx*dx+dy*dy<=range*range and not S.wallTime(w,a.x,a.y,dx,dy,0)then return b end
 end
 function M.roleGain(a,b)
  local stat=M.rawStat(b,'attack')>=M.rawStat(b,'spAtk')and'attack'or'spAtk'
  local base=M.rawStat(a,stat);local own=a.battler.mon;local foe=b.battler.mon
  local scaled=M.rawStat(b,stat)*math.max(1,own.level or 1)/math.max(1,foe.level or 1)
  local value=math.min(scaled,base*1.3)
  return stat,math.max(0,math.floor(value)-base)
 end
 function M.copyRole(a,b)
  local stat,gain=M.roleGain(a,b)
  M.remove(a,M.source.role)
  if gain<=0 then return false end
  local e=M.set(a,M.source.role,7,{raw={[stat]=gain},label=(stat=='attack'and'ATK up'or'SP.ATK up')})
  e.palette=palettes and palettes[b.species]or{.65,.75,1};e.target=b.species;e.stat=stat
  return true
 end
 function M.reason(w,a,key,ownOnly)
  local r=w.library.moves[key]
  if not ownOnly and r and config(r).revision=='r_role_play'and not M.target(w,a,72)then return 'No visible foe within 72 px' end
 end
 function M.utility(w,a,o,t,distance,brain,followCost,paidCost)
  local rev=t.revision;local own=a.statuses or{}
  if brain and w.time<(brain.nextSetup or 0)then return nil,'Wait between setup casts' end
  local seen=brain and brain.seenAttack
  if seen and w.time-seen.at>8 then seen=nil end
  if rev=='r_haze'then
   local helpful=o.mistyRawBoost or(o.statuses or{}).composure or(o.statuses or{}).moon_guard or(o.statuses or{}).mist_power or false
   for _,stat in ipairs(statKeys)do if M.stage(a,stat)<0 or(o.mistyStages or{})[stat]and o.mistyStages[stat]>0 then helpful=true end end
   return helpful and distance<=56 and 2.1 or nil,'Clear observed temporary stages'
  elseif rev=='r_role_play'then
   return o.visible and distance<=72 and M.remaining(a,M.source.role)<1.4 and 1.5 or nil,'Borrow visible fighting style'
  elseif rev=='r_reflect'then
   return(not own.reflect or own.reflect.remaining<1.4)and seen and seen.damaging and seen.category=='physical' and 2 or nil,'Screen observed physical attacks'
  elseif rev=='r_minimize'then
   return(not a.mistyMinimize or a.mistyMinimize.remaining<1)and distance<90 and 1.65 or nil,'Reduce silhouette under pressure'
  elseif rev=='r_cosmic'then
   return M.remaining(a,M.source.cosmic)<1.4 and seen and seen.damaging and 1.7 or nil,'Reinforce both defenses'
  elseif rev=='r_calm'or rev=='r_dance'then
   local want=rev=='r_calm'and'special'or'physical';local compatible=false
   for _,key in pairs(a.moves)do
    local r=w.library.moves[key];local q=config(r)
    if not q.no_damage and(q.damage or 0)>0 and r.category==want then compatible=true end
   end
   local source=rev=='r_calm'and M.source.calm or M.source.dance
   local affordable=not followCost or(a.stamina or 0)>=(paidCost or 0)+followCost+(brain and brain.reserve or 0)
   return compatible and affordable and M.remaining(a,source)<1.4 and 1.6 or nil,'Improve compatible follow-up attacks'
  end
 end
 function M.attach(s)
  local w=s.world;w.mistyStats=M;w.mistyStatFX={};w.mistyShieldProviders=w.mistyShieldProviders or{}
  local utilityDecoy=w.decoyUtilityContact
  w.decoyUtilityContact=function(a,b,r,c)
   local rev=config(r).revision
   if a~=b and(rev=='r_role_play'or rev=='r_haze')then return true end
   return utilityDecoy and utilityDecoy(a,b,r,c)or false
  end
  local unavailable=w.moveUnavailable
  w.moveUnavailable=function(a,key,ownOnly)return M.reason(w,a,key,ownOnly)or unavailable and unavailable(a,key,ownOnly)end
  local can=w.canAttack
  w.canAttack=function(a,key,ownOnly)
   if M.reason(w,a,key,ownOnly)then return false end
   return not can or can(a,key,ownOnly)
  end
  w.mistyUtility=function(a,o,t,distance,brain,followCost,paidCost)return M.utility(w,a,o,t,distance,brain,followCost,paidCost)end
  local start=w.onAttackStarted
  w.onAttackStarted=function(a,c,r)
   if start then start(a,c,r)end
   if config(r).revision=='r_dance'then
    local t=config(r);local tick=w.library.timebase.seconds_per_tick
    local cue=r.release_events[c.facing+1].ticks*tick;local duration=cue
    for _,clip in ipairs(w.library.bodies[tostring(a.species)].clips)do
     if clip.id==r.body_clip then duration=clip.directions[c.facing+1].duration_ticks*tick;break end
    end
    c.release=.4;c.bodyStart=0;c.qTellSeconds=.4;c.qBodyCue=cue
    c.bodyEnd=.4+math.max(0,duration-cue)/((t.body_speed or 1)*(t.post_release_speed or 1))
   end
  end
  local release=w.releaseRevision
  w.releaseRevision=function(a,c,r)
   local t=config(r);local rev=t.revision;local done=true
   if rev=='r_calm'then M.set(a,M.source.calm,8,{stages={spAtk=1,spDef=1},label='SP.ATK/DEF +1'})
   elseif rev=='r_cosmic'then M.set(a,M.source.cosmic,8,{stages={defense=1,spDef=1},label='DEF/SP.DEF +1'})
   elseif rev=='r_dance'then
    M.set(a,M.source.dance,7,{stages={attack=1},label='ATK +1'});a.statuses.dragon_dance=status(7,1.2)
   elseif rev=='r_minimize'then M.minimize(a,5)
   elseif rev=='r_reflect'then a.statuses.reflect=status(7,.5);a.statuses.reflect.pulse=.22
   elseif rev=='r_role_play'then
    local b=M.target(w,a,72)
    if b then S.hit(w,a,b,r,b.x+b.hurtX,b.y+b.hurtY,c,1)end
   elseif rev=='r_haze'then
    local changed=M.haze(w,a)
    if changed and w.afterStatus then w.afterStatus(a,a,r,c,true)end
    for _,b in ipairs(w.actors)do if b~=a and active(w,b)then
     local dx,dy=b.x-a.x,b.y-a.y
     if dx*dx+dy*dy<=56*56 and not S.wallTime(w,a.x,a.y,dx,dy,0)then S.hit(w,a,b,r,b.x+b.hurtX,b.y+b.hurtY,c,1)end
    end end
    w.mistyStatFX[#w.mistyStatFX+1]={kind='haze',x=a.x,y=a.y,age=0,duration=.4,radius=56}
   else done=false end
   if not done then return release and release(a,c,r)end
   local effect=S.effect(w,t.impact,a.x+a.hurtX,a.y+a.hurtY,c.facing,a,t.impact_speed)
   if effect and (rev=='r_dance' or rev=='r_calm' or rev=='r_cosmic' or rev=='r_minimize' or rev=='r_reflect') then effect.impactKey=c.key end
   S.event(w,'self',a,r.name);return true
  end
  local damage=w.contactDamage
  w.contactDamage=function(a,b,r,c,shot,count,contact)
   local amount=damage(a,b,r,c,shot,count,contact)
   if not r.adaptation then r=w.library.moves[r.id]or r end
   return M.applyShields(w,a,b,r,c,amount)
  end
  local after=w.afterHit
  w.afterHit=function(a,b,r,c,amount,shot)
   if after then after(a,b,r,c,amount,shot)end
   local rev=config(r).revision
   if rev=='r_role_play'then M.copyRole(a,b)
   elseif rev=='r_haze'then
    local changed=M.haze(w,b)
    if changed and w.afterStatus then w.afterStatus(a,b,r,c,true)end
   end
   -- Resolve the breaking blow with the existing screens. Only a damaging
   -- hit opens the target to the next attack. Barrier has separate layers.
   if amount>0 and (r.borrowedFrom or r.id or ''):match(':MOVE_BRICK_BREAK$') then
    b.statuses.reflect,b.statuses.light_screen=nil,nil
   elseif amount>0 and M.managesShields(w,a,b,r,c)then
    local isPhysical=r.category=='physical'
    if isPhysical and not M.bypassPhysical(r,c)and not config(r).damage_mode then
     if b.statuses.reflect then b.statuses.reflect.pulse=.22 end
    elseif r.category=='special' and b.statuses.light_screen then b.statuses.light_screen.pulse=.22 end
   end
   if b.hp<=0 then M.leave(b)end
  end
  local before=w.beforeActorStep
  w.beforeActorStep=function(a,input,dt)
   if before then before(a,input,dt)end
   M.tickActor(w,a,dt)
  end
  local walk=w.walkVector
  w.walkVector=function(a,dx,dy)
   if walk then dx,dy=walk(a,dx,dy)end
   local dance=a.statuses.dragon_dance
   return dx*(dance and dance.multiplier or 1),dy*(dance and dance.multiplier or 1)
  end
  local step=w.stepRevisions
  w.stepRevisions=function(dt)
   if step then step(dt)end
   for i=#w.mistyStatFX,1,-1 do local e=w.mistyStatFX[i];e.age=e.age+dt;if e.age>=e.duration then table.remove(w.mistyStatFX,i)end end
  end
  local final=w.afterStep
  w.afterStep=function(dt)
   if final then final(dt)end
   for _,a in ipairs(w.actors)do if not active(w,a)then M.leave(a)end end
  end
 end
 function M.drawReflect(a,x,y)
  local v=a.statuses.reflect;if not v then return end
  local g=love.graphics;local points={};local radius=math.max(7,a.hurtRadius+4)
  for i=0,5 do local angle=-math.pi/2+i*math.pi/3;points[#points+1]=math.floor(x+math.cos(angle)*radius+.5);points[#points+1]=math.floor(y+math.sin(angle)*radius+.5)end
  local fade=math.min(1,v.remaining/.3);local flash=(v.pulse or 0)>0
  g.setColor(1,.58,.74,(flash and .3 or .1)*fade);g.polygon('fill',points)
  g.setColor(1,.78,.88,(flash and 1 or .65)*fade);g.setLineWidth(1);g.polygon('line',points)
 end
 function M.drawFX(w,e,x,y)
  local g=love.graphics;local t=e.age/e.duration;local cover=S.coverQuery(w,e.x,e.y,e.radius,0)
  g.setLineWidth(1);g.setColor(.8,.9,1,(1-t)*.7);g.circle('line',x,y,e.radius*t)
  for i=1,32 do local angle=i*2.39996;local radius=e.radius*t*math.sqrt(i/32)
   local dx,dy=math.cos(angle)*radius,math.sin(angle)*radius
   if not cover(dx,dy)then g.setColor(.78,.88,.96,(1-t)*.65);g.rectangle('fill',math.floor(x+dx)-2,math.floor(y+dy)-3,5,3)end
  end
 end
 return M
end
