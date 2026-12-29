-- Multi-stage action estimates and input policy. Only own action state, public
-- geometry and delayed observations are consulted; combat still owns execution.
return function(K,M)
 local A={};local S,B=K.sim,K.behaviors
 local Damage=require('src.core.game3.battle.damage')
 local commitments={p_hyper=true,cannon=true,skull=true,thrash=true,o_roll=true,o_superpower=true,special_overload=true,blast_rings=true,frenzy=true}
 local function copy(t)local out={};for k,v in pairs(t)do out[k]=v end;return out end
 function A.describe(d,w,a)
  local t=d.tune
  local id=d.key:match('[^:]+$')
  d.commitment=commitments[t.revision] or id=='MOVE_SKY_ATTACK' or nil
  if t.revision=='p_hyper' then d.startup=.65/d.startupRate;d.recovery=t.recovery end
  if d.commitment and t.revision~='p_hyper' then
   local active,count,interval=K.combat_shapes.contactTiming(w,{release=d.startup},t)
   d.recovery=math.max(d.recovery,(count-1)*interval+math.max(active,t.lunge_seconds or 0)+(t.recovery or .25))
  end
  if t.revision=='o_flail' or id=='MOVE_REVERSAL' then
   d.hpPower=true;d.damage=d.damage*Damage.flailPower(a.hp,a.maxHP)/80
  end
  if t.revision=='super_fang' or t.revision=='endeavor' then d.hpDamage=t.revision;d.damage=math.max(1,d.damage)end
  if t.revision=='o_superpower' then d.drawback={source='o:superpower',stat='attack',stages=1,duration=4,defense=true}
  elseif t.revision=='special_overload' then d.drawback={source='special_overload',stat='spAtk',stages=2,duration=7}
  elseif t.revision=='thrash' then
   d.disorients=t.status_duration or 1.25
   -- Three separate native hits, with diminishing confidence in later swings.
   d.damage=d.damage*(1+.65+.4)
  elseif t.revision=='o_roll' then
   local rules=w.oContactMoves
   d.rolloutUse=w.rolloutNext(a)
   d.damage=d.damage*rules.rollPower(d.rolloutUse,a,w)/30 -- Native Rollout is rated at 30 power.
   d.motion={distance=rules.roll.distance,seconds=rules.roll.seconds}
  end
  -- Only known own drawbacks; do not probe the opposing stat sheet.
  local stat=d.category=='physical' and 'attack' or 'spAtk';local stage=0
  for _,source in ipairs({'o:superpower','special_overload'})do
   local v=(a.mistyStatContributions or {})[source]
   if v and v.remaining>d.startup then stage=stage+math.min(0,(v.stages or {})[stat] or 0)end
  end
  if stage<0 then d.damage=d.damage*2/(2-math.max(-6,stage))end
  if t.revision=='hydro' or t.revision=='solar' then
   local field=t.revision=='solar' and 'solarCharge' or 'hydroCharge'
   local power=math.max(0,math.min(1,a[field] or 0))
   local receipt=a.chargingHydro and a.chargingHydro.key==d.key and a.chargingHydro
   local scale=w.passiveCostScale and w.passiveCostScale(a,d.key) or 1
   local upkeep=w.upkeepScale and w.upkeepScale(a,receipt or {costScale=scale},w.library.moves[d.key]) or scale
   local rate=(receipt and receipt.startupRate or d.startupRate or 1)/2
   local fireCost=w.actionCost and w.actionCost(a,d.key,0) or 0
   d.stored={field=field,power=power,rate=rate,upkeep=20*upkeep,fireCost=fireCost}
   d.action=power>=1-1e-7 and 'release' or 'charge';d.channel=false
   d.damage=d.damage*(t.revision=='hydro' and 1.5 or 1)
   d.cost=fireCost+(d.action=='charge' and (1-power)/rate*20*upkeep or 0)
   d.startup=d.action=='charge' and .18+(1-power)/rate or 0
   d.recovery=t.revision=='hydro' and .45 or d.recovery
  elseif t.phase_kind and t.emerge_attack and t.kind=='area'
   and (t.phase_kind=='earth' or t.phase_kind=='water' or t.phase_kind=='sky') then
   local rate=d.startupRate or 1;local duration=t.charge_seconds/rate
   d.phase={duration=duration,transition=math.min(.2,t.charge_seconds/3)/rate,speed=t.phase_speed or 1}
   -- Native emergence begins its body animation during the final transition.
   d.startup=math.max(duration,d.startup-d.phase.transition)
  end
 end
 function A.damage(a,o,d,w)
  if not d.hpDamage then return d.damage/10 end
  if not o.hp or not o.maxHP or o.maxHP<=0 then return 0 end
  local loss
  if d.hpDamage=='fixed' then loss=math.min(d.fixedPoints or math.huge,math.max(1,(d.fixedPoints and math.ceil or math.floor)(o.maxHP*d.fixedFraction)))
  else loss=math.min(d.hpDamage=='super_fang' and math.max(1,math.floor(o.hp/2)) or math.max(0,o.hp-a.hp),math.max(1,math.floor(o.maxHP*.35)))end
  if loss<=0 then return 0 end
  if w and w.scaleDamage then loss=w.scaleDamage(loss)end
  return math.min(o.hp,loss)/o.maxHP*10
 end
 function A.cost(w,a,o,d,descs,damage,hit,elapsed)
  local cost=0;local hp=a.hp/a.maxHP
  if d.tune.recoil_fraction then
   -- A coarse loss budget, capped by observed HP. Never a native KO prediction.
   local loss=math.min(o.hp or math.huge,a.maxHP*math.min(.45,damage/10))*d.tune.recoil_fraction*hit
   cost=cost+loss/a.maxHP*6/math.max(.06,hp)
  end
  if d.commitment then
   local observed=w.time-o.at+elapsed
   local opening=math.max(M.remaining(o,'sleep',observed),M.remaining(o,'freeze',observed),M.remaining(o,'stun',observed),
    o.recovering and math.max(0,(o.recoveryLeft or 0)-observed) or 0)
   cost=cost+math.max(0,d.recovery-opening)*.45
   local motion=math.sqrt((o.vx or 0)^2+(o.vy or 0)^2)
   cost=cost+math.min(.8,motion*d.startup/60)
  end
  if d.rolloutUse==1 then
   -- Starting the sequence trades access to the rest of the loadout for
   -- stronger future rolls. Only value that option when we can afford it.
   local reserve=math.min(1,a.stamina/math.max(1,d.cost*w.oContactMoves.roll.uses))
   cost=cost+(1-reserve)*.8-reserve*hp*hit*.65
  end
  if d.drawback then
   local v=(a.mistyStatContributions or {})[d.drawback.source]
   local extension=math.max(0,d.drawback.duration-math.max(0,(v and v.remaining or 0)-elapsed))
   local compatible=0
   for _,f in ipairs(descs)do if f.damage>0 and f.category==d.category and M.available(w,a,f)then compatible=compatible+1 end end
   cost=cost+extension/d.drawback.duration*(.25+math.min(3,compatible)*.15)*d.drawback.stages
   if d.drawback.defense then cost=cost+.2*(2-hp)end
  end
  cost=cost+(d.crash or 0)*(1-hit)/12+(d.missRecovery or 0)*(1-hit)*.6
  if d.disorients and M.remaining(a,'confuse',elapsed)<d.disorients then cost=cost+.25*d.disorients end
  return cost
 end
 function A.variants(d)
  if d.areaCharge then return M.areas.variants(d)end
  if d.contactCharge then return M.strikes.variants(d)end
  if not d.stored or d.action~='charge' or d.stored.power<.2 then return {d} end
  local shot=copy(d);shot.action='release';shot.startup=.02+(d.hesitation or 0);shot.cost=d.stored.fireCost
  local full=d.tune.revision=='hydro' and 1.5 or 1
  shot.damage=d.damage*(.15+(full-.15)*d.stored.power)/full
  return {d,shot}
 end
 function A.speed(a,o,dx,dy)
  return M.passives.baseSpeed(a)*M.mobility.speed(a)*M.passives.walkScale(a,o,dx or 0,dy or 0)
 end
 -- The target is a position estimate, not a live actor. Choose a reachable
 -- emergence point with room for both bodies and a clear final damage lane.
 function A.phaseGoal(s,a,o,d,x,y,seconds)
  local phase=d.phase;if not phase then return end
  local tx,ty=o.x,o.y
  local lead=.15;local vx,vy=(o.vx or 0)*lead,(o.vy or 0)*lead
  local length=math.sqrt(vx*vx+vy*vy);if length>10 then vx,vy=vx*10/length,vy*10/length end
  tx,ty=tx+vx,ty+vy
  local distance=M.distance(x,y,tx,ty)
  local band=math.max(a.r+(o.r or 8)+2,math.min(d.reach*.65,d.reach-3))
  local travel=math.max(0,distance-band)
  local nx,ny=S.normalize(tx-x,ty-y);local gx,gy=x+nx*travel,y+ny*travel
  local duration=M.passives.travel(s,a,o,gx,gy,M.passives.baseSpeed(a)*phase.speed,true,x,y)
  local budget=math.max(0,seconds or phase.duration-2*phase.transition)
  if B.blocked(a,'move')then budget=0 end
  if duration>budget+.01 then return end
  if gx<a.r+1 or gy<a.r+1 or gx>s.world.w-a.r-1 or gy>s.world.h-a.r-1 then return end
  local body={x=x,y=y,r=a.r}
  if not M.clear(s.world,body,gx,gy) or not M.mobility.allowed(a,o,gx,gy) or not M.lane(s.world,a,o,gx,gy,d) then return end
  return {x=gx,y=gy,travel=duration,start=phase.transition,finish=phase.duration-phase.transition}
 end
 function A.phaseInput(s,a,b,o,input)
  local c=a.attack;local t=b.tactics
  if not c or not c.phaseKind then t.phaseMove=nil;return false end
  if not t.phaseMove or t.phaseMove.cast~=c then t.phaseMove={cast=c,nextThink=0}end
  local state=t.phaseMove
  local transition=math.min(.2,c.phaseDuration/3)
  local seconds=math.max(0,(c.phaseDuration-transition-c.age)/(c.startupRate or 1))
  if B.phaseAmount(a)<1 then
   b.reason=c.age<transition and 'Commit to entering the phase' or 'Commit to emergence';return true
  end
  if o and o.visible and s.world.time>=state.nextThink then
   state.nextThink=s.world.time+t.settings.think
   local desc=M.describe(s.world,a,c.key)
   local goal=A.phaseGoal(s,a,o,desc,a.x,a.y,seconds)
   -- If the foe has moved beyond this phase's reach, travel toward the last
   -- estimate only as far as the remaining protected interval permits.
   if not goal then
    local dx,dy=S.normalize(o.x-a.x,o.y-a.y)
    local step=math.min(24,seconds*A.speed(a,o,dx,dy)*(c.phaseSpeed or 1))
    local gx,gy=a.x+dx*step,a.y+dy*step
    if step>1 and M.clear(s.world,a,gx,gy) and M.mobility.allowed(a,o,gx,gy) and M.distance(gx,gy,o.x,o.y)>a.r+(o.r or 8)+1 then goal={x=gx,y=gy}end
   end
   state.goal=goal;state.observedAt=o.at
  end
  local goal=state.goal
  if goal and s.world.time-(state.observedAt or 0)<1.2 and M.distance(a.x,a.y,goal.x,goal.y)>3 and not B.blocked(a,'move') then
   local dx,dy=S.normalize(goal.x-a.x,goal.y-a.y)
   if M.clear(s.world,a,a.x+dx*5,a.y+dy*5)then input.mx,input.my=dx,dy end
  end
  b.phase='phase';b.reason=input.mx and 'Travel toward the observed emergence point' or 'Hold the emergence position'
  return true
 end
 function A.holdCharge(s,a,b,o)
  local c=a.chargingHydro;local plan=b.tactics.charge
  if not c then return end
  if plan and plan.desc.action=='release' then a.aiChargeHeld=false;return end
  local d=M.describe(s.world,a,c.key)
  local visible=o and o.visible and s.world.time-o.at<1.2
  local danger=visible and M.risk(s,a,o,a.x,a.y,0,.45) or 0
  local hold=visible and danger<1 and a.stamina>(b.reserve or 18)+d.stored.fireCost+d.stored.upkeep*.05
  -- An early button-up is a shot, not a bank. Finish the short tap window
  -- before banking on lost sight or danger; never accidentally fire at a foe
  -- whose current position is unknown.
  a.aiChargeHeld=hold or c.age<.18
  b.phase='charge';b.reason=hold and 'Build stored power' or 'Bank charge and reassess'
  if not hold then b.tactics.bankUntil=s.world.time+.65 end
 end
 return A
end
