-- Provisional native-sound bindings. Events, rather than native animation
-- delays, own playback. The five pilot moves bypass this layer completely.
local Auto={};Auto.__index=Auto
-- Keep the original cues but separate simultaneous voices and give the
-- last blow of the rampage a lower, heavier note.
local dragonPitches={DRAGON_CLAW=.81,DRAGONBREATH=1.18,DRAGON_RAGE=.8,TWISTER=.9}
local outragePitches={1.13,1,.72}
local strikePitches={SUBMISSION={.81},VITAL_THROW={.84},REVERSAL={.89},REVENGE={1.05},
 DOUBLE_KICK={1.1,.84},TRIPLE_KICK={1.18,1,.79},
 SEISMIC_TOSS={.79},SKY_UPPERCUT={1.15},ROLLING_KICK={1.12},ROCK_SMASH={.95},
 JUMP_KICK={1.08},HI_JUMP_KICK={.85},DYNAMICPUNCH={.82},SUPERPOWER={.74}}
local comboPitches={BARRAGE={1.1,1.18,1.27,.8},THRASH={1.09,.93,.68},SPIKE_CANNON={1.22,1.36,.85},
 COMET_PUNCH={1.05,1.23,.72},FURY_SWIPES={1.22,1.08,.84},
 FURY_ATTACK={.97,1.16,.81},DOUBLESLAP={1.24,1.44,.91}}
local callPitches={SELFDESTRUCT=1.14,EXPLOSION=.72,CRABHAMMER=.84,CLAMP=1.1,WRAP=.98,BIND=.8,CONSTRICT=1.23,
 SWORDS_DANCE=1.18,GROWTH=1.1,BELLY_DRUM=1.15,BULK_UP=.86,AGILITY=1.31,FOCUS_ENERGY=1.2,
 CALM_MIND=.94,COSMIC_POWER=1.07,
 RECOVER=1.23,SOFTBOILED=1.14,MORNING_SUN=1.08,MOONLIGHT=.81,
 REFRESH=1.24,REST=.87,WISH=1.16,RECYCLE=1.28,
 PROTECT=1.18,DETECT=1.34,COUNTER=.86,MIRROR_COAT=1.31,
 BARRIER=.93,REFLECT=.88,LIGHT_SCREEN=1.24,SAFEGUARD=1.12,
 HARDEN=.92,DEFENSE_CURL=1.33,AMNESIA=.86,MEDITATE=.92,SHARPEN=1.22,
 RAGE=.86,MINIMIZE=1.16,TELEPORT=1.28,LEER=1.15,GLARE=1.12,SCARY_FACE=.74,
 MEAN_LOOK=.82,FORESIGHT=1.25,TICKLE=1.4,YAWN=.92,WHIRLWIND=.81,
 ATTRACT=1.14,CHARM=1.19,LOVELY_KISS=.89,SWEET_KISS=1.29,SWAGGER=.91,SWEET_SCENT=1.1,
 SMOKESCREEN=.82,FLASH=1.22,BLOCK=.82,DISABLE=.77,ENCORE=1.24,IMPRISON=.84,
 LOCK_ON=1.06,MIND_READER=1.19,ODOR_SLEUTH=1.47,PSYCH_UP=1.22,CAMOUFLAGE=.83,
 DOUBLE_TEAM=1.15,ENDURE=.86,SUBSTITUTE=.92,PAIN_SPLIT=1.26,CURSE=.86,SPLASH=1.27,
 RETURN=1.18,FRUSTRATION=.78,FACADE=.93,ENDEAVOR=1.26,COVET=1.26,
 MEGA_PUNCH=.89,MEGA_KICK=.8,SLASH=1.19,SLAM=.8,VITAL_THROW=.73,SUBMISSION=.8,
 GUILLOTINE=.72,STRENGTH=.87,TAKE_DOWN=.96,FLAIL=1.22,SUPER_FANG=.82,PRESENT=1.35,
 HORN_DRILL=.76,SKULL_BASH=.77,FAKE_OUT=1.28,SONICBOOM=.79,SPIKE_CANNON=1.34,
 SEISMIC_TOSS=.84,ROLLING_KICK=1.22,JUMP_KICK=1.13,HI_JUMP_KICK=.87,DYNAMICPUNCH=.9,SUPERPOWER=.8,
 HYPER_BEAM=.84,GROWL=.91,SNORE=.69,HYPER_VOICE=.8,UPROAR=.95,
 WIDE_SLASH=.8,VICEGRIP=.74,DIZZY_PUNCH=1.32,FALSE_SWIPE=1.27}
local replyPitches={WRAP=.86,CONSTRICT=1.21,BIND=.74,SECRET_POWER=.94,
 RETURN=1.14,FRUSTRATION=.77,FACADE=.87,ENDEAVOR=.82,COVET=1.23,
 SLASH=1.2,SLAM=.85,
 GUILLOTINE=.72,STRENGTH=.73,TAKE_DOWN=.86,FLAIL=1.17,SUPER_FANG=1.2,PRESENT=1.42,
 SKULL_BASH=.72,HEADBUTT=.84,HORN_DRILL=.71,EGG_BOMB=.82,SONICBOOM=1.19,FAKE_OUT=1.2,
 HYPER_BEAM=1.26,SING=1.26,SUPERSONIC=.74,SCREECH=.78,SNORE=.86,HYPER_VOICE=.74}
local function chain(w,key,fn)
 local prior=w[key]
 w[key]=function(...)if prior then prior(...)end;fn(...)end
end
function Auto.new(audio,profiles,bank,kernel)
 local self=setmetatable({audio=audio,s=audio.s,profiles=profiles.moves,bank=bank,kernel=kernel,
  prepared={},casts=setmetatable({},{__mode='k'}),channels={},charges={},drums={}},Auto)
 local w=self.s.world
 chain(w,'onAttackStarted',function(a,c,r)
  if (r.borrowedFrom or c.key):match(':MOVE_HYPER_BEAM$') then
   audio:cue('auto_se_203',a,{gain=.16,pitch=1.34,maxAge=.59,follow=true,role='charge'})
  end
 end)
 chain(w,'onRecharged',function(a)
  audio:cue('auto_se_167',a,{gain=.14,pitch=1.44,maxAge=.26,role='release'})
 end)
 chain(w,'onSplashLanding',function(a,h)
  if h.wet then audio:cue('auto_se_117',a,{gain=.18,pitch=1.17,maxAge=.32,role='impact'}) end
 end)
 chain(w,'onDelayedHeal',function(a,name,healed)
  if healed>0 then
   audio:cue('auto_se_188',a,{gain=.19,pitch=name=='WISH' and 1.44 or .97,maxAge=.65,role='impact'})
  end
 end)
 chain(w,'onGuardTrigger',function(a,owner,name)
  local sound=name=='DETECT' and 'auto_se_128' or 'auto_se_113'
  audio:limited(sound,a,.18,{gain=.14,pitch=name=='SAFEGUARD' and 1.49 or 1.17,maxAge=.24,role='impact'})
 end)
 chain(w,'onWallStagger',function(b,slide)
  local r=w.library.moves[slide.key]
  if r and (r.borrowedFrom or r.id):match(':MOVE_FRUSTRATION$') then
   audio:cue('auto_se_132',b,{gain=.22,pitch=.66,maxAge=.32,role='impact'})
  end
 end)
 chain(w,'onAttackReleased',function(a,c,r)
  local p=self:profile(c.key)
  if p then self:release(a,c,p)end
 end)
 chain(w,'onProjectileSpawned',function(a,c,r,shot)
  local p=self:profile(c.key)
  if p and not p.channel then
   local name=(r.borrowedFrom or c.key):match(':MOVE_(.+)$')
   if shot and (shot.shot or 1)>1 and name=='BARRAGE' then
    audio:cue(p.release,a,{gain=p.release_gain*.72,pitch=comboPitches.BARRAGE[shot.shot],maxAge=.18,role='release'})
   elseif shot and (shot.shot or 1)>1 and name=='SPIKE_CANNON' then
    audio:cue(p.release,a,{gain=p.release_gain,pitch=shot.shot==2 and 1.48 or .95,maxAge=.32,role='release'})
   else self:release(a,c,p) end
  end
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
 chain(w,'afterHit',function(a,b,r,c,damage,shot)if damage>0 then self:impact(a,b,r,c,shot)end end)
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
  local pitch=callPitches[name]
  -- The release callback runs before the charges are spent.
  if name=='STOCKPILE' then pitch=.94+.24*(a.stockpile or 0)
  elseif name=='SPIT_UP' then pitch=1.4-.2*(a.stockpile or 0)
  elseif name=='SWALLOW' then pitch=1+.1*(a.stockpile or 0) end
  if name=='BELLY_DRUM' then
   self.drums[a]={start=self.s.world.time,battler=a.battler,clip=p.release,beat=1}
  end
  self.audio:cue(p.release,c.supportRecipient or a,{gain=p.release_gain,pitch=pitch,maxAge=p.channel and .20 or 1.2,role='release'})
 end
end
function Auto:impact(a,b,r,c,shot)
 local p=self:profile(c.key);if not p or not p.impact then return end
 local st=self:state(c);local now=self.s.world.time
 -- A damaging hit followed by its status notification is one sound. Long
 -- fields/channels cannot fill the voice budget with every simulation tick.
 local interval=p.channel and .32 or .12
 if now<(st.hits[b.id]or -math.huge)+interval then return end
 st.hits[b.id]=now
 local pitch
 if r and r.move_type=="WATER" then
  local name=(r.borrowedFrom or r.id):match(":MOVE_(.+)$")
  if name=="CRABHAMMER" then pitch=.74 elseif name=="CLAMP" then pitch=1.08 end
 elseif r and r.move_type=="DRAGON" then
  local name=(r.borrowedFrom or r.id):match(":MOVE_(.+)$")
  pitch=name=="OUTRAGE" and outragePitches[(c.pulse or 0)+1] or dragonPitches[name]
 elseif r and r.move_type=="NORMAL" then
  local name=(r.borrowedFrom or r.id):match(":MOVE_(.+)$")
  -- One detonation regardless of how many targets the blast reaches.
  if name=="EXPLOSION" or name=="SELFDESTRUCT" then return end
  local pitches=comboPitches[name]
  local beat=(name=="SPIKE_CANNON" or name=="BARRAGE") and shot or (c.pulse or 0)+1
  pitch=pitches and pitches[beat] or replyPitches[name]
  if name=='SPIT_UP' then pitch=1.48-.24*(c.stockCount or 1) end
  if c.megaCharge then pitch=1.18-.44*c.megaCharge end
 elseif r and r.move_type=="FIGHTING" then
  local name=(r.borrowedFrom or r.id):match(":MOVE_(.+)$")
  -- The guard and the thrown fighter's landing have separate casts.
  if name=="VITAL_THROW" and not c.vitalThrowDistance then return end
  local pitches=strikePitches[name]
  if pitches then pitch=pitches[(c.pulse or 0)+1] end
  if name=="REVENGE" and c.mistyNativePower==120 then pitch=.76 end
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
   and not(self.s.transfer and self.s.transfer.mode=='recall'and self.s.transfer.members[a])
 end
 -- The first beat plays on release. Use combat time for the remaining
 -- two so pausing or a hit stop holds the sound and ripples together.
 for a,d in pairs(self.drums)do
  if not valid(a) or a.battler~=d.battler then self.drums[a]=nil
  elseif w.time-d.start>=.145*d.beat then
   audio:cue(d.clip,a,{gain=.21,pitch=d.beat==1 and .97 or .78,maxAge=.34,role='release'})
   if d.beat==2 then self.drums[a]=nil else d.beat=2 end
  end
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
