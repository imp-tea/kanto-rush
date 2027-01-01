-- The host chooses a trainer from this chapter. Only the trainer ID and
-- optional shuffled species cross the link. Both games rebuild the rest.
local Flags=require("src.core.game3.scripting.flags")
local Space=require("src.core.game3.scripting.space")
local Trainers=require("src.core.game3.scripting.trainers")
local Story=require("src.core.game3.constants.firered.flags").byName
local Vars=require("src.core.game3.constants.firered.vars").byName
local Items=require("src.core.game3.constants.firered.items").byName
local Bag=require("src.core.game3.bag")
local Pokemon=require("src.core.game3.pokemon")
local Fame=require("src.core.game3.fame_checker")
local chapter=...
-- Six bytes of defeated trainer bits in fixed chapter order. The three
-- Cerulean rival variants share a bit and the host picks the starter.
local posts={
  {7,102,103,104,531,532},{10,142,414},{11,89,90,105,106,107,116,117,118},
  {13,91,108,109,120,121,169,181},{15,170,351,352,353,354},
  {16,332,355},{18,92,110,122,123,143,144,356},{19,93,94,95,125,153,182,183,184,471},
  {17,150,234,415},
}
local ids,areas={},{}
for _,group in ipairs(posts) do
  for i=2,#group do ids[#ids+1]=group[i];areas[group[i]]=group[1] end
end
local function rival(id) return id>=332 and id<=334 end
local lines={
  [102]={"Two of you? Good thing I brought","two bug Pokemon!","You got past both my bugs!"},
  [103]={"My team has a third Pokemon","waiting in the wings!","You kept up with all three!"},
  [104]={"One last battle before you","leave the forest!","You made it through!"},
  [531]={"Let's see whose Pokemon","are quicker!","That was fast!"},
  [532]={"Evolution can change everything.","Watch my team in action!","Time for more training!"},
  [142]={"Think you can take on BROCK?","Show me your teamwork first!","Give BROCK your best shot!"},
  [414]={"I'm BROCK, Pewter's Gym Leader.","Can you break my defense?","You earned the Boulder Badge!"},
}
lines[170]={"Hey! I found these fossils.","Battle me for first pick!","Choose a fossil up ahead!"}
lines[332]={"Heading for Nugget Bridge?","Let's see how far you've come!","You're ready for the bridge!"}
lines[355]={"That TM? I found it here!","You want it back? Fight me!","Fine! Keep the TM!"}
lines[356]={"Five wins! You've earned a prize.","Now face Team Rocket!","Keep the Nugget!"}
lines[415]={"I'm Misty! You've come a long","way. Can you beat my team?","You earned the Cascade Badge!"}
local T={story=chapter}

function T.snapshot()
  local state=chapter.state()
  local bytes={state}
  local mask=0
  for i,id in ipairs(ids) do
    local tid=id==332 and 334-tonumber(state:sub(3),16) or id
    if Flags.isTrainerDefeated(Space.store,tid) or chapter.cleared(id) then mask=mask+2^((i-1)%8) end
    if i%8==0 then bytes[#bytes+1]=("%02x"):format(mask);mask=0 end
  end
  return table.concat(bytes)
end

function T.populate(w,game,wire,encounters)
  w.trainers={}
  chapter.read(w,wire)
  for _,area in ipairs(w.areas) do area.trainers={} end
  for i,base in ipairs(ids) do
    local offset=5+2*math.floor((i-1)/8)
    local beaten=math.floor(tonumber(wire:sub(offset,offset+1),16)/2^((i-1)%8))%2==1
    local id=base==332 and w.rival or base
    local area=w.areas[areas[base]]
    local npc=assert(game.data.maps[area.id].objects[encounters.trainers[area.id][id]])
    local info=Trainers.get(id)
    local facing=npc.range:lower()
    local n={id=id,area=area,x=npc.x,y=npc.y,face=facing,sight=npc.sight,
      sprite=npc.graphicsId,name=rival(id) and "RIVAL" or info.className.." "..info.name,
      lines=lines[base] or {"You two look ready for a fight.","Let's battle together!","You beat my team!"},
      beaten=beaten or w.rocketsGone and id>=351 and id<=354}
    if facing=="any_dir" or facing=="up_down" then n.turn=facing;n.face="down" end
    if rival(id) then n.y=5 end
    w.trainers[id]=n
    if not (n.beaten and (rival(id) or id==355 or id==356 or w.rocketsGone and id>=351 and id<=354)) then
      area.trainers[#area.trainers+1]=n
    end
  end
end

function T.retire(w,id)
  local n=w.trainers[id]
  n.beaten=true
  if id==414 then w.trainers[142].beaten=true end
  if id==415 then w.trainers[150].beaten=true;w.trainers[234].beaten=true end
  if rival(id) or id==355 or id==356 then
    for j,v in ipairs(n.area.trainers) do if v==n then table.remove(n.area.trainers,j);break end end
  end
end

function T.encode(session,id)
  local plan=session.modData.kantoTrainerTeams
  local team=plan and plan.teams[tostring(id)] or {}
  if id==415 and #team==2 then
    team={}
    for i,mon in ipairs(Trainers.foeFromId(id).party) do team[i]=mon.species end
  end
  local starter=0
  if rival(id) and session.modData.kantoStarters then
    local native=Trainers.get(id).party
    starter=require("kanto_starters").rival(session.modData.kantoStarters,native[#native].species)
  end
  return ("%03x%02x%02x%02x%02x%02x"):format(id,team[1] or 0,team[2] or 0,team[3] or 0,team[4] or 0,starter)
end

function T.decode(w,data)
  local id=tonumber(data:sub(1,3),16)
  local npc=w.trainers[id]
  if not npc or npc.area~=w.area or npc.beaten or #data~=13 then return end
  if id==355 and not w.ticket then return end
  if id==356 then
    for _,tid in ipairs({110,123,92,122,144}) do if not w.trainers[tid].beaten then return end end
  end
  local count=#Trainers.get(id).party+((id==414 or id==415) and 1 or 0)
  local starter=tonumber(data:sub(12,13),16)
  if not starter or starter>251 or starter~=0 and not rival(id) then return end
  local species={}
  for slot=1,4 do
    local v=tonumber(data:sub(2*slot+2,2*slot+3),16)
    if not v or v>251 or (slot>count and v~=0) then return end
    if v>0 then species[slot]=v end
  end
  for slot=1,count do if (species[slot]~=nil)~=(species[1]~=nil) then return end end
  return {id=id,species=species,wire=data,npc=npc,starter=starter}
end

function T.roster(info,api,seed,hostParty)
  local id,rows=info.id,{}
  local trainer=Trainers.get(id)
  if info.rows then
    -- Shadow and confirmed simulations must own different combat copies.
    for slot,row in ipairs(info.rows) do
      local clone={}
      for k,v in pairs(row) do
        if type(v)=="table" then
          clone[k]={}
          for i,value in pairs(v) do clone[k][i]=value end
        else clone[k]=v end
      end
      rows[slot]=clone
    end
  else
    -- foeFromId applies the local randomizer, which may belong to the guest.
    for slot,row in ipairs(trainer.party) do
      local iv=tonumber(row.iv) or math.floor((row.rawIv or 0)*31/255)
      rows[slot]={species=row.species,level=row.level,iv=iv,rawIv=row.rawIv,
        moves=row.moves,heldItem=row.heldItem,trainerId=id,
        ivs={hp=iv,atk=iv,def=iv,spa=iv,spd=iv,spe=iv}}
    end
    if info.starter and info.starter>0 then
      local ace=rows[#rows]
      ace.kantoOriginalStarter,ace.species,ace.moves=ace.species,info.starter,nil
    end
    if info.species[1] then
      rows=api.trainerTeams.party({teams={[tostring(id)]=info.species}},rows,id)
    end
    -- Route walks reconstruct the team here. Full Story already sent
    -- the scaled rows from the host, before the shared co-op bonuses.
    rows=api.leaders.battleParty(id,rows,hostParty or {},api.leaders.aiSkill(id,trainer.class))
  end
  local class=trainer and trainer.class
  local levels,hp=1,105
  if class==87 or class==90 then levels,hp=3,125
  elseif class==84 or class==83 then levels,hp=2,125
  elseif class==81 or class==89 then levels,hp=2,115
  elseif #rows==1 then levels,hp=2,150 end
  for slot,mon in ipairs(rows) do
    mon.level,mon.fieldTrainerSlot=math.min(100,mon.level+levels),slot
    mon.personality,mon.item=seed+slot+2,mon.heldItem or 0
    Pokemon.applyStats(mon)
    mon.maxHp=math.ceil(mon.maxHp*hp/100)
    mon.hp=mon.maxHp
    mon.unionMoves=api.trainerMoves({trainerId=id,trainerTower=info.tower},mon)
  end
  return rows,api.leaders.tuning(id,class)
end

function T.victory(game,id,say)
  assert(areas[id] or rival(id))
  local store,session=Space.store,game.session
  Flags.setTrainerDefeated(store,nil,id,true)
  if id==414 then
    -- Pewter Gym's post-battle script. Never run the live map VM inside
    -- the clerk's conversation. Leave the TM claim open if the Bag is full.
    Flags.setFlag(store,nil,Story.FLAG_DEFEATED_BROCK,true)
    Flags.setBadge(store,1,true)
    Flags.setVar(store,nil,Vars.VAR_MAP_SCENE_PEWTER_CITY,1)
    Flags.setFlag(store,nil,Story.FLAG_HIDE_PEWTER_CITY_GYM_GUIDE,true)
    Flags.setFlag(store,nil,Story.FLAG_HIDE_PEWTER_CITY_RUNNING_SHOES_GUY,false)
    Flags.setFlag(store,nil,Story.FLAG_WORLD_MAP_PEWTER_CITY,true)
    -- The native badge script retires Liam even if the player walked
    -- around his sight line (the first Gym's settrainerflag subroutine).
    Flags.setTrainerDefeated(store,nil,142,true)
    Fame.setFlavorText(2,1,session)
    if not Flags.getFlag(store,nil,Story.FLAG_GOT_TM39_FROM_BROCK) then
      if Bag.add(session.bag,Items.ITEM_TM39,1) then
        Flags.setFlag(store,nil,Story.FLAG_GOT_TM39_FROM_BROCK,true)
        say("You received TM39 Rock Tomb!")
      else say("Bag full. Visit BROCK in solo play for TM39.") end
    end
  end
  chapter.victory(game,id,say)
  Space.persistSession(nil,game)
end

function T.after(id,host)
  if id==414 and not host then return "BROCK awarded the host the Boulder Badge!" end
  if id==415 and not host then return "Misty awarded the host the Cascade Badge!" end
  if id==170 and not host then return "The host gets first pick of the fossils!" end
  if rival(id) then return lines[332][3] end
  return lines[id] and lines[id][3] or Trainers.get(id).name.." was defeated!"
end
return T
