-- Run after the real desk, invitation and exit to Viridian in union_room.lua.
return function(game,seat,t,session,d)
  local Flags=require("src.core.game3.scripting.flags")
  local Saves=require("src.core.SaveData")
  local Bag=require("src.core.game3.bag")
  local Prize=require("src.core.game3.battle.prize")
  local w,host=t.walk,seat==1
  local tap,wait,both,untilReady=d.tap,d.wait,d.both,d.untilReady
  local function capture(file)
    game.capturePath=love.filesystem.getSaveDirectory().."/"..file
    untilReady(file,function() return love.filesystem.getInfo(file) end)
  end
  local function path(steps)
    for dir,n in steps:gmatch("(%a+)(%d+)") do
      d.go(dir,(dir=="up" or dir=="down") and "ty" or "tx",tonumber(n))
    end
  end
  local function travel(steps,dir,i)
    if host then path(steps);d.exit(dir,i) end
    d.area(i)
  end
  local pending
  local function fight(id,count)
    d.stage("trainer")
    assert(w.trainer.id==id and not w.trainer.npc.beaten,"Unexpected trainer "..w.trainer.id)
    local before,xp=session.money,session.party[1].exp
    local fs=Saves.persistenceFs()
    local file=Saves.saveFilename(session.version)
    local writeFile=fs.write
    if (id==414 or id==415) and host then
      fs.write=function(path,data,...)
        if path==file..".tmp" and not pending then pending=data end
        return writeFile(path,data,...)
      end
    end
    game.driverSpeed=1
    if host and id==104 then
      -- Leave the guest to finish a trainer battle after the host faints.
      session.party[1].hp,session.party[1].status=1,"BRN"
      session.party[2].hp=0
    end
    both("facing "..id)
    if host then tap() end
    d.stage("battle")
    local m=t.match
    local s=m.state
    local replaying=m.rollback
    for _,battle in ipairs({s,m.display}) do
      assert(battle.world.protectedTeams[1]==(not w.friendlyFire) and battle.world.protectedTeams[2])
    end
    assert(s.coopTrainer==id and m.hud.trainerId==id and m.hud.canConcede and #s.opponents==count)
    assert(#s.world.actors==2+math.min(2,count))
    for _,item in ipairs(s.sides[seat].kit) do
      assert(not require("src.core.game3.battle.catching").isBall(item))
    end
    assert(s.world.actors[seat].selectedTarget==(count==1 and 3 or seat+2))
    assert(s.world.actors[seat].moves[1]=="009:MOVE_WATER_GUN")
    local g=s.ground
    for x=0,g.columns-1 do for y=0,g.rows-1 do
      local tx,ty=g.ox/16+x,g.oy/16+y
      assert(w.area.inside(tx,ty) and g.behaviorAt(tx,ty)==w.area.behaviorAt(tx,ty))
      if g.passable[y*g.columns+x] then assert(w.area.battleTile(tx,ty)>0) end
    end end
    for _,p in ipairs(g.posts) do
      assert(w.area.battleTile(g.ox/16+math.floor(p.x/16),g.oy/16+math.floor(p.y/16))==1)
    end
    for _,p in ipairs(g.spawns) do
      assert(g.passable[math.floor(p.y/16)*g.columns+math.floor(p.x/16)])
    end
    untilReady("trainer throws",function() return m.tick>=252 end)
    assert(s.transfer.mode=="send" and #s.transfer.actors==#s.world.actors)
    untilReady("trainer countdown",function() assert(m==t.match,w.notice);return m.tick>365 end)
    if id==415 then
      capture("misty.png")
      -- The HUD can still render if a failed prediction left the world
      -- pass on a flame shader. Sample the pool and dock between panels.
      local shot=love.image.newImageData("misty.png")
      local width,height=shot:getDimensions()
      local lit=0
      for x=4,12 do for y=5,11 do
        local r,g,b=shot:getPixel(math.floor(width*x/16),math.floor(height*y/16))
        if r+g+b>1 then lit=lit+1 end
      end end
      shot:release()
      assert(lit>20,"Cerulean Gym did not render")
    elseif id==170 then
      capture("mt-moon.png")
    elseif id==414 then
      assert(s.opponents[3].species==95 and s.opponents[3].level==16)
      capture("brock.png")
    elseif id==103 then
      assert(s.opponents[1].level==8)
      tap("x");wait(18)
      assert(not s.ball and not next(s.sides[seat].bag.used))
    elseif id==104 then
      assert(s.opponents[1].level==11)
      untilReady("host out of Pokemon",function()return s.world.actors[1].withdrawn end)
    end
    local sawFaint,sawSend
    untilReady("defeated "..id,function() return t.stage~="battle" end,function()
      if s.knockouts then sawFaint=true;wait(1);return end
      if s.announcement then
        assert(s.transfer.mode=="send")
        for _,a in ipairs(s.transfer.actors) do
          if a.id>=3 then sawSend=true end
        end
      end
      if s.transfer then wait(1);return end
      if m.result then wait(1);return end
      local a=s.world.actors[seat]
      local b=s.world.actors[a.selectedTarget]
      assert(b.hp>0,"Still fighting with a fainted target")
      local dx,dy=b.x-a.x,b.y-a.y
      local dir=math.abs(dx)>math.abs(dy) and (dx>0 and "right" or "left") or (dy>0 and "down" or "up")
      if dx*dx+dy*dy>40*40 then game:keypressed(dir) end
      tap("leftshoulder")
      game:keyreleased(dir)
    end)
    assert(m.result==m.peerResult and not m.failed and m.winner==1,w.notice)
    assert(m.rollback==replaying,"Lost rollback during trainer "..id)
    assert(sawFaint and (count<=2 or sawSend),"Missing knockout or replacement announcement")
    assert(#s.cleared==count and s.deployed==count)
    local slots={}
    for _,row in ipairs(s.cleared) do assert(not slots[row.slot]);slots[row.slot]=true end
    untilReady("trainer rewards",function() assert(t.walk==w,t.message);return t.stage=="walking" end,function()
      if t.stage=="rewards" then tap("b") else wait(1) end
    end)
    fs.write=writeFile
    w.grace=10000
    assert(w.trainers[id].beaten and not w.trainer)
    local save=assert(Saves.decode(d.save()))
    assert(Flags.isTrainerDefeated(save,id)==(host or id==103))
    if not d.misty then
      assert(Flags.hasBadge(save,1)==(host and id==414))
      assert(Bag.get(save.bag,8)==2 and Bag.get(save.bag,327)==(host and id==414 and 1 or 0))
    end
    assert(save.money-before==math.floor(Prize.calc(id,{})*(host and 1 or .75)))
    if host and id==104 then
      assert(save.party[1].hp==1 and not save.party[1].status and save.party[2].hp==0)
      assert(save.party[1].exp==xp)
      print("PASS host lead revived at 1 HP after guest trainer victory")
      require("src.core.game3.party").healAll(session.party)
    else
      -- The walk to Misty can leave a poisoned lead on its last HP.
      -- A knocked-out lead earns no EXP even on a shared win.
      local side=s.sides[seat]
      local hp=side.slot==1 and s.world.actors[seat].hp or side.team[1].hp
      if hp==0 then
        assert(save.party[1].exp==xp)
        local wiped=true
        for slot,mon in ipairs(side.team) do
          if (slot==side.slot and s.world.actors[seat].hp or mon.hp)>0 then wiped=false end
        end
        assert(save.party[1].hp==(wiped and side.initialHealth[1].hp>0 and 1 or 0))
      else assert(save.party[1].exp>xp) end
    end
    print("PASS",session.name,"trainer",id,"cleared",count,"paid",save.money-before,"EXP",save.party[1].exp-xp)
    both("cleared "..id)
    game.driverSpeed=4
  end
  game.driverSpeed=4
  assert(w.northOpen and w.trainers[102].beaten and w.trainers[103].beaten==d.misty)
  if d.misty then
    assert(love.filesystem.load("misty_test.lua"))().play(game,seat,t,session,d,fight,capture)
  else
    travel("left23 up19 left22 up0","up",5)
    travel("up67 left5 up56 right11 up53 left7 up52 left5","up",6)
    travel("up2","up",7)
    if host then
      path("up58 right31 up55 right39 up45 right43")
      assert(t.stage=="walking","Host already beat Rick")
      path("up30")
    end
    both("near Doug")
    if not host then tap("start");tap("dpdown");tap() end
    wait(20);capture("forest.png")
    both("forest views")
    if host then path("up29") end
    fight(103,3)
    if host then path("up27 left42 up19 left27 down23 left23 up10 left11 down27 left7 up23 left6 up22") end
    fight(104,1)
    travel("up13 left5 up10","up",8)
    travel("up2","up",5)
    travel("up2 right8 up0 right9","up",9)
    travel("up26 right22 up12 left8 down17 right15","up",10)
    -- A guest can attract Liam's attention. Declining dialogue or conceding
    -- before a knockout must leave him eligible and both story slots intact.
    if not host then path("up13") end
    d.stage("trainer")
    both("decline Liam")
    if host then tap("b") end
    d.stage("walking")
    d.area(10)
    both("Liam declined")
    if not host then path("down14 up13") end
    d.stage("trainer")
    game.driverSpeed=1
    both("retry Liam")
    if host then tap() end
    d.stage("battle")
    local replay=t.match
    untilReady("concession countdown",function() return replay.tick>365 end)
    if not host then game:keypressed("r") end
    d.stage("walking")
    if not host then game:keyreleased("r") end
    assert(replay.reason=="forfeit" and not w.trainers[142].beaten and w.notice=="You conceded.")
    d.area(10)
    both("Liam conceded")
    if not host then path("down14 up13") end
    fight(142,2)
    if host then path("up4") end
    both("at Brock")
    if not host then tap("start");tap("dpdown");tap();wait(10) end
    capture("gym.png")
    both("gym views")
    if host then tap() end
    fight(414,3)
    if host then
      tap()
      assert(t.stage=="walking" and w.notice:match("already defeated"))
    end
    both("Brock cannot pay twice")
  end
  d.write(session.name..".receipt",session.modData.kantoCoopReceipt)
  d.write(session.name..".exp",tostring(session.party[1].exp))
  d.write(session.name..".money",tostring(session.money))
  if host then tap("start");tap("dpdown");tap() end
  d.stage("notice")
  if host then
    assert(pending and Saves.decode(pending).modData.kantoCoopPending.trainer==(d.misty and 415 or 414))
    assert(Saves.persistenceFs().write(Saves.saveFilename(session.version),pending))
  end
  assert(love.filesystem.write(d.misty and "misty-verified" or "trainers-verified","ok"))
  love.event.quit(0)
end
