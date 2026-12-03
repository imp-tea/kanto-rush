-- Each voice owns its playback cursor, pitch, pan, gain and lifetime. The
-- bank's immutable buffer is shared; no native UI/music player is displaced.
local Pool={};Pool.__index=Pool
local function clamp(v,lo,hi)return math.max(lo,math.min(hi,v))end
function Pool.new(bank,master,limit,gain)
 return setmetatable({bank=bank,master=master,gain=gain or 1,limit=limit or 16,voices={},serial=0,
  paused=false,loopsPaused=false,stats={played=0,dropped=0,stolen=0,peak=0}},Pool)
end
function Pool:remove(v)
 if v.dead then return end
 v.dead=true;v.source:stop();v.source:release()
 for i=#self.voices,1,-1 do if self.voices[i]==v then table.remove(self.voices,i);break end end
end
function Pool:play(name,opts)
 opts=opts or {}
 local clip=self.bank.get(name);if not clip then return nil end
 local priority=opts.priority or (clip.loop and 3 or 2)
 if #self.voices>=self.limit then
  local oldest
  for _,v in ipairs(self.voices)do
   if not v.loop and v.priority<=priority and(not oldest or v.priority<oldest.priority)then oldest=v end
  end
  if not oldest then self.stats.dropped=self.stats.dropped+1;return nil end
  self:remove(oldest);self.stats.stolen=self.stats.stolen+1
 end
 self.serial=self.serial+1
 local src=clip.source:clone()
 src:setLooping(clip.loop);src:setRelative(true);src:setRolloff(0)
 local v={source=src,name=name,id=self.serial,loop=clip.loop,priority=priority,
  gain=opts.gain or 1,pitch=opts.pitch or 1,pan=opts.pan or 0,age=0,
  fadeIn=opts.fadeIn or (clip.loop and .025 or 0),position=opts.position,maxAge=opts.maxAge,
  paused=self.paused or(clip.loop and self.loopsPaused)}
 self.voices[#self.voices+1]=v
 self:apply(v)
 if not v.paused then src:play();v.started=true end
 self.stats.played=self.stats.played+1;self.stats.peak=math.max(self.stats.peak,#self.voices)
 return v
end
function Pool:apply(v)
 local pan=clamp(v.pan,-.85,.85)
 v.source:setPosition(pan,0,-math.sqrt(1-pan*pan))
 v.source:setPitch(clamp(v.pitch,.25,3))
 local fade=v.fade and math.max(0,1-v.fade.age/v.fade.duration)or 1
 if v.fadeIn>0 then fade=fade*math.min(1,v.age/v.fadeIn)end
 -- Boost quiet cues at playback, without overdriving the sample buffer.
 -- Cap before fades/user volume so neither fade timing nor the SFX slider
 -- gets flattened by the louder mix. A half-volume setting stays half volume.
 local level=clamp(v.gain*self.gain,0,1)
 v.source:setVolume(level*fade*clamp(self.master and self.master()or 1,0,1))
end
function Pool:stop(v,seconds)
 if not v or v.dead then return end
 if not seconds or seconds<=0 or v.paused then self:remove(v)
 elseif not v.fade then v.fade={age=0,duration=seconds}end
end
function Pool:update(dt,paused,loopsPaused)
 self.paused=paused==true;self.loopsPaused=loopsPaused==true
 for i=#self.voices,1,-1 do
  local v=self.voices[i]
  local hold=self.paused or(v.loop and self.loopsPaused)
  if not v.paused and v.started and not v.source:isPlaying()then self:remove(v)end
  if not v.dead and hold~=v.paused then
   v.paused=hold
   if hold then v.source:pause()else v.source:play();v.started=true end
  end
  if not v.dead and not hold then
   v.age=v.age+dt
   if v.maxAge and v.age>=v.maxAge then self:stop(v,.06)end
   if v.fade then v.fade.age=v.fade.age+dt end
   if v.fade and v.fade.age>=v.fade.duration or not v.source:isPlaying()then self:remove(v)end
  end
  if not v.dead then self:apply(v)end
 end
end
function Pool:close()
 for i=#self.voices,1,-1 do self:remove(self.voices[i])end
end
return Pool
