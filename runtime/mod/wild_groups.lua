-- Stable IDs: player 1, wild actors 2..4. Selecting a target never swaps actors.
return function(S,ground,AI,policy,library)
 local Encounters=require('src.core.game3.encounters')
 local Pokemon=require('src.core.game3.pokemon')
 local Rng=require('src.core.game3.rng')
 local Dex=require('src.core.game3.dex')
 local Audio=require('src.core.game3.audio')
 local Song=require('src.core.game3.song_ids')
 local G={}
 function G.chances(lead,maximum)
  local over=math.min(20,math.max(0,lead-maximum))
  -- Keep the first five levels gentle, then accelerate to 35% / 10% at +20.
  local boost=(math.max(0,over-5)/15)^2
  return (.10+over*.01)+.05*boost,(.01+over*.001)+.07*boost
 end
 function G.rows(game,enc,lead)
  local rows={enc.foe}
  if enc.trainerId or enc.dojo or enc.singleWild or enc.foe.roamer or enc.foe.wildScripted then return rows end
  local Player=require('src.core.game3.player')
  local wet=ground.waterCell(Player.cellX,Player.cellY)
  local pool=enc.foe.wildPool
  local area=pool or Encounters._h.area_for(game.session.map,wet and 'water'or 'land')
  if not area or not area.slots or #area.slots==0 then return rows end
  local weights=pool and pool.weights or policy.activeWeights({
    slots=area.slots,weights=wet and Encounters._h.WATER_WEIGHTS or Encounters._h.LAND_WEIGHTS
  },game.session)
  local maxLevel=0
  for i,e in ipairs(area.slots)do
   if (weights[i]or 1)>0 then maxLevel=math.max(maxLevel,e.maxLevel or e.level or e[2]or 1) end
  end
  if maxLevel==0 then return rows end
  local two,three=G.chances(lead.level,maxLevel)
  local roll=Rng.Random()/65536
  local count=roll<three and 3 or roll<three+two and 2 or 1
  -- Deterministic QA injection on the ephemeral bridge encounter, never a save option.
  if enc.wildGroupSize then count=math.max(1,math.min(3,enc.wildGroupSize))end
  for i=2,count do
   local e=pool and policy.frequency.pick(game.session,pool,function()return Rng.Random()/65536 end)
     or Encounters._h.pick_slot(area.slots,weights)
   local species=e and(e.species or e[1]);local dex=species and Pokemon.national(species)
   if dex and policy.wildAllowed(game.session.map,dex,game.session)and library.bodies[tostring(dex)]then
    local level=Encounters._h.level_of(e)
    if Encounters._h.wild_level_allowed_by_repel(level)then rows[#rows+1]={species=species,level=level,item=e.item}end
   end
  end
  return rows
 end
 function G.selected(s)return s.world.actors[s.targetId or 2]end
 function G.select(s,id,lock)
  local a=s.world.actors[id];if not S.hostile(s.world.actors[1],a) then return end
  s.targetId=id;s.enemySlot=a.groupSlot or s.enemySlot or 1;s.foe=s.opponents[s.enemySlot]
  s.enemyName=library.bodies[tostring(a.species)].name;s.enemyLevel=s.foe.level
  s.brain=s.brains and s.brains[id]or s.brain
  local player=s.world.actors[1]
  if player.selectedTarget~=id then player.suspendedLock=nil;player.phaseLock=nil end
  player.selectedTarget=id
  if lock or player.lockTarget then player.lockTarget=S.trackable(a)and id or nil end
  if lock then s.reacquireTarget=not player.lockTarget or nil end
 end
 function G.cycle(s)
  local w=s.world;local current=s.targetId or 2
  for step=1,#w.actors-1 do
   local id=2+(current-2+step)%(#w.actors-1);local a=w.actors[id]
   if S.hostile(w.actors[1],a) and a.hp>0 and not a.withdrawn then G.select(s,id,true);return true end
  end
  return false
 end
 -- A send-out starts locked to the selected opponent. A recalled actor may
 -- still carry a suspended lock from a different turn on the field.
 function G.lockOnSendOut(s)
  local w=s.world;local player=w.actors[1]
  player.lockTarget,player.suspendedLock,player.phaseLock=nil,nil,nil
  s.reacquireTarget=nil
  local foe=G.selected(s)
  if not S.hostile(player,foe) or foe.hp<=0 or foe.withdrawn then
   foe=nil
   for i=2,#w.actors do
    local other=w.actors[i]
    if S.hostile(player,other) and other.hp>0 and not other.withdrawn then
     foe=foe or other
     if S.trackable(other) then foe=other;break end
    end
   end
  end
  if not foe then return end
  G.select(s,foe.id,true)
  player.lockTarget=foe.id
  S.faceTarget(w,player)
  s.reacquireTarget=not player.lockTarget and not player.suspendedLock or nil
 end
 -- The editor already checked every footprint. Keep the lead and first foe
 -- in their usual slots, with active allies separate from both reserve lists.
 function G.stageLab(s,bind)
  local w,lab=s.world,s.lab
  w.target=function(a)return S.target(w,a)end
  s.targetId=2
  s.group=#s.opponents>1 or #lab.allies>0
  s.brains={}
  local function deploy(mon,id,team,slot)
   local a=w.actors[id]
   if not a then
    a=S.new(library).actors[2]
    a.id,a.team=id,team
    bind(s,a,mon)
    w.actors[id]=a
   end
   a.team,a.groupSlot,a.labMon=team,slot,mon
   if mon==lab.empty then
    w.practice=true
    a.withdrawn,a.hp,a.moves,a.x,a.y=true,0,{},-w.w,-w.h
   else
    local f=lab.settings[mon]
    a.x,a.y,a.labSkill=f.x,f.y,f.skill
    a.facing=team==1 and 2 or 6
   end
   if id~=1 then
    local brain=AI.new(a,w.time,nil,s.leaderTuning)
    -- Spread the 20 Hz observations across the six simulation ticks.
    if #lab.fighters>4 then brain.nextObserve=w.time+(id-2)%6/120 end
    s.brains[id]=brain
   end
  end
  deploy(s.mon,1,1)
  for slot,mon in ipairs(s.opponents)do deploy(mon,slot+1,2,slot) end
  for _,mon in ipairs(lab.allies)do deploy(mon,#w.actors+1,1) end
  if not w.practice then G.select(s,2,false) end
 end
 function G.attach(s,bind)
  local w=s.world
  s.targetId=2;w.target=function(a)return S.target(w,a)end
  for _,a in ipairs(w.actors)do a.team=a.id==1 and 1 or 2 end
  if s.trainerId and not s.pairTrainers or s.dojo and not s.dojoGroup then return end
  w.actors[2].groupSlot=1
  local kept={s.opponents[1]}
  for slot=2,#s.opponents do
   local b=S.new(library).actors[2];b.id=#w.actors+1;b.team=2;b.groupSlot=#kept+1
   bind(s,b,s.opponents[slot])
   local lead=w.actors[2]
   b.x,b.y=lead.x+(slot==2 and -32 or 32),lead.y+16
   local placed
   if s.dojoGroup then
    placed=ground.placeReplacement(s.ground,w,b,w.actors[1],S)
    if not placed then return false end
    b.cooldowns={};b.facing=S.facing(w.actors[1].x-b.x,w.actors[1].y-b.y)
   elseif s.pairTrainers then
    b.fieldTrainer=s.pairTrainers[slot]
    placed=ground.placeSendOut(s.ground,w,b,b.fieldTrainer,w.actors[1],S)
    if not placed then return false end
    b.facing=S.facing(w.actors[1].x-b.x,w.actors[1].y-b.y)
   else placed=ground.placeWild(s.ground,w,b,S) end
   if placed then
    kept[#kept+1]=s.opponents[slot];w.actors[#w.actors+1]=b
   end
  end
  s.opponents=kept
  if #kept<2 then return end
  s.group=true;s.brains={};s.groupParticipants={};s.groupResolved={}
  for i=2,#w.actors do
   local a=w.actors[i];s.brains[i]=AI.new(a,w.time,nil,s.leaderTuning)
   if s.pairTrainers and i==3 then s.brains[i].nextDecision=w.time+.65 end
   s.groupParticipants[i]={[s.slot]=true}
   Dex.registerEncounter(s.game.session.dex,kept[a.groupSlot].species,s.game.session)
  end
  G.select(s,2,false)
 end
 function G.sync(s)
  if not s.group then return end
  for i=2,#s.world.actors do local a=s.world.actors[i]
   if a.labMon then a.labMon.hp=a.hp
   else
    s.opponents[a.groupSlot].hp=a.hp
    if a.hp>0 and not a.withdrawn then s.groupParticipants[i][s.slot]=true end
   end
  end
 end
 function G.inputs(s,player)
  local inputs={[1]=player}
  for i=2,#s.world.actors do
   local actor=s.world.actors[i]
   -- An absent input also skips terrain-avoidance steering for practice targets.
   if actor.labSkill~='passive' and not (s.lab and s.world.practice) then
    inputs[i]=AI.input(s,actor,s.brains and s.brains[i]or s.brain)
   end
  end
  return inputs
 end
 function G.intro(s)
  if not s.group then return false end
  if s.audio:cryPlaying()then return true end
  local nextId=s.introCryNext or 3;local a=s.world.actors[nextId]
  if a then s.introCryNext=nextId+1;s.audio:cry(a,'encounter');return true end
  return false
 end
 function G.living(s)
  local count=0;for i=2,#s.world.actors do local a=s.world.actors[i];if S.hostile(s.world.actors[1],a) and a.hp>0 and not a.withdrawn then count=count+1 end end
  return count
 end
 function G.resume(s)
  s.captureCompleted=nil
  s.world.winner=nil;s.endAge=0;s.accumulator=0;s.attack,s.dodge,s.pendingChannel=nil,nil,nil
  local b=G.selected(s)
  if not b or b.hp<=0 or b.withdrawn then G.cycle(s)
  else G.select(s,b.id,true)end
 end
 function G.poll(s,cinematic,award,finish,transfer)
  if s.reacquireTarget then
   for i=2,#s.world.actors do local foe=s.world.actors[i]
    if S.hostile(s.world.actors[1],foe) and not foe.withdrawn and S.trackable(foe)then G.select(s,i,true);break end
   end
  end
  if s.lab then
   local player=s.world.actors[1]
   for _,a in ipairs(s.world.actors)do
    if a.hp<=0 then a.withdrawn=true
    elseif player.hp<=0 and a.team==player.team and (not s.watchedAlly or s.watchedAlly.hp<=0) then
     s.watchedAlly=a
    end
   end
   if s.world.practice then return false end
   local selected=G.selected(s)
   local watched=s.watchedAlly and s.world.actors[s.watchedAlly.selectedTarget]
   if watched and watched.hp>0 and not watched.withdrawn and watched~=selected then
    G.select(s,watched.id,false)
   elseif selected.hp<=0 or selected.withdrawn then G.cycle(s) end
   return false
  end
  if s.rocket then return s.rocket:poll(cinematic,award,finish,transfer)end
  if not s.group or s.world.actors[1].hp<=0 then return false end
  G.sync(s)
  if s.dojoGroup then
   -- The same stable actors and targeting run in the dojo, without rewarding
   -- an isolated sparring KO or entering the story battle's reward sequence.
   for i=2,#s.world.actors do local a=s.world.actors[i]
    if a.hp<=0 and not s.groupResolved[i]then
     s.groupResolved[i]='fainted';a.withdrawn=true
    end
   end
   local selected=G.selected(s)
   if selected.hp<=0 or selected.withdrawn then G.cycle(s)end
   return false
  end
  for i=2,#s.world.actors do local a=s.world.actors[i]
   if a.hp<=0 and not s.groupResolved[i]then
    s.groupResolved[i]='fainted';s.groupHadKO=true
    local saved=s.targetId
    G.select(s,i,false);s.participants=s.groupParticipants[i]
    local rewards=award();s.world.winner=nil
    cinematic.start(s,nil,rewards);s.cut.actor=a
    s.cut.groupFinal=G.living(s)==0
    for j=2,#s.world.actors do if not s.groupResolved[j]then s.cut.groupFinal=false end end
    s.cut.groupContinue=s.pairTrainers and not s.cut.groupFinal
    s.cut.resume=function()
     a.withdrawn=true
     if G.living(s)==0 then
      -- Other simultaneous KOs must each get their own rewards and presentation.
      for j=2,#s.world.actors do if not s.groupResolved[j]then G.resume(s);return end end
      finish(s,'win')
     else
      if s.world.actors[saved].hp>0 then G.select(s,saved,false)end
      G.resume(s)
     end
    end
    return true
   end
  end
  if G.living(s)==0 then finish(s,s.groupHadKO and 'win'or 'catch');return true end
  local selected=G.selected(s);if selected.hp<=0 or selected.withdrawn then G.cycle(s)end
  return false
 end
 function G.caught(s,finish)
  local music=s.ball.battleMusic
  local a=s.ball.actor or G.selected(s)
  s.groupResolved[a.id]='caught';a.caught=true;a.withdrawn=true;a.hp=0;a.attack=nil;a.dodge=nil
  s.ball,s.page,s.pages=nil,nil,nil
  G.sync(s)
  if G.living(s)==0 then
   -- Resolve any foes knocked out before this catch before leaving the field.
   local pending=false;for i=2,#s.world.actors do if not s.groupResolved[i]then pending=true end end
   if not pending then finish(s,s.groupHadKO and 'win'or 'catch');return end
  end
  Audio.playSong(music and music.id or Audio.role('battleWild') or Song.MUS_VS_WILD,{bookmark=music})
  if s.resumeCapture then s.resumeCapture(function()G.resume(s)end)else G.resume(s)end
 end
 return G
end
