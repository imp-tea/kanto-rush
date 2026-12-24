-- Sweeps are drawn in the cast's local frame. Detached impacts stay at
-- the hit position, so a target can slide clear of its own hit flash.
local K,emitters=...
local Damage=require("src.core.game3.battle.damage")
local S,g=K.sim,love.graphics
local pi,cos,sin,abs,min,max=math.pi,math.cos,math.sin,math.abs,math.min,math.max
local M={moves={GUILLOTINE=true,SCRATCH=true,STRENGTH=true,SUPER_FANG=true,
  TAKE_DOWN=true,FLAIL=true,BARRAGE=true,PRESENT=true}}
local ink={.15,.09,.16}
local metal={.31,.34,.43}
local silver={.78,.81,.86}
local white={1,1,1}
local pearl={1,.96,.79}
local gold={1,.75,.16}
local amber={.97,.4,.065}
local umber={.45,.19,.08}
local wine={.51,.045,.14}
local red={.96,.17,.21}
local leaf={.59,.82,.21}
local pine={.19,.36,.09}
local function unit(t) return min(1,max(0,t)) end
local function out(t) return 1-(1-unit(t))^3 end
local function angle(c) return math.atan2(c.dy,c.dx) end
local function tint(c,a) g.setColor(c[1],c[2],c[3],a) end
local function oval(c,a,x,y,r,h)
  if r>0 and h>0 then tint(c,a);g.ellipse("fill",x,y,r,h,20) end
end
local function glint(x,y,d,a)
  if d<.5 then return end
  local w=d*.19
  tint(white,a)
  g.polygon("fill",x-d,y,x,y-w,x+d,y,x,y+w)
  g.polygon("fill",x,y-d,x-w,y,x,y+d,x+w,y)
end

-- A curved double taper with a separate cutting edge. The gradient runs
-- across the stroke and follows the normal as the blade turns.
local path={}
local function stroke(shade,face,edge,a,width,x,y,cx,cy,ex,ey)
  if a<=0 or width<.2 then return end
  local ax,ay,bx,by,dx,dy=x,y,x,y,x,y
  for i=1,12 do
    local t=i/12
    local u=1-t
    local px,py=u*u*x+2*t*u*cx+t*t*ex,u*u*y+2*t*u*cy+t*t*ey
    local vx,vy=u*(cx-x)+t*(ex-cx),u*(cy-y)+t*(ey-cy)
    local w=width*4*t*u/max(.01,(vx*vx+vy*vy)^.5)
    local nx,ny=-vy*w,vx*w
    local x1,y1,x2,y2=px-nx*.6,py-ny*.6,px+nx*.6,py+ny*.6
    tint(shade,a)
    g.polygon("fill",ax,ay,bx,by,x2,y2,x1,y1)
    local x3,y3=px-nx*.32,py-ny*.32
    tint(face,a)
    g.polygon("fill",dx,dy,bx,by,x2,y2,x3,y3)
    ax,ay,bx,by,dx,dy=x1,y1,x2,y2,x3,y3
  end
  if edge then
    tint(edge,a)
    g.setLineWidth(1)
    for i=1,11 do
      local t=i/12
      local u=1-t
      path[2*i-1],path[2*i]=u*u*x+2*t*u*cx+t*t*ex,u*u*y+2*t*u*cy+t*t*ey
    end
    g.line(path)
  end
end

local function fury(a)
  return (Damage.flailPower(a.hp,a.maxHP)-20)/180
end
function M.pose(n,a)
  local c=a.attack
  local dt=c.age-c.release
  local t=unit(c.age/max(c.release,.001))
  if n=="FLAIL" then
    local amplitude=(2+3*fury(a))*(1-out(dt/.2))
    return sin(t*2*pi+dt*26)*amplitude,-abs(sin(dt*23))*amplitude
  elseif n=="PRESENT" or n=="BARRAGE" then
    local beat=n=="BARRAGE" and dt>0 and dt<.66 and dt%.18 or dt
    local recoil=-2*unit(1-abs(beat)/.105)
    return c.dx*recoil,c.dy*recoil
  end
  local wind=n=="SCRATCH" and 1 or n=="TAKE_DOWN" and 2 or 3
  local kick=n=="STRENGTH" and 5 or n=="TAKE_DOWN" and 2 or 3
  local off=-wind*t+(wind+kick)*out(1+dt/.043)-kick*out(dt/.14)
  return off*c.dx,off*c.dy
end

-- The two blades open through the charge, hover for the aim lock and
-- cross on release. A specular highlight travels from heel to tip.
local function shear(t,dt,r)
  local close=unit(1+dt/.075)^3
  local fade=unit(1-dt/.14)*out(t*3)*(1-.52*close)
  local lift=out(t*1.7)
  local d=r*(.57+.43*lift)+3*out(dt/.18)
  for side=-1,1,2 do
    g.push()
    g.scale(1,side)
    local y=(5+12*lift)*(1-close)
    local tip=y-12*close
    local heel=y*.38+13*close
    local mid=y+11-12*close
    stroke(ink,metal,nil,fade,6,4,heel,d-5,mid,d+11,tip-7)
    stroke(metal,silver,white,fade,3.7,5,heel-1,d-5,mid-2,d+11,tip-7)
    local f=unit((t-.35)*1.65)
    local u=1-f
    glint(5*u*u+2*u*f*(d-5)+f*f*(d+11),u*u*(heel-1)+2*u*f*(mid-2)+f*f*(tip-7),
      (2+5*sin(f*pi))*lift,fade)
    if dt>-.055 and dt<0 then
      stroke(wine,red,pearl,fade,2.2,6,heel+3,d,mid+3,d+10,tip-2)
    end
    g.pop()
  end
end

local function scratch(dt,d)
  if dt<-.048 or dt>.13 then return end
  g.push()
  g.translate(d+2,0);g.rotate(-.55)
  for i=-1,1 do
    local f=unit((dt+.041-.008*i)/.155)
    local open=out(f*3)
    local tail=unit((f-.45)/.55)
    local x=i*4
    local l=10-abs(i)*1.5
    stroke(ink,silver,white,1-tail,2.2,x-4,-l+2*l*tail,x+4,0,x-2,-l+2*l*open)
  end
  g.pop()
end

-- Opposed ivory hooks tighten around the bite. Leave the center open
-- during the windup, even when the opponent fills the entire gap.
local function bite(t,dt,d,hit)
  local shut=unit(1+dt/.052)^2
  local a=out(t*1.5)*unit(1-dt/(hit and .052 or .13))
  local gap=5+9*unit(t*1.5)-10*shut+7*out(dt/.17)
  g.translate(d*(.65+.35*out(t)),0)
  for side=-1,1,2 do
    g.push()
    g.scale(side,side)
    stroke(ink,wine,nil,.85*a,3.5,-14,gap-2,-4,gap+9,12,gap-2)
    for j=0,1 do
      local x=7-12*j
      local length=11-4*j
      stroke(ink,pearl,white,a,4.8-j,x-3,gap+3,x+4,gap+2,x+1,gap-length)
    end
    g.pop()
  end
end

local function shove(t,dt,r,hit)
  local f=out(dt/.17)
  local a=unit(1-dt/(hit and .052 or .21))*t
  local d=r*(.36+.35*t*t+.29*f)
  for i=0,2 do
    local x=d-5*i
    local h=5+5*t+9*f-2*i
    stroke(umber,i==0 and gold or pearl,white,a*(1-.22*i),4-i,
      x-8,-h,x+8,0,x-8,h)
  end
end

local function rush(dt,r)
  local t=unit(dt/.18)
  local a=out(t*6)*unit((1-t)*3)
  -- Keep the shoulder ahead of the sprite for the duration of the lunge.
  local d=r*.93
  for side=-1,1,2 do
    g.push();g.scale(1,side)
    stroke(wine,amber,pearl,a,4.5,-2,13,d-4,13,d,0)
    stroke(umber,pearl,nil,a*.7,1.6,3,8,d-4,7,d-2,1)
    g.pop()
  end
end

-- Two interrupted arcs leave room for the fighter. They sweep through
-- different angles and radii as Flail climbs its native power bands.
local function flail(a,dt,r)
  local power=fury(a)
  local t=unit((dt+.135)/.34)
  if t<=0 or t>=1 then return end
  local fade=sin(t*pi)^.5
  local h=9+10*power
  g.translate(r*.25,0)
  for i=-1,1,2 do
    g.push()
    g.rotate(i*(1.7-3.9*t)+.65)
    g.scale(1,i)
    local d=h*(1+i*.1)
    stroke(umber,power>.4 and gold or pearl,white,fade,3+power*2,
      -d*.96,3,-d*.3,-d*1.68,d,-d*.44)
    stroke(amber,pearl,nil,fade*power,2,-d*1.14,1,-d*.55,-d*1.65,d*.62,-d*.89)
    g.pop()
  end
end

-- An asymmetrical kernel turns end over end. Only the heavier fourth
-- seed carries a glint. The ground shadow follows the simulated sweep.
local function seed(age,last)
  g.push()
  if last then g.scale(1.24) end
  g.rotate(age*13-.6)
  oval(ink,1,0,0,5.7,4.2)
  oval(umber,1,0,0,5,3.4)
  oval(amber,1,.7,-.6,4,2.5)
  stroke(umber,pearl,nil,1,1.4,-3,-1,1,-3,4,0)
  oval(pine,1,-3.4,0,2.5,3.7)
  oval(leaf,1,-4,-.6,1.2,2.4)
  g.pop()
  if last then glint(3,-3,3+sin(age*22)*2,.95) end
end

local function parcel()
  -- Red paper, cream ribbon and a narrow shaded side, at field scale.
  local function box(c,x,y,w,h)
    tint(c,1);g.rectangle("fill",x,y,w,h)
  end
  box(ink,-5,-5,10,10)
  box(wine,-4,-4,8,8)
  box(red,-4,-4,6,7)
  box(ink,-6,-5,12,4)
  box(red,-5,-4,10,2)
  box(gold,-2,-4,3,8)
  box(pearl,-2,-4,2,7)
  for i=-1,1,2 do
    oval(umber,1,i*2,-6,2.5,1.9)
    oval(gold,1,i*2,-6.5,2,1.3)
    oval(wine,1,i*2,-6,.9,.6)
  end
  box(pearl,-1,-7,2,2)
end

-- Grounded gifts remain readable when optional battle VFX are off.
function M.gifts(w,add,fx)
  for _,gift in ipairs(w.gifts or {}) do
    local left=gift.expiresAt-w.time
    local floor=add(gift.x,gift.y,function(x,y)
      g.translate(x,y)
      oval(ink,.34,0,0,7,2.6)
      local bob=fx and 1+sin(7*left) or 0
      g.translate(0,-5-math.floor(bob+.5))
      parcel()
      if fx then glint(4,-5,3+2*sin(left*(left<.7 and 32 or 9)),.85) end
    end,-math.huge)
    floor.kind="combat_ground"
  end
end

function M.shot(w,n,p,x,y,f)
  if n~="BARRAGE" and n~="PRESENT" then return false end
  local height=S.projectileGroundOffset(w,p)
  local arc=sin(pi*unit(f))
  g.push("all");g.translate(x,y)
  g.setLineStyle("rough")
  oval(ink,.32,0,height,5-arc,2)
  g.translate(0,(height-5)*f^4-arc*(n=="PRESENT" and 8 or 5))
  if n=="BARRAGE" then
    seed(p.age,p.shot==4)
  else
    local spin=p.dx>=0 and 1 or -1
    g.rotate(spin*(2*pi*out(f)+.33*sin(4*pi*f)))
    parcel()
    glint(3,-4,2+2*sin(17*p.age),1)
  end
  g.pop()
  return true
end

function M.live(w,a,c,n,add,layer,reach)
  local dt=c.age-c.release
  if dt>.22 then return end
  local t=unit(c.age/max(c.release,.001))
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  if n=="BARRAGE" or n=="PRESENT" then
    if c.released or t<.05 then return end
    layer(add,x+c.dx*a.emitterForward,y+c.dy*a.emitterForward,false,function()
      g.translate(0,-6*sin(pi*t));g.scale(out(t))
      if n=="PRESENT" then parcel() else seed(0,false) end
    end)
    return
  end
  local r=reach(w,a,c)
  layer(add,x,y,false,function()
    g.rotate(angle(c))
    if n=="GUILLOTINE" then shear(t,dt,r)
    elseif n=="SCRATCH" then scratch(dt,r)
    elseif n=="SUPER_FANG" then bite(t,dt,r,c.hadHit)
    elseif n=="STRENGTH" then shove(t,dt,r,c.hadHit)
    elseif n=="TAKE_DOWN" then rush(dt,r)
    elseif n=="FLAIL" then flail(a,dt,r) end
  end)
end

-- Split the paper and ribbon at the hit. The same ribbon curls upwards
-- on pickup so an ally taking the gift is distinct from a damaging hit.
local function unwrap(t,pickup)
  local f,a=out(.14+.86*t),1-t*t
  for i=-1,1,2 do
    g.push();g.scale(i,1)
    local x,y=4+f*(pickup and 8 or 15),t*t*22-f*(pickup and 43 or 21)
    stroke(wine,red,pearl,a,3,0,y*.47,x*1.25,y+13,x,y)
    for j=1,4 do
      g.push()
      g.translate(f*(6+j*4),y+f*(j%2==0 and -6 or j*6))
      g.rotate(t*12+j)
      tint(j%2==0 and red or gold,a)
      g.rectangle("fill",-1.5,-1,3,2)
      g.pop()
    end
    glint(x*.75,y-2,5*a,a)
    g.pop()
  end
end

local function shell(t,plant,last)
  local f=out(t)
  for i=-1,1,2 do
    g.push();g.scale(i,1)
    local x=f*(last and 15 or 10)
    local y=12*t*t-9*f
    stroke(pine,leaf,nil,1-t,4,x*.5,y+3,x-4,y-6,x+2,y-4)
    oval(umber,1-t,x+2,y+4,2,1.5)
    if plant then
      stroke(pine,leaf,pearl,1-t,3,0,1,1,-8*f,6*f,-6*f)
    end
    g.pop()
  end
end

local function burst(t,c,size,count)
  local f,a=out(t),1-t
  for j=1,count do
    local h=j*2*pi/count+.17
    local r=size*(.63+.37*sin(j*7.17)^2)
    local front=r*(.57+.43*f)
    local back=r*f*.82
    g.push()
    g.rotate(h)
    stroke(ink,c,pearl,a,(2+r*.1)*a,back,0,(front+back)*.5,2*a,front,0)
    g.pop()
  end
  oval(c,.73*a,0,0,size*.32*a,size*.26*a)
  glint(0,0,size*.56*a,a)
end

local function pressure(t,r)
  local f=out(.12+.88*t)
  for i=-1,1,2 do
    g.push();g.scale(1,i)
    local x,h=r*f,9+13*f
    stroke(umber,gold,white,1-t,4,-7+x,h,x+9,h-4,x+6,0)
    stroke(amber,pearl,nil,1-t,2,x-18,h*.74,x,h*.66,x,3)
    g.pop()
  end
end

function M.paint(e,t,add,layer)
  layer(add,e.x,e.y,false,function()
    local n=e.name
    if n=="PRESENT" then
      if not e.miss then unwrap(t,e.pickup) end
      if e.pickup then return end
      if e.plant then
        local d=5+8*out(t)
        tint(pearl,1-t);g.setLineWidth(1);g.ellipse("line",0,0,d,d*.38)
        return
      end
      burst(t,gold,e.miss and 8 or 19,7)
    elseif n=="BARRAGE" then
      shell(t,e.plant,e.last)
      if not e.plant then burst(t,gold,e.last and 20 or 11,6) end
    else
      g.rotate(e.angle)
      if n=="GUILLOTINE" then
        local f=out(t)
        for i=-1,1,2 do
          g.push();g.rotate(i*.77)
          local d=27+8*f
          stroke(wine,red,white,1-t,4*(1-t),-d,0,0,0,d,0)
          glint(d*f,0,7*(1-t),1-t)
          g.pop()
        end
        glint(0,0,16*(1-t),1-t)
      elseif n=="SCRATCH" then
        glint(1,-2,7*(1-t),1-t)
        glint(-6,6,4*sin(pi*t),1-t)
      elseif n=="SUPER_FANG" then
        g.scale(1.27,.59);burst(t,red,18,6)
      elseif n=="STRENGTH" then
        pressure(t,33)
        g.translate(23*out(t),0)
        burst(t,gold,23,8)
      elseif n=="TAKE_DOWN" then
        g.scale(1.22,.91);burst(t,amber,25,9)
      elseif n=="FLAIL" then
        burst(t,gold,11+13*e.fury,7)
      end
    end
  end)
end

function M.hit(s,n,b,c,beat,spawn)
  local life=n=="SCRATCH" and .14 or n=="PRESENT" and .39 or n=="BARRAGE" and .21 or .29
  local e=spawn(s,"wild",n,b.x+b.hurtX,b.y+b.hurtY,life)
  e.angle,e.last=angle(c),beat==4
  if n=="FLAIL" then
    e.fury=0
    for _,a in ipairs(s.world.actors) do
      if a.attack==c then e.fury=fury(a);break end
    end
  end
  if n=="GUILLOTINE" or n=="STRENGTH" or n=="TAKE_DOWN" then
    s.vfx:addTrauma(.18,c.dx,c.dy,2)
  end
  return true
end

function M.attach(s,name,spawn)
  local w=s.world
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,why,b,connected,obstacle)
    if ended then ended(a,p,r,why,b,connected,obstacle) end
    local n=name(p.key)
    if connected or why=="clash" or (n~="BARRAGE" and n~="PRESENT") then return end
    local x,y=emitters.projectilePosition(w,p,S.config(r),S)
    if why=="expiry" then y=p.y+S.projectileGroundOffset(w,p) end
    local e=spawn(s,"wild",n,x,y,.23)
    e.miss,e.plant,e.last=true,why=="expiry",p.shot==4
  end
  w.onGiftCollected=function(a,gift)
    local e=spawn(s,"wild","PRESENT",gift.x,gift.y-5,.36)
    e.pickup=true
  end
end
return M
