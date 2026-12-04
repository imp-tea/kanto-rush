-- Exercise the story entry point inside a disposable profile created by play.py.
return function(game)
  assert(love.filesystem.getIdentity():match("^kanto%-rush%-verify%-"))
  io.stdout:setvbuf("no")
  local function frames(n) for _=1,n do coroutine.yield() end end
  local function ui(button)
    game:gamepadpressed(nil,button)
    frames(1)
    game:gamepadreleased(nil,button)
    frames(2)
  end
  local function waitFor(label, cond, step, limit)
    for _=1,limit do
      if cond() then return end
      step()
    end
    local scene=game.boot and game.boot.newGame
    if scene then
      local names=require("src.ui.game3.new_game_scene")
      for _,t in ipairs(scene.tasks) do for name,fn in pairs(names) do if fn==t.func then print("Active intro task",name) end end end
      print("Intro UI",scene.win and scene.win.menu and scene.win.menu.kind,scene.naming and scene.naming.stage,scene.printer and scene.printer.state)
    end
    error("Timed out during " .. label .. " (" .. tostring(game.phase) .. ", " ..
          tostring(game.boot and game.boot.phase) .. ")")
  end
  local Runtime=require("src.mods.Runtime")
  assert(#(Runtime.errors or {})==0, "Mod failed to load")
  local maps=0
  for _ in pairs(game.kantoMapPatches or {}) do maps=maps+1 end
  assert(maps==47 and game.kantoMapPatches.FR_OAKS_LAB, "Expected 47 story maps including Oak's lab")
  game.driverSpeed=8
  local Items=require("src.core.game3.items_data")
  local id=require("src.core.game3.constants.firered.items").byName.ITEM_X_SPECIAL
  assert(Items.info(500).iconItem==id, "Ability Capsule icon override missing")
  local bag=require("src.ui.game3.bag_chrome")
  assert(bag.iconImage(500), "Could not render the Ability Capsule icon")
  waitFor("project credit",function() return game.boot.phase=="kanto_credit" end,function() ui("start") end,500)
  frames(30)
  assert(game.boot.phase=="kanto_credit" and game.boot.timer>=0.3, "Credit must wait for input after fading in")
  game:mousepressed(120,80,1,false)
  frames(1)
  game:mousereleased(120,80,1,false)
  assert(game.boot.phase=="title", "Clicking the credit should open the FireRed title")
  frames(20)
  waitFor("main menu",function() return game.boot.phase=="menu" end,function() ui("a") end,500)
  waitFor("New Game",function() return game.boot.newGame end,function() ui("a") end,500)
  local oak=false
  waitFor("Oak's introduction",function() return game.phase=="field" end,function()
    local scene=game.boot and game.boot.newGame
    oak=oak or (scene and scene.section=="oak")
    local menu=scene and scene.win and scene.win.menu
    if menu and menu.kind=="names" and menu.cursor==0 then ui("dpdown")
    elseif scene and scene.naming then ui("start"); ui("a")
    else ui("a") end
  end,6000)
  local session=assert(game.session)
  assert(oak and session.map=="FR_PLAYERS_HOUSE_2F","New Game did not reach the player's bedroom: "..tostring(session.map))
  print("PASS New Game through Oak's introduction into the bedroom")
  local speedOption=require("src.core.GameSpeed").optionKey(game:speedCategory())
  for _,trigger in ipairs({"triggerleft","triggerright"}) do
    local speed=game.options[speedOption]
    game:gamepadaxis(nil,trigger,1)
    frames(1)
    game:gamepadaxis(nil,trigger,0)
    assert(game.options[speedOption]==speed,"Default trigger changed field speed: "..trigger)
  end
  local Player=require("src.core.game3.player")
  local Map=require("src.core.game3.map")
  local Collision=require("src.core.game3.collision")
  local Message=require("src.ui.game3.message")
  local Choice=require("src.ui.game3.choice")
  local Field=require("src.core.game3.field")
  local Space=require("src.core.game3.scripting.space")
  local Naming=require("src.ui.game3.naming")
  local Stack=require("src.ui.game3.stack")
  local Flags=require("src.core.game3.scripting.flags")
  local function battle()
    for _,l in ipairs(Stack._layers) do if l.id=="kanto_field_battle" then return l.mod end end
  end
  local dirs={{"right",1,0},{"up",0,-1},{"down",0,1},{"left",-1,0}}
  local function direction(targetX,targetY)
    local queue={{Player.cellX,Player.cellY}}
    local seen={[Player.cellX..","..Player.cellY]=true}
    local at=1
    while at<=#queue do
      local row=queue[at]; at=at+1
      for _,d in ipairs(dirs) do
        local x,y=row[1]+d[2],row[2]+d[3]
        local key=x..","..y
        if not seen[key] and Collision.canEnter(game,x,y,{dir=d[1],fromX=row[1],fromY=row[2],elevation=Player.elevation}) then
          if x==targetX and y==targetY then return row[3] or d[1] end
          seen[key]=true
          queue[#queue+1]={x,y,row[3] or d[1]}
        end
      end
    end
  end
  local function step(key)
    local x,y=Player.cellX,Player.cellY
    game:keypressed(key)
    for i=1,26 do
      frames(1)
      if Player.moving or x~=Player.cellX or y~=Player.cellY then break end
    end
    game:keyreleased(key); frames(14)
  end
  local function walk(x,y)
    local start=Map.current
    for i=1,75 do
      if Map.current~=start or (Player.cellX==x and Player.cellY==y) then return end
      local key=direction(x,y)
      assert(key,"No path in "..start.." from "..Player.cellX..","..Player.cellY.." to "..x..","..y)
      step(key)
    end
    error("Walk timed out: "..Map.current.." at "..Player.cellX..","..Player.cellY.." to "..x..","..y)
  end
  frames(100)
  walk(10,2)
  waitFor("bedroom stairs",function() return Map.current=="FR_PLAYERS_HOUSE_1F" end,function() step("left") end,15)
  frames(60);walk(4,8)
  waitFor("front door",function() return Map.current=="FR_PALLET_TOWN" end,function() step("down") end,15)
  frames(60);walk(12,1)
  local function dialogue()
    if Choice.isOpen() or Message.isOpen() then ui("a")
    else frames(3) end
  end
  waitFor("Oak escort to lab",function() return Map.current=="FR_OAKS_LAB" and Flags.getVar(Space.store,nil,0x4055)==2 and not Player.moving and not Field.isLocked() and not Space.vm:isRunning() and not Message.isOpen() end,dialogue,2500)
  print("PASS walked from bedroom to Oak's lab")
  frames(20)
  local ball=assert(require("src.core.game3.objects").find(7), "Charmander ball missing")
  walk(ball.cellX,ball.cellY+1)
  waitFor("settle at starter ball",function() return not Player.moving end,function() frames(1) end,120)
  game:keypressed("up")
  waitFor("face starter ball",function() return Player.facing=="up" end,function() frames(1) end,45)
  game:keyreleased("up"); frames(4)
  assert(Player.cellX==ball.cellX and Player.cellY==ball.cellY+1)
  ui("a")
  waitFor("choose Charmander",function()
    return session.party[1] and Flags.getVar(Space.store,nil,0x4055)==3 and not Field.isLocked() and not Space.vm:isRunning() and not Message.isOpen()
  end,function()
    if Choice.isOpen() and session.party[1] then ui("b")
    elseif Naming.isOpen() then ui("start"); ui("a")
    else dialogue() end
  end,1800)
  assert(session.party[1].species==4,"Selected species "..tostring(session.party[1].species))
  waitFor("starter follower",require("src.world.game3.Follower").actor,function() frames(1) end,120)
  print("PASS chose Charmander in Oak's lab")
  walk(10,6); walk(8,6)
  game:keypressed("down")
  for _=1,180 do frames(1); if Space.vm:isRunning() then break end end
  game:keyreleased("down")
  waitFor("first rival battle",battle,dialogue,1800)
  local s=assert(battle())
  assert(s.firstBattle and s.trainerId==326)
  waitFor("rival tutorial",function() return s.intro<=0 and not s.tutorial and not s.introPrompt and not s.transfer end,function() ui("a") end,1500)
  local a,b=s.world.actors[1],s.world.actors[2]
  local hp=b.hp
  local cast
  local hit=false
  local function fight()
    local dx,dy=b.x-a.x,b.y-a.y
    local n=math.max(1,math.sqrt(dx*dx+dy*dy))
    game:gamepadaxis(nil,"rightx",dx/n); game:gamepadaxis(nil,"righty",dy/n)
    game:gamepadaxis(nil,"leftx",n>12 and dx/n or 0); game:gamepadaxis(nil,"lefty",n>12 and dy/n or 0)
    if a.attack then cast=a.attack; frames(1) else ui("leftshoulder") end
    hit=hit or (b.hp<hp and cast and cast.released)
  end
  waitFor("first rival battle result",function() return s.world.winner end,fight,12000)
  assert(hit,"A released player move must deal damage in the field battle")
  print("PASS gamepad Scratch dealt damage, first rival battle result",s.world.winner==1 and "win" or "loss")
  for _,axis in ipairs({"rightx","righty","leftx","lefty"}) do game:gamepadaxis(nil,axis,0) end
  waitFor("return to exploration",function() return not battle() and not Field.isLocked() and not Space.vm:isRunning() and not Message.isOpen() end,
    function() ui("a") end,3000)
  assert(game.session==session and game.phase=="field" and #(Runtime.errors or {})==0)
  assert(not package.loaded["src.import.RomImporter"] and not package.loaded["src.import.LauncherView"])
  print("PASS resumed exploration in "..session.map)
  assert(love.filesystem.write("story-verified.txt","New Game, starter, first rival field battle and return\n"))
  love.event.quit(0)
end
