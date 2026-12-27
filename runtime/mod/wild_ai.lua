-- One field/dojo controller. All clocks use combat time, not wall-clock time.
return function(sim,ground,moveCost,behaviors,dodgeCost,tactical)
 dodgeCost=dodgeCost or 10
 local AI={}
 local confusionDelay=.25
 local profiles={
  general={name='General',reserve=20,refill=48,circle=.45,pace=.94,retreat=.76},
  bird={name='Pidgey',reserve=20,refill=52,circle=.8,pace=.92,retreat=.80},
  rat={name='Rattata',reserve=16,refill=44,circle=.25,pace=1,retreat=.82},
 }
 local function random(b,lo,hi)
  b.seed=b.seed*16807%2147483647
  return lo+(hi-lo)*b.seed/2147483647
 end
 local function phase(b,name,now,duration,reason)
  b.phase,b.untilTime,b.nextSteer=name,now+duration*b.tempo,now
  b.mx,b.my=0,0;b.reason=reason
  b.transitions=b.transitions+1
  b.trace[#b.trace+1]={time=now,phase=name,reason=reason,move=b.move}
  if #b.trace>64 then table.remove(b.trace,1)end
 end
 function AI.new(foe,now,seed,tuning)
  local p=foe.species>=16 and foe.species<=18 and profiles.bird
    or (foe.species==19 or foe.species==20) and profiles.rat or profiles.general
  local b={profile=p,seed=seed or love.math.random(1,2147483646),walkSpeed=foe.aiBaseSpeed or foe.speed,
   side=1,nextObserve=now or 0,observations={},trace={},transitions=0,decisions=0,casts=0,
   nextDecision=now or 0,reserve=p.reserve,dodges=0,defensiveDodges=0,mobilityDodges=0,seenThreats={},threatOrder={},pressure=0,adaptation=0,pressureAt=now or 0,
   learnedCasts=setmetatable({},{__mode='k'}),observedVolleys=0,sidesteps=0}
  b.tempo=tuning and tuning.tempo or 1
  b.baseAggression=tuning and tuning.aggression or 0
  foe.aiBaseSpeed=b.walkSpeed
  b.reaction=random(b,.12,.20)*(tuning and tuning.reaction or 1);b.side=random(b,0,1)<.5 and -1 or 1
  phase(b,'watch',now or 0,random(b,.25,.40),'Opening observation')
  return b
 end
 local function available(w,a,other)
  return sim.hostile(a,other) and w.actors[other.id]==other and other.hp>0 and not other.withdrawn
 end
 -- Sample nearby opponents alongside the other public tells. A clear lane
 -- and a small commitment bias keep two passing enemies from stealing aim
 -- back and forth. The next plan still waits for the new target's history.
 local function preferredTarget(w,a,current)
  local best,score,hidden=nil,math.huge
  for _,other in ipairs(w.actors)do
   if available(w,a,other)then
    if behaviors.trackable(other)then
     local body=other.substitute or other
     local dx,dy=body.x-a.x,body.y-a.y
     local cost=math.sqrt(dx*dx+dy*dy)-(other==current and 24 or 0)
     if cost<score and sim.wallTime(w,a.x,a.y,dx,dy,0)then cost=cost+64 end
     if cost<score then best,score=other,cost end
    else hidden=hidden or other end
   end
  end
  return best or current or hidden
 end
 local function focus(w,a,b)
  local target=b.target
  if not available(w,a,target)then
   target=preferredTarget(w,a)
  elseif not (a.attack or a.chargingHydro or a.teleportTurn) and available(w,a,b.preferred)
    and behaviors.trackable(b.preferred)then
   target=b.preferred
  end
  if target~=b.target then
   b.preferred,b.nextScan=nil,w.time+.35
   if a.teleportTurn and a.teleportTurn.target~=target then a.teleportTurn=nil end
  end
  a.selectedTarget=target and target.id
  return target
 end
 local function observe(b,target,now,w,a,reaction,s)
  if b.target~=target then
   b.target=target;b.seenAttack=nil;b.evade=nil;b.observed=nil;b.observations={};b.nextObserve=math.max(now,b.nextObserve);b.move=nil
   if b.transitions>1 then phase(b,'watch',now,b.reaction+.06,'Reacquire switched target')end
  end
  if now>=b.nextObserve then
   local visible=behaviors.trackable(target) and not target.withdrawn
   local snap={at=now,visible=visible,shots={},rangedCasts={}}
   if #w.actors>2 and now>=b.nextScan then
    snap.preferred=preferredTarget(w,a,target)
    b.nextScan=now+.35
   end
   for _,p in ipairs(w.projectiles or {})do
    if p.owner~=a.id then
     local recipe=w.library.moves[p.key];local t=sim.config(recipe)
     local source=p.caster or w.actors[p.owner];local visible=source and behaviors.trackable(source) and not source.withdrawn
     local shot={x=p.x,y=p.y,dx=p.dx,dy=p.dy,speed=p.grounded and 0 or (p.speed or t.speed),
      radius=p.radius or t.radius,remaining=(p.range or t.range)-(p.distance or 0),grounded=p.grounded,
      threat=p.attack or p,throughWalls=t.through_walls,groundOffset=sim.projectileGroundOffset(w,p),
      type=recipe.move_type,delivery='projectile',status=t.status,statusDuration=t.status_duration,utilityDecoy=t.revision and t.revision:match('^q_')~=nil,category=recipe.category,damaging=not t.no_damage and (t.damage or 0)>0 and not (p.attack and p.attack.reflectedHP),sourceX=visible and source.x,sourceY=visible and source.y}
     shot.friendly=source and not sim.hostile(a,source);shot.sourceId=p.owner
     if tactical and a.tacticalControlled then
      local mark=a.statuses.identified;local identity=source and source.battler and source.battler.mon or source
      shot.neutralFor=math.max(visible and source.statuses.odor_sleuth and source.statuses.odor_sleuth.remaining or 0,mark and mark.sources and mark.sources[identity] or 0)
      shot.unknownType=p.key:match('MOVE_HIDDEN_POWER$') or p.key:match('MOVE_WEATHER_BALL$') or p.key:match('MOVE_STRUGGLE$')
      shot.reflected=p.attack and p.attack.isMirrorReturn
      shot.sureHit=t.sure_hit or visible and source.statuses.sure_shot~=nil
     end
     local foe=a;shot.near=(p.x-foe.x)^2+(p.y-foe.y)^2
     snap.shots[#snap.shots+1]=shot
     if not p.grounded and sim.hostile(a,p.caster or w.actors[p.owner])then snap.rangedCasts[shot.threat]=true end
    end
   end
   for _,beam in ipairs(w.beams or {})do
    if sim.hostile(a,w.actors[beam.owner])and beam.attack then snap.rangedCasts[beam.attack]=true end
   end
   table.sort(snap.shots,function(a,b)return a.near<b.near end)
   -- Tactical attention ranks projected footprints after all public sources
   -- are collected. An earlier proximity-only cut could hide an incoming
   -- distant shot behind nearby shots travelling away. Classic keeps its cap.
   if not (tactical and a.tacticalControlled)then while #snap.shots>16 do table.remove(snap.shots)end end
   if visible then
    if w.moveMatchup and target.battler then snap.type1,snap.type2=target.battler.type1,target.battler.type2 end
    snap.lastReleasedMove=target.lastReleasedMove
    local seenBody=target.substitute or target
    snap.x,snap.y=seenBody.x,seenBody.y;snap.r=target.r
    snap.vx=not target.substitute and target.moving and target.moveVX or 0;snap.vy=not target.substitute and target.moving and target.moveVY or 0
    if target.attack then
     local c=target.attack;local recipe=w.library.moves[c.key];local t=sim.config(recipe)
     if t.kind~='self' then
      snap.attackType=recipe.move_type;snap.attackCategory=recipe.category;snap.attackStatus=t.status;snap.attackDelivery=t.kind
      snap.attackDamaging=not t.no_damage and (t.damage or 0)>0
     end
     if c.released and (t.kind=='projectile' or t.kind=='beam' or t.channel)then snap.rangedCasts[c]=true end
     if t.kind~='self' and t.kind~='projectile' and t.kind~='beam' and not t.channel then
      snap.strike={threat=c,dx=c.dx,dy=c.dy,range=t.range or 0,radius=t.radius or 0,
       melee=t.kind=='melee' or t.kind=='vines',
       contact=(c.release-c.age)/(a.tacticalControlled and not c.released and c.startupRate or 1)+(t.vine_extend or 0)}
     end
    end
    snap.hurtX,snap.hurtY,snap.hurtRadius=target.hurtX,target.hurtY,target.hurtRadius
    snap.maxHP=target.maxHP;snap.hp=math.ceil(target.hp/target.maxHP*4)/4*target.maxHP
    -- Public resource bars, deliberately rounded up and delayed like HP.
    snap.maxStamina=target.maxStamina
    snap.stamina=math.ceil(target.stamina/target.maxStamina*4)/4*target.maxStamina
    snap.sleep,snap.weaken=target.sleep,target.weaken;snap.statuses={}
    if w.mistyStats then
      snap.mistyStages={}
      for _,stat in ipairs({'attack','defense','spAtk','spDef'})do snap.mistyStages[stat]=w.mistyStats.stage(target,stat)end
      snap.mistyRawBoost=false
      for _,entry in pairs(target.mistyStatContributions or{})do
       for _,value in pairs(entry.raw or{})do if value>0 then snap.mistyRawBoost=true end end
      end
    end
    for key,value in pairs(target.statuses)do
      if key~='identified' or behaviors.identifiedBy(a,target) then snap.statuses[key]={remaining=value.remaining}end
    end
   end
   if tactical and a.tacticalControlled then tactical.observe(s,a,target,snap)end
   b.observations[#b.observations+1]=snap;b.nextObserve=now+.05
  end
  while b.observations[1] and b.observations[1].at<=now-reaction+1e-8 do
   b.observed=table.remove(b.observations,1)
   if b.observed.preferred then b.preferred=b.observed.preferred end
   if b.observed.attackType then
    b.seenAttack={at=b.observed.at,kind=b.observed.attackType,category=b.observed.attackCategory,delivery=b.observed.attackDelivery,status=b.observed.attackStatus,damaging=b.observed.attackDamaging}
   end
   for cast in pairs(b.observed.rangedCasts)do
    if not b.learnedCasts[cast] then
     b.learnedCasts[cast]=true;b.observedVolleys=b.observedVolleys+1
     b.pressure=math.min(4,b.pressure+1)
    end
   end
  end
 end
 local function clearPath(w,a,dx,dy)
  local r=math.max(0,a.r-.1)
  if a.x+dx<r or a.y+dy<r or a.x+dx>w.w-r or a.y+dy>w.h-r then return false end
  if sim.wallTime(w,a.x,a.y,dx,dy,r) or sim.rockTime(w,a.x,a.y,dx,dy,r)then return false end
  for _,body in ipairs(w.solidBodies or {})do
   local t=sim.circleSweep(a.x,a.y,dx,dy,body.x,body.y,r+body.r)
   if not body.trainerCrossing and t and (t>0 or (a.x-body.x)*dx+(a.y-body.y)*dy<0)then return false end
  end
  return true
 end
 -- Local flock separation, not assigned formation slots. Use teammates' current
 -- positions and the target's delayed observation; terrain always wins.
 local function spread(w,a,o,dx,dy,mode)
  local nx,ny=sim.normalize(o.x-a.x,o.y-a.y)
  local tx,ty=-ny,nx;local pushX,pushY=0,0
  for _,ally in ipairs(w.actors)do
   if ally~=a and not sim.hostile(a,ally) and ally.hp>0 and not ally.withdrawn then
    local vx,vy=a.x-ally.x,a.y-ally.y;local d=math.sqrt(vx*vx+vy*vy)
    local gap=math.max(44,a.r+ally.r+22)
    if d<gap then
     if d<.01 then vx,vy=tx*(a.id<ally.id and -1 or 1),ty*(a.id<ally.id and -1 or 1);d=1 end
     local weight=(1-d/gap)*1.8
     pushX,pushY=pushX+vx/d*weight,pushY+vy/d*weight
    end
    -- When an ally already occupies the same approach lane, peel toward a
    -- free flank. This avoids a queue of foes all chasing the same point.
    if mode=='approach' then
     local ux,uy=ally.x-o.x,ally.y-o.y;local ad=math.sqrt(ux*ux+uy*uy)
     local distance=math.sqrt((a.x-o.x)^2+(a.y-o.y)^2)
     if ad>1 and distance<105 and ad<=distance+8 and -(ux*nx+uy*ny)/ad>.80 then
      local side=vx*tx+vy*ty
      if math.abs(side)<1 then side=a.id<ally.id and -1 or 1 end
      local bend=(side<0 and -1 or 1)*.9
      pushX,pushY=pushX+tx*bend,pushY+ty*bend
     end
    end
   end
  end
  local sx,sy=sim.normalize(dx+pushX,dy+pushY)
  if (pushX~=0 or pushY~=0) and clearPath(w,a,sx*14,sy*14)then return sx,sy end
  return dx,dy
 end
 local function steer(s,b,a,o,mode)
  local nx,ny=sim.normalize(o.x-a.x,o.y-a.y)
  local sx,sy=-ny*b.side,nx*b.side
  local dx,dy=nx,ny
  if mode=='retreat' or mode=='recover' then dx,dy=-nx,-ny
  elseif mode=='circle' then dx,dy=sx,sy end
  -- Move toward a broad distance band; avoid a perfect maximum-range orbit.
  dx,dy=spread(s.world,a,o,dx,dy,mode)
  if clearPath(s.world,a,dx*14,dy*14)then return dx,dy end
  if mode=='approach' and s.ground and s.ground.passable then
   -- Path to the delayed observation, never the target's live position.
   b.navigation=b.navigation or {budget=128}
   local x,y=ground.waypoint(s.ground,a,o,s.world,sim,b.navigation)
   local px,py=sim.normalize(x-a.x,y-a.y)
   if clearPath(s.world,a,px*8,py*8)then return px,py end
  end
  if clearPath(s.world,a,sx*14,sy*14)then return sx,sy end
  if clearPath(s.world,a,-sx*14,-sy*14)then b.side=-b.side;return -sx,-sy end
  return 0,0
 end
 local function cost(w,key,a)
  local t=sim.config(w.library.moves[key])
  local base=t.channel and t.pulse_cost*math.min(4,math.max(1,math.floor(.6/t.pulse_interval)))
   or (t.revision=="hydro" or t.revision=="solar")and 40 or moveCost(key)
  return a and w.actionCost and w.actionCost(a,key,base)or base
 end
 local function ready(w,a,key,b)
  if not key or w.moveUnavailable and w.moveUnavailable(a,key)then return false end
  if key and w.library.moves[key]then
   if w.tFlowReason and w.tFlowReason(a,key)then return false end
   local rev=sim.config(w.library.moves[key]).revision
   if rev=='stock_store'and(a.stockpile or 0)>=3 then return false end
   if (rev=='stock_spit'or rev=='stock_heal')and(a.stockpile or 0)==0 then return false end
   if w.library.moves[key].borrowedFrom and(not a.mimic or a.mimic.alias~=key)then return false end
  end
  if a.statuses.disabled and (w.sameMove and w.sameMove(a.statuses.disabled.markedMove,key)or a.statuses.disabled.markedMove==key) then return false end
  return key and w.library.moves[key] and (a.cooldowns[key]or 0)<=0 and a.stamina>=cost(w,key,a)+b.reserve
 end
 local function ranged(t)
  return t.kind~='self' and (t.kind=='projectile' or t.kind=='beam' or t.channel or (t.range or 0)>55)
 end
 -- Utility is based on authored payloads and observations, never enemy inputs,
 -- hidden cooldowns or an assumed exact damage/KO calculation.
 local function remaining(a,status)
  if status=='sleep' or status=='weaken' then return a[status] or 0 end
  local v=status and a.statuses[status];return v and v.remaining or 0
 end
 local function damaging(t)return t.kind~='self' and not t.no_damage and (t.damage or 0)>0 end
 -- Pick a fighting distance from the opponent's own attacks. A ranged-only
 -- fighter advances to a useful firing position without crowding its minimum range.
 local function pressureRange(w,b,a,o)
  if b.adaptation<.4 or a.stamina<b.reserve+12 then return nil end
  local nearest
  for _,key in pairs(a.moves)do
   local t=sim.config(w.library.moves[key])
   if damaging(t) then
    local reach=w.oContactMoves and w.oContactMoves.reach(t) or t.range or 0
    local band=math.max((t.min_range or 0)+6,math.min(52,reach*.75))+o.hurtRadius
    nearest=math.min(nearest or band,band)
   end
  end
  return nearest
 end
 local function utility(w,b,a,o,k,t,distance)
  if w.mistyUtility and t.revision and t.revision:match('^r_')then
   local follow=math.huge
   for _,key in pairs(a.moves)do local q=sim.config(w.library.moves[key])
    if q.kind~='self'and not q.no_damage and(q.damage or 0)>0 then follow=math.min(follow,cost(w,key,a))end
   end
   return w.mistyUtility(a,o,t,distance,b,follow,cost(w,k,a))
  end
  if w.flowUtility then local handled,score,reason=w.flowUtility(a,o,k,t,distance,b);if handled then return score,reason end end
  if w.groundUtility then local handled,score,why=w.groundUtility(a,o,k,t,distance,b);if handled then return score,why end end
  if not behaviors.useful(a,o,t)then return nil end
  local hit=damaging(t);local self=t.kind=='self'
  local status=t.status
  local refresh=math.max(.6,math.min(1.5,(t.status_duration or 5)*.2))
  if not hit and status and remaining(self and a or o,status)>refresh then return nil end
  if not self and not hit and (remaining(o,'safeguard')>refresh or remaining(o,'protect')>.3
   or status=='sleep' and remaining(o,'sleepless')>refresh)then return nil end
  if (status=='disabled'or status=='encore' or t.revision=='spite')and not o.lastReleasedMove then return nil end
  if status=='destiny_bond' then return a.hp<=a.maxHP*.32 and 2.1 or nil,'Risk a last stand' end
  if status=='snatch' then
   local last=o.lastReleasedMove and w.library.moves[o.lastReleasedMove]
   return distance<=64 and last and w.snatchable(last) and 1.7 or nil,'Anticipate another support move'
  end
  if t.revision=='flash' then return remaining(o,'stun')<.15 and 1.6 or nil,'Stun visible foes' end
  if t.revision=='baton_pass' then return a.hp<a.maxHP*.55 and 1.8 or nil,'Pass to a healthy teammate' end
  if t.revision=='nightmare' then return o.sleep>1 and not o.statuses.nightmare and 2 or nil,'Haunt a sleeping target' end
  if t.revision=='splash'then return distance<65 and 1.1 or .35,'Reposition with Splash' end
  local rev=t.revision
  if rev=='p_acid'then
   if remaining(o,'p_acid')>1 then return .9,'Acid direct pressure' end
   return 1.5,'Set up a physical follow-up'
  elseif rev=='p_hyper'then
   if distance<55 and o.hp/o.maxHP>.35 then return nil end
   return 1.1,'Commit to a heavy beam with recovery'
  elseif rev=='q_kinesis'then
   local last=o.lastReleasedMove and w.library.moves[o.lastReleasedMove]
   if not last or sim.config(last).kind~='projectile' then return nil end
   return 1.4,'Deflect an observed projectile volley'
  elseif rev=='q_attract'then return 1.2,'Delay the next damaging startup'
  elseif rev=='q_spore'then
   for _,p in ipairs(w.qSporePatches or {})do if p.owner==a then return nil end end
   if distance>40 then return nil end
   return 1.5,'Leave a sleeping exposure patch'
  elseif rev=='q_flatter'then return .9,'Disorient with a special-attack tradeoff'
  elseif rev=='stock_heal'then
   if (a.stockpile or 0)==0 or a.hp/a.maxHP>.82 then return nil end
   return 2.5,'Consume stored healing'
  elseif rev=='stock_store'then
   local useful=false
   for _,key in pairs(a.moves)do local r=sim.config(w.library.moves[key]).revision
    if r=='stock_spit'or r=='stock_heal'then useful=true end
   end
   if not useful or (a.stockpile or 0)>=3 then return nil end
   return (a.stockpile or 0)==0 and 1.8 or 1.1,'Build stored charges'
  elseif rev=='teleport'then
   if distance>65 or behaviors.blocked(a,'move')or a.statuses.bound or a.statuses.binding then return nil end
   return 1.45,'Teleport away to create space'
  elseif rev=='metronome'then return 1.4,'Prepare a surprise attack'
  elseif rev=='mimic'then
   if a.mimic or not o.lastReleasedMove or not w.copyableMove or not w.copyableMove(w.library.moves[o.lastReleasedMove])then return nil end
   return 1.8,'Borrow an observed direct attack'
  elseif rev=='curse'then
   if w.ghostActor and w.ghostActor(a)then
    if a.hp/a.maxHP<.45 or remaining(o,'haunted')>0 then return nil end
    return 1.7,'Spend HP to haunt the foe'
   end
   if remaining(a,'curse_boost')>1 then return nil end
  end
  local aggression=b.aggression or 0
  local hp=a.hp/a.maxHP;local enemyHP=o.hp/o.maxHP
  local physical,sp,water,electric,follow=false,false,false,false,math.huge
  for _,key in pairs(a.moves)do
   local r=w.library.moves[key];local tune=sim.config(r)
   if damaging(tune)then
    if r.category=='special' then sp=true elseif r.category=='physical' then physical=true end
    if r.move_type=='WATER'then water=true end
    if r.move_type=='ELECTRIC'then electric=true end
    follow=math.min(follow,cost(w,key,a))
   end
  end
  local seen=b.seenAttack
  if seen and w.time-seen.at>8 then seen=nil end
  local danger=o.strike or #(o.shots or {})>0
  if hit then
   local score=1+aggression*.9
   local reason=aggression>=.35 and (o.hp/o.maxHP<=.5 and 'Press low health' or 'Press low stamina') or 'Use damaging move'
   if status and remaining(o,status)<refresh then score=score+.18 end
   if distance<=(t.range or 0)+o.hurtRadius then score=score+.25 end
   if enemyHP<=.25 then score=score+math.max(0,.25-(t.charge_seconds or 0)*.25)end
   if (t.drain_fraction or 0)>0 and hp<.65 then score=score+.5;reason='Damage and recover HP' end
   return score,reason
  end
  if self and (t.heal_fraction or t.regen_fraction or t.rest)then
   if t.regen_fraction and remaining(a,'regenerate')>.5 then return nil end
   local fraction=t.heal_fraction or t.regen_fraction or .5
   if 1-hp<math.max(.15,fraction*.7)then return nil end
   return 1.6+(1-hp)*1.6-(danger and .4 or 0),t.regen_fraction and 'Start sustained healing' or 'Recover missing HP'
  end
  if self and (t.cleanse or t.cleanse_statuses)then return 2.5,'Cleanse harmful conditions' end
  -- Buff/debuff setup must leave stamina for a damaging follow-up. Do not
  -- chain several utility casts while an opportunity or existing setup expires.
  local defensive=self and (status=='defense_up' or status=='light_screen' or status=='safeguard'
   or status=='decoy' or status=='evasion' or status=='protect' or status=='detect'
   or status=='countering' or status=='acid_armor' or status=='vital_throw' or status=='mirror_coat' or t.revision=='withdraw')
  if not defensive and (follow==math.huge or a.stamina<cost(w,k,a)+follow+b.reserve)then return nil end
  if w.time<(b.nextSetup or 0) then return nil end
  if self then
   if not defensive and (aggression>=.65 or hp<.3)then return nil end
   local score=1.65-aggression
   if danger then score=score-.6 end
   if rev=='curse'and not physical then return nil end
   if status=='charged' and not electric then return nil end
   if status=='growth' and not sp or status=='rage' and not physical then return nil end
   if rev=='meditate' or rev=='swords_dance' then
    if not physical or w.mistyStats.remaining(a,rev)>1 then return nil end
    return score,'Set up physical attacks'
   end
   if status=='focus' or status=='growth' or status=='power' or status=='rage' then
    return score,'Set up stronger attacks'
   end
   if status=='light_screen' then
    if not seen or not seen.damaging or seen.category~='special' then return nil end
    return score+.45,'Guard against observed special attacks'
   end
   if status=='mirror_coat' then
    if not danger or not seen or not seen.damaging or seen.category~='special' then return nil end
    return 2.4,'Reflect an incoming special attack'
   elseif status=='vital_throw' then
    if distance>24 or not o.strike or not o.strike.melee or not seen or seen.category~='physical' then return nil end
    return 2.4,'Catch a close physical strike'
   end
   if status=='defense_up' or status=='acid_armor' then
    if not seen or not seen.damaging or seen.category~='physical' then return nil end
    return score+.45,'Guard against observed physical attacks'
   end
   if status=='safeguard' then
    if not seen or not seen.status then return nil end
    return score+.4,'Prevent observed status attacks'
   end
   if t.revision=='withdraw' or status=='protect' or status=='detect' or status=='countering' then
    if not danger then return nil end
    return 2.1,'Defend against an observed attack'
   end
   if t.revision=='rain' then
    if not water or w.weather and w.weather.name=='rain' and w.weather.remaining>1.5 then return nil end
   elseif t.revision=='moon' then
    if remaining(a,'haste')>1 or remaining(a,'moon_guard')>1 or remaining(a,'moon_stamina')>1 then return nil end
   elseif t.revision=='mist' then
    if not sp or remaining(a,'mist_power')>1 or w.mistEmitters and w.mistEmitters[a.id] then return nil end
   elseif t.revision=='mud_patch' then
    local patch=w.mudPatches and w.mudPatches[a.id]
    if not seen or seen.kind~='ELECTRIC' or patch and (a.x-patch.x)^2+(a.y-patch.y)^2<patch.radius^2 then return nil end
   elseif t.revision=='mirror' then
    local memory=a.mirrorMemory
    if not memory or w.time-memory.time>5 then return nil end
    local copied=sim.config(w.library.moves[memory.key])
    if distance>(copied.range or 0)+o.hurtRadius then return nil end
   end
   return score,'Prepare a useful buff'
  end
  if enemyHP<=.25 then return nil end -- finish a weak opponent instead of setup
  if status=='special_exposed' and not sp then return nil end
  if status=='exposed' and not physical then return nil end
  if status=='weaken' and seen and seen.category=='special' then return nil end
  if status=='sleep' and (remaining(o,'freeze')>.6 or remaining(o,'stun')>.6)then return nil end
  local score=1.65-aggression*.65
  if status=='slow' or status=='numb' or status=='root' then
   if (o.vx or 0)^2+(o.vy or 0)^2>25 then score=score+.4 end
  elseif status=='exposed' then score=score+.2
  elseif status=='seed' and hp<.7 then score=score+.4 end
  return score,'Set up with '..(status or 'control')
 end
 local function choose(w,b,a,o,distance,closeOnly)
  local best,key,reason
  for _,k in pairs(a.moves)do
   local t=sim.config(w.library.moves[k])
   local close=damaging(t) and not ranged(t) and distance<=(t.range or 0)+o.hurtRadius-3 and distance>=(t.min_range or 0)
   if (not closeOnly or close) and ready(w,a,k,b) and (not ranged(t) or w.time>=(b.nextRanged or 0))then
    local score,why=utility(w,b,a,o,k,t,distance)
    if score and w.moveMatchup then
     local bonus=w.moveMatchup(w.library.moves[k],t,o)
     score=bonus and score+bonus
    end
    if score then
     local reach=math.max(1,w.oContactMoves and w.oContactMoves.reach(t)or t.range or 0)
     local gap=math.max(0,distance-reach)
     if b.pressRange and damaging(t) and not ranged(t) then gap=gap*.35 end
     score=score+random(b,0,.22)-(t.kind~='self' and gap/80 or 0)
     score=score-(k==b.lastMove and .25 or 0)
     if ranged(t) and b.profile==profiles.bird then score=score+.25 end
     if t.kind~='self' then score=score+(ranged(t) and -.25 or .8)*(b.adaptation or 0) end
     if not best or score>best then best,key,reason=score,k,why end
    end
   end
  end
  b.moveReason=reason
  return key
 end
 -- Predict threats only from delayed snapshots. No access to player inputs
 -- or the live projectile list once an observation has been taken.
 local function projectileAt(p,elapsed)
  if not p.grounded and p.speed*elapsed>p.remaining then return nil end
  return p.x+p.dx*p.speed*elapsed,p.y+p.dy*p.speed*elapsed
 end
 local function firingLane(w,a,o,now,margin)
  local nearest,bestTime
  for _,p in ipairs(o.shots or {})do
   local x,y=projectileAt(p,now-o.at)
   if x and p.speed>0 then
    local rx,ry=a.x+a.hurtX-x,a.y+a.hurtY-y
    local along=rx*p.dx+ry*p.dy;local side=math.abs(rx*p.dy-ry*p.dx)
    local remaining=p.remaining-p.speed*(now-o.at)
    if along>=-p.radius and along<=remaining and side<a.hurtRadius+p.radius+margin then
     local blocked=not p.throughWalls and sim.wallTime(w,x,y,p.dx*math.max(0,along),p.dy*math.max(0,along),0,p.groundOffset)
     local when=math.max(0,along/p.speed)
     if not blocked and (not bestTime or when<bestTime)then nearest,bestTime=p,when end
    end
   end
  end
  return nearest,bestTime
 end
 local function incoming(w,b,a,o,now)
  local elapsed=now-o.at
  local p,when=firingLane(w,a,o,now,3)
  if p and when<=.32 then return p.threat,-p.dy*b.side,p.dx*b.side,'Incoming projectile' end
  local t=o.strike
  if t and t.contact-elapsed>=-.06 and t.contact-elapsed<=.30 then
   local dx,dy=a.x-o.x,a.y-o.y;local d=math.sqrt(dx*dx+dy*dy)
   if d<t.range+a.hurtRadius+t.radius and dx*t.dx+dy*t.dy>d*.35 then
    local nx,ny=sim.normalize(dx,dy);return t.threat,nx,ny,'Incoming strike'
   end
  end
 end
 local function dodgeDirection(w,b,a,o,dx,dy)
  local distance=w.rules.dodge.distance
  for _,angle in ipairs({0,b.side*math.pi/4,-b.side*math.pi/4,b.side*math.pi/2,-b.side*math.pi/2,math.pi})do
   local c,sn=math.cos(angle),math.sin(angle);local nx,ny=dx*c-dy*sn,dx*sn+dy*c
   local safe=clearPath(w,a,nx*(distance+2),ny*(distance+2))
   local endX,endY=a.x+nx*distance-o.x,a.y+ny*distance-o.y
   if endX*endX+endY*endY<(a.r+(o.r or a.r))^2 then safe=false end
   for _,p in ipairs(o.shots or {})do
    local x,y=projectileAt(p,w.time-o.at+w.rules.dodge.duration)
    if x then
     local ex,ey=a.x+nx*distance+a.hurtX-x,a.y+ny*distance+a.hurtY-y
     if ex*ex+ey*ey<(a.hurtRadius+p.radius+3)^2 then safe=false end
     if p.grounded and sim.circleSweep(a.x+a.hurtX,a.y+a.hurtY,nx*distance,ny*distance,x,y,a.hurtRadius+p.radius)then safe=false end
    end
   end
   if safe then return nx,ny end
  end
 end
 local function dodge(w,b,a,o,dx,dy,reason,intent,defensive)
  local nx,ny=dodgeDirection(w,b,a,o,dx,dy)
  if not nx then return end
  b.dodges=b.dodges+1;b[defensive and 'defensiveDodges' or 'mobilityDodges']=b[defensive and 'defensiveDodges' or 'mobilityDodges']+1
  b.dodgeIntent=intent;b.nextDodge=w.time+random(b,1.4-.2*b.adaptation,2-.25*b.adaptation);b.nextMobility=w.time+random(b,2.4,3.4)
  phase(b,'dodge',w.time,w.rules.dodge.duration,reason)
  return {dodge=true,mx=nx,my=ny,aimx=a.aiAim.x,aimy=a.aiAim.y}
 end
 local function considerDodge(w,b,a,o,distance)
  if a.dodgeCooldown>0 or a.dodgeRecovery>0 or behaviors.blocked(a,'dodge') or w.time<(b.nextDodge or 0) or a.stamina<dodgeCost then return end
  if w.time<(b.nextDodgeCheck or 0) then return end
  b.nextDodgeCheck=w.time+.075
  local threat,dx,dy,reason=incoming(w,b,a,o,w.time)
  if threat and not b.seenThreats[threat] then
   b.seenThreats[threat]=true;b.threatOrder[#b.threatOrder+1]=threat
   if #b.threatOrder>32 then b.seenThreats[table.remove(b.threatOrder,1)]=nil end
   -- One roll per threat/volley, rather than retrying every frame until it wins.
   -- Ranged-spam adaptation improves projectile dodging, not every close
   -- strike. Melee keeps its reaction delay and one attempt per attack.
   local chance=reason=='Incoming projectile' and (.87+.08*b.adaptation)
     or (o.strike and o.strike.melee and .55 or .87)
   if random(b,0,1)<chance then
    local advance=reason=='Incoming projectile' and b.pressRange and distance>b.pressRange+8
    if advance then
     local tx,ty=sim.normalize(o.x-a.x,o.y-a.y)
     dx,dy=sim.normalize(dx+.6*tx,dy+.6*ty)
    end
    local result=dodge(w,b,a,o,dx,dy,reason,advance and 'approach' or 'retreat',true)
    if result then return result end
   end
  end
  if w.time<(b.nextMobility or 0) or b.phase=='windup' then return end
  b.nextMobility=w.time+.6
  local nx,ny=sim.normalize(o.x-a.x,o.y-a.y)
  local mode,need
  if b.phase=='approach' and b.move then
   local t=sim.config(w.library.moves[b.move])
   if distance>math.max(58,(t.range or 0)+16) then mode,need='approach',cost(w,b.move,a)+b.reserve end
  elseif (b.phase=='retreat' or b.phase=='recover') and distance<48 then
   nx,ny=-nx,-ny;mode,need='retreat',math.max(10,b.reserve-4)
  elseif b.phase=='circle' and b.profile==profiles.bird and distance>38 and distance<85 then
   nx,ny=-ny*b.side,nx*b.side;mode,need='circle',b.reserve+12
  end
  if mode and a.stamina>=dodgeCost+need and random(b,0,1)<.65 then
   return dodge(w,b,a,o,nx,ny,mode=='approach' and 'Dash to close distance' or 'Dash to reposition',mode,false)
  end
 end
 local function sidestep(w,b,a,o,input,distance)
  if behaviors.blocked(a,'move') then return end
  local p=firingLane(w,a,o,w.time,4+4*b.adaptation)
  if not p and (b.pressRange or not (b.evade and w.time<b.evade.untilTime))then b.evade=nil;return end
  local duration=.32
  local travel=b.walkSpeed*duration
  local chosen
  if b.evade and w.time<b.evade.untilTime and clearPath(w,a,b.evade.x*travel,b.evade.y*travel)then
   chosen=b.evade
  elseif p then
   local best=-math.huge
   local towardX,towardY=sim.normalize(o.x-a.x,o.y-a.y)
   -- Under repeated fire, angle the sidestep toward the shooter when affordable.
   local advance=b.pressRange and distance>b.pressRange+8 and .8 or 0
   for _,sign in ipairs({b.side,-b.side})do for _,forward in ipairs({advance,0,-.35})do
    local nx,ny=sim.normalize(-p.dy*sign+towardX*forward,p.dx*sign+towardY*forward)
    local safe=clearPath(w,a,nx*travel,ny*travel)
    local body=sim.circleSweep(a.x,a.y,nx*travel,ny*travel,o.x,o.y,a.r+(o.r or a.r))
    if body and (body>0 or (a.x-o.x)*nx+(a.y-o.y)*ny<0)then safe=false end
    local clearance=math.huge
    for _,shot in ipairs(o.shots or {})do
     local x,y=projectileAt(shot,w.time-o.at+duration)
     if x then
      local ex,ey=a.x+nx*travel+a.hurtX-x,a.y+ny*travel+a.hurtY-y
      if shot.grounded then
       if sim.circleSweep(a.x+a.hurtX,a.y+a.hurtY,nx*travel,ny*travel,x,y,a.hurtRadius+shot.radius)then safe=false end
      else
       local along=ex*shot.dx+ey*shot.dy
       if along>=-shot.radius then clearance=math.min(clearance,math.abs(ex*shot.dy-ey*shot.dx)-a.hurtRadius-shot.radius)end
      end
     end
    end
    local score=math.min(12,clearance)+(nx*towardX+ny*towardY)*advance*10
    if safe and score>best then best=score;chosen={x=nx,y=ny,untilTime=w.time+duration,closing=advance>0 and forward>0} end
   end end
   if chosen then b.evade=chosen;b.sidesteps=b.sidesteps+1 end
  end
  if not chosen then return end
  if b.phase=='windup' then phase(b,'approach',w.time,.5,'Abandon preparation to evade projectile')end
  b.reason=chosen.closing and 'Advance while evading ranged pressure' or 'Sidestep firing lane'
  b.mx,b.my=chosen.x,chosen.y;b.nextSteer=w.time+.08
  a.speed=b.walkSpeed*(.92+.08*b.adaptation)
  input.mx,input.my=b.mx,b.my
  return input
 end
 local function influenceKnockback(w,a,b,slide)
  local reach=math.max(16,slide.distance*(slide.remaining/slide.duration)^2)
  for _,side in ipairs({b.side,-b.side})do
   local mx,my=-slide.launchDY*side,slide.launchDX*side
   local dx,dy=sim.knockbackDirection(slide.launchDX,slide.launchDY,mx,my)
   if clearPath(w,a,dx*reach,dy*reach) then
    b.side=side;b.reason='Steer knockback toward open space'
    return {mx=mx,my=my}
   end
  end
  return {}
 end
 function AI.input(s,actor,brain)
  local w,b=s.world,brain or s.brain;local a=actor or w.actors[2];local now=w.time
  a.tacticalControlled=false
  if s.dojo and not s.dojo.ai then
   a.speed=b.walkSpeed;a.aiAim=nil;a.aiReserve=nil;a.aiChannelHeld=nil;a.aiChargeHeld=nil;a.aiContactHeld=nil;a.aiContactGoal=nil;a.aiAreaHeld=nil;a.aiAreaGoal=nil;a.manualAim=false;return {}
  end
  if w.winner or a.hp<=0 or a.withdrawn then return {}end
  local target=focus(w,a,b)
  if not target then a.aiAim=nil;return {} end
  a.manualAim=true
  b.pressure=b.pressure*2^(-math.max(0,now-b.pressureAt)/6);b.pressureAt=now
  local delay=.025+(a.statuses.confuse and confusionDelay or 0)
  local config=tactical and tactical.config(s)
  local requested=config and config.ai and config.aiMode=='tactical'
  local supported,missing
  if requested then tactical.refresh(w,a,b);supported,missing=tactical.supported(w,a)end
  b.tacticalFallback=requested and not supported and ('Classic fallback: '..(#missing>0 and table.concat(missing,', ') or 'No moves')) or nil
  a.tacticalControlled=supported or false
  local settings=supported and tactical.configure(s,a,b)
  observe(b,target,now,w,a,b.reaction*(settings and settings.reaction or 1)+delay,s)
  b.adaptation=math.min(1,b.pressure/3)
  if a.knockback and a.knockback.launchDX then return influenceKnockback(w,a,b,a.knockback) end
  if supported then return tactical.input(s,a,b,b.observed) end
  a.aiChannelHeld=nil
  a.aiChargeHeld=nil;a.aiChargePlan=nil;a.aiContactHeld=nil;a.aiContactGoal=nil;a.aiAreaHeld=nil;a.aiAreaGoal=nil
  local turnX,turnY=sim.teleportAim(w,a)
  if turnX then
   a.aiAim={x=turnX,y=turnY};return {aimx=turnX,aimy=turnY}
  end
  b.reserve=b.profile.reserve+math.floor(6*b.adaptation+.5);a.aiReserve=b.reserve
  local o=b.observed
  if not o or not o.visible then a.aiAim=nil;return {}end
  local hpPressure=o.hp/o.maxHP<=.25 and 1 or (o.hp/o.maxHP<=.5 and .35 or 0)
  local staminaPressure=o.stamina and o.stamina<=o.maxStamina/4 and .8 or 0
  b.aggression=math.max(hpPressure,staminaPressure,b.baseAggression)
  if a.stamina<45 or a.hp/a.maxHP<.25 then b.aggression=b.aggression*.35 end
  -- Keep a reserve even when pressing an advantage; adaptation can still raise it.
  b.reserve=b.reserve-math.floor(4*b.aggression);a.aiReserve=b.reserve
  local wasPressing=b.pressRange
  b.pressRange=pressureRange(w,b,a,o)
  if b.pressRange and not wasPressing and (b.phase=='watch' or b.phase=='circle' or b.phase=='retreat') then
   b.untilTime=now;b.nextDecision=now
  end
  local lead=math.min(.24,now-o.at+.08)
  local lx,ly=(o.vx or 0)*lead,(o.vy or 0)*lead
  local length=math.sqrt(lx*lx+ly*ly);if length>14 then lx,ly=lx*14/length,ly*14/length end
  local ax,ay=o.x+o.hurtX+lx,o.y+o.hurtY+ly
  -- Keep feeding delayed aim through melee startup. The shared move's
  -- tracking_commit/turn limit still locks its heading before contact.
  -- Released projectiles never bend toward the player's live coordinates.
  local casting=a.attack and sim.config(w.library.moves[a.attack.key])
  local traveling=casting and a.attack.phaseKind and behaviors.phaseAmount(a)>=1
  if casting and not traveling and not casting.channel and not casting.tracking_commit then
   ax,ay=b.aimX or ax,b.aimY or ay
  end
  if casting and casting.tracking_commit then
   local c=a.attack;local vx,vy=ax-a.x-a.emitterX,ay-a.y-a.emitterY
   local desired=math.atan2(vy,vx);local current=math.atan2(c.dy,c.dx)
   local delta=(desired-current+math.pi)%(2*math.pi)-math.pi
   local limit=math.rad(casting.tracking_turn or 540)*math.min(.05,math.max(0,now-(b.lastAimAt or now)))
   local angle=current+math.max(-limit,math.min(limit,delta));local reach=math.sqrt(vx*vx+vy*vy)
   ax,ay=a.x+a.emitterX+math.cos(angle)*reach,a.y+a.emitterY+math.sin(angle)*reach
  end
  b.lastAimAt=now
  a.aiAim={x=ax,y=ay};local input={aimx=ax,aimy=ay}
  if traveling then
   a.speed=b.walkSpeed
   if now>=b.nextSteer then
    local goal={x=o.x+lx,y=o.y+ly}
    b.mx,b.my=0,0
    if (goal.x-a.x)^2+(goal.y-a.y)^2>(a.r+o.r+1)^2 then
     b.mx,b.my=steer(s,b,a,goal,'approach')
    end
    b.nextSteer=now+.05
   end
   input.mx,input.my=b.mx,b.my
  end
  if a.attack or a.chargingHydro then b.wasCasting=true;return input end
  if a.dodge then b.wasDodging=true;return input end
  if a.dodgeRecovery>0 then return input end
  if b.wasDodging then
   b.wasDodging=nil
   phase(b,b.dodgeIntent=='approach' and 'approach' or 'retreat',now,.4,'Finish dodge; reassess spacing')
  end
  if a.sleep>0 and not a.attack and now>=b.nextSteer then
   for _,key in pairs(a.moves) do
    if behaviors.sleepMove(key) and not behaviors.blocked(a,'attack',key) and (a.cooldowns[key] or 0)<=0 and not w.moveUnavailable(a,key) then
     input.attack=key;b.nextSteer=now+b.reaction;return input
    end
   end
  end
  if a.hurt>0 or behaviors.blocked(a,'attack')then
   if b.phase~='watch' then phase(b,'watch',now,b.reaction,'Interrupted; reassess')end
   b.wasCasting=nil;return input
  end
  if b.wasCasting then
   b.wasCasting=nil
   phase(b,'retreat',now,random(b,.16,.30)*(1-.35*b.aggression),'Recovery opening after cast')
  end
  -- Honor explicit watch/steering holds used by field fixtures and cinematics.
  if now<b.nextSteer then input.mx,input.my=b.mx,b.my;return input end
  local dx,dy=ax-a.x-a.emitterX,ay-a.y-a.emitterY
  local distance=math.sqrt(dx*dx+dy*dy)
  local evasive=considerDodge(w,b,a,o,distance)
  if evasive then return evasive end
  local footwork=sidestep(w,b,a,o,input,distance)
  if footwork then return footwork end
  if b.phase=='windup' then
   if now>=b.untilTime then
    local t=b.move and sim.config(w.library.moves[b.move])
    local reach=t and(w.oContactMoves and w.oContactMoves.reach(t)or t.range or 0)or 0
    local inRange=t and(t.kind=='self' or distance<=reach+o.hurtRadius+4 and distance>=(t.min_range or 0)
      and not sim.wallTime(w,a.x,a.y,o.x-a.x,o.y-a.y,0))
    if inRange and ready(w,a,b.move,b) and utility(w,b,a,o,b.move,t,distance)then
     b.aimX,b.aimY=ax,ay
     if not damaging(t) and not t.heal_fraction and not t.regen_fraction and not t.cleanse and not t.cleanse_statuses then b.nextSetup=now+3.5 end
     input.attack=b.move;b.lastMove=b.move;b.casts=b.casts+1;b.lastRequest=now
     if ranged(sim.config(w.library.moves[b.move]))then b.nextRanged=now+random(b,3.5,4.5)*b.tempo end
    end
    phase(b,'retreat',now,random(b,.22,.38),'Committed attack; reposition')
   end
   return input
  end
  if now>=b.nextDecision then
   b.decisions=b.decisions+1;b.nextDecision=now+random(b,.09,.14)*b.tempo
   local cheapest=math.huge
   for _,key in pairs(a.moves)do cheapest=math.min(cheapest,cost(w,key,a))end
   local refill=math.min(a.maxStamina,math.max(b.profile.refill,cheapest+b.reserve+8))
   if not next(a.moves) then phase(b,'watch',now,1,'No equipped moves')
   elseif b.phase=='recover' and a.stamina<refill then
    b.reason='Refill stamina before recommitting'
   elseif a.stamina<cheapest+b.reserve then
    phase(b,'recover',now,1,'Low stamina: make space')
   elseif b.phase=='recover' or now>=b.untilTime or b.phase=='approach' and now>=(b.nextPlan or 0) then
    if b.phase=='retreat' and b.adaptation<.4 and b.aggression<.35 then
     local name=random(b,0,1)<b.profile.circle and 'circle' or 'watch'
     phase(b,name,now,random(b,.10,.22),'Reset spacing')
    else
     b.move=choose(w,b,a,o,distance);b.nextPlan=now+.4*b.tempo
     phase(b,b.move and 'approach' or 'watch',now,b.move and 2.2 or .32,b.move and (b.adaptation>=.4 and 'Close down repeated ranged attacks' or b.moveReason) or 'Wait for useful affordable move')
    end
   end
   -- A nearby opening can interrupt idle circling, but not recovery from a
   -- cast/dodge, exhaustion or the initial observation interval.
   if (b.phase=='circle' or b.phase=='watch' and now>=b.untilTime) and a.stamina>=cheapest+b.reserve
      and not sim.wallTime(w,a.x,a.y,o.x-a.x,o.y-a.y,0)then
    local close=choose(w,b,a,o,distance,true)
    if close then b.move=close;phase(b,'approach',now,.3,'Exploit close-range opening')end
   end
   if b.phase=='approach' and ready(w,a,b.move,b)then
    local t=sim.config(w.library.moves[b.move]);local long=ranged(t)
    local upper=(t.revision=="flow_follow"and 96 or(w.oContactMoves and w.oContactMoves.reach(t)or t.range or 0))+o.hurtRadius-3
    local lower=t.min_range or 0
    if b.pressRange and long and damaging(t) then upper=math.min(upper,math.max(lower+6,b.pressRange+6)) end
    local needsTarget=t.revision=='flow_follow'or t.revision=='metronome'or t.revision=='mimic'or t.revision=='curse'and w.ghostActor and w.ghostActor(a)
    local clear=t.kind=='self'and not needsTarget or not sim.wallTime(w,a.x,a.y,o.x-a.x,o.y-a.y,0)
    if (t.kind=='self'and not needsTarget or distance<=upper and distance>=lower) and clear then
     -- Latency already elapsed in perception. A short deliberate preparation
     -- adds a readable commitment without replacing the move's authored tell.
     local errorAngle=random(b,-.03,.03);local c,sn=math.cos(errorAngle),math.sin(errorAngle)
     b.aimX=a.x+a.emitterX+dx*c-dy*sn;b.aimY=a.y+a.emitterY+dx*sn+dy*c
     phase(b,'windup',now,long and random(b,.10,.16) or random(b,.025,.055),b.moveReason or 'Commit aim before casting')
     input.aimx,input.aimy=b.aimX,b.aimY;a.aiAim={x=b.aimX,y=b.aimY}
     return input
    end
   end
  end
  local mode=b.phase
  if b.pressRange and (mode=='watch' or mode=='circle' or mode=='retreat') and distance>b.pressRange+8 then
   mode='approach'
  end
  if mode=='recover' and distance>=76 then mode='watch' end
  if mode=='approach' and b.move then
   local t=sim.config(w.library.moves[b.move])
   if distance<(t.min_range or 0)+5 then mode='retreat' end
  end
  if mode=='approach' or mode=='retreat' or mode=='circle' or mode=='recover' then
   b.mx,b.my=steer(s,b,a,o,mode)
  else b.mx,b.my=0,0 end
  a.speed=b.walkSpeed*(mode=='approach' and b.profile.pace or b.profile.retreat)
  b.nextSteer=now+.05
  input.mx,input.my=b.mx,b.my
  return input
 end
 return AI
end
