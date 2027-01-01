-- One step per field tick (60 Hz). Only the cabinet handles the Coin Case.
local games = {}
local function clamp(x, lo, hi) return math.max(lo, math.min(x, hi)) end

-- Tetrimon. Each partner brings a distinct footprint. Fill a row with
-- four or more tiles of one partner to earn a type bonus.
local blocks = {name="TETRIMON", width=8, height=14, goal=12,
  species={25,7,1,4,35,94},
  shapes={
    {{0,0},{1,0},{1,1},{2,1}},
    {{0,0},{1,0},{0,1},{1,1}},
    {{0,0},{0,1},{1,1}},
    {{0,0},{1,0},{2,0},{2,1}},
    {{0,0},{1,0},{2,0}},
    {{0,0},{2,0},{0,1},{1,1},{2,1}},
  }}
games[1]=blocks

local function fits(s,cells,x,y)
  for _,c in ipairs(cells) do
    local col,row=x+c[1],y+c[2]
    if col<1 or col>blocks.width or row<1 or row>blocks.height or s.rows[row][col] then return false end
  end
  return true
end

local function drawPiece(s)
  if #s.bag==0 then
    for i=1,#blocks.shapes do s.bag[i]=i end
  end
  return table.remove(s.bag,s.random(#s.bag))
end

local function spawn(s)
  s.id,s.next=s.next,drawPiece(s)
  s.cells=blocks.shapes[s.id]
  s.x,s.y,s.fall,s.lock=4,1,0,0
  if not fits(s,s.cells,s.x,s.y) then s.over="STACK FULL" end
end

function blocks.new(random)
  local s={rows={},bag={},random=random,lines=0,coins=0}
  for i=1,blocks.height do s.rows[i]={} end
  s.next=drawPiece(s)
  spawn(s)
  return s
end

function blocks.landing(s)
  local y=s.y
  while fits(s,s.cells,s.x,y+1) do y=y+1 end
  return y
end

local function rotate(s)
  local cells,h={},0
  for _,c in ipairs(s.cells) do h=math.max(h,c[2]) end
  for i,c in ipairs(s.cells) do cells[i]={h-c[2],c[1]} end
  for _,dx in ipairs({0,-1,1,-2,2}) do
    if fits(s,cells,s.x+dx,s.y) then
      s.cells,s.x=cells,s.x+dx
      s.sound="SE_SELECT"
      return
    end
  end
end

local function lock(s)
  for _,c in ipairs(s.cells) do s.rows[s.y+c[2]][s.x+c[1]]=s.id end
  local bonus=0
  s.cleared={}
  for i=blocks.height,1,-1 do
    local row=s.rows[i]
    local count,best={},0
    for j=1,blocks.width do
      local id=row[j]
      if not id then break end
      count[id]=(count[id] or 0)+1
      best=math.max(best,count[id])
      if j==blocks.width then
        s.cleared[#s.cleared+1]=i
        if best>=4 then bonus=bonus+10 end
        table.remove(s.rows,i)
      end
    end
  end
  s.sound="SE_BALL_BOUNCE_2"
  local lines=#s.cleared
  if lines>0 then
    for _=1,lines do table.insert(s.rows,1,{}) end
    s.lines=s.lines+lines
    s.gain=25*lines+15*(lines-1)+bonus
    s.coins=s.coins+s.gain
    s.flash,s.sound=45,"SE_SUCCESS"
    if s.lines>=blocks.goal then
      s.coins,s.over=s.coins+75,"BOARD CLEAR"
      return
    end
  end
  spawn(s)
end

function blocks.step(s,key)
  if s.flash then s.flash=s.flash-1; if s.flash==0 then s.flash=nil end end
  local dx=key.left and -1 or key.right and 1 or 0
  if dx~=s.dir then s.dir,s.repeatIn,s.repeating=dx,0,false end
  if dx~=0 then
    if s.repeatIn==0 and fits(s,s.cells,s.x+dx,s.y) then s.x=s.x+dx end
    s.repeatIn=s.repeatIn+1
    if s.repeatIn==(s.repeating and 4 or 11) then s.repeatIn,s.repeating=0,true end
  end
  if key.a then rotate(s) end
  if key.up then s.y=blocks.landing(s); lock(s); return end
  if fits(s,s.cells,s.x,s.y+1) then
    s.fall,s.lock=s.fall+1,0
    if s.fall>=(key.down and 3 or 40-s.lines*2) then s.y,s.fall=s.y+1,0 end
  else
    s.lock=s.lock+1
    if s.lock>=(key.down and 4 or 20) then lock(s) end
  end
end

-- Magikarp Rapids. A lane is a repeating train of swimmers. Collision
-- checks and rendering use the same centers, including the screen edges.
local river={name="MAGIKARP RAPIDS", goal=5, hop=10, spacing={149,171,144,161},
  velocity={.75,-.92,.72,-1.04}, hitRadius=36}
games[2]=river

function river.new()
  return {x=120,row=0,offset={35,87,12,42},lives=3,time=45*60,crossings=0,coins=0,target=60}
end

function river.nearest(s,lane)
  local gap=river.spacing[lane]
  return (s.x-s.offset[lane]+gap/2)%gap-gap/2
end

local function resetFish(s)
  s.x,s.row,s.jump,s.pause=120,0,nil,36
end

function river.step(s,key)
  for lane,v in ipairs(river.velocity) do
    s.offset[lane]=(s.offset[lane]+v*(1+s.crossings*.18))%river.spacing[lane]
  end
  s.time=s.time-1
  if s.time==0 then s.over="TIME UP"; return end
  if s.pause then
    s.pause=s.pause-1
    if s.pause==0 then s.pause=nil end
    return
  end
  if not s.jump then
    local dx=key.left and -20 or key.right and 20 or 0
    local dy=dx==0 and (key.up and 1 or key.down and -1 or 0) or 0
    if (dx~=0 or dy~=0) and s.x+dx>=20 and s.x+dx<=220 and s.row+dy>=0 then
      s.jump={dx=dx,dy=dy,t=0}
      s.sound="SE_BIKE_HOP"
    end
  end
  local jump=s.jump
  if jump then
    jump.t=jump.t+1
    if jump.t<river.hop then return end
    s.jump=nil
    s.x,s.row=s.x+jump.dx,s.row+jump.dy
  end
  if s.row>#river.velocity then
    s.crossings=s.crossings+1
    local gain=s.x==s.target and 60 or 40
    s.coins,s.notice,s.sound=s.coins+gain,"+"..gain,"SE_SUCCESS"
    if s.crossings==river.goal then
      s.coins,s.over=s.coins+75,"RIVER MASTER"
    else
      s.target=({60,180,40,200,120})[s.crossings+1]
      resetFish(s)
    end
  elseif s.row>0 and math.abs(river.nearest(s,s.row))<river.hitRadius then
    s.lives,s.notice,s.sound=s.lives-1,"SPLASH!","SE_FAILURE"
    if s.lives==0 then s.over="OUT OF LIVES" else resetFish(s) end
  end
end

-- PokéPong. Hit near an end of the paddle to steer. A timed smash
-- accelerates the return until Raichu hits it back.
local pong={name="POKéPONG",goal=5,left=32,right=208,top=24,bottom=151,radius=15}
games[3]=pong

local function serve(s)
  s.x,s.y,s.rally,s.wait=120,88,0,55
  s.vx=-2
  s.vy=({1.15,-1.45,-.92,1.6})[(s.player+s.cpu)%4+1]
  s.power,s.cooldown,s.fast=0,0,false
end

function pong.new()
  local s={py=88,cy=88,player=0,cpu=0,coins=0}
  serve(s)
  return s
end

local function point(s,won)
  if won then
    s.player,s.coins,s.sound=s.player+1,s.coins+35,"SE_SUCCESS"
  else
    s.cpu,s.sound=s.cpu+1,"SE_FAILURE"
  end
  if s.player==pong.goal then s.coins,s.over=s.coins+75,"MATCH WON"
  elseif s.cpu==pong.goal then s.over="MATCH OVER"
  else serve(s) end
end

function pong.step(s,key)
  local function move(y,d)
    return clamp(y+d,pong.top+11,pong.bottom-11)
  end
  s.py=move(s.py,key.up and -2.6 or key.down and 2.6 or 0)
  local target=s.vx>0 and s.y or 88
  local pace=1.48+s.player*.09
  s.cy=move(s.cy,clamp(target-s.cy,-pace,pace))
  if s.wait>0 then s.wait=s.wait-1; return end
  s.cooldown=math.max(0,s.cooldown-1)
  s.power=math.max(0,s.power-1)
  if key.a and s.cooldown==0 then s.power,s.cooldown=12,48 end
  s.x,s.y=s.x+s.vx,s.y+s.vy
  if s.y<pong.top or s.y>pong.bottom then
    s.y=2*clamp(s.y,pong.top,pong.bottom)-s.y
    s.vy=-s.vy
    s.sound="SE_WALL_HIT"
  end
  local left=s.vx<0
  if (left and s.x<=pong.left) or (not left and s.x>=pong.right) then
    local offset=(s.y-(left and s.py or s.cy))/pong.radius
    if math.abs(offset)>1 then point(s,not left); return end
    s.rally=s.rally+1
    s.fast=left and s.power>0
    s.x=left and pong.left or pong.right
    local speed=math.min(3.6,2.1+s.rally*.12)
    s.vx=(left and 1 or -1)*speed*(s.fast and 1.6 or 1)
    s.vy=offset*speed*1.15*(s.fast and 1.6 or 1)
    if not left and math.abs(s.vy)<.8 then s.vy=s.y>88 and -1 or 1 end
    s.sound=s.fast and "SE_SUPER_EFFECTIVE" or "SE_BALL_BOUNCE_1"
  end
end

return games
