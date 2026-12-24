-- Close Fighting moves. A brace, throw or charge only paints while the
-- corresponding simulation state exists. Only damaging hits leave a mark.
local K,A=...
local Damage=require("src.core.game3.battle.damage")
local S,g=K.sim,love.graphics
local pi,sin,cos,abs,min,max=math.pi,math.sin,math.cos,math.abs,math.min,math.max
local unit,out,arc,stroke,glint=A.unit,A.out,A.arc,A.stroke,A.glint
local M={moves={REVENGE=true,REVERSAL=true,SUBMISSION=true,VITAL_THROW=true}}
local ink={.15,.08,.22}
local plum={.34,.13,.56}
local violet={.73,.48,1}
local navy={.1,.27,.47}
local aqua={.33,.93,1}
local white={1,1,1}
local cream={1,.96,.79}
local gold={1,.72,.17}
local orange={.98,.37,.085}
local rust={.56,.15,.06}
local wine={.5,.055,.19}
local red={1,.11,.17}

local function strength(power) return unit((power-20)/180) end

function M.pose(n,a,age,dir)
  local c=a.attack
  local dt=c.age-c.release
  local t=unit(c.age/max(c.release,.001))
  local load=sin(pi*t)
  local jab=unit(1-abs(dt)/.14)
  local push,lift=0,0
  if n=="SUBMISSION" then
    -- Pivot into the opponent, then let the body uncoil.
    dir=(c.facing+math.floor(8*t+.5))%8
    push,lift=4*jab-2*load,4*load-2*jab
  elseif n=="REVENGE" then
    push=-4*load+4*jab
    lift=-2*load
  elseif n=="REVERSAL" then
    push=4*jab-2*load
    lift=-3*load+4*jab
  elseif n=="VITAL_THROW" then
    push=2*jab
    lift=-2*load
  end
  return c.dx*push,c.dy*push-lift,age,dir
end

-- Wind up a pair of short forearm sweeps. An absorbed strike changes
-- them to a hot double edge, visible for the rest of the brace.
local function revenge(c,r,dt,t)
  local hot=c.mistyNativePower==120
  local f=out(1+dt/.082)
  local a=unit(1-dt/(c.hadHit and .075 or .19))*unit(6*t)
  local d=8+4*t+(r-12)*f
  local h=12-5*t+6*f
  local sideColor=hot and red or orange
  for side=-1,1,2 do
    g.push();g.scale(1,side)
    stroke(wine,sideColor,cream,a,3+2*f,d-14,h+2,d+2,h+4,d,1-3*f)
    if hot then
      stroke(wine,red,gold,a,3,d-18,h+4,d-1,h+10,d+4,3)
      glint(d-5,h+2,4+2*sin(c.age*26),a)
    end
    g.pop()
  end
end

local function reversal(a,c,r,dt)
  local power=strength(c.reversalPower or Damage.flailPower(a.hp,a.maxHP))
  local t=unit((dt+.125)/.31)
  local fade=unit(t*5)*unit((1-t)*2)
  local head=2.55-3.96*out(t*.86)
  local h=10+9*power
  g.translate(r*.39,0)
  arc(plum,white,fade,r*.59,h,head,-1.93,3+power*4)
  arc(ink,violet,fade,r*.59+4,h+4,head+.34,-1.56,2+power)
  if power>.3 then
    arc(plum,violet,fade*power,r*.59+8,h+7,head+.61,-1.27,3)
    glint((r*.59+2)*cos(head),(h+2)*sin(head),6*fade,fade)
  end
end

function M.live(w,a,c,n,tune,add,layer)
  local dt=c.age-c.release
  local t=unit(c.age/max(c.release,.001))
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  if n=="VITAL_THROW" then
    if dt<0 then
      layer(add,x,y,false,function()
        arc(navy,aqua,t,11,12,A.angle(c)+pi*t,2*pi*t,2.6)
      end)
    end
    return
  end
  if dt>.2 then return end
  local r=tune.range
  r=r*(S.wallTime(w,x,a.y,c.dx*r,c.dy*r,tune.radius) or 1)
  if r<3 then return end
  local angle=A.angle(c)
  if n=="SUBMISSION" then
    local f=out(1+dt/.14)
    local fade=unit(1-dt/.18)*unit(4*t)
    -- The rear half passes behind the sprite as the fighter spins.
    for side=-1,1,2 do
      layer(add,x+c.dx*r*.33*f,y+c.dy*r*.33*f,side<0,function()
        g.rotate(angle-.42)
        local head=pi*(side==1 and 1 or 2)+.32
        arc(rust,cream,fade,9+9*f,6+3*f,head,pi*t,4)
        arc(orange,gold,fade,11+10*f,9+4*f,head-.52,2*t,2)
      end)
    end
    return
  end
  layer(add,x,y,false,function()
    g.rotate(angle)
    if n=="REVENGE" then revenge(c,r,dt,t)
    else reversal(a,c,r,dt) end
  end)
end

-- The open end of the floor ring counts down the actual catch window.
function M.guard(w,b,add,layer)
  local stance=b.statuses.vital_throw
  local recipe=w.library.moves[stance.moveKey]
  if not recipe then return end
  local left=unit(stance.remaining/S.config(recipe).status_duration)
  local a=unit(6*left)
  local r=14+3*left
  layer(add,b.x,b.y-1,false,function()
    local th=pi*2*left-pi*.5
    arc(navy,aqua,a,r,6,th,left*pi*2,2.8)
    glint(r*cos(th),6*sin(th),3*a,a)
  end)
  layer(add,b.x+b.hurtX,b.y+b.hurtY,false,function()
    local d=12+2*sin(pi*left)
    for side=-1,1,2 do
      g.push();g.scale(side,1)
      stroke(navy,aqua,white,a,2.8,d-3,-7,d+5,2,d-5,8)
      g.pop()
    end
  end)
end

local function height(t) return 29*4*t*(1-t) end
function M.tossPose(toss,dir)
  local t=unit(toss.age/toss.duration)
  return height(t),(dir+math.floor(8*t+.5)*(toss.dx<0 and -1 or 1))%8
end
-- Let the thrower follow the turn with its body only. The held input
-- and direction of the next action are independent of this animation.
function M.pivot(w,a,dir)
  for _,toss in ipairs(w.tosses) do
    if toss.owner==a and toss.cast.vitalThrowDistance then
      local t=unit(toss.age/toss.duration)
      local spin=math.floor(8*t+.5)*(toss.dx<0 and -1 or 1)
      return ((dir or a.facing)+spin)%8
    end
  end
  return dir
end
function M.flight(toss,add,layer)
  local t=unit(toss.age/toss.duration)
  local b=toss.target
  local x,y=b.x+b.hurtX,b.y+b.hurtY-height(t)
  local fade=unit((1-t)*5)
  -- Use the same parabola as the hurt sprite. At a wall its remaining
  -- motion is vertical, so the trail no longer travels past the block.
  local distance=toss.stopped and 0 or toss.distance
  local tail=min(.33,t)
  local start=t-tail
  local dx,dy=-toss.dx*distance*tail,-toss.dy*distance*tail
  local rise=height(t)-height(start)
  local bend=height(t)-height(t-tail*.5)-29*tail^2
  layer(add,x,y,true,function()
    for side=-1,1,2 do
      local offset=side*6
      stroke(navy,aqua,white,fade,3.5,dx+offset,dy+rise,dx*.5+offset,dy*.5+bend,offset,0)
    end
  end)
  layer(add,x,y,false,function()
    local turn=toss.dx<0 and 1 or -1
    arc(navy,white,fade,11,11,turn*2*pi*t,-turn*2.5,2.8)
    if t<.25 then glint(0,0,10*(1-4*t),1) end
  end)
end

function M.impact(e,t)
  local f,a=out(t),1-t
  if e.name=="VITAL_THROW" then
    local d=9+16*f
    local color=e.wall and gold or aqua
    for side=-1,1,2 do
      g.push();g.scale(1,side)
      arc(navy,color,a,d,d*.31,pi,pi,4*a)
      g.pop()
    end
    if e.wall then
      g.push();g.translate(0,-8)
      A.rays(gold,a,23,8,f,.44);g.pop()
    end
    for side=-1,1,2 do
      g.push();g.scale(side,1)
      stroke(navy,color,white,a,5,4*f,0,d,-2,d+3,-11*f)
      stroke(navy,aqua,nil,a,3,6*f,-1,d*.61,-5,d*.8,-18*f)
      g.pop()
    end
    glint(0,-3,13*a*a,a)
    return
  end
  g.rotate(e.angle)
  if e.name=="REVENGE" then
    g.translate(8*f,0)
    local color=e.hot and red or orange
    local d=e.hot and 24 or 18
    for side=-1,1,2 do
      g.push();g.scale(1,side)
      stroke(wine,color,cream,a,5*a,-7,0,d*.75,1,d,6+14*f)
      if e.hot then stroke(wine,gold,white,a,4*a,-4,0,14,5,d*.46,18+5*f) end
      g.pop()
    end
    A.rays(color,a,d,8,f,.17)
    glint(0,0,d*.55*a*a,a)
  elseif e.name=="REVERSAL" then
    local d=11+12*e.strength
    g.translate(f*d*.75,0)
    arc(plum,white,a,d,7+d*.7,1-4*f,-3.3,6*a)
    arc(violet,white,a,d+4,11+d*.7,.86-4*f,-2.6,3*a)
    A.rays(violet,a,d,7,f,.42)
    glint(0,0,d*.6*a,a)
  else
    g.translate(11*f,0)
    for side=-1,1,2 do
      g.push();g.rotate(side*.81)
      local r=10+10*f
      arc(rust,cream,a,r,8,side*5*t,side*4,4*a)
      g.pop()
    end
    A.rays(orange,a,19,7,f,.45)
    glint(0,0,10*a*a,a)
  end
end

function M.hit(s,b,c,n,hitIndex)
  local landing=n=="VITAL_THROW" and not hitIndex
  if n=="VITAL_THROW" and not landing then return false end
  local fx=s.vfx
  local e={name=n,age=0,life=landing and .36 or .29,x=b.x+b.hurtX,
    y=landing and b.y or b.y+b.hurtY,angle=A.angle(c),wall=c.wallLanding,
    hot=c.mistyNativePower==120,strength=strength(c.reversalPower or 20)}
  fx.fighting[#fx.fighting+1]=e
  if landing then fx:addTrauma(.19,0,1,2)
  elseif e.hot or e.strength>.5 then fx:addTrauma(.15,c.dx,c.dy,2) end
  return true
end
return M
