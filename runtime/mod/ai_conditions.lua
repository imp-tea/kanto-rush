-- Conditional control uses public status timers and witnessed capabilities.
-- Native hit/status admission, random outcomes and resource changes stay native.
return function(K,M)
 local H={};local S,B=K.sim,K.behaviors
 local policies={q_attract='hesitate',q_flatter='flatter',q_glare='numb',q_hypnosis='sleep',q_kinesis='bend',
  q_yawn='yawn',swagger='swagger',spite='spite',nightmare='nightmare',flash='flash',scary='gaze'}
 function H.describe(d)
  local t=d.tune;d.condition=policies[t.revision]
  if t.revision=='q_glare' or t.revision=='q_kinesis' then d.kind='beam';d.ranged=true end
  if t.revision=='q_glare' then d.startup=.35/d.startupRate end
  if t.revision=='flash' then d.startup=.1/d.startupRate;d.status='stun';d.reaction=true end
  if t.revision=='scary' then d.exposure=.3;d.recovery=.5+(t.recovery or .25)end
 end
 function H.timing(a,d)
  -- Placement policies can mark an offensive area as self-centered. Native
  -- hesitation is determined by the damaging payload, not candidate geometry.
  if not d.hesitation and M.remaining(a,'q_attract')>0 and (d.damage>0 and d.tune.kind~='self' or d.stored)then
   d.hesitation=.4/(d.stored and 1 or d.startupRate or 1);d.startup=d.startup+d.hesitation
  end
 end
 function H.observe(s,a,target,o)
  if not o.visible then return end
  local cam=s.lastCamera
  local x,y=s.ground.ox+o.x+(o.hurtX or 0),s.ground.oy+o.y+(o.hurtY or 0)
  local radius=o.hurtRadius or 8
  o.onScreen=not not(cam and x+radius>=cam.x and x-radius<cam.x+cam.width and y+radius>=cam.y and y-radius<cam.y+cam.height)
  local c=target.attack
  if c then
   local r=s.world.library.moves[c.key];local t=S.config(r)
   if t.revision=='q_glare' or t.revision=='q_kinesis' then
    o.strike=nil
    if not c.released then o.lines[#o.lines+1]={x=target.x+target.emitterX,y=target.y+target.emitterY,
     dx=c.dx,dy=c.dy,range=t.range,radius=t.radius,at=math.max(0,c.release-c.age)/(c.startupRate or 1),
     category=r.category,damaging=false,status=t.status,statusDuration=t.status_duration,utilityDecoy=true,delivery='beam',groundOffset=-target.emitterY,sourceX=target.x,sourceY=target.y}end
   elseif t.revision=='flash' then
    o.strike=nil
    if not c.released and cam then
     o.flash={at=math.max(0,c.release-c.age)/(c.startupRate or 1),x=cam.x-s.ground.ox,y=cam.y-s.ground.oy,width=cam.width,height=cam.height}
    end
   elseif t.revision=='scary' then
    o.strike=nil
    o.gaze={x=target.x+target.emitterX,y=target.y+target.emitterY,dx=c.dx,dy=c.dy,range=t.range,radius=t.radius,
     angle=math.rad(t.contact_half_angle),start=math.max(0,c.release-c.age)/(c.startupRate or 1),finish=(c.released and c.release-c.age or math.max(0,c.release-c.age)/(c.startupRate or 1))+.5,
     -- Estimate prior exposure from the visible hold; do not inspect native
     -- target/admission bookkeeping. Leaving the copied cone resets it.
     exposure=math.max(0,math.min(.3,c.age-c.release)),groundOffset=-target.emitterY}
   end
  end
 end
 function H.flashRisk(s,a,o,pos,horizon,contact)
  local f=o.flash;if not f then return 0 end
  local at=f.at-(s.world.time-o.at)
  if at<0 or at>horizon or not M.effects.statusUseful(a,{status='stun',status_duration=1,unblockable_status=true},at)then return 0 end
  local x,y=pos(at);local body=M.survival.body(a,at);x=x+(body.hurtX or 0);y=y+(body.hurtY or 0)
  local r=body.hurtRadius
  if x+r<f.x or x-r>=f.x+f.width or y+r<f.y or y-r>=f.y+f.height then return 0 end
  contact(at,2.4,{category='status',damaging=false,unblockable=true,delivery='flash'})
  return 2.4
 end
 function H.gazeRisk(s,a,o,state,x,y,ex,ey,t0,t1,evading,guarding,contact)
  local g=o.gaze;if not g or state.attempted then return 0 end
  local elapsed=s.world.time-o.at;local start=math.max(t0,g.start-elapsed);local finish=math.min(t1,g.finish-elapsed)
  if finish<=start then return 0 end
  local function inside(x,y)
   local dx,dy=x+(a.hurtX or 0)-g.x,y+(a.hurtY or 0)-g.y
   return K.combat_shapes.touchesSector(dx,dy,g.dx,g.dy,g.range,g.angle,g.radius+a.hurtRadius)
    and not S.wallTime(s.world,g.x,g.y,dx,dy,0,g.groundOffset)
  end
  if inside(x,y) and inside(ex,ey) and not evading((start+finish)/2)then
   local before=state.exposure or g.exposure;state.exposure=before+finish-start
   if state.exposure>=.3 then
    state.attempted=true;local at=start+math.max(0,.3-before)
    if not guarding(at) and M.effects.statusUseful(a,{status='slow',status_duration=5},at)then
     contact(at,1.9,{category='status',damaging=false,delivery='gaze'});return 1.9
    end
   end
  else state.exposure=0 end
  return 0
 end
 local function threat(o,w,kind,future)
  if o.attackCategory and (kind=='projectile' or o.attackDamaging~=false and o.attackCategory~='status') and (not kind or o.attackCategory==kind or o.attackDelivery==kind)then return true end
  for _,seen in ipairs(o.knowledge and o.knowledge.moves or {})do
   if (seen.damaging or kind=='projectile' and seen.status) and (not kind or seen.category==kind or seen.kind==kind)
    and (seen.started or seen.releaseAt)+(seen.cooldown or 0)<w.time+future then return true end
  end
  return false
 end
 local function follow(w,a,o,d,descs,travel,reserve,settings,distance,delay,status,duration)
  local effect={};for k,v in pairs(d)do effect[k]=v end
  effect.startup=d.startup+(delay or 0);effect.duration=duration or d.duration;effect.status=status or d.status
  local gain,key=M.effects.followup(w,a,o,descs,effect,travel,reserve,distance)
  return gain*settings.follow,key
 end
 local function admission(o,d,elapsed)
  if d.condition=='flash' then return 1 end
  if M.remaining(o,'detect',elapsed)>0 then return .15 end
  if d.tune.revision:match('^q_') and M.remaining(o,'decoy',elapsed)>0 then return 1/((o.statuses.decoy.copies or 2)+1)end
  return 1
 end
 function H.value(w,a,o,d,descs,travel,reserve,settings,distance,site)
  distance=distance or M.distance(site and site.x or a.x,site and site.y or a.y,o.x,o.y)
  local flight=d.kind=='projectile' and distance/math.max(1,d.tune.speed or 120) or 0
  local delay=flight+(d.exposure or 0)
  local elapsed=w.time-o.at+travel+d.startup+delay
  local kind=d.condition
  local payload=d.tune
  if kind=='flash' then
   if not o.onScreen then return nil,'Observed target outside Flash viewport' end
   payload={status='stun',status_duration=1,unblockable_status=true}
  elseif kind=='spite' then payload={status='disabled',status_duration=3}end
  if not M.effects.statusUseful(o,payload,elapsed)then return nil,'Condition active or protected' end
  local gain,key=follow(w,a,o,d,descs,travel,reserve,settings,distance,delay)
  local value
  if kind=='hesitate' then
   if not threat(o,w,nil,d.duration) then return nil,'No observed damaging action to delay' end
   value=.95+math.min(.6,gain*.2)
  elseif kind=='bend' then
   if not threat(o,w,'projectile',d.duration) then return nil,'No observed projectile volley to bend' end
   value=1.15
  elseif kind=='flatter' or kind=='swagger' then
   local category=kind=='flatter' and 'special' or 'physical'
   local danger=threat(o,w,category,d.duration) and 1.65 or threat(o,w,nil,d.duration) and .15 or .7
   value=.9+math.min(1.4,gain)+(M.passive(a)=='interrogator' and .25 or 0)-danger
   if value<=.25 then return nil,'Confusion would strengthen the observed threat too much' end
  elseif kind=='yawn' then
   local sleepAt=elapsed+d.duration
   if M.remaining(o,'sleep',elapsed)>0 or not M.effects.statusUseful(o,{status='sleep',status_duration=2.75},sleepAt)then return nil,'Delayed sleep would be redundant or protected' end
   gain,key=follow(w,a,o,d,descs,travel,reserve,settings,distance,d.duration,'sleep',2.75)
   value=.65+math.min(1.5,gain)*.7
  elseif kind=='spite' then
   local last=o.knowledge and o.knowledge.last
   if not last then return nil,'No witnessed release to exhaust' end
   local wait=(last.started or last.releaseAt)+(last.cooldown or 0)-w.time-travel-d.startup
   if wait>settings.horizon or M.remaining(o,'disabled',elapsed)>1 then return nil,'Denial overlaps observed recovery or restriction' end
   value=1.15+math.min(3,last.streak or 1)*.2
  elseif kind=='nightmare' then
   if M.remaining(o,'sleep',elapsed)<=0 then return nil,'Nightmare needs sleep at contact' end
   value=1.8+math.min(.7,gain*.3)
  elseif kind=='flash' then
   local interrupt=o.action and not o.action.released and o.action.releaseAt>w.time+travel+d.startup
   value=.6+math.min(1.5,gain)+(interrupt and .8 or 0)
  elseif kind=='gaze' then
   local lateral=math.sqrt((o.vx or 0)^2+(o.vy or 0)^2)*.3
   if lateral>(o.hurtRadius or 8)+(d.tune.radius or 0)+distance*math.tan(math.rad(12))then return nil,'Target unlikely to stay in the narrow gaze' end
   value=.65+math.min(1.5,gain)
  else value=.6+math.min(1.8,gain)end
  local accuracy=kind=='flash' and 1 or M.control.accuracy(w,a,o,d,travel+d.startup+delay,travel+d.startup)
  return value*admission(o,d,elapsed)*accuracy,nil,key
 end
 -- Own scheduled sleep constrains commitments and routes before it lands.
 local function drowsy(a)
  local mark=a.statuses.yawn
  if not mark then return end
  local at=math.max(0,mark.remaining)
  for _,key in ipairs({'sleepless','protect','safeguard'})do if M.remaining(a,key,at)>0 then return end end
  return at,mark.sleepDuration or 2
 end
 local function sleepWindows(a)
  local current=math.max(0,a.sleep or 0);local at,duration=drowsy(a)
  if at and at<=current then current=math.max(current,at+duration);at=nil end
  return current,at,duration
 end
 function H.sleeping(a,future)
  local current,at,duration=sleepWindows(a)
  return future<current or at and future>=at and future<at+duration
 end
 function H.travel(a,walk)
  if walk<=0 then return 0 end
  local current,at,duration=sleepWindows(a);local finish=walk+current
  return at and finish>at and finish+duration or finish
 end
 function H.motion(a,future)
  local current,at,duration=sleepWindows(a)
  -- Add the awake intervals directly. Subtracting elapsed sleep from the
  -- horizon loses precision on the stationary plateau at a Yawn boundary.
  if at then return math.max(0,math.min(future,at)-current)+math.max(0,future-at-duration)end
  return math.max(0,future-current)
 end
 -- Sleep cancels a committed cast. A lunge stops where interrupted, including
 -- its return leg; waking does not resume the old attack's movement.
 function H.commitTime(a,future,start)
  local at=drowsy(a)
  return at and at>=start and math.min(future,at) or future
 end
 function H.fits(a,d,travel)
  local at=drowsy(a)
  if not at or B.sleepMove(d.key) or travel>at+(a.statuses.yawn.sleepDuration or 2)then return true end
  return travel+d.startup+(d.exposure or 0)<at
 end
 function H.bonus(a,o,d)
  if d.tune.revision=='o_thief' then
   -- Opposing stamina is an observed coarse bar, never a live resource probe.
   local cap=M.remaining(o,'taunt',d.startup)>0 and d.tune.taunt_steal or d.tune.steal_stamina
   return math.min(cap,math.max(0,a.maxStamina-a.stamina+d.cost),math.max(0,o.stamina or 0))/12
  end
  return 0
 end
 return H
end
