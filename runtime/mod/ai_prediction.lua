-- Fallible commitments from delayed, public observations. This module never
-- reads the opposing actor, its input, cooldowns or unrevealed move slots.
return function(K,M,dodgeCost)
 local P={};local S,B=K.sim,K.behaviors
 local function random(p)
  p.seed=p.seed*16807%2147483647;return p.seed/2147483647
 end
 local function copy(o)local out={};for k,v in pairs(o)do out[k]=v end;return out end
 function P.observe(w,a,b,o)
  local t=b.tactics;local p=t.prediction
  if not p or o and p.target~=o.targetToken then
   p={target=o and o.targetToken,seed=(b.seed*48271)%2147483646+1,stable=0};t.prediction=p
  end
  if not o or not o.visible or w.time-o.at>.6 then
   p.at=nil;p.stable=0;p.vx,p.vy=0,0;p.guess=nil;p.ticket=nil;return p
  end
  if p.meleeAt and w.time-p.meleeAt>t.settings.memory then p.meleeAt=nil;p.meleeCount=0;p.cadence=nil end
  if p.at and o.at<=p.at then return p end
  local vx,vy=o.vx or 0,o.vy or 0;local speed=math.sqrt(vx*vx+vy*vy)
  if speed>140 then vx,vy=vx*140/speed,vy*140/speed end
  local previous=math.sqrt((p.vx or 0)^2+(p.vy or 0)^2)
  local consistent=previous>5 and speed>5 and (vx*p.vx+vy*p.vy)/math.max(1,previous*math.min(speed,140))>.7
  p.stable=consistent and math.min(.5,p.stable+math.min(.1,o.at-p.at)) or 0
  p.vx,p.vy=vx,vy;p.at=o.at
  if not p.nextLead or w.time>=p.nextLead then
   p.leadScale=.8+random(p)*.4;p.nextLead=w.time+.65
  end
  local action=o.action
  if action and action.released and action.id~=p.serial then
   p.serial=action.id
   if action.damaging and (action.kind=='melee' or action.kind=='vines')then
    local interval=p.meleeStarted and action.started-p.meleeStarted
    if interval and interval>.3 and interval<4 then p.cadence=p.cadence and p.cadence*.6+interval*.4 or interval end
    p.meleeStarted=action.started;p.meleeAt=o.at;p.meleeRange=math.min(70,action.range or 24)
    p.meleeCount=math.min(6,(p.meleeCount or 0)+1)
   end
  end
  return p
 end
 function P.project(w,a,b,o,future)
  local p=b.tactics.prediction;local horizon=b.tactics.settings.prediction
  if not p or not o.visible or horizon<=0 or p.stable<.1 or w.time-o.at>.4 then return end
  local age=math.max(0,w.time-o.at);local time=math.min(horizon,age+future)*(p.leadScale or 1)
  local dx,dy=p.vx*time,p.vy*time;local length=math.sqrt(dx*dx+dy*dy)
  if length<3 then return end
  if length>60 then dx,dy=dx*60/length,dy*60/length end
  local x,y=o.x+dx,o.y+dy
  if x<(o.r or 8) or y<(o.r or 8) or x>w.w-(o.r or 8) or y>w.h-(o.r or 8)then return end
  if not M.clear(w,{x=o.x,y=o.y,r=o.r or 8},x,y)then return end
  local out=copy(o);out.x,out.y=x,y
  return out,.5+math.min(.3,p.stable*.6)
 end
 function P.attack(w,a,b,o,d,x,y,travel)
  if d.damage<=0 or d.self or d.channel or d.stored or d.contactCharge or d.phase or d.mobility or d.spatial or d.field or d.zone or d.areaPolicy
   or d.control or d.counter or d.targeting or d.condition or d.reactive or d.dynamic or d.strikePolicy then return end
  if d.kind~='melee' and d.kind~='vines' and d.kind~='projectile' and d.kind~='beam' then return end
  local flight=d.kind=='projectile' and M.distance(x,y,o.x,o.y)/math.max(1,d.tune.speed or 120) or 0
  return P.project(w,a,b,o,(travel or 0)+d.startup+flight)
 end
 function P.points(s,a,b,o,band,points)
  local future=P.project(s.world,a,b,o,.45);if not future then return end
  local nx,ny=S.normalize(a.x-future.x,a.y-future.y)
  local x,y=future.x+nx*band,future.y+ny*band
  if x>a.r and y>a.r and x<s.world.w-a.r and y<s.world.h-a.r
   and M.distance(x,y,o.x,o.y)>a.r+(o.r or 8)+2 and M.clear(s.world,a,x,y) and M.mobility.allowed(a,o,x,y)then
   points[#points+1]={x=x,y=y}
  end
 end
 function P.canDodge(w,a)
  return not w.winner and not a.attack and not a.dodge and a.hp>0 and a.hurt<=0 and not B.blocked(a,'dodge')
   and a.stamina>=dodgeCost and a.dodgeCooldown<=0 and a.dodgeRecovery<=0 and (not w.canDodge or w.canDodge(a))
 end
 local function landing(s,a,o,x,y)
  local w=s.world
  if x<a.r or y<a.r or x>w.w-a.r or y>w.h-a.r or not M.clear(w,a,x,y) or not M.mobility.allowed(a,o,x,y)then return false end
  if M.distance(x,y,o.x,o.y)<a.r+(o.r or 8)+3 then return false end
  for _,ally in ipairs(o.allies or {})do
   if M.distance(x,y,ally.footX or ally.x,ally.footY or ally.y)<a.r+(ally.bodyRadius or 8)+2 then return false end
  end
  return true
 end
 function P.dodges(s,a,b,o,descs,band,add)
  local w,t=s.world,b.tactics;local p=t.prediction;local skill=t.settings
  if not p or not o.visible or w.time-o.at>.4 or not P.canDodge(w,a)then return end
  local distance=M.distance(a.x,a.y,o.x,o.y);local nx,ny=S.normalize(o.x-a.x,o.y-a.y)
  local closing=-((o.vx or 0)*nx+(o.vy or 0)*ny)
  local learned=(p.meleeCount or 0)>0
  local close=distance<=(learned and p.meleeRange or 24)+a.r+(o.r or 8)+12
  local rhythm=p.cadence and p.meleeStarted and w.time-p.meleeStarted>=p.cadence-.25
   and w.time-p.meleeStarted<=p.cadence+.35
  -- An approach can be a feint. One belief per opportunity, not a fresh roll
  -- on every snapshot until an inevitable preemptive dodge occurs.
  if skill.anticipation>0 and close and not o.action and (closing>8 or learned and rhythm)
   and w.time>=(p.nextGuess or 0)then
   p.nextGuess=w.time+1.0+random(p)*.6
   p.guess=random(p)<skill.anticipation*(learned and .95 or .55) and w.time+.22 or nil
  end
  if skill.mobility>0 and w.time>=(p.nextTicket or 0)then
   p.nextTicket=w.time+.65+(1-skill.mobility)*1.6
   p.ticket=random(p)<.25+skill.mobility*.65 and w.time+.24 or nil
  end
  local anticipate=p.guess and p.guess>w.time and close and not o.action
  local mobile=p.ticket and p.ticket>w.time
  local cheapest,ready,follow=math.huge,false,nil
  local duration=w.rules.dodge.duration;local recovery=w.rules.dodge.recovery or 0
  for _,d in ipairs(descs)do
   if d.damage>0 and M.available(w,a,d) and M.matchup(d,o,a,duration+recovery,w.time)>0 then
    cheapest=math.min(cheapest,d.cost)
    if M.legal(w,a,d,0)then ready=true end
    if not d.self and not d.phase and not d.mobility and a.stamina>=dodgeCost+d.cost+(d.crash or 0)+(d.extraReserve or 0)
     and (a.cooldowns[d.key] or 0)<=duration+recovery then
     if not follow or d.damage>follow.damage then follow=d end
    end
   end
  end
  local approach=mobile and follow and distance>band+16
  local exit=mobile and distance<math.max(70,band) and (cheapest<math.huge and (a.stamina<cheapest+2 or not ready)
   or p.exchangeUntil and p.exchangeUntil>w.time or t.style=='skirmisher' and distance<band-16)
  local purpose=anticipate and 'anticipate' or exit and 'disengage' or approach and 'approach'
  if not purpose then return end
  local length=w.rules.dodge.distance+(w.dodgeBonus and w.dodgeBonus(a) or 0)
  local candidates={}
  local angles=purpose=='anticipate' and {math.pi/2,-math.pi/2,math.pi} or {0,.6,-.6}
  for _,angle in ipairs(angles)do
   local dx,dy=K.combat_shapes.rotate(nx,ny,angle)
   if purpose=='disengage' then dx,dy=-dx,-dy end
   local x,y=a.x+dx*length,a.y+dy*length
   if landing(s,a,o,x,y)then
    local after=M.distance(x,y,o.x,o.y);local improvement=purpose=='approach' and distance-after or after-distance
    local useful=purpose=='anticipate' or improvement>12
    local canFollow=follow and M.inRange(a,o,follow,x,y) and M.lane(w,a,o,x,y,follow)
    if purpose=='approach' and after<band-15 and not canFollow then useful=false end
    if useful then
     local score=purpose=='anticipate' and 1.4+skill.anticipation
      or purpose=='disengage' and 1.1+math.min(1,improvement/50)+(p.exchangeUntil and p.exchangeUntil>w.time and .6 or 0)
      or .5+math.min(1.5,improvement/45)+skill.mobility*.7+(canFollow and math.min(1,follow.damage/30) or 0)
     candidates[#candidates+1]={kind='dodge',dodgePurpose=purpose,x=x,y=y,travel=duration,score=score,
      reason=purpose=='anticipate' and 'Predict a close attack; risk a feint' or purpose=='disengage' and 'Dodge out to reset the exchange' or 'Dodge in for a follow-up'}
    end
   end
  end
  table.sort(candidates,function(x,y)if x.score==y.score then return x.x<y.x end;return x.score>y.score end)
  -- Only two extra full forecasts per decision, even with long boss loadouts.
  for i=1,math.min(2,#candidates)do
   local c=candidates[i];local gain,hazard=M.position(s,a,o,c.x,c.y,duration)
   c.risk=M.risk(s,a,o,c.x,c.y,duration,math.max(.35,recovery),true)
   c.score=c.score+gain-hazard*.3-c.risk*t.profile.risk-dodgeCost/60
   add(c)
  end
 end
 function P.dodged(w,b,purpose)
  local p=b.tactics.prediction;if not p then return end
  p.ticket=nil;p.guess=nil
  if purpose=='approach' then p.burstUntil=w.time+2.5 end
  if purpose=='disengage' then p.exchangeUntil=nil;p.burstUntil=nil end
 end
 function P.finished(w,b)
  local p=b.tactics.prediction
  if p and p.burstUntil and p.burstUntil>w.time then p.exchangeUntil=w.time+1.2;p.burstUntil=nil end
 end
 return P
end
