local mod,library,poses=...
local g=love.graphics
local Font=require("src.ui.game3.frlg_font")
local floor=math.floor
local ink={.055,.075,.17}
local navy={.105,.15,.29}
local ice={.75,.87,1}
local white={1,1,1}
local gold={1,.84,.28}
local mint={.34,1,.79}
local rose={1,.48,.52}
local accent={rose,mint,gold}
local colors={gold,{.21,.72,1},{.30,.88,.48},{1,.39,.19},{1,.55,.76},{.66,.48,1}}
local function box(x,y,w,h,c)
  g.setColor(c)
  g.rectangle("fill",floor(x),floor(y),w,h)
end

local function text(str,x,y,c,large)
  local opts={small=not large,color=c or white,shadow=ink}
  Font.draw(str,floor(x-Font.measure(str,opts)/2),y,opts)
end

-- The same directional Rescue Team clips used by the field fighters.
local sprites={}
local function mon(id,x,y,dir,t,k,waterline)
  local sprite=sprites[id]
  if not sprite then
    local body=library.bodies[tostring(id)]
    local idle
    for _,clip in ipairs(body.clips) do
      if clip.native.body_animation_id==7 then idle=clip; break end
    end
    local image=mod.assets:image(idle.image)
    image:setFilter("nearest","nearest")
    sprite={clip=idle,image=image,quads={}}
    sprites[id]=sprite
  end
  local f=poses.frameAt(sprite.clip,dir,t/60,library.timebase.seconds_per_tick,true)
  local r=f.rect
  local quad=sprite.quads[f]
  if not quad then
    -- Clip at the water surface in the source frame, keeping native pixels.
    local height=waterline and f.origin[2]-waterline or r[4]
    quad=g.newQuad(r[1],r[2],r[3],height,sprite.image:getDimensions())
    sprite.quads[f]=quad
  end
  k=k or 1
  g.setColor(white)
  g.draw(sprite.image,quad,floor(x+(f.offset[1]-f.origin[1])*k),floor(y+(f.offset[2]-f.origin[2])*k),0,k,k)
end

local function ball(x,y,hot)
  local red=hot and gold or rose
  box(x-3,y-4,6,9,ink); box(x-4,y-3,8,7,ink)
  box(x-3,y-2,6,2,red); box(x-2,y-3,4,1,red)
  box(x-3,y+1,6,2,white); box(x-2,y+3,4,1,ice)
  box(x-1,y-1,3,3,ink); box(x,y,1,1,white)
end

local function tile(x,y,id,ghost)
  local c=colors[id]
  box(x,y,10,10,ink)
  box(x+1,y+1,9,9,c)
  if ghost then box(x+2,y+2,7,7,navy); return end
  box(x+2,y+1,6,1,white)
  box(x+2,y+8,7,2,{0,0,.25,.28})
  box(x+3,y+4,1,2,ink); box(x+7,y+4,1,2,ink)
end

local function blocks(game,s,t,a)
  for i=0,7 do box(0,i*20,240,10,{.14,.18,.33}) end
  box(77,7,86,146,rose); box(78,8,84,144,ink)
  local function cell(x,y,id,ghost)
    tile(70+x*10,y*10,id,ghost)
  end
  for i,row in ipairs(s.rows) do
    for j=1,game.width do
      if row[j] then cell(j,i,row[j])
      else box(70+j*10,i*10,9,9,navy) end
    end
  end
  local landing=game.landing(s)
  for _,c in ipairs(s.cells) do cell(s.x+c[1],landing+c[2],s.id,true) end
  for _,c in ipairs(s.cells) do cell(s.x+c[1],s.y+c[2],s.id) end
  text(game.name,38,7,rose,true)
  mon(game.species[s.id],38,60,1,t,1.5)
  text("ROWS",38,70,ice)
  text(s.lines.." / "..game.goal,38,84,white,true)
  box(7,107,63,39,ink)
  text("COINS",38,109,ice)
  text("+"..s.coins,38,125,gold,true)
  text("NEXT",201,7,mint)
  for _,c in ipairs(game.shapes[s.next]) do tile(186+c[1]*10,27+c[2]*10,s.next) end
  mon(game.species[s.next],201,76,7,t)
  if s.flash and s.flash>31 then
    for _,row in ipairs(s.cleared) do
      local x=80+(45-s.flash)*3
      box(x,row*10+3,math.max(0,80-(x-80)*2),3,gold)
    end
  end
  if s.flash then text("+"..s.gain.." COINS",201,81,gold) end
  text(a.."  Spin",201,98)
  text("Up  Drop",201,114)
  text("Down  Fast",201,130)
end

local function bank(y)
  box(0,y,240,16,{.18,.58,.38})
  box(0,y+2,240,12,{.44,.79,.36})
  for x=2,239,20 do
    box(x,y+6,2,4,{.25,.68,.37}); box(x+2,y+8,2,3,{.25,.68,.37})
    box(x+8,y+11,3,1,{.69,.93,.42})
  end
end

local foam={.77,1,1}
local spray={.35,.86,.98}
local function swimmer(x,y,v,t)
  local dir=v>0 and 1 or -1
  local bob=floor(math.sin(t*.1+x*.04)+.5)
  mon(130,x,y+46+bob,dir==1 and 2 or 6,t,1,34)
  -- Break up the waterline with a curling bow wave and trailing wake.
  local line=y+11+bob
  box(x-31,line,62,2,spray)
  for j=-2,2 do
    local dx=j*12
    box(x+dx-6,line+floor(math.sin(t*.16+j)),9,1,foam)
  end
  box(x+dir*29-3,line-2,6,2,foam)
  box(x+dir*32-1,line-4,2,2,foam)
  box(x-dir*36-6,line-1,12,1,spray)
  box(x-dir*45-3,line+1,6,1,foam)
end

local rowY={ [0]=152,130,103,76,49,26 }
local function river(game,s,t)
  for lane,v in ipairs(game.velocity) do
    local y=rowY[lane]
    box(0,y-15,240,28,lane%2==1 and {.12,.56,.77} or {.10,.48,.70})
    for i=0,7 do
      local x=(i*33+v*t*.5)%255-8
      box(x,y-8,7,1,{.48,.88,.96})
      box(x+7,y-9,3,1,{.48,.88,.96})
      box(x+15,y+6,4,1,{.25,.71,.86})
    end
    local gap=game.spacing[lane]
    for x=s.offset[lane]-gap,290,gap do
      swimmer(x,y,v,t+lane*14)
    end
  end
  bank(18); bank(144)
  local tx=s.target
  box(tx-6,19,12,14,ink); box(tx-8,21,16,10,ink)
  box(tx-5,20,10,12,gold); box(tx-7,22,14,8,gold)
  box(tx-4,22,8,8,{.66,.36,.12}); box(tx-2,23,4,6,gold)
  box(tx-5,21,4,2,floor(t/16)%2==1 and gold or white)
  local jump=s.jump
  local p=jump and jump.t/game.hop or 0
  local x=s.x+(jump and jump.dx*p or 0)
  local y=rowY[s.row]
  if jump then y=y+(rowY[s.row+jump.dy]-y)*p end
  box(x-7,y+4,14,2,{.03,.20,.35,.5})
  local dir=jump and (jump.dx<0 and 6 or jump.dx>0 and 2 or jump.dy<0 and 0) or 4
  mon(129,x,y+2-8*math.sin(p*math.pi)-math.abs(math.sin(t*.12))*2,dir,t,.8)
  box(0,0,240,18,ink)
  text(s.crossings.." / "..game.goal,21,1,mint,true)
  text("LIVES  "..s.lives,77,1)
  text(math.ceil(s.time/60).." s",139,1,s.time<600 and rose or white,true)
  text("+"..s.coins.." COINS",201,1,gold)
  if s.pause then
    box(77,78,86,20,ink); text(s.notice,120,80,gold,true)
  end
end

local function pong(game,s,t,a)
  box(0,19,240,137,mint)
  box(0,21,240,133,{.05,.39,.39})
  for i=0,5 do box(i*40,21,20,133,{.07,.42,.42}) end
  for y=23,152,8 do box(119,y,2,4,{.46,.81,.70}) end
  box(0,86,240,2,{.24,.60,.54})
  box(28,21,2,133,navy); box(210,21,2,133,navy)
  box(0,0,240,19,ink)
  text("YOU  "..s.player,31,1,gold,true)
  text("+"..s.coins.." COINS",120,1,white)
  text(s.cpu.."  RAICHU",201,1,rose,true)
  mon(25,15,s.py+9,2,t)
  mon(26,224,s.cy+9,6,t)
  local function paddle(x,y,c)
    box(x-1,y-15,6,31,ink); box(x,y-14,4,29,c)
    box(x+1,y-13,1,26,white)
  end
  paddle(25,s.py,s.power>0 and white or gold)
  paddle(211,s.cy,rose)
  box(0,157,floor(240*(1-s.cooldown/48)),3,gold)
  if s.wait>0 then
    box(78,49,84,21,ink)
    text("GET READY",120,51,gold,true)
    box(65,108,110,19,ink)
    text(a.."  Smash before hit",120,109)
  end
  if s.fast then
    for i=1,4 do box(s.x-s.vx*i,s.y-s.vy*i,5-i,5-i,gold) end
  end
  ball(s.x,s.y,s.fast)
end

local function banner(i,t)
  box(0,0,240,60,ink)
  local c=accent[i]
  for x=3,239,8 do
    box(x,2,4,2,(x+floor(t/6)*8)%32<10 and white or c)
    box(x,57,4,2,(x-floor(t/6)*8)%32<10 and white or c)
  end
  if i==1 then
    for j,id in ipairs({1,4,7}) do mon(id,48+(j-1)*72,49,0,t+j*12,1.5) end
    for j=0,1 do
      tile(74+72*j,24,3+j); tile(84+72*j,24,3+j)
      tile(74+72*j,34,3+j)
    end
  elseif i==2 then
    for x=0,230,20 do box(x,45,14,2,mint); box(x+14,43,6,2,mint) end
    swimmer(52,32,1,t); swimmer(188,32,-1,t)
    mon(129,120,46-11*math.abs(math.sin(t*.08)),0,t,1.5)
  else
    mon(25,46,48,2,t,1.5); mon(26,194,48,6,t,1.5)
    box(68,19,4,26,gold); box(168,19,4,26,rose)
    ball(120+44*math.sin(t*.07),32+12*math.sin(t*.14),false)
  end
end

local views={blocks,river,pong}
return function(screen,keyboard)
  local i,game,s,t=screen.index,screen.game,screen.round,screen.age
  local a,b=keyboard and "Z" or "A",keyboard and "X" or "B"
  g.push("all")
  box(0,0,240,160,navy)
  if screen.phase=="play" then
    views[i](game,s,t,a)
  else
    banner(i,t)
    local title=game.name
    local one,two,three,yes,no
    if screen.phase=="ready" then
      if i==1 then
        one="Fill 12 rows. Match 4 in a row for extra!"
        two="Left / Right move. "..a.." spins."
        three="Down speeds up. Up drops."
      elseif i==2 then
        one="Cross 5 times. Dodge GYARADOS!"
        two="Use directions to hop. Hold to repeat."
        three="Land on gold for 20 extra COINS."
      else
        one="Beat RAICHU to 5 points!"
        two="Tap "..a.." just before impact to smash."
        three="Up / Down move. Aim with the ends."
      end
      yes,no="Play","Exit"
    elseif screen.phase=="pause" then
      title="PAUSED"
      one=game.name
      two=s.coins.." COINS earned"
      three="Cash out to end this round."
      yes,no="Resume","Cash out"
    else
      title=s.over
      one=({"Rows  "..(s.lines or 0),"Crossings  "..(s.crossings or 0),
        (s.player or 0).."  to  "..(s.cpu or 0)})[i]
      two="+"..screen.paid.." COINS"
      three=screen.paid<s.coins and "COIN CASE full!" or "COIN CASE   "..screen.balance.." / 9999"
      yes,no="Replay","Exit"
    end
    text(title,120,61,accent[i],true)
    text(one,120,78)
    text(two,120,93,gold)
    text(three,120,108,ice)
    box(0,127,240,33,ink)
    text(a.."  "..yes,56,128,mint,true)
    text(b.."  "..no,184,128,white,true)
    if screen.phase=="ready" then
      text("Free play     "..b.."  Pause     Case  "..screen.balance,120,143,ice)
    else text("GAME CORNER",120,143,ice) end
  end
  g.pop()
end
