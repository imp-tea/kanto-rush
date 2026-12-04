-- Native FireRed sound recipes rendered once, then shared by independent
-- Sources. Never call playSe: that API replaces the GBA music-player slot.
local Audio=require('src.core.game3.audio')
local Player=require('src.core.game3.m4a_player')
local Pokemon=require('src.core.game3.pokemon')
local Mix=require('src.core.game3.m4a_mix')
local Sample=require('src.core.game3.m4a_sample')
local Warm=require('src.core.game3.warm')
-- Another ~3 dB over the previous buffers, with a smooth peak ceiling.
-- Retain per-cue balance and the user's SFX setting, without hard clipping.
local Bank={sampleGain=2.8,clips={},cryDefinitions={},raw={},rawOrder={},definitions={
 shiny_appearance={id=require('src.core.game3.se_ids').SE_SHINY},
 scratch_swing={id=148,from=0,to=.13},
 scratch_hit={id=148},
 ember_launch={id=144},ember_hit={id=137},
 flame_start={id=139,from=0,to=.20},
 flame_loop={id=139,from=.16,to=.48,loop=true},
 flame_end={id=139,from=.35,to=.52},
 hydro_charge={id=157,from=.12,to=.38,loop=true},
 hydro_ready={id=157,from=0,to=.13},
 hydro_release={id=157},hydro_hit={id=157,from=.36,to=.55},
 wave_launch={id=131},wave_hit={id=112,from=0,to=.28},
}}
local pilotNames={};for name in pairs(Bank.definitions)do pilotNames[#pilotNames+1]=name end
function Bank.configure(definitions)
 for name,def in pairs(definitions or {})do Bank.definitions[name]=def end
end
function Bank.cryName(species,mode)
 local name=('cry_%03d_%d'):format(species,mode or 0)
 Bank.cryDefinitions[name]={species=species,cryMode=mode or 0}
 return name
end
local function reset()
 if Bank.pack==Audio._pack then return end
 for _,clip in pairs(Bank.clips)do clip.source:release()end
 Bank.pack=Audio._pack;Bank.clips={};Bank.raw={};Bank.rawOrder={}
end
local function build(name)
 reset()
 if Bank.clips[name]then return Bank.clips[name]end
 if not Audio.isReady()then return nil end
 local def=assert(Bank.definitions[name]or Bank.cryDefinitions[name],name)
 if def.species then
  -- Same sample and cry-mode renderer as the stock battle, but our own
  -- immutable mono buffer lets the voice pool own pan, pause and cleanup.
  local slot=Player.startCry(Audio._pack,Pokemon.speciesFromNational(def.species),{pitch=1})
  local index=slot and slot.info and slot.info.cryIndex
  local cry=index and Audio._pack.index.cries[index]
  local meta=cry and Audio._pack.samples[cry.sampleId]
  local pcm=meta and Sample.loadPcm(Audio._pack.samplesBin,meta)
  if not pcm then return nil end
  local cfg=Audio.config()
  local params=Sample.cryParams(def.cryMode,cfg.cryDefaultVolume,cfg.cryModeOverrides)
  local sd=Sample.renderCry(pcm,Mix.waveRate(meta.freq),params,{outRate=Mix.SAMPLE_RATE,mono=true})
  if not sd then return nil end
  local clip={source=love.audio.newSource(sd,'static'),data=sd,
   duration=sd:getDuration(),loop=false,species=def.species,cryMode=def.cryMode}
  Bank.clips[name]=clip
  return clip
 end
 local raw=Bank.raw[def.id]
 if not raw then
  local slot={voices={}}
  if not Player.start(Audio._pack,Audio._cache,slot,def.id,{forceSeq=true})then return nil end
  local l,r=Player.bakeSlot(slot,{raw=true,maxSec=4,stopOnGoto=true})
  raw={l=l,r=r};Bank.raw[def.id]=raw
  Bank.rawOrder[#Bank.rawOrder+1]=def.id
  if #Bank.rawOrder>4 then Bank.raw[table.remove(Bank.rawOrder,1)]=nil end
 end
 local rate=Mix.SAMPLE_RATE
 -- Strip the renderer's silent release padding before choosing a tail/loop.
 local last=#raw.l
 while last>1 and math.abs(raw.l[last]or 0)+math.abs(raw.r[last]or 0)<.0001 do last=last-1 end
 local first=math.min(last-1,math.floor((def.from or 0)*rate))
 if def.tail then first=math.max(0,last-math.floor(def.tail*rate))end
 local finish=math.min(last,def.to and math.floor(def.to*rate)or last)
 if def.autoLoop then
  -- Approximate sustained variants use the strongest quarter-second after
  -- the onset, not a fixed slice that may land in a silent native release.
  local width=math.min(last,math.floor(rate*.3));local best,bestAt=-1,0
  for at=math.min(math.floor(rate*.08),math.max(0,last-width)),math.max(0,last-width),math.max(1,math.floor(rate*.025))do
   local energy=0
   for i=at+1,at+width,16 do local v=((raw.l[i]or 0)+(raw.r[i]or 0))*.5;energy=energy+v*v end
   if energy>best then best,bestAt=energy,at end
  end
  first,finish=bestAt,bestAt+width
 end
 local n=math.max(1,finish-first)
 local samples={}
 for i=1,n do samples[i]=((raw.l[first+i]or 0)+(raw.r[first+i]or 0))*.5 end
 if def.loop then
  -- Overlap the end with the beginning, so the loop never repeats the onset
  -- or jumps between unrelated waveform values at its boundary.
  local fade=math.min(math.floor(rate*.025),math.floor(n/4))
  for i=1,fade do
   local t=i/fade
   samples[n-fade+i]=samples[n-fade+i]*(1-t)+samples[i]*t
  end
  local loop={};for i=fade+1,n do loop[#loop+1]=samples[i]end
  samples=loop;n=#samples
 else
  local fadeIn=math.min(math.floor(rate*.002),n)
  local fadeOut=math.min(math.floor(rate*.008),n)
  for i=1,n do samples[i]=samples[i]*math.min(1,(i-1)/math.max(1,fadeIn),(n-i)/math.max(1,fadeOut))end
 end
 local sd=love.sound.newSoundData(n,rate,16,1)
 local peak,energy=0,0
 for i=1,n do
  local v=samples[i]*Bank.sampleGain
  local magnitude=math.abs(v)
  if magnitude>.75 then v=(v<0 and -1 or 1)*(.75+.2*(1-math.exp(-(magnitude-.75)/.2)))end
  sd:setSample(i-1,v);peak=math.max(peak,math.abs(v));energy=energy+v*v
  if i%4096==0 then Warm.yield()end
 end
 local clip={source=love.audio.newSource(sd,'static'),data=sd,duration=n/rate,
  loop=def.loop or false,peak=peak,rms=math.sqrt(energy/n),nativeId=def.id}
 Bank.clips[name]=clip
 return clip
end
function Bank.prewarm(names)
 reset()
 for _,name in ipairs(names or pilotNames)do
  if not Bank.clips[name]then Warm.add('kanto-audio:'..name,function()build(name)end,4)end
 end
end
function Bank.get(name)
 reset();Warm.flush('kanto-audio:'..name)
 return Bank.clips[name]or build(name)
end
return Bank
