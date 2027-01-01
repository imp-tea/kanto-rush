local Stack=require("src.ui.game3.stack")
local Coins=require("src.core.game3.bag").Coins
local Audio=require("src.core.game3.audio")
local SE=require("src.core.game3.se_ids")
local flags=require("src.core.game3.constants.firered.flags").byName
local layer="kanto_arcade"

return function(bundle,games,draw,keyboard)
  -- Each playable machine sets VAR_0x8004 to its seat number and jumps
  -- here. Keep the native Coin Case branch and VM wait/close handshake,
  -- passing the real seat instead of rolling for a lucky machine.
  bundle.scripts["g3:0816c96c"]={
    {op="checkflag",flag=flags.FLAG_GOT_COIN_CASE},
    {op="goto_if",cond=0,target="g3:0816caa0"},
    {op="playslotmachine",0x8004},
    {op="releaseall"},{op="end"},
  }

  -- FireRed has one playslotmachine call site. Use a fresh layer for
  -- every visit so a cleared stack can't pay or resume a previous game.
  require("src.ui.game3.slot_machine").show=function(opts)
    local seat=opts.machineIdx
    local index=seat<7 and 1 or seat<14 and 2 or 3
    local game=games[index]
    local screen={index=index,game=game,phase="ready",age=0,balance=Coins.get(opts.session)}
    local function change(phase)
      screen.phase,screen.age=phase,0
    end
    local function settle()
      local before=Coins.get(opts.session)
      Coins.add(opts.session,screen.round.coins)
      screen.balance=Coins.get(opts.session)
      screen.paid=screen.balance-before
      change("result")
      Audio.playSe(screen.paid>0 and SE.SE_SUCCESS or SE.SE_FAILURE)
    end
    function screen.update()
      screen.age=screen.age+1
    end
    function screen.handleInput(input)
      local a,b=input:wasPressed("a"),input:wasPressed("b")
      if screen.phase=="play" then
        if b or input:wasPressed("start") then change("pause"); return end
        local s=screen.round
        game.step(s,{left=input:isDown("left"),right=input:isDown("right"),
          up=index==1 and input:wasPressed("up") or index~=1 and input:isDown("up"),
          down=input:isDown("down"),a=a})
        if s.over then settle()
        elseif s.sound then Audio.playSe(SE[s.sound]); s.sound=nil end
      elseif screen.phase=="pause" then
        if a or input:wasPressed("start") then change("play")
        elseif b then screen.round.over="CASHED OUT"; settle() end
      elseif screen.age>8 then
        if b then
          Stack.pop(layer)
          opts.onClose()
        elseif a then
          screen.round=game.new(love.math.random)
          change("play")
          Audio.playSe(SE.SE_SELECT)
        end
      end
    end
    function screen.draw() draw(screen,keyboard()) end
    Stack.push(layer,screen,{fullscreen=true,isMenu=true})
  end
end
