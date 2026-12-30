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
  for _,o in ipairs(Objects.forDraw()) do
    local sprite=tonumber(o.graphicsId)
    if sprite and sprite>=0 and sprite<=255 and area.inside(o.cellX,o.cellY) and #actors<64 then
      local index=not o.foreignMap and o.def and area.services.index(o.def.scriptKey) or 0
      actors[#actors+1]=("%02x%02x%02x%x%02x"):format(o.cellX,o.cellY,sprite,directions[o.facing] or 1,index)
    end
  end
  local text=w.shared or ""
  if text=="" and area.id=="FR_POKEMON_LEAGUE_HALL_OF_FAME" then
    text="Hall of Fame! Waiting for the host."
  end
  text=text:gsub("é","e"):gsub("É","E"):gsub("’","'"):gsub("[\r\n]"," "):gsub("[^ -~]",""):sub(1,192)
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
  local bytes=#data-13-tiles*10-actors*9
  if minute>=1440 or flags>6 or tiles>300 or actors>64 or bytes<0 or bytes>384 or bytes%2~=0 then return false end
  local changes,objects={},{}
  local k=14
  for i=1,tiles do
    local x,y,mid=n(k,2),n(k+2,2),n(k+4,4)
    if not area.inside(x,y) or mid>1023 then return false end
    changes[y*256+x]={mid,n(k+8,2)}
    k=k+10
  end
  for i=1,actors do
    local x,y,face=n(k,2),n(k+2,2),faces[n(k+6,1)]
    if not area.inside(x,y) or not face then return false end
    objects[i]={x=x,y=y,sprite=n(k+4,2),face=face,service=n(k+7,2)}
    k=k+9
  end
  local text=love.data.decode("string","hex",data:sub(k))
  if text:find("[^ -~]") then return false end
  area.changes,area.trainers=changes,objects
  w.shoes,area.surfing,w.bike=flags>=4,flags%4==1,flags%4==2
  w.light={modData={kantoTime=minute*60}}
  w.storyPage=ticket
  w.dialogue=text~="" and text or nil
  if ticket>0 then w.interrupt() end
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
  local function enter(index,area,visit)
    if not w.host then w.interrupt() end
    w.visit,w.area,w.index=visit,area,index
    w.request,w.initiator=nil,nil
    w.peer,w.ready,w.grace,w.menu,w.jump,w.talk={},false,12,nil,nil,nil
    w.waiting=love.timer.getTime()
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
    if w.host and (p.visit~=w.visit or p.area~=w.index or not p.field:match("^0[01]%x%x%x%x$")) then return end
    if p.visit==w.visit and p.area~=w.index then return end
    local area=areaFor(p.area)
    if not area or not area.inside(p.x,p.y) or not area.inside(p.tx,p.ty) then return end
    if not w.host and p.serial~=w.lastSerial then
      if not unpackField(w,area,p.field) then return end
      w.lastSerial,w.lastHost=p.serial,p
      if w.visit<p.visit then
        enter(p.area,area,p.visit)
        regroup(p)
      elseif math.max(math.abs(w.me.tx-p.tx),math.abs(w.me.ty-p.ty))>28
          or w.me.frames==0 and not area.open(w.me.x,w.me.y) then
        regroup(p)
      end
    end
    local moved=w.ready and (w.peer.x~=p.tx or w.peer.y~=p.ty)
    w.ready=true
    motion.advance(w.peer,p)
    if w.host then
      local request=p.field:sub(1,2)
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
    if not w.host then return end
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
  function w.close()
    if w.releaseChoices then w.releaseChoices() end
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
    if w.index~=index or jumped then enter(index,area,w.visit+1) end
    local face=directions[Player.facing] and Player.facing or "down"
    local a=place(x,y,face)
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
    if w.service or w.battlePending or (w.storyPage or 0)>0 then return end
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
    if not w.area.inside(x,y) or w.area.warp(x,y) then return notice("The host leads travel.") end
    if w.area.ledge(x,y,face) and w.area.open(x+d[1],y+d[2]) then w.jump=face
    elseif not w.area.open(x,y) then return end
    local run=w.shoes and w.area.canRun and input:isDown("b")
    a.tx,a.ty,a.frames=x,y,w.bike and 4 or run and 8 or 16
    a.stepFlip=not a.stepFlip
  end
  local function tick(a)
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
    motion.publish({walk=id,area=w.index,visit=w.visit,x=a.x,y=a.y,tx=a.tx,ty=a.ty,
      face=a.face,frames=a.frames,field=w.host and field or (w.talk or "00")..("%04x"):format(not w.service and w.storyPage or 0)})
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
      if not w.host and w.ready then tick(w.me) end
      elapsed=elapsed-1
    end
    w.publish(dt)
  end
  return w
end
