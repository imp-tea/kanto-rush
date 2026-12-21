-- Provisional native-sound bindings. Events, rather than native animation
-- delays, own playback. The five pilot moves bypass this layer completely.
local Auto={};Auto.__index=Auto
-- Keep the original cues but separate simultaneous voices and give the
-- last blow of the rampage a lower, heavier note.
local dragonPitches={DRAGON_CLAW=.81,DRAGONBREATH=1.18,DRAGON_RAGE=.8,TWISTER=.9}
local outragePitches={1.13,1,.72}
local kickPitches={DOUBLE_KICK={1.1,.84},TRIPLE_KICK={1.18,1,.79}}
local comboPitches={COMET_PUNCH={1.05,1.23,.72},FURY_SWIPES={1.22,1.08,.84},
 FURY_ATTACK={.97,1.16,.81},DOUBLESLAP={1.24,1.44,.91}}
local callPitches={GROWL=.91,SNORE=.69,HYPER_VOICE=.8,UPROAR=.95,
 WIDE_SLASH=.8,VICEGRIP=.74,DIZZY_PUNCH=1.32,FALSE_SWIPE=1.27}
local replyPitches={SING=1.26,SUPERSONIC=.74,SCREECH=.78,SNORE=.86,HYPER_VOICE=.74}
local function chain(w,key,fn)
 local prior=w[key]
 w[key]=function(...)if prior then prior(...)end;fn(...)end
end
function Auto.new(audio,profiles,bank,kernel)
 local self=setmetatable({audio=audio,s=audio.s,profiles=profiles.moves,bank=bank,kernel=kernel,
  prepared={},casts=setmetatable({},{__mode='k'}),channels={},charges={}},Auto)
 local w=self.s.world
 chain(w,'onAttackReleased',function(a,c,r)
  local p=self:profile(c.key)
  if p then self:release(a,c,p)end
 end)
 chain(w,'onProjectileSpawned',function(a,c,r)
  local p=self:profile(c.key);if p and not p.channel then self:release(a,c,p)end
 end)
 chain(w,'onChannelPulse',function(a,c,r)
  local p=self:profile(c.key);if not p or not p.channel then return end
  self:release(a,c,p)
  local st=self.channels[a]
  if st and st.cast~=c then audio.pool:stop(st.voice,.08);st=nil end
  if not st or st.voice.dead then
   local voice=audio:cue(p.sustain,a,{gain=p.sustain_gain,follow=true,role='sustain'})
   if voice then self.channels[a]={cast=c,voice=voice}end
  end
 end)
 chain(w,'afterHit',function(a,b,r,c,damage)if damage>0 then self:impact(a,b,r,c)end end)
 chain(w,'afterStatus',function(a,b,r,c,applied)if applied then self:impact(a,b,r,c)end end)
 return self
end
function Auto:profile(key)
 local recipe=key and self.s.world.library.moves[key]
 if recipe and recipe.borrowedFrom then key=recipe.borrowedFrom end
 local move=key and key:match('MOVE_(.+)$');local p=self.profiles[move]
 return p and not p.manual and p or nil
end
function Auto:state(c)
 local st=self.casts[c];if not st then st={hits={}};self.casts[c]=st end
 return st
end
function Auto:release(a,c,p)
 local st=self:state(c);if st.released then return end
 st.released=true
 local r=self.s.world.library.moves[c.key]
 local name=(r.borrowedFrom or c.key):match('MOVE_(.+)$')
 if name=='ROAR' then
  self.audio:cue(self.bank.cryName(a.species,0),a,{gain=.27,pitch=.78,maxAge=.85,role='release'})
 else
  self.audio:cue(p.release,a,{gain=p.release_gain,pitch=callPitches[name],maxAge=p.channel and .20 or 1.2,role='release'})
 end
end
function Auto:impact(a,b,r,c)
 local p=self:profile(c.key);if not p or not p.impact then return end
 local st=self:state(c);local now=self.s.world.time
 -- A damaging hit followed by its status notification is one sound. Long
 -- fields/channels cannot fill the voice budget with every simulation tick.
 local interval=p.channel and .32 or .12
 if now<(st.hits[b.id]or -math.huge)+interval then return end
 st.hits[b.id]=now
 local pitch
 if r and r.move_type=="DRAGON" then
  local name=(r.borrowedFrom or r.id):match(":MOVE_(.+)$")
  pitch=name=="OUTRAGE" and outragePitches[(c.pulse or 0)+1] or dragonPitches[name]
 elseif r and r.move_type=="NORMAL" then
  local name=(r.borrowedFrom or r.id):match(":MOVE_(.+)$")
  local pitches=comboPitches[name]
  pitch=pitches and pitches[(c.pulse or 0)+1] or replyPitches[name]
 elseif r and r.move_type=="FIGHTING" then
  local pitches=kickPitches[(r.borrowedFrom or r.id):match(":MOVE_(.+)$")]
  if pitches then pitch=pitches[(c.pulse or 0)+1] end
 end
 self.audio:limited(p.impact,b,interval,{gain=p.channel and .10 or p.impact_gain,pitch=pitch,priority=3,maxAge=.8,role='impact'})
end
function Auto:prepare(key)
 if self.prepared[key]then return end;self.prepared[key]=true
 local p=self:profile(key);if not p then return end
 local names={}
 for _,role in ipairs({'release','impact','sustain','charge'})do if p[role]then names[#names+1]=p[role]end end
 self.bank.prewarm(names)
end
function Auto:sync()
 local w=self.s.world;local audio=self.audio
 local function valid(a)
  return w.actors[a.id]==a and a.hp>0 and not a.withdrawn and not w.winner
   and not(self.s.transfer and self.s.transfer.mode=='recall'and self.s.transfer.actor==a)
 end
 for _,a in ipairs(w.actors)do
  for _,key in pairs(a.moves)do self:prepare(key)end
  if a.attack then self:prepare(a.attack.key)end
  local c=valid(a)and a.chargingHydro
  local p=c and self:profile(c.key)
  local st=self.charges[a]
  local charging=p and p.charge and c.age>=.18 and a.hurt<=0 and not a.dodge
   and not self.kernel.behaviors.blocked(a,'attack')
  if charging then
   if not st or st.cast~=c or st.voice.dead then
    if st then audio.pool:stop(st.voice,.06)end
    local voice=audio:cue(p.charge,a,{gain=.16,pitch=.8,follow=true,role='charge'})
    st=voice and {cast=c,voice=voice};self.charges[a]=st
   end
   if st then local power=a[p.charge_field]or 0;st.voice.pitch=.8+.4*power;st.voice.gain=.16+.08*power end
  elseif st then audio.pool:stop(st.voice,.06);self.charges[a]=nil end
 end
 for a,st in pairs(self.channels)do
  if not valid(a)or a.attack~=st.cast or st.cast.channelStopped then
   audio.pool:stop(st.voice,.08);self.channels[a]=nil
  end
 end
 for a,st in pairs(self.charges)do
  if not valid(a)then audio.pool:stop(st.voice,.06);self.charges[a]=nil end
 end
end
return Auto
