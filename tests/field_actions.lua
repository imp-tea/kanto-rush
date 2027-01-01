-- Route 1 regression checks for play.py verify --encounters.
return function(game)
  assert(love.filesystem.getIdentity():match("^kanto%-rush%-verify%-"))
  io.stdout:setvbuf("no")
  local function frames(n) for _=1,n do coroutine.yield() end end
  local function press(button)
    game:gamepadpressed(nil,button)
    frames(1)
    game:gamepadreleased(nil,button)
    frames(2)
  end
  local function waitFor(label,ready,advance)
    for _=1,600 do
      if ready() then return end
      if advance then advance() else frames(1) end
    end
    error("Timed out during "..label)
  end
  local Stack=require("src.ui.game3.stack")
  local function battle()
    local top=Stack.top()
    if top and top.id=="kanto_field_battle" then return top.mod end
  end
  local Field=require("src.core.game3.field")
  local Player=require("src.core.game3.player")
  local Encounters=require("src.core.game3.encounters")
  local Flags=require("src.core.game3.scripting.flags")
  local Schema=require("src.core.game3.save_schema_firered")
  local session=Schema.newGame({name="LEAF",gender=1})
  require("src.mods.Runtime").emit("save.created",{game=game,save=session})
  session.map,session.x,session.y="FR_ROUTE_1",12,24
  assert(require("src.core.game3.party").giveMon(session,1,40))
  local mon=session.party[1]
  require("src.core.game3.pokemon").replaceMove(mon,4,230)
  game:_enterField(session,"continue")
  local ids=require("src.ui.game3.screens").flags(session).IDS
  Flags.setFlag(require("src.core.game3.scripting.space").store,nil,ids.SYS_POKEMON_GET,true)
  frames(30)
  local morning=assert(session.modData.kantoTime)
  frames(60)
  assert(session.modData.kantoTime==morning+60)
  do
    local g=love.graphics
    local canvas=g.newCanvas(80,48)
    local function sample(map,hour)
      g.push("all")
      g.setCanvas(canvas)
      g.origin()
      g.clear(1,1,1,1)
      game.fieldLighting({modData={kantoTime=hour*3600}},game.data.maps[map],80,48)
      g.pop()
      local pixels=canvas:newImageData()
      local r,green,b=pixels:getPixel(40,24)
      local corner=pixels:getPixel(0,0)
      assert(corner==pixels:getPixel(79,47) and corner==pixels:getPixel(79,0)
        and corner==pixels:getPixel(0,47) and r==pixels:getPixel(20,24))
      return r,green,b,corner
    end
    local r,green,b,corner=sample(session.map,0)
    assert(r<green and green<b and b<1 and corner>r*.8 and corner<r*.9)
    local sunset,_,blue,duskCorner=sample(session.map,18)
    assert(sunset>blue and sunset>r and duskCorner<sunset and duskCorner/sunset>corner/r)
    assert(select(4,sample(session.map,12))==1 and select(4,sample("FR_OAKS_LAB",0))==1)
    canvas:release()
    print("PASS outdoor lighting, corner vignette, unchanged interiors and clock speed")
  end
  do
    local Follower=require("src.world.game3.Follower")
    local Sprite=require("src.import.pmd.Sprite")
    local Pokemon=require("src.core.game3.pokemon")
    local function lead(dex)
      mon.species=Pokemon.speciesFromNational(dex)
      frames(3)
      return assert(Follower.actor()).renderer
    end
    for _,dex in ipairs({198,92,41,169,110,200,12,251,4,129,226}) do
      local sprite=lead(dex)
      local ticks=sprite.pmdTicks
      frames(20)
      assert(sprite.pmdTicks>ticks and not Follower.current().moving,"Frozen follower "..dex)
    end
    local function checkPose(sprite,name,animation)
      local meta=love.filesystem.load("asset_packs/pmd_red/sprites/"..name..".lua")()
      for _,facing in ipairs({"down","left","up","right"}) do
        local pose=sprite:getPoseGeometry(facing)
        local frame=Sprite.frame(meta,animation,facing,sprite.pmdTicks)
        assert(pose.x==(frame[1]-1)%sprite.def.frameColumns*sprite.def.frameWidth)
        assert(pose.y==math.floor((frame[1]-1)/sprite.def.frameColumns)*sprite.def.frameHeight)
      end
    end
    local rock=lead(74)
    checkPose(rock,"geodude",7)
    rock:follow(true,true)
    checkPose(rock,"geodude",0)
    local trio=lead(51)
    checkPose(trio,"dugtrio",7)
    trio:follow(true,true)
    checkPose(trio,"dugtrio",7)
    local walker=lead(1)
    frames(16)
    assert(walker.pmdTicks==0)
    print("PASS flying and hovering followers, directional Dugtrio and grounded walk cycles")
  end
  do
    local Follower=require("src.world.game3.Follower")
    local Message=require("src.ui.game3.message")
    local Pokemon=require("src.core.game3.pokemon")
    local npc=assert(Follower.current())
    local Audio=require("src.core.game3.audio")
    local playCry,cries=Audio.playCry,0
    function Audio.playCry(species,...)
      assert(species==mon.species)
      cries=cries+1
      return playCry(species,...)
    end
    local x,y,facing=npc.cellX,npc.cellY,Player.facing
    local nickname,friendship=mon.nickname,mon.friendship
    npc.cellX,npc.cellY=Player.cellX,Player.cellY+1
    npc.px,npc.py=npc.cellX*16,npc.cellY*16
    Player.facing="up"
    press("a")
    assert(not Message.open)
    Player.facing="down"
    npc.hidden=true
    press("a")
    assert(not Message.open)
    assert(cries==0)
    npc.hidden=false
    mon.nickname="BUDDY"
    for _,band in ipairs({
      {0,0,"simply detests"}, {1,49,"very wary"}, {50,99,"not very used"},
      {100,149,"getting used"}, {150,199,"likes you"}, {200,254,"very happy"}, {255,255,"adores you"},
    }) do
      for value=band[1],band[2],math.max(1,band[2]-band[1]) do
        local before=cries
        mon.friendship=value
        if value==255 then mon.nickname=nil end
        press("a")
        assert(cries==before+1)
        assert(Message.open and npc.facing=="up","Follower did not answer at "..value)
        local text=table.concat(Message._pages," "):gsub("%s+"," ")
        assert(text:find(mon.nickname or Pokemon.name(mon.species),1,true) and text:find(band[3],1,true),text)
        waitFor("closing follower dialogue",function() return not Message.open end,function() press("a") end)
        assert(mon.friendship==value and cries==before+1)
      end
    end
    Audio.playCry=playCry
    mon.nickname,mon.friendship=nickname,friendship
    npc.cellX,npc.cellY,npc.px,npc.py=x,y,x*16,y*16
    Player.facing=facing
    print("PASS one cry per follower friendship dialogue, all band edges, hidden and facing checks")
  end
  do
    local Steps=require("src.core.game3.step_events")
    local Sem=require("src.core.game3.field_semantics")
    local Pokemon=require("src.core.game3.pokemon")
    local Rng=require("src.core.game3.rng")
    local npc=assert(require("src.world.game3.Follower").current())
    local counter=Sem.var(session,"happinessSteps")
    local original,random=session.party,Rng.Random
    local function member()
      local copy={}
      for k,v in pairs(mon) do copy[k]=v end
      copy.friendship,copy.happiness,copy.metLocation,copy.pokeball=100,100,-1,4
      return copy
    end
    local lead,other=member(),member()
    session.party={lead,other}
    local function step(count,roll,a,b)
      session.vars[counter]=count
      Rng.Random=function() return roll end
      Steps.onStepTaken(session,game)
      Rng.Random=random
      assert(lead.friendship==a and other.friendship==b,
        ("Walking friendship: got %d/%d, expected %d/%d"):format(lead.friendship,other.friendship,a,b))
    end
    step(126,0,100,100)
    step(127,1,101,100) -- Both miss, only the follower gains.
    step(127,0,102,101) -- Both succeed, no double reward.
    npc.hidden=true
    step(127,1,102,101)
    step(127,0,103,102)
    npc.hidden=false
    lead.pokeball,lead.metLocation=11,assert(Pokemon.currentMapSec(session))
    step(127,1,106,102)
    step(127,0,109,103)
    lead.friendship=254
    step(127,1,255,103)
    session.party=original
    print("PASS 128-step follower guarantee, normal party rolls, hidden follower, bonuses and cap")
  end
  do
    local Start=require("src.ui.game3.start_menu")
    local Options=require("src.ui.game3.option_menu")
    Start.show({game=game,session=session})
    local tips=false
    for _,entry in ipairs(Start.ENTRIES) do
      assert(entry.id~="mods")
      if entry.id=="tips" then tips=true end
    end
    assert(tips)
    Start.close(true)
    local function open()
      Options.show({game=game,session=session})
      local seen={}
      for _,r in ipairs(Options._flat) do seen[r.id]=true end
      assert(seen.performance and seen.frameType and seen.kantoExpShare and seen.kantoBattleCamera and seen.kantoHoldItem)
      for _,id in ipairs({"mods","buttonMode","shaderfx","shaderfx2","zoom","tilt","textSpeed","speedBattle","speedMenu","speedOverworld"}) do
        assert(not seen[id],id)
      end
      assert(Options._pages[1].rows[1].id=="controls")
      press("a")
      assert(Stack.top().id=="kanto_controls")
      return Stack.top().mod
    end
    local menu=open()
    local buttons={"leftshoulder","rightshoulder","triggerleft","triggerright"}
    local grips={"l4","r4","l5","r5"}
    for i=1,4 do
      press("a")
      local key="f"..(5+i)
      game:keypressed(key);game:keyreleased(key)
      assert(game.options.kantoControls[buttons[i]].pad==grips[i])
      press("dpdown")
    end
    -- A grip can start practice in the field and still attack in practice.
    menu.click(125,22)
    assert(menu.tab==4)
    menu.click(160,49)
    game:keypressed("f6");game:keyreleased("f6")
    press("b");press("b");frames(10)
    game:keypressed("f6");game:keyreleased("f6");frames(4)
    local drill=assert(battle())
    for i,button in ipairs(buttons) do
      local key="f"..(5+i)
      game:keypressed(key)
      assert(drill.held[button])
      game:keyreleased(key)
      assert(not drill.held[button])
    end
    assert(not drill.returnPan)
    press("start")
    waitFor("grip practice return",function()return not battle() end)
    menu=open()
    local pad={
      isGamepad=function() return true end,
      getGamepadMapping=function(_,name) if name=="a" then return "button",1 end end,
    }
    for i,button in ipairs(buttons) do
      press("a")
      assert(menu.listening())
      game:joystickpressed(pad,1)
      assert(menu.listening(),"Raw duplicate of A captured")
      game:joystickpressed(pad,16+i)
      game:joystickreleased(pad,16+i)
      assert(game.options.kantoControls[button].pad=="joy"..(16+i))
      press("dpdown")
    end
    press("a");game:keypressed("f");game:keyreleased("f")
    assert(require("src.core.SaveData").loadOptions().kantoControls.a.key=="f")
    press("a");press("b")
    assert(menu.pending)
    press("b")
    assert(not menu.pending and not game.options.kantoControls.a.pad)
    press("a");press("b");press("a")
    assert(game.options.kantoControls.a.pad=="b" and game.options.kantoControls.b.pad=="a")
    press("dpright");assert(menu.tab==2)
    press("a");game:keypressed("escape");game:keyreleased("escape")
    assert(not menu.listening() and Stack.top().mod==menu)
    press("a")
    game:gamepadpressed(nil,"b")
    assert(menu.cancelAt)
    menu.cancelAt=0
    frames(2)
    game:gamepadreleased(nil,"b")
    assert(not menu.listening() and not menu.pending)
    press("dpright")
    press("a");game:keypressed("u");game:keyreleased("u")
    press("dpright")
    press("a");game:keypressed("g");game:keyreleased("g")
    press("dpright")
    press("a");game:gamepadaxis(nil,"triggerleft",.9);game:gamepadaxis(nil,"triggerleft",0)
    assert(game.input.padBindings.triggerleft=="a")
    press("b");press("b");frames(10)
    game:keypressed("g");game:keyreleased("g");frames(5)
    local practice=assert(battle())
    game:keypressed("u")
    assert(practice.keys.w)
    game:keyreleased("u")
    assert(not practice.keys.w)
    for i,button in ipairs(buttons) do
      game:joystickpressed(pad,16+i)
      assert(practice.held[button])
      game:keypressed(tostring(i))
      game:joystickreleased(pad,16+i)
      assert(practice.held[button])
      game:keyreleased(tostring(i))
      assert(not practice.held[button])
    end
    game:keypressed("g");game:keyreleased("g")
    waitFor("practice return",function()return not battle() end)
    menu=open()
    press("a")
    game:gamepadaxis(nil,"triggerleft",.7)
    game:gamepadaxis(nil,"triggerleft",.6)
    game:gamepadaxis(nil,"triggerleft",0)
    assert(game.options.kantoControls.leftshoulder.pad=="triggerleft" and not menu.listening())
    frames(3)
    assert(not menu.listening(),"Trigger jitter reopened the capture prompt")
    press("dpup");press("a");assert(menu.pending)
    press("a")
    assert(not game.options.kantoControls and not game.options.bindings)
    -- Rebind both columns using Controls, then turn on confirmation before
    -- trying practice (immediate return) and a real encounter below.
    press("dpright")
    for _=1,5 do press("dpdown") end
    press("a");game:keypressed("f");game:keyreleased("f")
    press("a");game:keypressed("f7");game:keyreleased("f7")
    local use=game.options.kantoControls.x
    assert(use.key=="f" and use.pad=="r4")
    press("b")
    for _,row in ipairs(Options._pages[1].rows) do
      if row.id=="group.battle" then break end
      press("dpdown")
    end
    press("a")
    for _,row in ipairs(Options._pages[2].rows) do
      if row.id=="kantoHoldItem" then break end
      press("dpdown")
    end
    assert(not session.options.kantoHoldItem)
    press("a")
    assert(session.options.kantoHoldItem)
    press("b");press("b");frames(10)
    print("PASS Start and Option menus, rebinding, extra buttons, holds, swaps, persistence and reset")
  end
  do
    local Shop=require("src.ui.game3.shop_menu")
    local Bag=require("src.core.game3.bag")
    local ids=require("src.core.game3.constants.firered.items").byName
    local poke,great,gift=ids.ITEM_POKE_BALL,ids.ITEM_GREAT_BALL,ids.ITEM_PREMIER_BALL
    local shopper=Schema.newGame({name="TEST"})
    shopper.map,shopper.money=session.map,99999
    assert(require("src.ui.game3.bag_chrome").iconImage(gift))
    local ball=require("src.core.game3.battle.ball_open").ballIdForItem(gift)
    assert(ball==11 and require("src.core.game3.battle.ui").ballQuad(ball,0))
    assert(require("src.core.game3.battle.catching").isBall(gift))
    Shop.show({session=shopper,items={poke,great,ids.ITEM_POTION}})
    Shop.mode="buy"
    local function key(k)
      Shop.handleInput({wasPressed=function(_,button) return k==button end})
    end
    local function order(index,qty,confirm,expected)
      Shop.cursor=index
      key("a")
      assert(Shop.mode=="buy_qty")
      local item,money=Shop._pending,shopper.money
      local count=Bag.get(shopper.bag,item.id)
      Shop.qty=qty
      key("a")
      assert(Shop.mode=="buy_confirm")
      if confirm=="broke" then shopper.money,money=0,0 end
      key(confirm=="cancel" and "b" or "a")
      if confirm=="buy" then
        assert(Shop.mode=="buy_msg")
        assert((Shop._status:find("PREMIER BALL",1,true)~=nil)==(item.id~=ids.ITEM_POTION and qty>=10))
      end
      local bought=confirm=="buy" and qty or 0
      assert(shopper.money==money-item.price*bought and Bag.get(shopper.bag,item.id)==count+bought)
      if Shop.mode=="buy_msg" then key("a") end
      assert(Shop.mode=="buy" and Bag.get(shopper.bag,gift)==expected)
    end
    order(1,9,"buy",0)
    order(1,10,"cancel",0)
    order(3,10,"buy",0)
    order(2,10,"buy",1)
    order(1,10,"buy",2)
    order(1,20,"buy",4)
    order(2,29,"buy",6)
    order(1,10,"broke",6)
    Shop.close()
    print("PASS Premier Ball assets and one free ball per ten balls purchased")
  end
  do
    local Case=require("src.ui.game3.tm_case")
    local Bag=require("src.core.game3.bag")
    local ids=require("src.core.game3.constants.firered.items").byName
    local Pokemon=require("src.core.game3.pokemon")
    local nativeMove=assert(love.filesystem.load("mods/kanto_field/native_move.lua"))()
    local bag=Schema.newGame({name="TEST"}).bag
    for i=1,50 do assert(Bag.add(bag,ids[("ITEM_TM%02d"):format(i)],1)) end
    Case.show(session,bag,{cursor=10,scroll=6})
    press("a"); press("dpdown"); press("a")
    assert(Case.mode=="details" and Case.details.detailFirst==1)
    press("dpdown")
    assert(Case.details.detailFirst==math.min(2,math.max(1,#Case.details.details-6)))
    press("b")
    assert(Case.mode=="action" and Case.actionCursor==2 and Case.cursor==10 and Case.scroll==6)
    press("dpdown"); press("a")
    assert(Case.mode=="message") -- Give
    press("b")
    local function key(button)
      Case.handleInput({wasPressed=function(_,name) return button==name end,isDown=function() return false end})
    end
    local rows=Case.list()
    assert(#rows==50)
    for i,row in ipairs(rows) do
      Case.cursor=i
      key("a"); key("down"); key("a")
      assert(Case.mode=="details","Missing TM preview for "..row.id)
      local page=Case.details
      assert(nativeMove({id=page.rows[1]})==Pokemon.moveFromTmItem(row.id))
      assert(#page.details>2)
      Case.draw()
      key("b"); key("b")
      assert(Case.mode=="list" and Bag.get(bag,row.id)==1)
    end
    key("a"); key("up"); key("a")
    assert(Case.mode=="list") -- Exit
    Case.close()
    print("PASS all 50 TM detail previews, scrolling, return, Give, Exit and inventory")
  end
  press("leftshoulder")
  frames(30)
  local Summary=require("src.ui.game3.summary_menu")
  local page=assert(Summary._movePage)
  assert(#page.rows>5 and page.first==1)
  local BagChrome=require("src.ui.game3.bag_chrome")
  local function arrows(expected)
    local drawn={}
    local draw=BagChrome.drawArrow
    BagChrome.drawArrow=function(dir,...)
      drawn[dir]=true
      return draw(dir,...)
    end
    frames(6)
    BagChrome.drawArrow=draw
    assert((drawn.up or false)==(expected~="down"))
    assert((drawn.down or false)==(expected~="up"))
  end
  arrows("down")
  for i=1,4 do press("dpdown") end
  assert(page.cursor==5 and page.first==2)
  arrows("both")
  for i=6,#page.rows do press("dpdown") end
  assert(page.first+3==#page.rows)
  arrows("up")
  local last=page.first
  assert(page.click(230,25) and page.first==last-1 and page.mode=="list")
  assert(page.click(230,110) and page.first==last and page.mode=="list")
  print("PASS Known Moves scroll",#page.rows)
  local function key(k)
    game:keypressed(k);frames(1);game:keyreleased(k);frames(2)
  end
  local function checkHeader()
    local controls=Summary.controlsString(Summary._page,false)
    -- The progress dots end at x=145, just left of the right-aligned hints.
    assert(require("src.ui.game3.pokedex_chrome").measureControlInfo(controls)<=90,controls)
  end
  do
    local first,second,extra=page.rows[1],page.rows[2],page.rows[5]
    page.selectMove(first)
    checkHeader()
    press("dpright")
    assert(page.mode=="details" and page.detailFirst==1 and #page.details>7)
    checkHeader()
    press("dpdown")
    assert(page.detailFirst==2)
    press("dpright")
    assert(page.cursor==2 and page.detailFirst==1)
    press("b")
    assert(page.mode=="list")
    press("a");press("dpdown");press("a")
    assert(page.mode=="details")
    press("b")
    assert(page.mode=="options" and page.choice==2)
    press("b")
    page.selectMove(extra)
    press("a");press("a");press("dpdown")
    assert(page.mode=="assign" and page.slot==2 and page.moves[2]==second)
    press("b");press("b")
    assert(page.mode=="list" and page.moves[2]==second)
    press("a");press("a");press("dpdown");press("a")
    assert(page.cursor==2 and page.moves[2]==extra)
    page.selectMove(second)
    assert(page.cursor>4)
    key("2")
    assert(page.moves[2]==second)
    checkHeader()
    press("leftshoulder")
    assert(page.moves[1]==second and not page.moves[2])
    press("dpright");press("dpright")
    assert(page.mode=="details" and page.cursor==3) -- skip the freed slot
    assert(page.detailIndex==2 and page.detailCount==#page.rows-1)
    press("b")
    page.selectMove(second)
    assert(page.click(135,149) and page.mode=="assign")
    press("b");press("b")
    assert(page.click(158,26) and page.mode=="options")
    assert(page.click(145,98) and page.mode=="assign")
    assert(page.click(157,60) and page.moves[2]==second)
    page.selectMove(first)
    press("leftshoulder")
    assert(page.moves[1]==first and page.moves[2]==second)
    key("left");frames(20)
    assert(Summary._page==Summary.PAGE_SKILLS)
    checkHeader()
    local ability=mon.kantoPassiveId
    key("return")
    local book=Stack.top().mod
    assert(Stack.top().id=="kanto_help" and book.current and book.count==6)
    local original=book.name
    press("dpright")
    assert(not book.current and book.name~=original)
    book.click(15,140)
    assert(book.name==original and book.current)
    press("b")
    assert(Stack.top().mod==Summary and mon.kantoPassiveId==ability)
    press("b");frames(20)
    Summary.openMenu(session.party,1,{session=session,fieldMoves="view",page=Summary.PAGE_MOVES})
    local view=Summary._movePage
    press("rightshoulder")
    assert(view.moves[1]==first and view.moves[2]==second)
    press("a")
    assert(view.mode=="details")
    press("b");press("b");frames(30)
    print("PASS move details, assignment, read-only access and passive browsing")
  end

  press("x")
  local s=assert(battle())
  assert(s.practice and s.ground.follower.hidden)
  local practicePace=s.walkSpeed
  assert(practicePace>s.world.rules.actor_defaults.speed) -- Lv. 40 Bulbasaur
  game:gamepadaxis(nil,"leftx",1)
  frames(75)
  assert(s.world.actors[1].speed==practicePace)
  game:gamepadaxis(nil,"leftx",0)
  local a=s.world.actors[1]
  local f=s.ground.follower
  local x,y=f.px+8-s.ground.ox,f.py+8-s.ground.oy
  local start=s.fieldViewOptions(240,160).cameraX
  local finish=Player.px+8-120
  local time=s.world.time
  press("x")
  local p=assert(s.returnPan)
  assert(p.runner and p.length and p.length>12)
  waitFor("pan midpoint",function()return p.age>=p.duration*.45 end)
  assert(p.runner.moving and p.runner.x~=a.x and p.runner.x~=x)
  local mid=s.fieldViewOptions(240,160).cameraX
  assert(mid<start and mid>finish and s.world.time==time)
  waitFor("practice return",function()return not battle() end)
  assert(not f.hidden and math.abs(p.runner.x-x)<.01 and math.abs(p.runner.y-y)<.01)
  print("PASS practice run and camera return")

  local Bag=require("src.core.game3.bag")
  local items=require("src.core.game3.constants.firered.items").byName
  assert(Bag.add(session.bag,items.ITEM_POTION,3))
  assert(Bag.add(session.bag,items.ITEM_SUPER_POTION,1))
  local move=require("src.core.game3.field_moves").sweetScentFromMenu({mon=mon})
  assert(move.ok and Encounters.terrainAt(Player.cellX,Player.cellY)=="land")
  Field.executeFieldMove(move)
  assert(Field.isLocked())
  waitFor("Sweet Scent encounter",battle)
  local wild=battle()
  assert(wild.walkSpeed==practicePace)
  local stamina=assert(love.filesystem.load("mods/kanto_field/stamina.lua"))()
  assert(a.maxStamina==stamina.stats(mon) and wild.world.actors[1].maxStamina==a.maxStamina)
  for i=2,#wild.world.actors do
    local foe=wild.world.actors[i]
    local target=foe.battler.mon
    assert(foe.maxStamina==stamina.stats(target,target.level))
  end
  print("PASS follower and battle walking pace match",practicePace/16,"tiles/s")
  -- A group can bring up its tutorial after the opening pan.
  waitFor("wild intro",function()return wild.world.time>0 end,function()press("a")end)
  do
    local player=wild.world.actors[1]
    local hp=player.maxHP-24
    player.hp=hp
    assert(wild.holdToUse and wild.item==items.ITEM_POTION)
    press("start")
    press("x")
    assert(wild.clock.rates.pause and not wild.itemHold and player.hp==hp)
    game:keypressed("f")
    assert(wild.itemHold and not wild.itemHold.pad)
    game:keyreleased("f")
    assert(not wild.itemHold and wild.clock.rates.pause and player.hp==hp)
    game:keypressed("f")
    press("dpdown")
    assert(not wild.itemHold and wild.item==items.ITEM_SUPER_POTION)
    game:keyreleased("f")
    press("dpup")
    assert(wild.item==items.ITEM_POTION and Bag.get(session.bag,wild.item)==3)
    press("start")
    press("dpdown");press("dpup")
    assert(wild.clock.rates.selector)
    game:keypressed("f7")
    assert(wild.itemHold.pad and wild.clock.rates.selector)
    wild.itemHold.started=love.timer.getTime()-.51
    frames(1)
    assert(not wild.itemHold and not wild.clock.rates.selector and player.hp>hp)
    game:keypressed("f7") -- duplicate press while the grip is still down
    assert(not wild.itemHold and Bag.get(session.bag,items.ITEM_POTION)==2)
    game:keyreleased("f7")
    print("PASS remapped item hold, early release, selection change and one Potion per hold")
  end
  game:gamepadpressed(nil,"back")
  waitFor("escape",function()return wild.outcome=="run" end)
  game:gamepadreleased(nil,"back")
  press("a")
  waitFor("wild return",function()return not battle() end)
  assert(not Field.isLocked())
  -- battle_rules.lua reopens this same verification profile and checks
  -- the default tap-to-use behavior with the original X binding.
  session.options.kantoHoldItem,game.options.kantoControls=nil,nil
  game:writeOptions()
  local saved=require("src.core.SaveData").loadOptions()
  assert(not saved.kantoControls and not require("src.core.game3.options").block(saved).kantoHoldItem)
  do
    local Exp=require("src.core.game3.battle.experience")
    local Use=require("src.core.game3.item_use")
    local Events=require("src.mods.Runtime")
    local PartyMenu=require("src.ui.game3.party_menu")
    local Daycare=require("src.core.game3.daycare")
    local cut=require("src.core.game3.constants.firered.items").byName.ITEM_HM01_CUT
    assert(require("src.core.game3.bag").add(session.bag,cut,1))
    local function module(file)
      return assert(love.filesystem.load("mods/kanto_field/"..file..".lua"))()
    end
    local lib=wild.world.library
    local loadout=module("loadout")(lib,module("native_move"))
    local function teach()
      assert(require("src.core.game3.party").giveMon(session,4,12))
      local slot=#session.party
      local member=session.party[slot]
      assert(Use.useTm(session,session.bag,cut,slot))
      local h=loadout.remember(session,member)
      assert(h.cutLevel==12 and h.known.MOVE_CUT)
      for _,key in pairs(loadout.equipped(session,member))do assert(key~="004:MOVE_CUT") end
      return member,h
    end
    local function decline()
      assert(Stack.top().id=="kanto_assign_move")
      frames(18)
      press("b")
    end
    local member,h=teach()
    Exp.apply(member,Exp.expForLevel(member,16)-member.exp)
    assert(require("src.core.game3.evolution").apply(member,5,session,session.bag,"level"))
    assert(h.cutLevel==12 and not h.known.MOVE_WIDE_SLASH)
    local function candy(move)
      local offer=Events.call("party.rare_candy_moves",function()end,session,session.party,2)
      assert(Use.useRareCandy(session,member))
      local done=false
      offer(function()done=true end)
      assert(not done and PartyMenu.mode=="message" and h.known[move])
      PartyMenu.dismissMessage()
      decline()
      assert(done and not Stack.top())
      for _,key in pairs(loadout.equipped(session,member))do assert(key~="005:"..move) end
    end
    candy("MOVE_WIDE_SLASH")
    assert(member.level==17 and not h.known.MOVE_VACUUM_CUT)
    local trade=module("union_offer")(lib,loadout,module("union_validation")(lib))
    local text=assert(trade.pack(session,2))
    local received=assert(trade.read(text,{party={},modData={}}))
    assert(received.history.cutLevel==12 and received.history.known.MOVE_WIDE_SLASH)
    Exp.apply(member,Exp.expForLevel(member,21)-member.exp)
    assert(not loadout.remember(session,member).known.MOVE_VACUUM_CUT)
    candy("MOVE_VACUUM_CUT")
    assert(member.level==22 and h.known.MOVE_WIDE_SLASH)
    print("PASS unequipped Cut at 12, evolution, Rare Candy prompts at 17 and 22, and trade history")

    local other,second=teach()
    assert(not second.known.MOVE_WIDE_SLASH and not second.known.MOVE_VACUUM_CUT)
    assert(Daycare.depositRoute5(session,3))
    -- A legacy save has no teaching level. Start at the deposited level
    -- before the withdrawal applies EXP. Existing progress must survive.
    second.cutLevel=nil
    second.known.MOVE_WIDE_SLASH,second.known.MOVE_VACUUM_CUT=true,true
    Events.emit("save.loaded",{game=game,save=session})
    assert(second.cutLevel==12 and not second.known.MOVE_WIDE_SLASH and not second.known.MOVE_VACUUM_CUT)
    assert(h.cutLevel==12 and h.known.MOVE_VACUUM_CUT)
    Daycare.route5Of(session).steps=Exp.expForLevel(other,22)-other.exp
    assert(Daycare.takeRoute5(session)==4 and other.level==22 and not Stack.top())
    Events.emit("script.ended",{completed=true})
    for i=1,2 do
      assert(Stack.top().id=="kanto_learn_move")
      press("a")
      decline()
    end
    assert(not Stack.top() and second.known.MOVE_WIDE_SLASH and second.known.MOVE_VACUUM_CUT)
    print("PASS Day Care pickup offers both Cut techniques after the dialogue")
  end
  press("start")
  assert(require("src.ui.game3.start_menu").isOpen())
  print("PASS Sweet Scent returned control to the field")
  local start=require("src.ui.game3.start_menu")
  session.modData.kantoTime=18*3600
  local font=require("src.ui.game3.frlg_font")
  local draw,shown=font.draw,false
  font.draw=function(line,...)
    if line=="6:00 PM" then shown=true end
    return draw(line,...)
  end
  frames(6)
  font.draw=draw
  assert(shown and session.modData.kantoTime==18*3600,"Start clock missing or advancing")
  for _=1,#start.ENTRIES do
    if start.ENTRIES[start.cursor].id=="tips" then break end
    press("dpdown")
  end
  assert(start.ENTRIES[start.cursor].id=="tips")
  local cursor=start.cursor
  press("a")
  local book=Stack.top().mod
  assert(Stack.top().id=="kanto_help" and book.topic and book.group==1 and book.index==1)
  press("dpleft")
  assert(book.group>1 and book.index==book.count)
  press("a")
  assert(book.group==1 and book.index==1)
  key("down")
  assert(book.group==2 and book.index==1)
  key("x")
  assert(Stack.top().mod==start and start.cursor==cursor)
  press("b")
  assert(not Stack.top())
  print("PASS Tips navigation, wraparound and return to the field")
  assert(love.filesystem.write("field_actions-verified.txt","ok"))
  love.event.quit(0)
end
