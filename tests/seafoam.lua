-- Exercise the imported falls, map scripts and both lanes of the B3F waterfall.
return function(game)
  assert(love.filesystem.getIdentity():match("^kanto%-rush%-verify%-"))
  io.stdout:setvbuf("no")
  local Map=require("src.core.game3.map")
  local Player=require("src.core.game3.player")
  local Field=require("src.core.game3.field")
  local Warp=require("src.core.game3.warp")
  local Space=require("src.core.game3.scripting.space")
  local Flags=require("src.core.game3.scripting.flags")
  local Schema=require("src.core.game3.save_schema_firered")
  local Saves=require("src.core.SaveData")
  local Mods=require("src.mods.Runtime")
  local holes,river,pool="FR_SEAFOAM_ISLANDS_B2F","FR_SEAFOAM_ISLANDS_B3F","FR_SEAFOAM_ISLANDS_B4F"
  local session=Schema.newGame({name="LEAF",gender=1})
  Mods.emit("save.created",{game=game,save=session})
  assert(require("src.core.game3.party").giveMon(session,8,60))
  require("src.core.game3.field_semantics").setVar(session,"repelSteps",200)
  for _,id in ipairs({0x46,0x47,0x4c,0x4d}) do Flags.setFlag(session,nil,id,true) end
  game.driverSpeed=8
  local function frames(n) for _=1,n do coroutine.yield() end end
  local function free()
    return not (Field.isLocked() or Warp.isBusy() or Space.vm:isRunning() or Player.moving)
  end
  local function checkExit()
    for _=1,540 do
      if session.map==pool and free() then break end
      frames(1)
    end
    assert(session.map==pool and Player.cellX==27 and Player.cellY==18 and free(),"Seafoam ride failed")
    assert(Player.surfing and session.surfing and Flags.getVar(Space.store,nil,0x4063)==0)
    game:gamepadpressed(nil,"dpup")
    -- Continue may face south and spend the first input turning around.
    for _=1,30 do
      frames(1)
      if Player.moving then break end
    end
    game:gamepadreleased(nil,"dpup")
    frames(16)
    assert(Player.cellY==17 and Player.surfing and free(),"Cannot swim away from the current")
  end

  -- Both saves predate the fix. Neither has a running fall script.
  local waterfall,landing=Schema.toSaveTable(session),Schema.toSaveTable(session)
  waterfall.map,waterfall.x,waterfall.y,waterfall.surfing=river,26,22,true
  landing.map,landing.x,landing.y,landing.surfing=pool,27,18,false
  assert(Saves.createSlot("firered",true))
  local function resume(save)
    assert(Saves.save(save))
    game:_handleBootAction({action="continue"})
    session=assert(game.session)
    frames(35)
    checkExit()
  end
  resume(waterfall)
  game:returnToTitle({skipIntro=true})
  resume(landing)
  print("PASS Seafoam Continue at the waterfall and old B4F landing")

  for x=25,26 do
    Map.load(nil,game,river,{x=x,y=18,facing="down"})
    frames(20)
    Player.surfing=true
    Player.syncSavePosition(game)
    assert(Player.tryMove("down",game)=="step")
    checkExit()
  end
  print("PASS both Seafoam waterfall lanes outside the scripted fall")

  local function fall(x)
    Map.load(nil,game,holes,{x=x,y=9,facing="up"})
    frames(20)
    assert(Player.tryMove("up",game)=="step")
    frames(150)
    assert(session.map==river and Player.surfing)
  end
  fall(24)
  checkExit()
  Flags.setFlag(Space.store,nil,0x46,false)
  fall(27)
  checkExit()
  Flags.setFlag(Space.store,nil,0x47,false)
  fall(24)
  frames(60)
  assert(session.map==river and free() and Player.surfing and Player.cellX==23 and Player.cellY==9)
  assert(Flags.getFlag(Space.store,nil,0x2d2) and not Flags.getFlag(Space.store,nil,0x2d3))
  print("PASS both B2F holes and zero, one and two B3F boulders")
  assert(love.filesystem.write("seafoam-verified.txt","ok"))
  love.event.quit(0)
end
