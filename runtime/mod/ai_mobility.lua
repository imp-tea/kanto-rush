-- Spatial control and deliberate movement actions. Opposing locations and
-- commitments are copied observations; native controls own every displacement.
return function(K,M)
 local P={};local S,B=K.sim,K.behaviors;local Types=require('src.core.game3.battle.types')
 local function copy(t)local n={};for k,v in pairs(t)do n[k]=v end;return n end
 function P.describe(d,w,a)
  local rev=d.tune.revision
  if rev=='bind' or rev=='wrap' or rev=='toss' or rev=='uproar' then d.spatial=rev
  elseif d.status=='camouflage' then d.spatial='camouflage'
  elseif d.key:match(':MOVE_ROAR$') or d.key:match(':MOVE_WHIRLWIND$') then d.spatial='push'
  elseif rev=='teleport' or rev=='splash' then
   d.spatial=rev;d.mobility={distance=rev=='teleport' and 45 or 14,seconds=rev=='teleport' and 0 or .18}
   if rev=='teleport' then d.startup=.08/d.startupRate;d.mobility.invulnerable=.1 end
  end
  if rev=='toss' then
   d.hpDamage='fixed';d.fixedPoints=a.battler.mon.level;d.fixedFraction=math.huge
   d.recovery=math.max(d.recovery,.22)
  end
 end
 local function link(a)
  local l=a.bindLink
  return l and l.remaining>0 and (a.statuses.bound or a.statuses.binding) and l
 end
 function P.speed(a)return link(a) and B.effectiveSlow(a,.5) or 1 end
 function P.routeTime(a,t)
  local moving=M.conditions.motion(a,t);local l=link(a)
  return l and moving-(1-P.speed(a))*M.conditions.motion(a,math.min(t,l.remaining)) or moving
 end
 function P.travel(a,t)
  local l=link(a);if not l then return M.conditions.travel(a,t)end
  local moving=M.conditions.motion(a,l.remaining);local covered=moving*P.speed(a)
  return M.conditions.travel(a,t<=covered and t/P.speed(a) or moving+t-covered)
 end
 function P.allowed(a,o,x,y)
  local l=link(a);if not l then return true end
  local other=l.owner==a and l.target or l.owner
  if (other.battler or other)~=o.targetToken then return M.distance(x,y,a.x,a.y)<1 end
  return M.distance(x,y,o.x,o.y)<=math.max(l.length,M.distance(a.x,a.y,o.x,o.y))+.1
 end
 function P.position(a,o,x,y,future)
  local root=o.wrap
  if not root or not root.ours or root.remaining<=future then return 0 end
  return M.distance(x+(a.emitterX or 0),y+(a.emitterY or 0),o.x+(o.hurtX or 0),o.y+(o.hurtY or 0))<=root.leash and .2 or -.35
 end
 -- One read-only swept endpoint for hops, blinks and estimated forced travel.
 function P.clip(w,a,o,x,y,dx,dy,distance,opponent)
  local r=opponent and (o.r or 8) or a.r
  local at=S.wallTime(w,x,y,dx*distance,dy*distance,r)
  if at then distance=math.max(0,distance*at-.05)end
  local bodies={}
  for _,body in ipairs(w.solidBodies or {})do if not body.trainerCrossing then bodies[#bodies+1]=body end end
  if opponent then bodies[#bodies+1]={x=a.x,y=a.y,r=a.r}
  else bodies[#bodies+1]={x=o.x,y=o.y,r=o.r or 8}end
  for _,body in ipairs(o.allies or {})do bodies[#bodies+1]=body end
  for _,body in ipairs(bodies)do
   local hit=S.circleSweep(x,y,dx*distance,dy*distance,body.x,body.y,r+(body.r or 8))
   if hit and (hit>0 or (x-body.x)*dx+(y-body.y)*dy<0)then distance=math.max(0,distance*hit-.05)end
  end
  return x+dx*distance,y+dy*distance,distance
 end
 local function armor(o,elapsed,guard)
  return (o.spatialArmor or 0)>elapsed or guard and M.remaining(o,'withdraw',elapsed)>0
 end
 function P.displace(w,a,o,d,x,y)
  local dx,dy=S.normalize(o.x+(o.hurtX or 0)-x-(a.emitterX or 0),o.y+(o.hurtY or 0)-y-(a.emitterY or 0))
  return P.clip(w,{x=x,y=y,r=a.r},o,o.x,o.y,dx,dy,B.pushDistance(d.spatial=='toss' and 45 or d.tune.knockback or 0,d.tune.fixed_knockback),true)
 end
 function P.value(w,a,o,d,descs,travel,reserve,settings,distance,site)
  local elapsed=w.time-o.at+travel+d.startup;local kind=d.spatial
  if d.mobility then return nil,'Movement action needs a deliberate destination' end
  if kind=='camouflage' then
   if M.remaining(a,'camouflage',travel+d.startup)>1 then return nil,'Camouflage already active' end
   if M.remaining(a,'scented',travel+d.startup)>.5 then return nil,'Scent still reveals the user' end
   if not o.attackCategory or o.attackDamaging==false then return nil,'No observed pressure to conceal from' end
   return .55+((o.attackDelivery=='projectile' or o.attackDelivery=='strike' or o.attackDelivery=='electric') and .65 or .2)
    +(1-a.hp/a.maxHP)*.5+(1-a.stamina/a.maxStamina)*.3
  end
  if kind=='push' then
   if M.remaining(o,'protect',elapsed)>0 or armor(o,elapsed) then return nil,'Observed protection against displacement' end
   if d.tune.no_damage and M.matchup(d,o,a,travel+d.startup,w.time)==0 then return nil,'Observed immunity to this push' end
   local x,y=site and site.x or a.x,site and site.y or a.y
   local px,py,shift=P.displace(w,a,o,d,x,y)
   local current=distance or M.distance(x,y,o.x,o.y);local after=M.distance(x,y,px,py)
   local best,follow=0,nil
   for _,f in ipairs(descs)do if f.damage>0 and M.available(w,a,f) and a.stamina>=d.cost+f.cost+reserve then
    local gap=math.max(0,after-f.reach-(o.hurtRadius or 8))/math.max(1,M.actions.speed(a))
    local wait=math.max(gap,(a.cooldowns[f.key] or 0)-travel-d.startup-d.recovery)
    if wait+f.startup<(d.tune.end_stun or 0)+(d.tune.knockback_seconds or 0)+1 then
     local score=f.damage/10*math.min(2,M.matchup(f,o,a,travel+d.startup+d.recovery+wait+f.startup,w.time))/(1+gap*.5)
     if score>best then best,follow=score,f.key end
    end
   end end
   local threat=o.attackDamaging~=false and (o.attackDelivery=='melee' or o.attackDelivery=='vines' or o.attackDelivery=='area')
   local safety=threat and math.min(1,(after-current)/40)*(.6+(1-a.hp/a.maxHP)) or 0
   local stun=M.remaining(o,'stun',elapsed)<.3 and M.remaining(o,'safeguard',elapsed)==0 and (d.tune.end_stun or 0) or 0
   if safety<=0 and best<=0 and not (o.action and not o.action.released and d.tune.spin_target) then return nil,'No useful separation or follow-up' end
   return (.3+math.min(1.4,best*.45)*settings.follow+safety+stun*.5)*M.control.accuracy(w,a,o,d,travel+d.startup),nil,follow
  end
  local ordinary=copy(d);ordinary.spatial=nil
  local base,why=M.effects.value(w,a,o,ordinary,descs,travel,reserve,settings,distance,site)
  if kind=='uproar' then
   local awake=M.remaining(a,'sleepless',travel+d.startup)>1
   local benefit=not awake and (M.remaining(a,'yawn',travel+d.startup)>0 and 1.3 or o.attackStatus=='sleep' and .5 or 0) or 0
   if not base and benefit==0 then return nil,why end
   return (base or 0)+benefit
  end
  if not base then return nil,why end
  if kind=='toss' then
   if not armor(o,elapsed,true) then
    local px,py=P.displace(w,a,o,d,site and site.x or a.x,site and site.y or a.y)
    local gap=M.distance(site and site.x or a.x,site and site.y or a.y,px,py)
    base=base+.25-math.min(.35,math.max(0,gap-d.reach)/120)
   end
   return base
  end
  if not M.effects.statusUseful(o,d.tune,elapsed) then return base end
  local best,follow=0,nil
  for _,f in ipairs(descs)do if f.key~=d.key and f.damage>0 and M.available(w,a,f) and a.stamina>=d.cost+f.cost+reserve then
   local wait=math.max(0,(a.cooldowns[f.key] or 0)-travel-d.startup-d.recovery)
   local gap=math.max(0,(distance or M.distance(a.x,a.y,o.x,o.y))-f.reach)/math.max(1,a.speed)
   if math.max(wait,gap*(kind=='bind' and 2 or 1))+f.startup+d.recovery<d.duration-.2 then
    local score=f.damage/10*math.min(2,M.matchup(f,o,a,travel+d.startup+d.recovery+wait+f.startup,w.time))
    if score>best then best,follow=score,f.key end
   end
  end end
  local gain=math.min(1.3,best*.4)*settings.follow
  if kind=='bind' then
   gain=gain+.25-.35-(1-a.hp/a.maxHP)*.8
   if site then gain=gain-M.risk(site.s,a,o,site.x,site.y,travel,math.min(1.4,d.duration))*.12 end
  end
  return base+gain,nil,follow
 end
 function P.plan(s,a,b,o,d,dx,dy,band,reserve)
  if not d.mobility or B.blocked(a,'move') or not M.legal(s.world,a,d,reserve) or not M.conditions.fits(a,d,0) then return end
  local x,y,length=P.clip(s.world,a,o,a.x,a.y,dx,dy,d.mobility.distance)
  if length<4 then return end
  local motion={x=x,y=y,start=d.startup,seconds=d.mobility.seconds*length/d.mobility.distance,
   instant=d.spatial=='teleport',invulnerable=d.mobility.invulnerable}
  local horizon=math.max(b.tactics.settings.horizon,d.startup+motion.seconds+d.recovery)
  local danger=M.risk(s,a,o,a.x,a.y,0,horizon)
  local risk=M.risk(s,a,o,a.x,a.y,0,horizon,nil,nil,nil,nil,motion)
  local from,to=M.distance(a.x,a.y,o.x,o.y),M.distance(x,y,o.x,o.y)
  local progress=(math.abs(from-band)-math.abs(to-band))/70
  local gain,hazard=M.position(s,a,o,x,y,d.startup+motion.seconds)
  local old=M.position(s,a,o,a.x,a.y,0)
  if danger-risk<.25 and progress<.08 and gain-old<.25 then return end
  local score=gain-math.min(2,math.abs(to-band)/70)*.45+progress*.7-risk*b.tactics.profile.risk-d.cost/60-d.startup*.18
  return {kind='mobility',key=d.key,desc=d,x=a.x,y=a.y,moveX=x,moveY=y,dx=dx,dy=dy,score=score,
   reason=d.spatial=='teleport' and 'Blink toward a reachable opening' or 'Hop toward a useful opening',travel=0,risk=risk}
 end
 function P.candidates(s,a,b,o,descs,band,reserve,add)
  for _,d in ipairs(descs)do if d.mobility then
   for i=0,7 do local angle=i*math.pi/4
    local plan=P.plan(s,a,b,o,d,math.cos(angle),math.sin(angle),band,reserve)
    if plan then add(plan)end
   end
  end end
 end
 function P.observe(s,a,target,o)
  if not o.visible then return end
  local l=target.bindLink
  if l then for _,key in ipairs({'bound','binding'})do if o.statuses[key] then o.statuses[key].remaining=l.remaining end end end
  local root=target.statuses.root
  if root and root.wrapSource then o.wrap={ours=root.wrapSource==a,remaining=root.remaining,leash=root.leash}end
  local c=target.attack
  if c then
   local t=S.config(s.world.library.moves[c.key])
   if t.startup_armor and not c.startupArmorEnded and not c.channelStopped then o.spatialArmor=math.max(0,c.release+(t.vine_extend or 0)-c.age)/(c.startupRate or 1)end
   if o.strike and (c.key:match(':MOVE_ROAR$') or c.key:match(':MOVE_WHIRLWIND$')) then
    o.strike.push=true;o.strike.typed=t.no_damage;o.strike.type=s.world.library.moves[c.key].move_type
    local mark=a.statuses.identified;local source=target.battler and target.battler.mon or target
    o.strike.bypassRemaining=math.max(M.remaining(o,'odor_sleuth'),mark and mark.sources and mark.sources[source] or 0)
   end
  end
 end
 function P.strikeUseful(w,a,o,strike,future)
  if not strike.push then return true end
  if strike.typed and (strike.bypassRemaining or 0)<=w.time-o.at+future
   and Types.effectiveness(Types.ID[strike.type],a.battler.type1,a.battler.type2)==0 then return false end
  local c=a.attack
  if c and S.startupArmored(w,a) and M.conditions.commitTime(a,future,0)==future
   and (c.release-c.age)/(c.startupRate or 1)>future then return false end
  return true
 end
 return P
end
