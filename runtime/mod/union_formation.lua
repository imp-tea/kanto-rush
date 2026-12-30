-- A battle descriptor contains the host's finalized opponents, never the
-- party randomizer, quest flags, script pointers or a serialized game object.
local Pokemon=require("src.core.game3.pokemon")
local Trainers=require("src.core.game3.scripting.trainers")
local Player=require("src.core.game3.player")
local Objects=require("src.core.game3.objects")
local Items=require("src.core.game3.items_data")
local conditions=...
local F={conditions=conditions}
local stats={"hp","atk","def","spa","spd","spe"}
local ailments={"SLP","PSN","BRN","FRZ","PAR","TOX"}

-- Keep the encounter in frame and favor open ground near it. Every
-- battlefield cell corresponds to exactly one cell of the original map.
local function court(area,lead)
  local width,height=math.min(12,area.width),math.min(9,area.height)
  local ax=math.max(0,math.min(area.width-1,lead and lead.x/16 or Player.cellX))
  local ay=math.max(0,math.min(area.height-1,lead and lead.y/16 or Player.cellY))
  local tiles,best={},-math.huge
  local ox,oy
  for y=math.max(0,ay-height+1),math.min(ay,area.height-height) do
    for x=math.max(0,ax-width+1),math.min(ax,area.width-width) do
      local score=-3*(math.abs(x+2-ax)+math.abs(y+4-ay))
      for j=y,y+height-1 do
        for i=x,x+width-1 do
          local id=j*256+i
          if not tiles[id] then tiles[id]=area.battleTile(i,j) end
          if tiles[id]>0 then score=score+1 end
        end
      end
      if score>best then best,ox,oy=score,x,y end
    end
  end
  return ox,oy,width,height,tiles
end

function F.encode(w,session,enc,rows,ghost)
  local tid=enc.trainerId
  local npc=enc.npcId and Objects.find(enc.npcId)
  local unique=not tid and (enc.singleWild or enc.foe.roamer or enc.foe.legendary or enc.foe.wildScripted)
  local kind=tid and (enc.trainerTower and 3 or enc.fieldPair and 2 or 1) or
    ghost=="mother" and 6 or unique and (enc.foe.legendary or enc.foe.roamer) and 5 or unique and 4 or 0
  local x,y,width,height,tiles=court(w.area,w.approach and w.approach[w.approach.lead])
  local wet=Player.surfing or enc.foe and enc.foe.wildPool and enc.foe.wildPool.method=="water"
  local options=(session.modData.kantoWildShuffle and 1 or 0)+(wet and 2 or 0)
  local out={("%08x%03x%08x%x%03x%02x%x%02x%02x%02x%x"):format(w.visit,w.index,w.round+1,kind,
    tid or 0,npc and npc.graphicsId or 0,options,x,y,width,height)}
  -- Terrain-dependent moves must see the same floor even when an animated
  -- tile or a puzzle changed between the last pose and this reliable event.
  for j=y,y+height-1 do
    for i=x,x+width-1 do
      out[#out+1]=("%x%02x"):format(tiles[j*256+i],w.area.behaviorAt(i,j) or 0)
    end
  end
  for _,row in ipairs(rows) do
    out[#out+1]=("%02x%02x"):format(Pokemon.national(row.species),row.level)
    if tid then
      local iv=row.iv or row.ivs and row.ivs.hp or math.floor((row.rawIv or 0)*31/255)
      local item=Items.toNumericId(row.heldItem or row.item) or 0
      out[#out+1]=("%02x%03x%x%02x"):format(iv,item,row.kantoTrainerKit or 0,row.kantoOriginalStarter or 0)
      for i=1,4 do out[#out+1]=("%03x"):format(tonumber((row.moves or {})[i]) or 0) end
    else
      local status=0
      for i,code in ipairs(ailments) do
        if conditions.kind(row.status)==conditions.kind(code) then status=i end
      end
      out[#out+1]=("%08x%03x%x%x"):format(row.personality,row.hp,status,Pokemon.isShiny(row) and 1 or 0)
      for _,key in ipairs(stats) do out[#out+1]=("%02x"):format(row.ivs[key]) end
    end
  end
  return table.concat(out)
end

function F.decode(w,data)
  local k=1
  local function read(len)
    local v=tonumber(data:sub(k,k+len-1),16)
    k=k+len
    return v
  end
  if #data<59 or read(8)~=w.visit or read(3)~=w.index or read(8)~=w.round+1 then return end
  local kind,id,sprite,options=read(1),read(3),read(2),read(1)
  local x,y,width,height=read(2),read(2),read(2),read(1)
  if kind>6 or options>3 or width<1 or width>12 or height<1 or height>9
      or not w.area.inside(x+width-1,y+height-1) then return end
  local tiles,terrain,open={},{},false
  if #data-k+1<3*width*height then return end
  for j=y,y+height-1 do
    for i=x,x+width-1 do
      local tile=read(1)
      if tile>2 then return end
      if tile>0 then open=true end
      tiles[j*256+i],terrain[j*256+i]=tile,read(2)
    end
  end
  if not open then return end
  local trainer=kind>=1 and kind<=3
  local count=(#data-k+1)/(trainer and 24 or 29)
  if count%1~=0 or count<1 or count>(trainer and 6 or kind==0 and 2 or 1) then return end
  local info={wire=data,court={x,y,width,height},shuffled=options%2==1,wet=options>=2,species={0,0},
    unique=kind>=4,legendary=kind==5,uncatchable=kind==6,tower=kind==3,pair=kind==2}
  function info.battleTile(i,j) return tiles[j*256+i] end
  function info.behaviorAt(i,j) return terrain[j*256+i] end
  if trainer then
    local def=Trainers.get(id)
    if kind~=3 and (id==0 or not def) or kind==3 and id~=0 then return end
    info.id=id
    info.npc={sprite=sprite,name=kind==3 and "Tower Trainer" or def.name}
    info.rows={}
  elseif id~=0 then return end
  for slot=1,count do
    local dex,level=read(2),read(2)
    if dex<1 or dex>251 or level<1 or level>100 then return end
    if trainer then
      local iv,item,kit,starter=read(2),read(3),read(1),read(2)
      if iv>31 or kit>8 or starter>251 or item>0 and
          (not Items.info(item) or Items.pocketOf(item)=="KEY_ITEMS" or Items.isHm(item)) then return end
      local moves={}
      for i=1,4 do
        local move=read(3)
        if move>354 then return end
        moves[i]=move
      end
      info.rows[slot]={species=Pokemon.speciesFromNational(dex),level=level,heldItem=item,trainerId=id,
        moves=moves,kantoTrainerKit=kit>0 and kit or nil,kantoOriginalStarter=starter>0 and starter or nil,
        ivs={hp=iv,atk=iv,def=iv,spa=iv,spd=iv,spe=iv}}
    else
      local pid,hp,status,shiny=read(8),read(3),read(1),read(1)
      if hp<1 or status>#ailments or shiny>1 then return end
      local ivs={}
      for _,key in ipairs(stats) do
        local iv=read(2)
        if iv>31 then return end
        ivs[key]=iv
      end
      info[slot]={species=dex,level=level,personality=pid,hp=hp,status=ailments[status],isShiny=shiny==1,ivs=ivs}
      info.species[slot]=dex
    end
  end
  return info
end
return F
