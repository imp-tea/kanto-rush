-- Pilot cue bindings. Physical launch/contact events own sounds; animation
-- frames and rendering never retrigger them. Neither team uses combat RNG.
return function(Bank,Pool,kernel,Profiles,Auto)
 local Native=require('src.core.game3.audio')
 local A={};A.__index=A
 A.mix={effectsGain=3.5,musicGain=.45,attack=.045,hold=.12,release=.35}
 local function action(key,library)
  local r=key and library and library.moves[key]
  return (r and r.borrowedFrom or key or ''):match('MOVE_(.+)$')
 end
 local function chain(w,key,fn)
  local prior=w[key]
  w[key]=function(...)if prior then prior(...)end;fn(...)end
 end
 function A.new(s)
  local self=setmetatable({s=s,states={},cooldowns={},events={},closed=false,musicGain=1,musicHold=0},A)
  self.pool=Pool.new(Bank,function()return Native._sfxVolume or 1 end,16,A.mix.effectsGain)
  Bank.prewarm()
  local w=s.world
  chain(w,'onAttackReleased',function(a,c,r)
   local move=action(c.key,self.s.world.library)
   if move=='SCRATCH'then self:cue('scratch_swing',a,{gain=.24,pitch=1.15})
   elseif move=='THUNDER_WAVE'then self:cue('wave_launch',a,{gain=.48})
   elseif move=='HYDRO_PUMP'then
    local p=c.hydroPower or 0
    self:cue('hydro_release',a,{gain=.30+.35*p,pitch=1.15-.20*p,maxAge=.22+.65*p,priority=3})
   end
  end)
  chain(w,'onProjectileSpawned',function(a,c,r,p)
   local move=action(c.key,self.s.world.library)
   if move=='EMBER'then self:cue('ember_launch',a,{gain=.40})
   elseif move=='FLAMETHROWER'then
    local st=self:state(a)
    if st.flameCast~=c then
     self:stopFlame(a,st)
     st.flameCast=c
     self:cue('flame_start',a,{gain=.35})
    end
    if not st.flame or st.flame.dead then st.flame=self:cue('flame_loop',a,{gain=.25,follow=true})end
   end
  end)
  chain(w,'afterHit',function(a,b,r,c,damage)
   if damage<=0 then return end
   local move=action(c.key,self.s.world.library)
   if move=='SCRATCH'then self:cue('scratch_hit',b,{gain=.55,pitch=.95,priority=3})
   elseif move=='EMBER'then self:cue('ember_hit',b,{gain=.48,priority=3})
   elseif move=='FLAMETHROWER'then self:limited('ember_hit',b,.12,{gain=.16,pitch=1.08})
   elseif move=='HYDRO_PUMP'then
    self:cue('hydro_hit',b,{gain=.32+.28*(c.hydroPower or 0),pitch=.95,priority=3})
   end
  end)
  chain(w,'afterStatus',function(a,b,r,c,applied)
   if applied and action(c.key,self.s.world.library)=='THUNDER_WAVE'then self:cue('wave_hit',b,{gain=.40,priority=3})end
  end)
  -- One spatial cue per material burst, even when Cut takes several sections.
  local coverSounds={stone='auto_se_124',ice='auto_se_235',hedge='scratch_hit',
    melt='hydro_hit',burn='ember_hit'}
  chain(w,'onCoverEvent',function(body,kind)
   if kind=='rise' or kind=='expire' then return end
   local cue=coverSounds[kind] or coverSounds[body.material]
   if cue and w.time>=(self.cooldowns[cue] or 0) then
    self.cooldowns[cue]=w.time+.08
    local chip=kind=='chip'
    self:cue(cue,body,{gain=chip and .15 or .25,pitch=chip and 1.32 or .86,role='impact',priority=2})
   end
  end)
  if Auto then self.auto=Auto.new(self,Profiles,Bank,kernel)end
  return self
 end
 function A:state(a)
  self.states[a]=self.states[a]or{}
  return self.states[a]
 end
 function A:pan(x)
  if Native._mono then return 0 end
  local s=self.s;local camera=s.audioCamera
  if camera then return math.max(-.8,math.min(.8,(s.ground.ox+x-camera.x-camera.width/2)/(camera.width/2)))end
  return math.max(-.8,math.min(.8,(x-s.world.w/2)/(s.world.w/2)))
 end
 function A:cue(name,a,opts)
  if self.closed then return end
  opts=opts or {};opts.pan=self:pan(a.x)
  opts.position=opts.follow and a or{x=a.x,y=a.y}
  local voice=self.pool:play(name,opts)
  if voice then
   self.events[#self.events+1]={name=name,role=opts.role,reason=opts.reason,species=a.species,actor=a.id,cast=a.attack and a.attack.id,time=self.s.world.time,voice=voice.id}
   if #self.events>128 then table.remove(self.events,1)end
  end
  return voice
 end
 function A:cry(a,reason)
  return self:cue(Bank.cryName(a.species,reason=='faint'and 5 or 0),a,
   {gain=.28,priority=4,follow=true,role='cry',reason=reason})
 end
 function A:cryPlaying()
  for _,v in ipairs(self.pool.voices)do
   if v.name:match('^cry_') and not v.dead and (v.paused or v.source:isPlaying())then return true end
  end
  return false
 end
 function A:limited(name,a,interval,opts)
  local key=name..':'..a.id;local now=self.s.world.time
  if now<(self.cooldowns[key]or 0)then return end
  self.cooldowns[key]=now+interval;return self:cue(name,a,opts)
 end
 function A:stopFlame(a,st)
  if st.flame then
   self.pool:stop(st.flame,.08)
   if not self.s.world.winner and a.hp>0 then self:cue('flame_end',a,{gain=.18})end
  end
  st.flame,st.flameCast=nil,nil
 end
 function A:sync()
  if self.closed then return end
  local s=self.s;local w=s.world
  if self.auto then self.auto:sync()end
  for _,a in ipairs(w.actors)do
   local st=self:state(a)
   if st.crySpecies~=a.species then
    st.crySpecies=a.species
    Bank.prewarm({Bank.cryName(a.species,0),Bank.cryName(a.species,5)})
   end
   -- Also catches residual damage and self-recoil; each active actor gets
   -- one faint cry regardless of which damage path reduced HP to zero.
   if a.hp<=0 and not a.withdrawn and not a.caught and not st.fainted then st.fainted=true;self:cry(a,'faint')
   elseif a.hp>0 then st.fainted=nil end
  end
  for a,st in pairs(self.states)do
   local recall=s.transfer and s.transfer.mode=='recall'and s.transfer.members[a]
   local valid=w.actors[a.id]==a and a.hp>0 and not a.withdrawn and not recall and not w.winner
   if st.flameCast and(not valid or a.attack~=st.flameCast or st.flameCast.channelStopped)then self:stopFlame(a,st)end
   local c=valid and a.chargingHydro
   local charging=c and action(c.key,self.s.world.library)=='HYDRO_PUMP'and c.age>=.18 and a.hurt<=0
    and not a.dodge and not kernel.behaviors.blocked(a,'attack')
   local power=a.hydroCharge or 0
   if charging then
    if not st.charge or st.charge.dead then st.charge=self:cue('hydro_charge',a,{gain=.24,pitch=.7,follow=true})end
    if st.charge then st.charge.pitch=.7+.55*power;st.charge.gain=.18+.12*power end
   elseif st.charge then self.pool:stop(st.charge,.06);st.charge=nil end
   if valid and power>=1-1e-7 and not st.ready then
    self:cue('hydro_ready',a,{gain=.38,pitch=1.45,priority=3});st.ready=true
   elseif power<1-1e-7 then st.ready=false end
  end
 end
 function A:update(dt)
  if self.closed then return end
  self:sync()
  local s=self.s
  -- Short impact tails ring through hit lag and KO cinematics. Explicit pause
  -- holds every cursor; transfer/capture holds only ongoing sustained effects.
  local paused=s.clock.rate==0 or Native._suspended==true
  local loopsPaused=s.transfer~=nil or s.cut~=nil or s.ball~=nil
   or s.introPrompt==true or s.lossSpeech==true or s.evolving==true
  for _,v in ipairs(self.pool.voices)do if v.position then v.pan=self:pan(v.position.x)end end
  self.pool:update(dt,paused,loopsPaused)
  self:updateMusic(dt)
 end
 function A:updateMusic(dt)
  -- Follow audible voices, not input/cast timers: charge/held streams keep the
  -- dip alive, a pause releases it, and silent/unimplemented moves do not duck.
  local audible=false
  for _,v in ipairs(self.pool.voices)do
   if not v.paused and v.source:isPlaying()and v.source:getVolume()>.001 then audible=true;break end
  end
  local mix=A.mix
  if audible then self.musicHold=mix.hold
  else self.musicHold=math.max(0,self.musicHold-dt)end
  local target=(audible or self.musicHold>0)and mix.musicGain or 1
  if self.s.ball and not self.s.catchingUI then
   target=self.s.ball.musicSilenced and 0 or math.min(target,.45)
  end
  local duration=target<self.musicGain and mix.attack or mix.release
  local delta=(1-mix.musicGain)*dt/duration
  if target<self.musicGain then self.musicGain=math.max(target,self.musicGain-delta)
  else self.musicGain=math.min(target,self.musicGain+delta)end
  Native.setBgmMixGain(self,self.musicGain<1 and self.musicGain or nil)
 end
 function A:close()
  if self.closed then return end
  self.closed=true;self.pool:close();self.states={}
  Native.setBgmMixGain(self,nil)
 end
 return A
end
