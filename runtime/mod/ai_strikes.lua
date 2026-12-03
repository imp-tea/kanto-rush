-- Contact commitments and conditional damage, using own resources and public
-- observations. Native attacks still own charge clocks, movement and hit rolls.
return function(K,M)
 local H={};local S,B=K.sim,K.behaviors
 local policies={dragon_fixed=true,sonic_boom=true,heavy_cut=true,o_horn=true,false_swipe=true,facade=true,
  dynamic_punch=true,jump_crash=true,triple_kick=true,p_acid=true,p_voice=true,faint_attack=true,
  rage=true,spin=true,mega_punch=true,mega_kick=true}
 local function copy(t)local n={};for k,v in pairs(t)do n[k]=v end;return n end
 function H.describe(d,w,a)
  local t=d.tune;local rev=t.revision
  d.strikePolicy=policies[rev] or d.status=='sharpen'
  if rev=='dragon_fixed' or rev=='sonic_boom' or rev=='heavy_cut' then
   d.hpDamage='fixed';d.fixedPoints=rev=='dragon_fixed' and 40 or rev=='sonic_boom' and 20 or nil
   d.fixedFraction=rev=='heavy_cut' and .45 or .4
  end
  if rev=='heavy_cut' or rev=='o_horn' or rev=='dynamic_punch' or rev=='triple_kick' or rev=='jump_crash' then d.commitment=true end
  if rev=='o_horn' then d.startup=.6/d.startupRate;d.bypassPhysical=true end
  if rev=='p_voice' then d.ranged=true end
  if rev=='dynamic_punch' then d.startup=.4/d.startupRate;d.missRecovery=.45 end
  if rev=='jump_crash' then d.crash=d.key:match('HI_JUMP_KICK$') and 12 or 6 end
  if rev=='triple_kick' then d.damage=d.damage*(1+2*.7+3*.45)/3;d.recovery=math.max(d.recovery,.36+.3)end
  if rev=='facade' then d.afflictedPower=true end
  if rev=='rage' then d.strikeSetup='rage' elseif d.status=='sharpen' then d.strikeSetup='sharpen' end
  if rev=='mega_punch' or rev=='mega_kick' then
   d.contactCharge=true;d.chargeGoal=1;d.baseDamage=d.damage;d.startup=1.25+.01
   d.damage=d.baseDamage*1.25;d.commitment=true
   if rev=='mega_kick' then d.reach=t.range*2 end
  end
  -- Authored lunges share this geometry even when their payload was supported
  -- by an earlier adapter (for example Skull Bash, Pursuit and Mach Punch).
  if t.lunge_distance or rev=='mega_kick' then
   d.motion={distance=rev=='mega_kick' and d.reach-t.range*.5 or t.lunge_distance,
    seconds=t.lunge_seconds or .14,returnSeconds=t.lunge_return_seconds}
   d.recovery=math.max(d.recovery,d.motion.seconds+(d.motion.returnSeconds or 0)+(t.recovery or .25))
  elseif rev=='faint_attack' then d.motion={distance=12,seconds=0,side=true}end
 end
 function H.variants(d)
  local out={}
  for _,goal in ipairs({.25,.6,1})do
   local v=copy(d);v.chargeGoal=goal;v.startup=1.25*goal+.01+(d.hesitation or 0);v.damage=d.baseDamage*(.25+goal)
   if d.tune.revision=='mega_kick' then
    v.reach=d.tune.range*(.75+1.25*goal);v.motion=copy(d.motion);v.motion.distance=v.reach-d.tune.range*.5
   end
   out[#out+1]=v
  end
  return out
 end
 function H.hold(s,a,b,o)
  local c=a.attack
  if not c or c.megaCharge==nil or c.released then a.aiContactHeld=nil;a.aiContactGoal=nil;return end
  local t=b.tactics
  if s.world.time<(t.contactThink or 0)then return end
  t.contactThink=s.world.time+t.settings.think
  local visible=o and o.visible and s.world.time-o.at<1.2
  local danger=visible and M.risk(s,a,o,a.x,a.y,0,.4) or 0
  a.aiContactHeld=visible and c.megaCharge<(a.aiContactGoal or 1)-1e-8 and danger<1.3
  b.reason=a.aiContactHeld and 'Hold the planned contact charge' or 'Release the committed contact charge'
 end
 function H.motion(s,a,o,d,x,y,travel)
  local motion=d.motion;if not motion then return end
  local dx,dy=S.normalize(o.x+(o.hurtX or 0)-x-(a.emitterX or 0),o.y+(o.hurtY or 0)-y-(a.emitterY or 0))
  if motion.side then dx,dy=-dy,dx end
  local distance=motion.distance
  if not motion.side then distance=math.min(distance,math.max(0,M.distance(x,y,o.x,o.y)-a.r-(o.r or 8)-1))end
  local hit=S.wallTime(s.world,x,y,dx*distance,dy*distance,a.r)
  if hit then distance=math.max(0,distance*hit-.1)end
  for _,body in ipairs(s.world.solidBodies or {})do
   local at=S.circleSweep(x,y,dx*distance,dy*distance,body.x,body.y,a.r+body.r)
   if at and not body.trainerCrossing then distance=math.max(0,distance*at-.1)end
  end
  local active=K.combat_shapes.contactTiming(s.world,{release=d.startup},d.tune)
  -- Native return speed uses the authored distance, even when the outward leg
  -- was clipped. A short blocked lunge therefore gets home sooner.
  local returning=motion.returnSeconds and motion.returnSeconds*distance/math.max(.001,motion.distance)
  return {x=x+dx*distance,y=y+dy*distance,start=travel+d.startup,seconds=motion.seconds*distance/math.max(.001,motion.distance),returnSeconds=returning,turnAt=math.max(motion.seconds,active)}
 end
 function H.utility(w,a,o,d,descs,travel,reserve,settings,distance)
  local future=travel+d.startup
  if M.remaining(a,d.strikeSetup,future)>1 then return nil,'Contact setup already active' end
  if d.strikeSetup=='rage' and (a.hp/a.maxHP<.45 or not o.attackCategory or o.attackDamaging==false or o.attackCategory=='status')then
   return nil,'Rage needs survivable observed pressure'
  end
  local best,key=0,nil
  for _,f in ipairs(descs)do
   if f.damage>0 and f.category=='physical' and not f.hpDamage and M.available(w,a,f) and a.stamina>=d.cost+f.cost+reserve then
    local gap=math.max(0,(distance or M.distance(a.x,a.y,o.x,o.y))-f.reach)/math.max(1,a.speed)
    local wait=math.max(gap,(a.cooldowns[f.key] or 0)-future-d.recovery)
    if wait+f.startup+d.recovery<d.duration-.3 then
     local value=f.damage/10*math.min(2,M.matchup(f,o,a,future+d.recovery+wait+f.startup,w.time))
     if value>best then best,key=value,f.key end
    end
   end
  end
  if best==0 then return nil,'No affordable physical follow-up for contact setup' end
  return .55+math.min(1.5,best*(d.strikeSetup=='rage' and .45 or .4))*settings.follow,nil,key
 end
 function H.bonus(w,a,o,d,descs,travel,reserve,settings,distance,hit)
  local elapsed=w.time-o.at+travel+d.startup;local rev=d.tune.revision;local bonus=0
  if rev=='false_swipe' then
   if o.hp and o.hp<=1 then return nil,'Observed target cannot lose HP to a nonlethal hit' end
   bonus=bonus-.5*(1-(o.hp or o.maxHP)/o.maxHP)
  elseif rev=='spin' then
   for _,key in ipairs({'seed','root','bound','binding'})do if M.remaining(a,key,travel+d.startup)>0 then bonus=bonus+.8 end end
  elseif rev=='p_acid' and M.effects.statusUseful(o,{status='p_acid',status_duration=6},elapsed+(distance or 0)/125)then
   local best=0
   for _,f in ipairs(descs)do if f.damage>0 and f.category=='physical' and M.available(w,a,f) and a.stamina>=d.cost+f.cost+reserve then
    local wait=math.max(0,(a.cooldowns[f.key] or 0)-travel-d.startup-d.recovery)
    local gap=math.max(0,(distance or 0)-f.reach)/math.max(1,a.speed)
    if math.max(wait,gap)+f.startup+d.recovery<5.7 then best=math.max(best,f.damage/10*.2*math.min(2,M.matchup(f,o,a,travel+d.startup+math.max(wait,gap)+f.startup,w.time)))end
   end end
   bonus=bonus+math.min(.8,best)*settings.follow*hit
  end
  if d.bypassPhysical then
   bonus=bonus+math.min(.6,math.max(0,(o.mistyStages or {}).defense or 0)*.15)
   if M.remaining(o,'defense_up',elapsed)>0 or M.remaining(o,'acid_armor',elapsed)>0 then bonus=bonus+.3 end
  end
  return bonus
 end
 function H.attackScale(w,a,o,d,elapsed,distance)
  if d.category~='physical' then return 1 end
  local scale=M.remaining(o,'p_acid',w.time-o.at+elapsed)>0 and 1.2 or 1
  if d.afflictedPower then
   local afflicted=false
   for _,key in ipairs({'burn','toxic','poison','numb','paralyze'})do if M.remaining(a,key,elapsed)>0 then afflicted=true end end
   local status=a.battler and a.battler.mon.status
   if afflicted or status=='BRN' or status=='PSN' or status=='TOX' or status=='PAR' then scale=scale*2 end
  end
  if d.motion and not d.motion.side and distance then distance=math.max(a.r+(o.r or 8)+1,distance-d.motion.distance)end
  if M.remaining(a,'sharpen',elapsed)>0 and (distance or M.distance(a.x,a.y,o.x,o.y))>=(d.tune.range or d.reach)*.5 then scale=scale*1.4 end
  if not d.hpDamage and M.remaining(a,'rage',elapsed)>0 then scale=scale*(1+.5*math.min(2,a.statuses.rage.stacks or 0))end
  return scale
 end
 function H.points(s,a,o,add,descs)
  descs=descs or {}
  local sharpen=M.remaining(a,'sharpen')>0
  for _,d in ipairs(descs)do if d.strikeSetup=='sharpen' then sharpen=true end end
  if not sharpen then return end
  local count=0;local nx,ny=S.normalize(a.x-o.x,a.y-o.y)
  for _,d in ipairs(descs)do if d.damage>0 and d.category=='physical' and d.reach>0 then
   local radius=math.max(a.r+(o.r or 8)+3,d.reach*.65)
   add(o.x+nx*radius,o.y+ny*radius);count=count+1;if count==3 then break end
  end end
 end
 function H.observe(s,a,target,o)
  if not o.visible or not target.attack then return end
  local c=target.attack;local r=s.world.library.moves[c.key];local t=S.config(r)
  if t.revision=='p_voice' then
   o.strike=not c.released and {threat=c,contact=math.max(0,c.release-c.age)/(c.startupRate or 1),range=80,radius=0,
    halfAngle=math.rad(35),x=target.x+target.emitterX,y=target.y+target.emitterY,groundOffset=-target.emitterY,
    dx=c.dx,dy=c.dy,category=r.category,damaging=true,delivery='area',sourceX=target.x,sourceY=target.y} or nil
  elseif c.megaCharge and not c.released and o.strike then
   o.strike.contact=math.max(.05,(1-c.megaCharge)*1.25)
   o.strike.range=t.revision=='mega_kick' and t.range*2 or t.range
  end
 end
 return H
end
