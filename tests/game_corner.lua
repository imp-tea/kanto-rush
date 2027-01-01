-- Exercise the installed machines through FireRed's field scripts.
return function(game)
  assert(love.filesystem.getIdentity():match("^kanto%-rush%-verify%-"))
  io.stdout:setvbuf("no")
  local Stack=require("src.ui.game3.stack")
  local Message=require("src.ui.game3.message")
  local Space=require("src.core.game3.scripting.space")
  local Flags=require("src.core.game3.scripting.flags")
  local Player=require("src.core.game3.player")
  local Schema=require("src.core.game3.save_schema_firered")
  local Coins=require("src.core.game3.bag").Coins
  local session=Schema.newGame({name="LEAF",gender=1})
  require("src.mods.Runtime").emit("save.created",{game=game,save=session})
  session.map,session.x,session.y,session.facing="FR_CELADON_CITY_GAME_CORNER",1,7,"left"
  game:_enterField(session,"continue")
  game.driverSpeed=6
  local function frames(n) for _=1,n do coroutine.yield() end end
  local function press(key)
    game:gamepadpressed(nil,key); frames(1)
    game:gamepadreleased(nil,key); frames(3)
  end
  frames(40)
  press("a"); frames(40)
  assert(Message.isOpen() and not Stack.top(),"Machine requires the Coin Case")
  press("a"); frames(20)
  local flag=require("src.core.game3.constants.firered.flags").byName.FLAG_GOT_COIN_CASE
  Flags.setFlag(Space.store,nil,flag,true)
  assert(Coins.get(session)==0)

  local function puzzle(m)
    local s=m.round
    press("dpleft")
    assert(s.x==3)
    press("a")
    -- Complete two rows with Squirtle, including one matching bonus.
    s.id,s.cells,s.x=2,m.game.shapes[2],7
    s.rows[13]={1,1,1,1,3,4}
    s.rows[14]={1,1,3,3,4,4}
    s.rows[12]={5}
    press("dpup")
    assert(s.lines==2 and s.coins==75 and s.rows[14][1]==5 and #s.rows==14)
    press("b")
    local age=s.fall
    frames(45)
    assert(m.phase=="pause" and s.fall==age and Coins.get(session)==0)
    press("a"); assert(m.phase=="play")
    press("b"); press("b"); frames(12)
    assert(m.phase=="result" and m.paid==75 and Coins.get(session)==75)
    press("a")
    assert(m.round~=s and m.round.coins==0 and Coins.get(session)==75)
    for _=1,16 do
      if m.phase=="result" then break end
      press("dpup")
    end
    assert(m.round.over=="STACK FULL" and Coins.get(session)==75)

    -- A plain single on the last row awards the completion bonus once.
    local last=m.game.new(function() return 1 end)
    last.lines,last.id,last.cells=11,5,m.game.shapes[5]
    last.rows[14]={1,2,3,nil,nil,nil,4,6}
    m.game.step(last,{up=true})
    assert(last.over=="BOARD CLEAR" and last.coins==100)
  end

  local function rapids(m)
    local s=m.round
    game:keypressed("up"); frames(10); game:keyreleased("up")
    assert(s.row==1 and s.lives==3)
    s.offset[1]=s.x%m.game.spacing[1]
    frames(1)
    assert(s.row==0 and s.lives==2)
    s.pause,s.row,s.x=nil,#m.game.velocity,s.target
    game:gamepadpressed(nil,"dpup"); frames(10); game:gamepadreleased(nil,"dpup")
    assert(s.crossings==1 and s.coins==60 and s.row==0)
    s.time=1; frames(2)
    assert(s.over=="TIME UP" and m.paid==60 and Coins.get(session)==135)

    -- Wait for a safe opening on each bank and make all five trips.
    local run=m.game.new()
    for trip,delay in ipairs({230,47,54,47,47}) do
      while run.pause do m.game.step(run,{}) end
      for _=1,delay do m.game.step(run,{}) end
      for _=1,5*m.game.hop do m.game.step(run,{up=true}) end
      assert(run.crossings==trip and run.lives==3)
    end
    assert(run.over=="RIVER MASTER" and run.coins==295)
  end

  local function match(m)
    local s=m.round
    press("dpup")
    assert(s.py<88)
    s.wait,s.x,s.y=0,m.game.left+1,s.py+9
    press("a")
    assert(s.fast and s.vx>0 and s.vy>0)
    s.x,s.y=m.game.right-1,s.cy+40
    frames(1)
    assert(s.player==1 and s.coins==35)
    s.player,s.wait,s.vx,s.x,s.y=4,0,2,m.game.right-1,s.cy+40
    frames(1)
    assert(s.over=="MATCH WON" and s.coins==145 and m.paid==10)
    assert(Coins.get(session)==Coins.MAX_COINS)

    -- Aim off center and time smashes against the live opponent.
    local rally=m.game.new()
    for _=1,3600 do
      local aim=rally.y+10
      m.game.step(rally,{down=aim>rally.py+1.3,up=aim<rally.py-1.3,a=rally.vx<0 and rally.x<45})
      if rally.over then break end
    end
    assert(rally.over=="MATCH WON" and rally.coins==250)
  end

  local checks={puzzle,rapids,match}
  local counts={0,0,0}
  for _,e in ipairs(Space.ensureBundle(nil).events[session.map].bgEvents) do
    if (e.kind==3 or e.kind==4) and e.y>=6 and e.y<=10 then
      local x=e.x+(e.kind==4 and 1 or -1)
      Player.cellX,Player.px,Player.cellY,Player.py=x,x*16,e.y,e.y*16
      Player.facing=e.kind==4 and "left" or "right"
      frames(4)
      local i=math.floor(x/6)+1
      if i==3 and counts[i]==0 then Coins.set(session,Coins.MAX_COINS-10) end
      local before=Coins.get(session)
      press("a"); frames(14)
      if Stack.top() then
        local m=Stack.top().mod
        assert(Stack.top().id=="kanto_arcade" and m.phase=="ready" and m.index==i)
        assert(m.balance==before)
        counts[i]=counts[i]+1
        if counts[i]==1 then
          press("a")
          assert(m.phase=="play" and Coins.get(session)==before)
          checks[i](m)
          frames(12)
        end
      else
        assert(Message.isOpen(),"Expected a reserved or broken machine")
        frames(40)
      end
      press("b"); frames(18)
      assert(not Stack.top() and not Message.isOpen())
    end
  end
  assert(counts[1]==6 and counts[2]==7 and counts[3]==6)
  assert(Coins.get(Schema.fromSaveTable(Schema.toSaveTable(session)))==9999)
  print("PASS Game Corner case gate, 19 machines, three games, replay, cash out, cap and save")
  assert(love.filesystem.write("game_corner-verified.txt","ok"))
  love.event.quit(0)
end
