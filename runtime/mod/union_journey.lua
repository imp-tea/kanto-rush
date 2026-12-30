-- Only the host leaves the clerk. A visitor renders local map art, plus a
-- bounded snapshot of visible world changes. No remote script or save data.
local Link=require("src.core.game3.link")
local Union=require("src.core.game3.link.union_room")
local Player=require("src.core.game3.player")
local Objects=require("src.core.game3.objects")
local Field=require("src.core.game3.field")
local Flags=require("src.core.game3.scripting.flags")
local Space=require("src.core.game3.scripting.space")
local Visit,Bindings=...
local Audio=require("src.core.game3.audio")
local ModAudio=require("src.core.game3.mod_audio")
local Song=require("src.core.game3.song_ids")
local Trainers=require("src.core.game3.scripting.trainers")
local Summary=require("src.ui.game3.summary_menu")
local Encounters=require("src.core.game3.encounters")
local Sight=require("src.core.game3.trainer_sight")
local Bridge=require("src.core.game3.battle_bridge")
local Hud=require("src.ui.game3.hud")
local Warp=require("src.core.game3.warp")
local F=require("src.core.game3.constants.firered.flags").byName
local faces={"down","up","left","right"}
local directions={down=1,up=2,left=3,right=4}

local function snapshot(w,area,session)
  local flags=(Player.surfing and 1 or Player.biking and 2 or 0)
    +(Flags.getFlag(Space.store,nil,F.FLAG_SYS_B_DASH) and 4 or 0)
  local tiles,actors={},{}
  for _,row in pairs(Field.metatileOverrides[area.id] or {}) do
    if area.inside(row.x,row.y) and #tiles<300 then
      local l=area.layout
      tiles[#tiles+1]=("%02x%02x%04x%02x"):format(row.x,row.y,l:midAt(row.x,row.y),l:collAt(row.x,row.y))
    end
  end
  -- Mirror a step, not a script. An identity survives draw order changes,
  -- and the target is the furthest point the guest may predict.
  area.ids=area.ids or setmetatable({},{__mode="k"})
  local used={}
  for _,o in ipairs(Objects.forDraw()) do
    local sprite,x,y=tonumber(o.graphicsId),o.cellX,o.cellY
    if sprite and sprite>=0 and sprite<=255 and x>=-32 and y>=-32 and x<192 and y<192
        and area.locate(x,y) and #actors<64 then
      local index=not o.foreignMap and o.def and area.services.index(o.def.scriptKey) or 0
      local id=area.ids[o]
      if not id or used[id] then
        repeat area.sequence=((area.sequence or 0)+1)%256 until not used[area.sequence]
        id=area.sequence
        area.ids[o]=id
      end
      used[id]=true
      local move,progress=0,0
      if o.moving and o.targetX and o.targetY then
        local dx,dy=o.targetX-x,o.targetY-y
        if math.abs(dx)+math.abs(dy)==1 then
          move=dx==1 and 4 or dx==-1 and 3 or dy==-1 and 2 or 1
          progress=math.min(15,math.floor(math.abs((o.px or x*16)-x*16)+math.abs((o.py or y*16)-y*16)))
        end
      end
      actors[#actors+1]=("%02x%02x%02x%x%02x%02x%x%x%02x"):format(x+32,y+32,sprite,
        directions[o.facing] or 1,index,id,move+(o.stepFlip and 8 or 0),progress,math.min(255,o.stepFrames or 16))
    end
  end
  local text=w.shared or ""
  if text=="" and area.id=="FR_POKEMON_LEAGUE_HALL_OF_FAME" then
    text="Hall of Fame! Waiting for the host."
  end
  text=text:gsub("é","e"):gsub("É","E"):gsub("’","'"):gsub("[\r\n]"," "):gsub("[^ -~]",""):sub(1,192)
  -- Bound the complete unreliable pose, including dialogue, to the relay limit.
  while 13+#tiles*10+#actors*15+#text*2>4096 do table.remove(tiles) end
  local minute=math.floor((session.modData.kantoTime or 28800)/60)%1440
  return ("%x%03x%02x%03x%04x"):format(flags,#tiles,#actors,minute,w.storyPage or 0)..table.concat(tiles)..table.concat(actors)
    ..love.data.encode("string","hex",text)
end

local function unpackField(w,area,data)
  if #data<13 then return false end
  local function n(i,len) return tonumber(data:sub(i,i+len-1),16) end
  local flags,tiles,actors=n(1,1),n(2,3),n(5,2)
  local minute=n(7,3)
  local ticket=n(10,4)
  local bytes=#data-13-tiles*10-actors*15
  if minute>=1440 or flags>6 or tiles>300 or actors>64 or bytes<0 or bytes>384 or bytes%2~=0 then return false end
  local changes,objects={},{}
  local k=14
  for i=1,tiles do
    local x,y,mid=n(k,2),n(k+2,2),n(k+4,4)
    if not area.inside(x,y) or mid>1023 then return false end
    changes[y*256+x]={mid,n(k+8,2)}
    k=k+10
  end
  local prior,byId=area.byId or {},{}
  for i=1,actors do
    local x,y,face=n(k,2)-32,n(k+2,2)-32,faces[n(k+6,1)]
    local id,code,progress,frames=n(k+9,2),n(k+11,1),n(k+12,1),n(k+13,2)
    local move=code%8
    if not face or not area.locate(x,y) or byId[id] or move>4 then return false end
    local dx,dy=move==3 and -1 or move==4 and 1 or 0,move==1 and 1 or move==2 and -1 or 0
    local prev=prior[id]
    local sprite=n(k+4,2)
    local px,py=x*16+dx*progress,y*16+dy*progress
    if prev and prev.sprite==sprite and math.abs(prev.px-px)+math.abs(prev.py-py)<=32 then
      px,py=prev.px,prev.py
    end
    local obj={x=x,y=y,sprite=sprite,face=face,service=n(k+7,2),px=px,py=py,flip=code>=8,
      tx=(x+dx)*16,ty=(y+dy)*16,speed=16/math.max(1,frames)}
    byId[id],objects[i]=obj,obj
    k=k+15
  end
  local text=love.data.decode("string","hex",data:sub(k))
  if text:find("[^ -~]") then return false end
  area.changes,area.trainers,area.byId=changes,objects,byId
  w.shoes,area.surfing,w.bike=flags>=4,flags%4==1,flags%4==2
  w.light={modData={kantoTime=minute*60}}
  w.storyPage=ticket
  w.dialogue=text~="" and text or nil
  if ticket>0 then w.notice=nil end
  return true
end

return function(game,w,id,motion,loadArea,place,delta)
  local input=game.input
  local keys,indices={},{}
  for key in pairs(game.data.maps) do keys[#keys+1]=key end
  table.sort(keys)
  for i,key in ipairs(keys) do indices[key]=999+i end
  w.journey=true
  w.options=w.host and {"Resume","End adventure"} or {"Resume","Regroup","Bag","Pokémon","End adventure"}
  local function notice(message)
    w.notice,w.untilTime=message,love.timer.getTime()+2
  end
  if not w.host then Visit.guest(game,w,delta,notice) end
  local function areaFor(index)
    if w.index==index then return w.area end
    local key=keys[index-999]
    if not key or key:find("UNION_ROOM") then return end
    local label=key:gsub("^FR_",""):gsub("^SEVII_",""):gsub("_"," ")
    local area=loadArea(game,nil,key,label,not w.host)
    area.services=Visit.catalog(game.data.maps[key])
    return area
  end
  local function enter(index,area,visit,x,y)
    local seam=w.ready and w.area.link(area.id)
    local old=w.host and w.me or w.lastHost
    if seam and math.max(math.abs(old.tx-x-seam.ox),math.abs(old.ty-y-seam.oy))>3 then seam=nil end
    if seam then
      local p=w.host and w.peer or w.me
      local dx,dy=seam.ox,seam.oy
      if area.locate(p.x-dx,p.y-dy) then
        p.x,p.y=p.x-dx,p.y-dy
        p.px,p.py=p.px-dx*16,p.py-dy*16
        if p.tx then p.tx,p.ty=p.tx-dx,p.ty-dy end
      else seam=nil end
    end
    if not w.host then w.interrupt() end
    w.visit,w.area,w.index=visit,area,index
    w.request,w.initiator=nil,nil
    if not seam or not w.host then w.peer={} end
    w.ready,w.grace,w.jump,w.talk=not not seam,12,nil,nil
    w.waiting=love.timer.getTime()
    return seam
  end
  local function regroup(p)
    for _,face in ipairs(faces) do
      local d=delta[face]
      local x,y=p.tx+d[1],p.ty+d[2]
      if w.area.open(x,y) then w.me=place(x,y,p.face);return end
    end
    w.me=place(p.tx,p.ty,p.face)
  end
  local function free()
    return game.phase=="field" and not Field.locked and not Player.moving and not w.menu
      and not Hud.busy() and not Warp.isBusy() and not (Space.vm and Space.vm:isRunning())
  end
  -- A visitor can draw attention but cannot name an opponent, run an
  -- arbitrary interaction, or bypass gates with a remote trainer ID.
  local function guestStep(p,talk)
    local x,y=p.tx,p.ty
    if not w.area.open(x,y) or Objects.blocks(x,y)
        or math.max(math.abs(Player.cellX-x),math.abs(Player.cellY-y))>28 then return end
    local d=delta[p.face]
    for _,eo in ipairs(Objects.forDraw()) do
      if not eo.foreignMap and not eo.moving and Sight.isTrainerType(eo) and Sight.getTrainerId(eo)
          and not Sight.isDefeated(eo,Space.store) and not Sight.blockedByDoubles(eo) then
        local sees=Sight.checkLineOfSight(eo,{cellX=x,cellY=y,currentElevation=w.area.layout:elevAt(x,y)},game)
        if sees or talk and eo.cellX==x+d[1] and eo.cellY==y+d[2] then
          -- The approach normally walks toward Player. Keep the NPC at
          -- its own tile since the visitor isn't a native collision object.
          w.initiator=2
          Sight.engage(game,eo,1,eo.facing)
          return
        end
      end
    end
    if talk or w.grace>0 or not Encounters.terrainAt(x,y) then return end
    if game.allowsFieldWildBattle and not game.allowsFieldWildBattle() then return end
    local roll=Encounters.onStep(w.area.id,nil,{x=x,y=y})
    if roll then
      w.initiator=2
      Bridge.startWild(nil,game,roll,{fieldStep=true})
      if not w.pending then w.initiator=nil end
    end
  end
  local function receive(p)
    if not p or p.walk~=id or p.visit<w.visit or not p.field then return end
    if w.host then
      if p.visit~=w.visit or not p.field:match("^[01][01]%x%x%x%x$") then return end
      if p.area~=w.index then
        local link=w.area.link(keys[p.area-999])
        if not link then return end
        local x,y=p.tx+link.ox,p.ty+link.oy
        local localArea=w.area.locate(x,y)
        if not localArea or localArea.id~=link.map then return end
        p=setmetatable({area=w.index,x=p.x+link.ox,y=p.y+link.oy,tx=x,ty=y},{__index=p})
      end
      if math.max(math.abs(p.tx-w.me.tx),math.abs(p.ty-w.me.ty))>29 then return end
    end
    if p.visit==w.visit and p.area~=w.index then return end
    local area=areaFor(p.area)
    if not area or not area.locate(p.x,p.y) or not area.locate(p.tx,p.ty) then return end
    if not w.host and not (area.inside(p.x,p.y) and area.inside(p.tx,p.ty)) then return end
    if not w.host and p.serial~=w.lastSerial then
      if not unpackField(w,area,p.field) then return end
      local arrived=w.visit<p.visit
      local seamless=arrived and enter(p.area,area,p.visit,p.x,p.y)
      w.lastSerial,w.lastHost=p.serial,p
      if arrived and not seamless or math.max(math.abs(w.me.tx-p.tx),math.abs(w.me.ty-p.ty))>28
          or w.me.frames==0 and not area.walkable(w.me.x,w.me.y) and not area.trainerAt(w.me.x,w.me.y) then
        regroup(p)
      end
    end
    local moved=w.ready and (w.peer.x~=p.tx or w.peer.y~=p.ty)
    w.ready=true
    motion.advance(w.peer,p)
    if w.host then
      local request=p.field:sub(2,2)
      local talk=w.talk and request~=w.talk
      w.talk,w.ack=request,tonumber(p.field:sub(3),16)
      if moved then w.grace=math.max(0,w.grace-1) end
      -- A moving host or an open personal menu can make a single press
      -- easy to miss. Only keep the visitor's latest tile, never replay it
      -- across a scene, warp or intervening battle.
      if moved or talk then w.request={pose=p,talk=talk} end
      if w.storyPage or w.pending then w.request=nil end
      if w.request and free() then
        local request=w.request
        w.request=nil
        guestStep(request.pose,request.talk)
      end
    end
  end

  local earlier=game.collectFieldActors
  function w.depart()
    w.waiting=love.timer.getTime()
    if not w.host then w.homeSong=Audio.currentMapMusic();return end
    w.releaseChoices=Visit.guardChoices(w)
    motion.away=true
    Union.stop("adventure")
    Link.doLinkRoomExit()
    game.collectFieldActors=function(list,cx,cy,width,height)
      if earlier then earlier(list,cx,cy,width,height) end
      if w.ready and game.session.map==w.area.id then
        local b=w.peer
        list[#list+1]={kind="npc",x=b.px,y=b.py,sortY=b.py,elevation=Player.elevation,
          draw=function(_,x,y) w.drawPeer(b,x,y,width,height) end}
      end
    end
  end
  function w.sync() receive(motion.fieldPose) end
  local function finish()
    local enc=w.pending
    if not enc then return end
    w.pending=nil
    if not w.result then
      if enc.trainerId then enc.cancel() else enc.complete("run",enc.foe) end
      return
    end
    -- The journal already settled HP, conditions and rewards. Discard
    -- the bridge's stale party copy before normal story/blackout handling.
    assert(enc.party~=game.session.party)
    for i=#enc.party,1,-1 do enc.party[i]=nil end
    assert(enc.complete(w.result,w.foe))
    w.result,w.foe=nil,nil
    w.saveAfterScript=true
  end
  function w.battleMusic()
    local trainer=w.trainer
    local role,fallback="battleWild",Song.MUS_VS_WILD
    if trainer then
      if trainer.tower then role,fallback="battleTrainer",Song.MUS_VS_TRAINER
      else role,fallback=Trainers.getBattleMusicRole(trainer.id) end
    end
    local species=not trainer and require("src.core.game3.pokemon").speciesFromNational(w.wild[1].species)
    Audio.playSong(species and Audio.legendaryBattleSong(species) or Audio.role(role) or fallback)
    w.musicArea=nil
  end
  function w.close()
    if w.releaseChoices then w.releaseChoices() end
    if not w.host then
      w.interrupt()
      if w.homeSong then Audio.playSong(w.homeSong) end
    end
    if w.host then game.collectFieldActors=earlier end
    finish()
  end
  function w.hostPose()
    local index=indices[game.session.map]
    if not index then return end
    local area=areaFor(index)
    local x,y=Player.cellX,Player.cellY
    if not area or not area.inside(x,y) then return end
    -- Teleport pads can connect two rooms on the same floor.
    local jumped=w.me and math.max(math.abs(x-w.me.tx),math.abs(y-w.me.ty))>2
    if w.index~=index or jumped then enter(index,area,w.visit+1,x,y) end
    local face=directions[Player.facing] and Player.facing or "down"
    local a=place(x,y,face)
    a.px,a.py=Player.px,Player.py
    local d=delta[face]
    if Player.moving and Player.targetX==x+d[1] and Player.targetY==y+d[2]
        and area.inside(Player.targetX,Player.targetY) then
      a.tx,a.ty,a.frames=Player.targetX,Player.targetY,math.max(1,math.min(64,Player.stepFrames or 16))
    end
    w.me,w.bike,area.surfing=a,Player.biking,Player.surfing
    return a
  end
  function w.input(event,pad)
    w.pad=pad
    local key=event.key or event.button
    if w.host then
      if key=="f1" or key=="f2" then return end
      if key=="f6" or pad and key=="back" then
        if event.phase=="pressed" then
          input:reset()
          if w.menu then w.menu=nil else w.menu=1 end
        end
        return
      end
      if not w.menu then
        if w.storyPage and w.storyPage~=w.ack and event.phase~="released" then return end
        return true
      end
      if event.phase=="pressed" then
        if key=="escape" or pad and key=="b" then w.menu=nil
        elseif key=="up" or key=="down" or key=="dpup" or key=="dpdown" then w.menu=3-w.menu
        elseif key=="return" or key=="z" or pad and key=="a" then w.leaving=w.menu==2;w.menu=nil end
      end
      return
    end
    -- Route the native Summary through the usual move assignment hooks.
    if w.service and Summary.isOpen() then
      if key=="f1" or key=="f2" then return end
      return true
    end
    if w.ready and not (w.service or w.pages or w.menu or w.battlePending or w.savePersonal) and (w.storyPage or 0)==0 then
      local action=Bindings.field(key or event.axis,pad)
      if action=="moves" or action=="party" then
        local phase=event.phase
        if phase=="axis" then
          local _,edge=input:triggerAxis(event.axis,event.value)
          phase=edge
        end
        if phase=="pressed" then w.openParty(action=="moves") end
        return
      end
    end
    if not pad then
      if event.phase=="pressed" then input:keypressed(key) else input:keyreleased(key) end
    elseif event.phase=="axis" then input:gamepadaxis(event.joystick,event.axis,event.value)
    elseif event.phase=="pressed" then input:gamepadpressed(event.joystick,key)
    else input:gamepadreleased(event.joystick,key) end
  end
  function w.handleInput()
    if w.service or w.savePersonal and not w.pages then return end
    if not (w.pages or w.menu) and (w.battlePending or (w.storyPage or 0)>0) then return end
    if w.pages then w.readPage()
    elseif input:wasPressed("start") then
      if w.menu then w.menu=nil else w.menu=1 end
    elseif w.menu then
      if input:wasPressed("b") then w.menu=nil
      elseif input:wasPressed("up") then w.menu=(w.menu-2)%#w.options+1
      elseif input:wasPressed("down") then w.menu=w.menu%#w.options+1
      elseif input:wasPressed("a") then
        if w.menu==2 and w.ready then regroup(w.lastHost)
        elseif w.menu==3 then w.openBag()
        elseif w.menu==4 then w.openParty(false) end
        w.leaving=w.menu==#w.options
        w.menu=nil
      end
    elseif w.ready and input:wasPressed("a") then
      if w.useService() then return end
      w.talk=w.talk=="01" and "00" or "01"
      notice("The host leads story interactions.")
    end
  end
  local function step(a,face)
    local d=delta[face]
    local x,y=a.x+d[1],a.y+d[2]
    a.face=face
    local host=w.lastHost
    if math.max(math.abs(x-host.tx),math.abs(y-host.ty))>28 then
      regroup(host)
      return
    end
    local area,tx,ty=w.area.locate(x,y)
    if not area or area.warp(tx,ty) then return notice("The host leads travel.") end
    if area.ledge(tx,ty,face) and w.area.walkable(x+d[1],y+d[2]) then w.jump=face
    elseif not w.area.walkable(x,y) then return end
    local run=w.shoes and area.canRun and input:isDown("b")
    a.tx,a.ty,a.frames=x,y,w.bike and 4 or run and 8 or 16
    a.stepFlip=not a.stepFlip
  end
  local function tick(a)
    for _,o in ipairs(w.area.trainers) do
      local dx,dy=o.tx-o.px,o.ty-o.py
      local distance=math.abs(dx)+math.abs(dy)
      if distance>0 then
        local t=math.min(1,math.max(o.speed,distance/8)/distance)
        o.px,o.py=o.px+t*dx,o.py+t*dy
      end
    end
    if not w.menu and not w.pages and not w.service and not w.battlePending and (w.storyPage or 0)==0 and a.frames==0 then
      for _,face in ipairs(faces) do
        if input:isDown(face) then step(a,face);break end
      end
    end
    if a.frames==0 then return end
    local d=delta[a.face]
    a.px,a.py=a.px+d[1]*16/a.frames,a.py+d[2]*16/a.frames
    if a.px==a.tx*16 and a.py==a.ty*16 then
      a.x,a.y,a.frames=a.tx,a.ty,0
      if w.jump then w.jump=nil;step(a,a.face)
      elseif w.grace>0 then w.grace=w.grace-1 end
    end
  end
  function w.resume(message)
    finish()
    w.grace,w.menu,w.trainer,w.wild=12,nil,nil,nil
    w.storyPage,w.shared,w.battlePending=nil,nil,nil
    notice(message)
  end
  local elapsed,refresh,field=0,0,"0"
  function w.publish(dt)
    if not w.me then return end
    if w.host then
      local shared=Visit.shared(w)
      if shared~=w.shared then
        w.shared,refresh=shared,0
        w.sequence=(w.sequence or 0)%65535+1
        w.storyPage=shared~="" and w.sequence or nil
        if w.storyPage then w.sentAt=love.timer.getTime();input:reset() end
      end
      refresh=refresh-dt
      if refresh<=0 or w.sent~=w.visit then
        field,refresh,w.sent=snapshot(w,w.area,game.session),.1,w.visit
      end
    end
    local a=w.me
    local area,tx,ty=w.area.locate(a.tx,a.ty)
    if not area then return end
    local from,x,y=w.area.locate(a.x,a.y)
    local frames=a.frames
    if from~=area then x,y,frames=tx,ty,0 end
    local payload=field
    if not w.host then
      local busy=w.personal()
      local ack=not busy and w.showingStory==w.dialogue and w.storyPage or 0
      payload=("%x%x%04x"):format(busy and 1 or 0,w.talk=="01" and 1 or 0,ack)
    end
    motion.publish({walk=id,area=indices[area.id],visit=w.visit,x=x,y=y,tx=tx,ty=ty,
      face=a.face,frames=frames,field=payload})
  end
  function w.update(dt)
    if not (w.savePersonal or w.service) and (w.leaving or not w.ready and love.timer.getTime()-w.waiting>30) then return "leave" end
    if w.host and not w.hostPose() then return end
    if (w.savePersonal or w.saveAfterScript and free()) and love.timer.getTime()>=(w.retryAt or 0) then
      w.writing=w.savePersonal
      local ok,written=pcall(game.saveGame,game)
      w.writing=nil
      if ok and written then
        w.saveAfterScript,w.savePersonal,w.retryAt=nil,nil,nil
      else
        notice("Story save failed. Retrying...")
        w.retryAt=love.timer.getTime()+2
      end
    end
    elapsed=elapsed+math.min(dt,.1)*60
    while elapsed>=1 do
      receive(motion.fieldPose)
      if not w.host and w.ready then w.updateText();tick(w.me) end
      elapsed=elapsed-1
    end
    if not w.host and w.ready then
      local area=w.area.locate(w.me.x,w.me.y)
      if area then
        w.localArea=area
        if w.musicArea~=area.id or w.surfMusic~=w.area.surfing then
          w.musicArea,w.surfMusic=area.id,w.area.surfing
          local index=Audio._pack and Audio._pack.index
          local song=ModAudio.mapSong(area.id) or game.data.maps[area.id].music or index and index.mapSongs and index.mapSongs[area.id]
          song=w.surfMusic and Audio.MUS_SURF or song
          if song and song~=0xffff then Audio.playSong(song) end
        end
      end
    end
    w.publish(dt)
  end
  return w
end
