-- The two games leave the desk with normal controls. Jump between chapters
-- in the host fixture only. All NPCs, battles and payouts use the live game.
return function(game,seat,t,session,d)
  local Map=require("src.core.game3.map")
  local Player=require("src.core.game3.player")
  local w=t.walk
  -- Background LÖVE mutes the output, so check the game's song selection.
  local Audio=require("src.core.game3.audio")
  local play,lighting=Audio.playSong,game.fieldLighting
  local song,lit
  function Audio.playSong(id,...)
    song=id
    return play(id,...)
  end
  function game.fieldLighting(source,map,...)
    if t.stage=="battle" and w.area.id=="FR_ROUTE_6" then lit=source end
    return lighting(source,map,...)
  end
  assert(w.journey)
  local function visit(map)
    d.untilReady(map,function()
      assert(t.walk==w,t.message)
      return w.area and w.area.id==map and w.ready
    end)
    d.both(map)
    print("FIELD",seat,Map.current,w.me.x,w.me.y,w.peer.x,w.peer.y)
  end
  visit("FR_VIRIDIAN_CITY_POKEMON_CENTER_2F")
  d.wait(60)
  if seat==1 then
    game:keypressed("down")
    d.untilReady("walk south",function() return Player.targetY==6 end)
    game:keyreleased("down")
    d.wait(20)
    print("Host below desk",Player.cellX,Player.cellY)
    assert(Player.cellY>=4)
  end
  d.both("below desk")
  if seat==2 then
    d.isolated()
    game:keypressed("right")
    d.wait(20)
    game:keyreleased("right")
    d.wait(20)
    d.tap("start")
    assert(w.menu==1)
    d.tap("dpdown")
    d.tap()
    assert(not w.menu)
  end
  d.both("guest regroup")
  local Bag=require("src.core.game3.bag")
  local item=require("src.core.game3.constants.firered.items").byName
  if seat==2 then
    local menu=require("src.ui.game3.bag_menu")
    local party=require("src.ui.game3.party_menu")
    local lead=session.party[1]
    lead.hp=lead.maxHp-5
    d.tap("start");d.tap("dpdown");d.tap("dpdown");d.tap()
    assert(menu.isOpen() and w.service==menu and menu._bag==session.bag)
    d.wait(60)
    d.tap()
    assert(menu.mode=="action" and menu.ACTIONS[1]=="USE")
    d.tap()
    d.untilReady("Bag party",function() return party.isOpen() and not party._open end)
    d.wait(40)
    d.tap()
    d.untilReady("used guest Potion",function() return lead.hp==lead.maxHp end)
    d.untilReady("closed guest Bag",function()return not w.service and not w.savePersonal end,function()d.tap("b")end)
    local summary=require("src.ui.game3.summary_menu")
    local function closed()
      d.untilReady("party saved",function()return not w.service and not w.savePersonal end)
    end
    local function swap()
      d.wait(45)
      d.tap()
      assert(party.mode=="action" and party.ACTIONS[2]=="SWITCH")
      d.tap("dpdown");d.tap()
      assert(party.mode=="switch")
      d.tap("dpright");d.tap()
      d.tap("b");closed()
    end
    d.tap("start");d.tap("dpdown");d.tap("dpdown");d.tap("dpdown");d.tap()
    assert(party.isOpen() and w.service==party and party._party==session.party)
    swap()
    assert(session.party[2]==lead)
    d.tap("rightshoulder")
    assert(party.isOpen() and w.service==party)
    swap()
    assert(session.party[1]==lead)
    d.tap("leftshoulder")
    assert(w.service==summary and summary._movePage.moves[1]=="150:MOVE_SWIFT")
    d.tap("rightshoulder")
    assert(summary._movePage.moves[2]=="150:MOVE_SWIFT")
    d.tap("b");closed()
    game:keypressed("m");game:keyreleased("m");d.wait(10)
    assert(w.service==summary and summary._movePage.moves[2]=="150:MOVE_SWIFT")
    d.tap("dpdown")
    game:keypressed("3");game:keyreleased("3");d.wait(10)
    assert(summary._movePage.moves[3]=="150:MOVE_SWIFT")
    d.tap("b");closed()
    print("PASS guest party order and Known Moves via menu, controller and keyboard")
  end
  d.both("personal Bag")
  assert(Bag.get(session.bag,item.ITEM_POTION)==(seat==1 and 2 or 1))
  print("PASS guest used own Potion in the field",seat)
  if seat==1 then
    game:keypressed("left")
    d.untilReady("took stairs",function()return Player.targetX==1 or Map.current~=w.area.id end)
    game:keyreleased("left")
  end
  visit("FR_VIRIDIAN_CITY_POKEMON_CENTER_1F")
  d.wait(60)
  if seat==1 then
    local actors={}
    w.collectPeer(actors,320,240)
    local under,over=require("src.core.game3.field_view").applyDrawOrder(actors)
    assert(#under==1 and #over==1 and over[1].kind=="tag","partner tag must clear the counter")
  end
  local function load(map,x,y,face)
    if seat==1 then Map.load(nil,game,map,{x=x,y=y,facing=face}) end
    visit(map)
  end
  local Flags=require("src.core.game3.scripting.flags")
  local Space=require("src.core.game3.scripting.space")
  local Message=require("src.ui.game3.message")
  -- Stand by a local NPC or counter without moving the guest's real player.
  local function stand(x,y,face)
    w.me={x=x,y=y,tx=x,ty=y,px=x*16,py=y*16,face=face,frames=0}
    d.wait(2)
  end
  local function talk()
    -- A wandering NPC can move while a pose is in flight. Pick an open
    -- adjacent square and approach again if the NPC walked away.
    for _=1,6 do
      for _,n in ipairs(w.area.trainers) do
        local service=w.area.services[n.service]
        if service and service.lines and w.area.open(n.x,n.y+1) then
          stand(n.x,n.y+1,"up")
          d.tap()
          if w.pages then assert(not w.dialogue);return end
        end
      end
      d.wait(12)
    end
    error("no adjacent conversational NPC")
  end
  if seat==2 then
    talk()
    d.tap("b")
    assert(not w.pages)
    session.party[1].hp=10
    stand(7,4,"up")
    d.tap()
    local Choice=require("src.ui.game3.choice")
    assert(w.heal and Message.isOpen(),"guest nurse")
    d.untilReady("nurse prompt",function()return Choice.active end)
    d.tap()
    assert(w.heal=="machine")
    d.untilReady("guest healing sequence",function() return not w.heal end)
    assert(session.party[1].hp==session.party[1].maxHp and Message.isOpen())
    d.tap("b")
    assert(not w.pages and not w.savePersonal)
    stand(11,2,"up")
    local PC=require("src.ui.game3.pc_menu")
    d.tap()
    assert(w.service==PC and PC.isOpen())
    d.tap()
    assert(PC.mode=="storage_menu")
    d.tap()
    local Box=require("src.ui.game3.box_storage_ui")
    assert(Box.isOpen() and Box._session==session and w.service==PC)
    Box.close()
    d.wait(10)
    d.tap("b")
    d.tap("b")
    assert(not w.service and not w.savePersonal)
    talk()
    assert(session.map=="FR_UNION_ROOM_PLAZA" and not Flags.hasBadge(Space.store,3))
  end
  d.both("personal NPC, nurse and PC")
  if seat==1 then
    local obj=game.data.maps[session.map].objects[4]
    Space.startScript(obj.scriptKey,obj.localId)
    d.untilReady("host personal text",function()return Message.isOpen() end)
    assert(not w.storyPage)
  end
  d.both("simultaneous talk")
  if seat==1 then
    d.untilReady("close personal conversation",function()return not Space.vm:isRunning() end,function()d.tap("b")end)
  else
    assert(w.pages and not w.dialogue)
  end
  d.both("personal text private")
  if seat==1 then
    -- A story prompt reusing the same words waits for the local page.
    local obj=game.data.maps[session.map].objects[4]
    local key="test:storyprompt"
    Space.bundle.scripts[key]={{op="lockall"},Space.bundle.scripts[obj.scriptKey][1],
      {op="callstd",std=5},{op="closemessage"},{op="releaseall"},{op="end"}}
    Space.startScript(key)
    local Choice=require("src.ui.game3.choice")
    d.untilReady("shared prompt delivered",function()
      return Choice.active and w.storyPage and w.ack==w.storyPage
    end,function() if not Choice.active then d.tap() else d.wait(1) end end)
  else
    d.untilReady("story queued behind guest dialogue",function()return w.storyPage>0 and w.dialogue end)
    d.wait(24)
    assert(w.pages and Message.isOpen() and not w.showingStory)
    d.tap("b")
    d.untilReady("guest sees story",function()return w.showingStory and Message.isOpen() end)
    assert(not w.pages and not w.menu)
    d.tap()
    d.untilReady("host choice visible",function() return w.dialogue and w.dialogue:find("> ") end)
  end
  d.both("forced story")
  if seat==1 then
    d.untilReady("host advanced",function()return not Space.vm:isRunning() and not w.storyPage end,function()d.tap("b")end)
  else
    d.untilReady("guest released",function()return not w.dialogue end)
  end
  d.both("returned from story")
  -- Skip the introductory Parcel delivery in this chapter fixture.
  if seat==1 then Flags.setVar(Space.store,nil,0x4057,2) end
  load("FR_VIRIDIAN_CITY_MART",4,3,"left")
  d.wait(45)
  local Shop=require("src.ui.game3.shop_menu")
  local before=session.money
  if seat==2 then
    stand(4,3,"left")
    d.tap()
    assert(Shop.isOpen() and w.service==Shop,"guest shop")
    d.tap()
    d.untilReady("guest stock",function()return Shop.mode=="buy" and not Shop._fading end)
    d.tap()
    assert(Shop.mode=="buy_qty")
    d.tap()
    assert(Shop.mode=="buy_confirm")
    d.tap()
    assert(Shop.mode=="buy_msg" and session.money<before)
    d.tap()
    d.tap("b")
    d.untilReady("leave buy",function()return Shop.mode=="root" and not Shop._fading end)
    d.tap("b")
    assert(not Shop.isOpen() and not w.savePersonal)
  end
  local guestSave=seat==2 and d.save()
  d.both("guest purchase")
  if seat==1 then assert(session.money==before and not Shop.isOpen()) end
  print("PASS native dialogue, healing, PC, shop and queued host choice",seat)
  local function battle(id,count,unique,cap)
    cap=cap or 96
    local n=0
    d.untilReady("field battle",function()
      assert(t.walk==w,t.message)
      return t.stage=="battle"
    end,function()
      n=n+1
      if n>1400 then error("No battle at "..w.area.id.." / "..tostring(w.notice)) end
      if seat==1 and t.stage=="walking" then d.tap() else d.wait(1) end
    end)
    local m=t.match
    local s=m.state
    print("FIGHT",seat,s.coopTrainer,#s.opponents,s.opponents[1].species,s.opponents[1].level)
    assert(s.coopTrainer==id and #s.opponents==count)
    assert(w.approach.lead==1)
    if not id and not unique then
      assert(song==(Audio.role("battleWild") or require("src.core.game3.song_ids").MUS_VS_WILD))
    end
    local localPose=w.approach[seat]
    local start=w.battleView({ground=s.ground,fieldCanvas={width=320,height=240}},{},0).approach
    assert(start.cx==localPose.x+8-160 and start.cy==localPose.y+8-120)
    assert(start[seat].face==localPose.face and not start[1].running)
    if not id then
      local open=w.battleView({ground=s.ground,fieldCanvas={width=320,height=240}},{},359).positions
      assert(open[1].x==start[1].x and open[1].y==start[1].y)
    end
    local scene=w.battleView({ground=s.ground,fieldCanvas={width=320,height=240}},{},132).approach
    assert(scene[1].x==w.approach[1].x and scene[1].y==w.approach[1].y)
    assert(math.abs(scene[2].x-scene[1].x)+math.abs(scene[2].y-scene[1].y)==16)
    assert(s.levelCap==cap and m.hud.mon.species==150 and m.hud.mon.level==(seat==1 and 95 or cap))
    if id==416 then
      assert(s.world.actors[1].moves[1]=="150:MOVE_SWIFT" and s.world.actors[2].moves[3]=="150:MOVE_SWIFT")
    end
    if id==440 then
      d.untilReady("trainers arrived",function()return m.tick>=212 end)
      local file="league.png"
      game.capturePath=love.filesystem.getSaveDirectory().."/"..file
      d.untilReady(file,function()return love.filesystem.getInfo(file) end)
    end
    if id==416 or not id and not unique then
      local speed=item.ITEM_X_SPEED
      d.untilReady("item countdown",function() return m.tick>365 end)
      assert(m.hud.item==speed)
      if id or seat==2 then d.tap("x") end
      d.untilReady("personal X Speed",function()
        return s.sides[2].bag.used[speed]==1 and (not id or s.sides[1].bag.used[speed]==1)
      end)
      assert(s.world.actors[2].statuses.haste and (not not s.world.actors[1].statuses.haste)==(id~=nil))
      assert(Bag.get(session.bag,speed)==(id and seat+1 or seat))
      print("PASS personal Battle Bag",seat,id or "wild")
    end
    if unique then
      assert(s.unique and not s.uncatchable and s.opponents[1].level==96 and s.opponents[1].metLevel==94)
      d.untilReady("legendary countdown",function()return m.tick>365 end)
      assert(m.hud.item==8)
      if seat==2 then d.tap("x") end
      d.wait(60)
      assert(not next(s.sides[2].bag.used))
    end
    d.untilReady("finish battle",function()return t.stage~="battle" end,function()
      if m.tick<365 or m.result or s.knockouts or s.transfer then d.wait(1);return end
      local a=s.world.actors[seat]
      local b=s.world.actors[a.selectedTarget]
      local dx,dy=b.x-a.x,b.y-a.y
      local dir=math.abs(dx)>math.abs(dy) and (dx>0 and "right" or "left") or (dy>0 and "down" or "up")
      if dx*dx+dy*dy>40*40 then game:keypressed(dir) end
      -- The reserve in party slot two has its move on the right bumper.
      d.tap(s.sides[seat].slot==2 and "rightshoulder" or a.moves[3]=="150:MOVE_SWIFT" and "triggerleft" or "leftshoulder")
      game:keyreleased(dir)
    end)
    print("Result",seat,m.winner,m.reason,m.tick,m.failed,m.result==m.peerResult,w.notice)
    assert(m.result==m.peerResult and not m.failed and m.winner==1,"No confirmed win")
    d.untilReady("rewards",function() assert(t.walk==w,t.message);return t.stage=="walking" end,function()
      if t.stage=="rewards" then d.tap("b") else d.wait(1) end
    end)
    d.both("back "..w.round)
    -- The fixture jumps between distant chapters, skipping Center visits.
    -- Check each fight's result before preparing the next chapter.
    local side=s.sides[seat]
    local wiped=true
    for _,mon in ipairs(side.team) do if mon.hp>0 then wiped=false end end
    for slot,mon in ipairs(side.team) do
      local real=session.party[slot]
      if mon.hp==0 then assert(real.hp==(wiped and slot==1 and 1 or 0))
      elseif mon.hp<mon.maxHp and mon.hp~=side.initialHealth[slot].hp then
        assert(real.hp>0 and real.hp<real.maxHp)
      end
    end
    require("src.core.game3.party").healAll(session.party)
    d.wait(20)
  end
  load("FR_VERMILION_CITY_GYM",17,3,"up")
  d.wait(45)
  if seat==2 then
    assert(session.map=="FR_UNION_ROOM_PLAZA" and d.save()==guestSave)
  end
  battle(416,5)
  assert(Bag.get(session.bag,item.ITEM_X_SPEED)==seat)
  local function finish()
    if seat==1 then
      local i=0
      d.untilReady("host story saved",function()
        return not w.saveAfterScript
      end,function()
        i=i+1
        if i%60==0 then
          print("after",i,Space.vm:isRunning(),require("src.core.game3.field").locked,Message.currentPage())
          assert(i<420)
        end
        d.tap("b")
      end)
    end
    d.both("saved "..w.round)
  end
  finish()
  print("BADGE",seat,Flags.hasBadge(Space.store,3),Flags.isTrainerDefeated(Space.store,416),session.money)
  assert(Flags.hasBadge(Space.store,3)==(seat==1))
  d.both("verified")
  load("FR_ROUTE_1",3,4,"down")
  if seat==2 then stand(4,4,"down") end
  d.both("at the ledge")
  if seat==2 then
    game:keypressed("down")
    d.wait(1)
    game:keyreleased("down")
    assert(w.me.jumping and w.me.frames==32 and w.me.ty==6)
    d.wait(15)
    assert(w.me.y==4 and w.me.py==5*16 and w.me.jumping)
    d.wait(16)
    assert(w.me.y==6 and not w.me.jumping)
  else
    d.untilReady("peer ledge takeoff",function() return w.peer.jumping end)
    assert(w.peer.x==4 and w.peer.y==6 and w.peer.py<6*16)
    d.untilReady("peer ledge landing",function() return w.peer.py==6*16 and not w.peer.jumping end)
  end
  d.both("guest landed")
  if seat==1 then
    game:keypressed("down")
    d.untilReady("host takeoff",function() return Player.jumping end)
    game:keyreleased("down")
    d.untilReady("host landing",function() return Player.cellY==6 and not Player.jumping end)
  else
    d.untilReady("mirrored host hop",function() return w.peer.jumping end)
    assert(w.peer.x==3 and w.peer.y==6 and w.peer.py<6*16)
    d.untilReady("mirrored host landing",function() return w.peer.py==6*16 and not w.peer.jumping end)
  end
  d.both("host landed")
  print("PASS shared two-tile ledge jumps in both directions",seat)
  load("FR_ROUTE_6",5,10,"down")
  local fieldSong=song
  if seat==2 then
    assert(w.musicArea=="FR_ROUTE_6" and fieldSong)
    d.tap("start")
    assert(w.menu)
  end
  d.both("guest menu open")
  if seat==1 then
    local E=require("src.core.game3.encounters")
    local roll=assert(E.rollSweetScent(session.map,"land"))
    assert(require("src.core.game3.battle_bridge").startWild(nil,game,roll,{}))
    d.wait(12)
    assert(t.stage=="sync" and not t.match)
  else
    d.untilReady("battle waits for guest",function()return w.menu and w.battlePending end)
    d.wait(36)
    d.tap("b")
  end
  battle(nil,2)
  finish()
  assert(lit==(seat==1 and session or w.light) or seat==2 and lit and lit.modData.kantoTime)
  if seat==2 then assert(song==fieldSong) end
  print("PASS guest menu before wild intro, map theme restoration and field lighting",seat)
  assert(Bag.get(session.bag,item.ITEM_X_SPEED)==1)
  session.modData.kantoLastBattleItem=8
  load("FR_POWER_PLANT",6,9,"up")
  battle(nil,1,true)
  finish()
  load("FR_FIVE_ISLAND_ROCKET_WAREHOUSE",12,20,"up")
  load("FR_POKEMON_LEAGUE_LORELEIS_ROOM",6,11,"up")
  d.wait(115)
  -- Bring the full League party to both six-opponent battles.
  local Party=require("src.core.game3.party")
  for i=3,6 do assert(Party.giveMon(session,150,95,"")) end
  for _,mon in ipairs(session.party) do
    if mon.species==150 then
      local key=table.concat({mon.otId or 0,mon.otSecretId or 0,mon.personality},":")
      session.modData.kantoLoadouts[key]={"150:MOVE_CONFUSION",false,false,false}
      session.modData.kantoExplicitLoadouts[key]=true
    end
  end
  battle(410,6,false,97)
  finish()
  load("SEVII_ONE_ISLAND",10,10,"down")
  -- Set the prerequisites for the last room on the host only. The
  -- challenge, final dialogue, induction and automatic save run normally.
  if seat==1 then
    for i=4,8 do Flags.setBadge(Space.store,i,true) end
    for id=411,413 do Flags.setTrainerDefeated(Space.store,nil,id,true) end
    Flags.setVar(Space.store,nil,0x4068,4)
  end
  d.both("ready for champion")
  load("FR_POKEMON_LEAGUE_CHAMPIONS_ROOM",6,18,"up")
  battle(440,6,false,97)
  local clear=require("src.core.game3.constants.firered.flags").byName.FLAG_SYS_GAME_CLEAR
  d.untilReady("Hall of Fame",function()
    assert(t.walk==w,t.message)
    if w.area.id~="FR_POKEMON_LEAGUE_HALL_OF_FAME" then return false end
    if seat==1 then return #(session.hallOfFameTeams or {})==1 end
    return w.dialogue and w.dialogue:find("Hall of Fame")
  end,function()
    if seat==1 then d.tap() else d.wait(1) end
  end)
  d.both("induction")
  assert(Flags.getFlag(Space.store,nil,clear)==(seat==1))
  assert(#(session.hallOfFameTeams or {})==(seat==1 and 1 or 0))
  print("PASS Champion and host-only Hall of Fame",seat)
  d.write(d.name..".money",tostring(session.money))
  d.write(d.name..".exp",tostring(session.party[1].exp))
  d.write(d.name..".receipt",session.modData.kantoCoopReceipt)
  if seat==2 then d.tap("start");d.tap("dpup");d.tap() end
  d.stage("notice")
  Audio.playSong,game.fieldLighting=play,lighting
  d.both("end")
  d.tap()
  assert(love.filesystem.write("journey-verified","ok"))
  love.event.quit()
end
