-- Heavy Fighting attacks. The cast drives the entire swing (including misses).
-- Only a confirmed contact starts an independent burst at the point of impact.
local K=...
local S,g=K.sim,love.graphics
local pi,sin,cos,max,min,abs=math.pi,math.sin,math.cos,math.max,math.min,math.abs
local tau=2*pi
local M={moves={SEISMIC_TOSS=true,SKY_UPPERCUT=true,ROLLING_KICK=true,ROCK_SMASH=true,
  JUMP_KICK=true,HI_JUMP_KICK=true,DYNAMICPUNCH=true,SUPERPOWER=true}}
local ink={.14,.075,.16}
local white={1,1,.98}
local cream={1,.96,.72}
local gold={1,.77,.17}
local rust={.58,.23,.10}
local fire={1,.32,.04}
local red={.8,.09,.075}
local sand={1,.83,.53}
local stone={.42,.29,.27}
local sea={.025,.47,.40}
local mint={.56,1,.76}
local sky={.42,.94,1}
local blue={.1,.39,.78}
local plum={.38,.09,.38}
local orchid={1,.53,.84}

local function unit(t) return min(1,max(0,t)) end
local function ease(t) return 1-(1-unit(t))^3 end
local function color(c,a) g.setColor(c[1],c[2],c[3],a) end
local function poly(c,a,...) color(c,a);g.polygon("fill",...) end
local function oval(c,a,x,y,w,h)
  if w>0 and h>0 then color(c,a);g.ellipse("fill",x,y,w,h,24) end
end
local function ring(c,a,x,y,w,h,weight)
  if w<=0 or h<=0 then return end
  color(c,a);g.setLineWidth(weight);g.ellipse("line",x,y,w,h,32)
end
local function spark(x,y,r,c,a)
  if r<.5 then return end
  local w=r*.24
  poly(c,a,x-r,y,x,y-w,x+r,y,x,y+w)
  poly(c,a,x,y-r,x+w,y,x,y+r,x-w,y)
  oval(white,a,x,y,w,w)
end

-- A tapered ribbon on a quadratic curve. Join both edges along the tangent
-- normals so even a tight bend keeps a continuous highlight at field scale.
local function stroke(x,y,bx,by,ex,ey,width,base,light,alpha)
  if width<.25 or alpha<=0 then return end
  local px,py,lx,ly,rx,ry
  for i=0,14 do
    local t=i/14
    local u=1-t
    local cx,cy=u*u*x+2*u*t*bx+t*t*ex,u*u*y+2*u*t*by+t*t*ey
    local dx,dy=u*(bx-x)+t*(ex-bx),u*(by-y)+t*(ey-by)
    local w=width*t*u*2/max(.01,math.sqrt(dx*dx+dy*dy))
    local ax,ay,c,d=cx-dy*w,cy+dx*w,cx+dy*w,cy-dx*w
    if i>0 then
      poly(base,alpha,lx,ly,ax,ay,c,d,rx,ry)
      poly(light,alpha,px,py,cx,cy,c,d,rx,ry)
    end
    px,py,lx,ly,rx,ry=cx,cy,ax,ay,c,d
  end
end
-- Circular brush stroke with a narrowing tail. Used in local space so its
-- plane can be tilted without scaling the battler.
local function spiral(x,y,r,start,span,width,base,light,a)
  if a<=0 or width<.25 then return end
  local lx,ly,rx,ry
  for i=0,22 do
    local t=i/22
    local th=start+span*t
    local d=r*(.71+.29*t)
    local h=width*t*(1-t)*2.3
    local dx,dy=cos(th),sin(th)
    local ax,ay,bx,by=x+dx*(d-h),y+dy*(d-h),x+dx*(d+h),y+dy*(d+h)
    if i>0 then
      poly(base,a,lx,ly,ax,ay,bx,by,rx,ry)
      poly(light,a,(lx+rx)/2,(ly+ry)/2,x+dx*d,y+dy*d,bx,by,rx,ry)
    end
    lx,ly,rx,ry=ax,ay,bx,by
  end
end
local function debris(t,r,n)
  for i=1,n do
    local v=unit(t*(1+.22*cos(23*i)))
    local a=unit(3-3*v)
    local theta=tau*i/n+.26
    local d=(.2+.8*ease(v))*r
    local x,y=d*cos(theta),d*.34*sin(theta)
    local h=sin(pi*v)*(10+7*cos(5*i))
    local size=(1.6+.65*sin(7*i))*a
    oval(ink,.28*a,x,y,size*1.25,size*.52)
    g.push();g.translate(x,y-h);g.rotate(i+6*v)
    local u=size
    poly(ink,a,-u*1.5,0,-.2*u,-1.5*u,u*1.4,-.35*u,u,1.35*u,-u,1.1*u)
    poly(stone,a,-u,0,0,-u,u,0,u*.6,u,-u*.6,u*.6)
    poly(sand,a,-u,0,0,-u,u,0,-.4*u,.2*u)
    g.pop()
  end
end

-- Takeoff leads the melee window. Don't move the ground footprint, and let
-- the native body clip finish as the fighter settles back onto the shadow.
local function jumpHeight(high,dt)
  local t=unit((dt+.125)/(high and .33 or .28))
  return (high and 16 or 8)*4*t*(1-t)
end
function M.pose(n,c,age,dir)
  local dt=c.age-c.release
  local wind=unit(c.age/max(.001,c.release))
  local load=sin(pi*wind)
  local thrust=unit(1-abs(dt)/.12)
  local push,lift=0,0
  if n=="JUMP_KICK" or n=="HI_JUMP_KICK" then
    lift=jumpHeight(n=="HI_JUMP_KICK",dt)
    push=thrust*4
    -- The source clip turns through the kick. Reach the extended leg
    -- before hit stop, then hold that pose through the start of travel.
    age=age+wind*.05-min(.06,max(0,dt))
  elseif n=="SKY_UPPERCUT" then
    lift=-3*load+thrust*3
    push=thrust*3
    age=age+wind*.045
  elseif n=="ROLLING_KICK" then
    dir=(c.facing+math.floor(8*wind+.5))%8
    lift=3*load
    age=age+wind*.05
  elseif n=="SEISMIC_TOSS" then
    push=4*thrust-3*load
    lift=-2*load+3*sin(pi*unit(dt/.2))
  elseif n=="ROCK_SMASH" then
    lift=5*load-2*thrust
    age=age+wind*.05
  elseif n=="DYNAMICPUNCH" or n=="SUPERPOWER" then
    push=-4*load+4*thrust
    age=age+wind*.058
  end
  return push*c.dx,push*c.dy-lift,age,dir
end

local function tossHeight(t) return 34*4*t*(1-t) end
function M.tossPose(toss,dir,fx)
  local t=unit(toss.age/toss.duration)
  if not fx or not S.config(toss.recipe).landing_radius then return 14*sin(pi*t),dir end
  local turn=math.floor(8*t+.5)*(toss.dx<0 and -1 or 1)
  return tossHeight(t),(dir+turn)%8
end
function M.flight(toss,add,layer)
  local b=toss.target
  local t=unit(toss.age/toss.duration)
  local lift=tossHeight(t)
  local a=sin(t*pi)
  -- The target may meet a wall partway through. Drop the horizontal
  -- wake there, but keep the vertical streaks on its actual descent.
  local travel=toss.stopped and 0 or 15
  local dx,dy=toss.dx*travel,toss.dy*travel+18*(2*t-1)
  layer(add,b.x+b.hurtX,b.y+b.hurtY-lift,true,function()
    for side=-1,1,2 do
      local x,y=-toss.dy*side*10,toss.dx*side*10
      stroke(x-dx,y-dy,x*1.6-dx*.4,y*1.6-dy*.45-5,x,y,3.5,gold,white,a)
      spiral(0,0,17,side*pi*.5+tau*t,1.9,3*a,rust,cream,a)
    end
  end)
end
local function grab(r,dt)
  local t=unit((dt+.105)/.25)
  local a=unit(t*5)*unit(2-2*t)
  for side=-1,1,2 do
    g.push();g.scale(1,side)
    local gap=13*(1-ease(t*1.7))
    stroke(r*.28,6+gap,r*.75,21+gap,r+2,1+gap,5*a,rust,cream,a)
    g.pop()
  end
end
local function uppercut(dx,dy,r,dt)
  local t=unit((dt+.075)/.28)
  local a=unit(5*t)*unit(2-2*t)
  local side=dx<0 and -1 or 1
  local u=ease(t)
  local x,y=dx*r,dy*r
  -- Keep a sideways bow when the aim and the upward swing are parallel.
  local bend=abs(dy)*10
  local head=14-39*u
  stroke(dx*4,10-16*t*t,x+side*(8+bend),y+16-10*u,x-side*4,y+head,10*a,blue,white,a)
  stroke(x-side*5,y+10,x+side*(12+bend),y-4,x+side*2,y+head-3,4*a,blue,sky,a)
end
local function rolling(r,dt)
  local t=unit((dt+.13)/.32)
  local a=unit(5*t)*unit(2-2*t)
  local head=5.6*(t-.4)
  g.push();g.scale(1,.47)
  spiral(4,0,r-2,head-3.8,3.8,12*a,rust,cream,a)
  spiral(4,0,r+2,head-2.65,2.35,5*a,fire,gold,a)
  g.pop()
end
local function jump(c,r,dt,high)
  local t=unit((dt+.07)/(high and .235 or .195))
  local a=unit(t*5)*unit(2-2*t)
  local h=jumpHeight(high,dt)
  local x,y=c.dx*r,c.dy*r
  local side=c.dx<0 and -1 or 1
  local vertical=abs(c.dy)
  if high then
    stroke(x*.55-side*9*vertical,-h-15+vertical*17,x+side*(6+12*vertical),y*.5-h-6,x,y+4,8*a,red,cream,a)
    stroke(x*.65-side*7*vertical,-h-15+vertical*17,x+side*(11+12*vertical),y*.65-h-5,x+side*4,y,3.5*a,fire,gold,a)
  else
    stroke(0,-h+1,x*.54-side*18*vertical,y*.54+12*(1-vertical),x,y-4,6*a,sea,white,a)
    stroke(x*.15,-h-2,x*.65-side*13*vertical,y*.7+5*(1-vertical),x,y-7,3*a,sea,mint,a)
  end
end
local function landing(high,dt,hit)
  local t=unit((dt-(high and .205 or .155))/.23)
  if t<=0 or t>=1 then return end
  local d=(hit and 10 or high and 23 or 16)*ease(t)
  local a=unit(2-2*t)
  ring(stone,a*.7,0,0,d,d*.32,2)
  ring(cream,a,0,-1,d,d*.32,1)
  if not hit then
    for side=-1,1,2 do
      stroke(0,0,side*d,-1,side*(d+3),-sin(pi*t)*(high and 12 or 6),5*a,stone,sand,a)
    end
  end
end

local function smash(x,y,dy,dt)
  local t=unit((dt+.09)/.21)
  local a=unit(t*4)*unit(2-2*t)
  local endY=y-24*(1-ease(1.8*t))
  local bend=14*abs(dy)
  local top=min(0,y)
  stroke(-bend,-19+top,x*.82+bend,-20+top,x,endY,9*a,rust,cream,a)
  stroke(-bend,-24+top,x*.88+bend,-25+top,x+3,endY-3,3*a,stone,gold,a)
end
local function ignite(r,dt,wind)
  -- The coils tighten around the knuckles through the armored windup.
  local f=ease(dt/.13)
  local a=unit(wind*4)*(1-f)
  local x=5+(r-5)*ease(1+dt/.085)
  local rad=16-9*wind+10*f
  local turn=wind*6+f*pi
  for i=0,2 do
    spiral(x,0,rad,turn+i*tau/3,1.86,4*a,red,gold,a)
  end
  local size=5*wind*(1-f)
  oval(red,a,x,0,size+1,size+1)
  oval(gold,a,x,0,size,size)
  spark(x,0,8*wind,cream,a)
end
local function drive(r,dt,wind)
  local f=ease(dt/.21)
  local a=unit(wind*4)*unit(1-dt/.23)
  for side=-1,1,2 do
    g.push();g.scale(1,side)
    local d=13-9*wind+14*f
    local x=r*ease(1+dt/.09)
    stroke(-14,16*wind+10*f,2,1+9*f,x,d,6*a,plum,orchid,a)
    stroke(-7,18*wind+14*f,2,3+12*f,x-1,d,3*a,plum,white,a)
    g.pop()
  end
end

function M.live(w,b,c,n,tune,add,layer)
  local dt=c.age-c.release
  local wind=unit(c.age/max(.001,c.release))
  local high=n=="HI_JUMP_KICK"
  local jumpKick=high or n=="JUMP_KICK"
  if jumpKick and dt>.15 then
    layer(add,b.x,b.y,false,function() landing(high,dt,c.hadHit) end)
  end
  if dt>.24 then return end
  local x,y=b.x+b.emitterX,b.y+b.emitterY
  local r=c.contactReach or tune.range
  r=r*(S.wallTime(w,x,y,c.dx*r,c.dy*r,tune.radius,-b.emitterY) or 1)
  if r<4 then return end
  local dx,dy=c.dx,c.dy
  local angle=math.atan2(dy,dx)
  if n=="ROLLING_KICK" then
    layer(add,x,y,false,function()
      g.rotate(angle)
      if dx<0 then g.scale(1,-1) end
      rolling(r,dt)
    end)
  elseif n=="ROCK_SMASH" then
    layer(add,x,y,false,function() smash(dx*r,dy*r-b.emitterY,dy,dt) end)
    -- An empty swing still strikes the ground, but never flashes a hit.
    if not c.hadHit and dt>=0 then
      layer(add,x+dx*r,b.y+dy*r,false,function()
        local t=unit(dt/.24)
        ring(stone,1-t,0,0,12*ease(t),4*ease(t),1)
        debris(t,12,4)
      end)
    end
  elseif jumpKick then
    layer(add,x,y,high,function() jump(c,r,dt,high) end)
  elseif n=="SKY_UPPERCUT" then
    layer(add,x,y,false,function() uppercut(dx,dy,r*.85,dt) end)
  else
    layer(add,x,y,n=="SUPERPOWER",function()
      g.rotate(angle)
      if n=="SEISMIC_TOSS" then grab(r,dt)
      elseif n=="DYNAMICPUNCH" then ignite(r,dt,wind)
      elseif n=="SUPERPOWER" then drive(r,dt,wind) end
    end)
  end
end

local function shock(t,r,low)
  local d=r*ease(t)
  local a=unit(2-2*t)
  ring(stone,a,0,0,d,d*.39,3*(1-t))
  ring(cream,a,0,-1,d,d*.39,1.5)
  if not low then
    ring(sand,a,0,0,d*.74,d*.25,1.5)
    for side=-1,1,2 do
      g.push();g.scale(side,1)
      stroke(d*.52,3,d*.9,2,d*1.13,-10*(1-t),7*a,rust,cream,a)
      g.pop()
    end
  end
  debris(t,r*.86,low and 6 or 10)
  spark(0,-3,(low and 11 or 17)*unit(1-3*t),cream,1)
end
local function flare(t)
  local f=ease(t)
  local a=unit(2-2*t)
  for i=1,3 do
    local theta=tau*i/3
    spiral(0,0,7+17*f,theta+f*3,2.2,5.5*a,red,gold,a)
    local r=10+18*f
    spark(r*cos(theta+f),r*sin(theta+f),3.4*a,fire,a)
  end
  -- A second curl travels in the opposite direction inside the blast.
  spiral(0,0,4+12*f,-f*5,-4.2,4*a,fire,cream,a)
  local h=unit(1-3*t)
  if h>0 then
    oval(fire,h,0,0,11*h,11*h)
    spark(0,0,18*h,cream,h)
  end
end
local function launch(t)
  local a=unit(2-2*t)
  local f=ease(t)
  for i=-1,1 do
    local x=i*(6+5*f)
    local y=abs(i)*4-19*f
    stroke(x*.35,y+6*(1-t),x,y-2*(1-t),x*1.3,y-12*(1-t),3.5*a,blue,sky,a)
  end
  ring(white,a,0,-11*f,5+11*f,2+4*f,1)
  spark(0,0,13*unit(1-t*3),white,a)
end
local function compression(t)
  local a=unit(2-2*t)
  for i=0,1 do
    local u=unit(t*1.4-.19*i)
    if i==0 or u>0 then
      local f=ease(u)
      local r=6+16*f
      local x=14*f-6*i
      ring(plum,a*(1-u),x,0,r*.54,r,4)
      ring(i==0 and white or orchid,a*(1-u),x,0,r*.54,r,2)
    end
  end
  for i=-2,2 do
    local x,y=23*ease(t),i*(3+5*ease(t))
    stroke(x-20*(1-t),y*.6,x-8*(1-t),y*.9,x,y,5*a,plum,orchid,a)
  end
  spark(0,0,17*unit(1-t*3),white,a)
end
function M.impact(e,t)
  local n=e.name
  if n=="SEISMIC_TOSS" then return shock(t,28,false) end
  if n=="ROCK_SMASH" then return shock(t,18,true) end
  if n=="SKY_UPPERCUT" then return launch(t) end
  if n=="DYNAMICPUNCH" then return flare(t) end
  g.rotate(e.angle)
  if e.flip then g.scale(1,-1) end
  if n=="SUPERPOWER" then return compression(t) end
  local f=ease(t)
  local a=unit(2-2*t)
  if n=="ROLLING_KICK" then
    g.push();g.scale(1,.76)
    spiral(0,0,10+10*f,4*f,4.3,6*a,rust,gold,a)
    spiral(0,0,9+8*f,pi+4*f,2.8,4*a,fire,cream,a)
    g.pop()
    spark(0,0,11*unit(1-3*t),cream,a)
  else
    local high=n=="HI_JUMP_KICK"
    local edge,light=high and red or sea,high and gold or mint
    g.rotate(high and .5 or -.28)
    for i=-1,1 do
      local d=(high and 24 or 18)*f
      local y=i*(4+8*f)
      stroke(-5+12*f,0,8+6*f,y*.45,d+6,y,6*a,edge,light,a)
    end
    spark(0,0,(high and 15 or 11)*unit(1-3*t),white,a)
  end
end
function M.hit(s,b,c,n,tune)
  local fx=s.vfx
  local slam=n=="SEISMIC_TOSS"
  local ground=slam or n=="ROCK_SMASH"
  local life=slam and .43 or ground and .35 or n=="DYNAMICPUNCH" and .38 or .29
  fx.fighting[#fx.fighting+1]={name=n,age=0,life=life,x=ground and b.x or b.x+b.hurtX,
    y=ground and b.y or b.y+b.hurtY,angle=math.atan2(c.dy,c.dx),flip=c.dx<0}
  if slam then
    fx.ground[#fx.ground+1]={slam=true,age=0,life=life,x=b.x,y=b.y,r=tune.landing_radius+10}
    fx:addTrauma(.19,0,1,2)
  elseif n=="SUPERPOWER" or n=="DYNAMICPUNCH" then
    fx:addTrauma(.13,c.dx,c.dy,1)
  end
  return true
end
return M
