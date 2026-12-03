-- Body selection shared by the renderer and state-transition tests.
-- RRT sub_806CEBC selects body 5 for sleep and body 7 for default idle.
local P={}
function P.frameAt(clip,facing,age,secondsPerTick,loop)
 local track=clip.directions[facing+1]
 local tick=math.max(0,age/secondsPerTick)
 if loop then tick=tick%track.duration_ticks end
 for index,frame in ipairs(track.frames) do
  if tick<frame.duration_ticks then return frame,index end
  tick=tick-frame.duration_ticks
 end
 return track.frames[#track.frames],#track.frames
end
-- Native diagonal contact tracks travel one tile on each axis. Normalize
-- their visual offset to the same radial reach as cardinal tracks. Sprite
-- origins and dimensions, world movement, and non-attack poses stay intact.
function P.bodyOffsetScale(a,library,clip,facing)
 if a.chargingHydro or (a.attack and a.attack.megaCharge and not a.attack.released) then return 0 end
 local cast=a.attack
 if not cast then return 1 end
 local recipe=library.moves[cast.key]
 if not clip or clip.id~=recipe.body_clip then return 1 end
 local tune=recipe.adaptation
 if tune.body_stationary then return 0 end
 if tune.kind=='melee' and facing%2==1 then return 1/math.sqrt(2) end
 return 1
end
function P.channelBodyAge(cast,recipe,secondsPerTick,facing)
 local tune=recipe.adaptation
 local speed=tune.body_speed or 1
 local start=cast.bodyStart or tune.charge_seconds or 0
 local release=recipe.release_events[facing+1].ticks*secondsPerTick
 local stopped=cast.channelStoppedAt
 local elapsed=math.max(0,math.min(cast.age,stopped or cast.age)-start)
 local age=math.min(elapsed*speed,release)
 if tune.channel_windup then
  -- Compress only windup to the cast's firing cue, for every facing. The
  -- native release pose stays held and the tail resumes at its usual speed.
  local windup=math.max(0,cast.release-start)
  age=release*(windup>0 and math.min(1,elapsed/windup) or 1)
 end
 if stopped then age=age+math.max(0,cast.age-stopped)*speed*(tune.post_release_speed or 1) end
 return age
end
local shake={{1,0},{0,1},{-1,0},{0,-1}}
function P.chargeShake(a)
 local c=a.chargingHydro or (a.attack and a.attack.megaCharge and not a.attack.released and a.attack)
 if not c or a.hp<=0 or a.hurt>0 or a.sleep>0 then return 0,0 end
 local offset=shake[math.floor(c.age*20)%#shake+1]
 return offset[1],offset[2]
end
function P.channelShake(a,library)
 local cast=a.attack
 if not cast or a.hp<=0 or a.hurt>0 or a.sleep>0 or cast.channelStopped
     or cast.age<cast.release or (cast.shots or 0)==0 then return 0,0 end
 local tune=library.moves[cast.key].adaptation
 if not tune.channel then return 0,0 end
 -- Presentation only, timed by the simulation so pause and slowdown affect it.
 local offset=shake[math.floor((cast.age-cast.release)*20)%#shake+1]
 local pixels=tune.channel_shake_px or 1
 return offset[1]*pixels,offset[2]*pixels
end
function P.projectilePlayback(clip,particle,tune,secondsPerTick)
 if tune.projectile_fit_lifetime then
  -- Distance / range equals age / (range / speed), and follows actual flight
  -- even when travel speed changes. Never wrap back to the ignition frames.
  local progress=math.max(0,math.min(1,particle.distance/(particle.range or tune.range)))
  return progress*clip.directions[particle.facing+1].duration_ticks*secondsPerTick,false
 end
 return particle.age*(tune.projectile_animation_speed or 1),true
end
function P.select(a,library,clips)
 if a.hp==0 then return clips[string.format('body.%03d.06',a.species)],a.age,false end
 if a.counterRush then
  local recipe=library.moves[a.counterRush.key]
  return clips[recipe.body_clip],recipe.release_events[a.facing+1].ticks*library.timebase.seconds_per_tick+a.counterRush.elapsed,false
 end
 local slide,stun=a.knockback,a.statuses and a.statuses.stun
 local spin=slide and slide.spinFacing and slide or stun and stun.spinFacing and stun
 if spin then
  local elapsed=(spin.spinDuration or spin.duration)-spin.remaining
  return clips[string.format('body.%03d.06',a.species)],elapsed,false,(spin.spinFacing+math.floor(elapsed/.04))%8
 end
 if a.statuses and a.statuses.stun then return clips[string.format('body.%03d.06',a.species)],a.age,false end
 if a.sleep>0 and not a.attack then return assert(clips[string.format('body.%03d.05',a.species)],'Missing native sleep clip'),a.age,true end
 if a.hurt>0 then return clips[string.format('body.%03d.06',a.species)],a.age,false end
 if a.statuses and a.statuses.freeze then return clips[string.format('body.%03d.07',a.species)],0,false end
 if a.dodge then return clips[string.format('body.%03d.00',a.species)],a.dodge.age*library.arena_rules.dodge.animation_speed,true end
 if a.toss then return clips[string.format('body.%03d.06',a.species)],a.toss.age,false end
 if a.chargingHydro then
  local recipe=library.moves[a.chargingHydro.key]
  if recipe.adaptation.revision=='solar' or recipe.adaptation.revision=='hydro' then
   return clips[recipe.charge_body_clip or recipe.body_clip],math.min(a.chargingHydro.age,recipe.release_events[a.facing+1].ticks*library.timebase.seconds_per_tick),false
  end
 end
 if a.attack then
  local recipe=library.moves[a.attack.key];local charge=a.attack.bodyStart or recipe.adaptation.charge_seconds or 0
  if recipe.charge_body_clip and a.attack.age<charge then
   local elapsed=math.max(0,a.attack.age-(a.attack.qStartupDelay or 0))
   return clips[recipe.charge_body_clip],elapsed*(recipe.adaptation.charge_body_speed or 1),true
  end
  local age=math.max(0,a.attack.age-charge);local tune=recipe.adaptation
  if (tune.hit_count or 1)>1 then age=age-math.min(tune.hit_count-1,math.floor(age/tune.hit_interval))*tune.hit_interval end
  age=age*(tune.body_speed or 1)
  if tune.post_release_speed and not tune.channel then
   local recoveryAt=a.attack.release+((tune.hit_count or 1)-1)*(tune.hit_interval or 0)
   if a.attack.age>=recoveryAt then
    age=math.max(0,a.attack.release-charge)*(tune.body_speed or 1)
      +(a.attack.age-recoveryAt)*(tune.body_speed or 1)*tune.post_release_speed
   end
  end
  if tune.channel then age=P.channelBodyAge(a.attack,recipe,library.timebase.seconds_per_tick,a.facing) end
  if a.attack.qTellSeconds then
   local elapsed=math.max(0,a.attack.age-charge)
   age=elapsed<a.attack.qTellSeconds and a.attack.qBodyCue*elapsed/a.attack.qTellSeconds
    or a.attack.qBodyCue+math.max(0,elapsed-a.attack.qTellSeconds)*(tune.body_speed or 1)*(tune.post_release_speed or 1)
  end
  if a.attack.sMagnitude or a.attack.megaCharge then
   local c=a.attack
   if c.released then age=c.sBodyCue+math.max(0,c.age-c.release)*(tune.body_speed or 1)*(tune.post_release_speed or 1)
   else age=math.min(c.sBodyCue,math.max(0,c.age-(c.bodyStart or 0))*(tune.body_speed or 1))end
  end
  if a.attack.solarPower~=nil then
   age=recipe.release_events[a.facing+1].ticks*library.timebase.seconds_per_tick+math.max(0,a.attack.age-(a.attack.qStartupDelay or 0))*(tune.body_speed or 1)*(tune.post_release_speed or 1)
  end
  if a.attack.holdUntil then
   age=recipe.release_events[a.facing+1].ticks*library.timebase.seconds_per_tick
    +math.max(0,a.attack.age-a.attack.holdUntil)*(tune.body_speed or 1)
  end
  local tell=({o_horn=.6,o_megahorn=.45})[tune.revision]
  if tell and not a.attack.qTellSeconds then
   local cue=recipe.release_events[a.facing+1].ticks*library.timebase.seconds_per_tick
   local elapsed=math.max(0,a.attack.age-charge)
   age=elapsed<tell and cue*elapsed/tell or cue+(elapsed-tell)*(tune.body_speed or 1)*(tune.post_release_speed or 1)
  end
  return clips[recipe.body_clip],age,false,tune.body_policy=='spin_idle' and (a.attack.facing+math.floor(age/.05))%8 or a.facing
 end
 return clips[string.format('body.%03d.%02d',a.species,a.moving and 0 or 7)],a.age,true
end
return P
