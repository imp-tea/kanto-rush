-- Self buffs share a release path across types. The tell follows the caster.
-- Only a completed release blooms, on whoever actually received the boost.
local moves,A=...
local M={}
local g=love.graphics
local sin,cos,pi,max,min,abs=math.sin,math.cos,math.pi,math.max,math.min,math.abs
local tau=2*pi
local unit,out,tint=A.unit,A.out,A.tint
local layer,arc,stroke,oval,glint,rays=A.layer,A.arc,A.stroke,A.oval,A.glint,A.rays
local white={1,1,.99}
local ink={.13,.08,.25}
local wine={.54,.07,.19}
local red={1,.23,.12}
local orange={1,.52,.09}
local gold={1,.84,.18}
local butter={1,.98,.72}
local pine={.035,.34,.2}
local grass={.35,.82,.18}
local lime={.85,1,.49}
local navy={.06,.24,.49}
local teal={.04,.57,.67}
local aqua={.32,1,1}
local silver={.79,.92,1}
local dusk={.26,.17,.53}
local lilac={.74,.52,1}
local pink={1,.53,.77}
local ice={.43,.78,1}
local paints={}
local durations={SWORDS_DANCE=.49,GROWTH=.73,BELLY_DRUM=.61,BULK_UP=.52,
  AGILITY=.37,FOCUS_ENERGY=.51,CALM_MIND=.72,COSMIC_POWER=.84}
local function name(key)
  local r=moves[key]
  if r then return (r.borrowedFrom or key):match(':MOVE_(.+)$') end
end
function M.replaces(key) return durations[name(key)] end

-- load runs up to one on the windup. t begins only after the release.
local function pulse(x) return sin(pi*unit(x)) end
function M.pose(c)
  local n=name(c.key)
  local load=unit(c.age/max(.001,c.release))
  local dt=max(0,c.age-c.release)
  if n=="SWORDS_DANCE" then return 3*sin(load*tau),-5*pulse(load) end
  if n=="BELLY_DRUM" then
    local u=dt/.145
    return 0,2*pulse(load)-3*pulse(u)+2*pulse(u-1)-4*pulse(u-2)
  end
  if n=="BULK_UP" then return 0,3*pulse(load)-4*pulse(dt/.26) end
  if n=="AGILITY" then
    local d=-4*load+8*out(dt*13)-4*out((dt-.08)*6)
    return c.dx*d,c.dy*d
  end
  if n=="FOCUS_ENERGY" then return 0,2*pulse(load) end
  -- The native Cosmic Power body clip drops below its own shadow on
  -- release. Float the idle sprite at the center of the spiral instead.
  if n=="COSMIC_POWER" then return 0,-8*out(load)*(1-out(dt*3)),c.facing end
  return 0,-(n=="GROWTH" and 2 or 4)*load*(1-out(dt*3))
end

-- Scything strokes wind around the feet before the two edges cross.
function paints.SWORDS_DANCE(back,r,u,t)
  local f=out(t*1.55)
  local a=unit(u*4)*unit((1-t)*1.4)
  local h=pi*1.61+5.85*u*u+f*2.43
  local d=11+11*out(u)+4*f
  for i=0,1 do
    local b=h+pi*i
    if (sin(b)<0)==back and t<.55 then
      local y=9*sin(b)
      local p=unit(1-t*2)
      g.push();g.translate(0,4)
      arc(navy,aqua,a*p,d,9,b,1.48,4)
      arc(teal,white,a*p,d+3,11,b-.16,1.13,2)
      g.translate(d*cos(b),y);g.rotate(.62*cos(b)+.35)
      local len=10+8*u
      stroke(navy,silver,white,a*p,5,-2,4,-1,-len*.4,4,-len)
      glint(-1,0,3*a*p,a*p)
      g.pop()
    end
  end
  if back or t==0 then return end
  local w=unit((.72-t)*2.8)
  for i=-1,1,2 do
    local x=i*(12+11*f)
    local y=11-17*f
    stroke(navy,aqua,white,a,4.4*w,-x,y+12,x*.23,y+9,x,y-17)
    stroke(teal,silver,nil,a,1.6*w,-x,y+15,x*.16,y+10,x*.97,y-10)
    glint(x*.84,y-12,6*w,a)
  end
  glint(0,-3,10*(1-f),a)
end

local function leaf(x,y,angle,length,a,sunny)
  g.push();g.translate(x,y);g.rotate(angle)
  local l=length
  stroke(pine,sunny and gold or grass,sunny and butter or lime,a,l*.48,
    0,0,l*.56,-l*.2,l,-l*.77)
  g.pop()
end

-- Two unfurling shoots. Only the extra Attack stage gives golden tips.
function paints.GROWTH(back,r,u,t,e)
  local sun=e and e.sun
  local f=out(t*1.54)
  local a=unit(u*3)*unit(2.8-2.8*t)
  local y=r*.76
  if back then
    if sun then
      for i=-1,1 do
        local x=15*i
        stroke(orange,butter,nil,a*pulse(t)*.51,7,x+12,-33,x,-13,x-7,5)
      end
    end
    for i=-1,1,2 do
      local h=4*u+f*(r+17)
      local x=i*(6+11*f+2*sin(6*t))
      stroke(pine,lime,nil,a,3.4,0,y,x*1.65,y-h*.32,x,y-h)
      for j=0,2 do
        local v=unit(3*f-.66*j)
        local k=.4+.26*j
        local px=x*(3.3*k-2.3*k*k)
        local py=y-h*(.64*k+.36*k*k)
        if v>0 then
          g.push();g.scale(i,1)
          leaf(px*i,py,.76-v*(j==2 and 1.04 or .51),v*(11-j),a,sun and j==2)
          g.pop()
        end
      end
    end
  else
    arc(pine,lime,a,5+14*u+f*6,3+5*u,.1+u*2.9+t*4,2.5,2.8*(1-t))
    if not e then return end
    for i=1,7 do
      local v=unit(t*1.41-.065*(i%5))
      local x=sin(5*i)*18+sin(v*6+i)*5
      local py=y-(24+12*abs(cos(i)))*v
      if i%2==0 then leaf(x,py,i+v*4,8*pulse(v),a,sun)
      elseif sun then glint(x,py,6*pulse(v),a)
      else oval(lime,a,x,py,1.6*pulse(v),1.6*pulse(v)) end
    end
  end
end

-- Each of the three Attack stages gets one beat. The last one travels
-- down to the floor and sends the widest ripple out from the body.
function paints.BELLY_DRUM(back,r,u,t,e)
  if back then return end
  local x,y=5*(e and e.dx or 0),3
  g.translate(x,y)
  if not e then
    for i=0,1 do arc(wine,gold,u,17-10*u,15-9*u,i*pi+u,1.85,4) end
    return
  end
  for i=0,2 do
    local k=(e.age-.145*i)/.31
    if k>=0 and k<1 then
      local f=out(k)
      local a=unit(1.4-1.4*k)
      local d=(12+6*i)*f+3
      for j=0,1 do
        local b=pi*j+.56+f*1.3
        arc(wine,i==1 and red or orange,a,d,d*.77,b,2.97,5*(1-k))
        arc(red,butter,a,d-1,d*.77-1,b,2.7,2)
      end
      rays(gold,a,d,5,f,i)
      glint(0,0,10*(1-f),a)
      if i==2 then
        g.push();g.translate(-x,r-3)
        arc(wine,orange,a,d*1.28,d*.35,5*f,5.8,3*a)
        g.pop()
      end
    end
  end
end

-- Compression at the ankles, then a pair of rising shoulder flares.
function paints.BULK_UP(back,r,u,t)
  local a=unit(u*4)*unit(1.82-1.82*t)
  local f=out(t*1.6)
  local y=r*.78
  if back then
    for i=-2,2 do
      local x=i*6
      local h=(7+9*u+f*27)*(1-abs(i)*.14)
      stroke(wine,red,gold,a,11*(1-t),x*.65,y,x*1.83,y-h*.5,x*1.24,y-h)
    end
  else
    for side=-1,1,2 do
      g.push();g.scale(side,1)
      local x=r+9-8*u+6*f
      local dy=y-26*f
      stroke(wine,orange,butter,a,6*(1-t),3,dy,x+5,dy+3,x+2,dy-13)
      stroke(wine,gold,white,a,3*(1-t),x+3,dy-1,x+9,dy-6,x+8,dy-20)
      for i=1,3 do
        local v=unit(1.3*t-.1*i)
        local px=x+5*i-3
        stroke(red,butter,nil,a,2,px,y-32*v,px,y-37*v,px+2,y-44*v)
      end
      g.pop()
    end
    arc(wine,orange,a,23-10*u+16*f,5+2*f,pi,pi,3*a)
  end
end

-- Long, parallel, tapered streaks point along the actual aim. The existing
-- haste afterimages take over as soon as the fighter starts running.
function paints.AGILITY(back,r,u,t,e,c)
  g.translate(0,5*(1-out(t*2)))
  local v=e or c
  g.rotate(A.angle(v))
  local p=out(t)
  local a=unit(3*u)*unit(1.54-1.54*t)
  for i=-3,3 do
    if (abs(i)<2)==back then
      local y=i*(4.4-u+1.5*p)
      local l=-15-6*sin(7*i)-15*u+44*p
      local x=-8+u*(11+5*cos(i))+p*(30-3*abs(i))
      stroke(navy,i%2==0 and silver or aqua,white,a,2.6-.3*cos(i),l,y+4*sin(i),l*.28,y,x,y-.67*i)
    end
  end
  if back then return end
  for i=-1,1,2 do
    g.push();g.scale(1,i)
    local x=-14+24*u+10*p
    stroke(teal,white,nil,a,3, x-18,15,x-4,11,x,0)
    g.pop()
  end
end

-- Pinch the sparks to a single point. Echo its shape only when the
-- center-line damage bonus is actually spent.
local function flash(k,a)
  local f=out(k*.73)
  for i=0,3 do
    g.push();g.rotate(i*pi*.5-.48)
    local d=(i%2==1 and 16 or 24)
    stroke(wine,gold,white,a,3*(1-k),d*f,0,d*f+3,0,d,0)
    g.pop()
  end
  glint(0,0,12*(1-f),a)
end
function paints.FOCUS_ENERGY(back,r,u,t)
  if back then return end
  local a=unit(u*3)*unit(2-2*t)
  local f=out(t*1.9)
  if t<.5 then
    for i=1,9 do
      local v=(1-u*u*.74)*(1-f)
      local b=i*tau/9+.7*v
      local d=(26+5*cos(i*2))*v
      g.push();g.rotate(b)
      stroke(wine,gold,butter,a,3,d,0,d+v*8,2*v,d+v*17,4*v)
      glint(d,0,4*a*(1-f),a)
      g.pop()
    end
  end
  if t>0 then
    local d=4+10*pulse(t)
    local y=-6-7*f
    g.translate(0,y)
    flash(t,a)
    for i=0,1 do
      arc(wine,gold,a,d,d,i*pi+6*t,2.45,3.3*(1-t))
      arc(red,butter,a,d+3,d+3,i*pi+6*t+.3,1.8,1.8*(1-t))
    end
    glint(0,0,5*a,a)
  end
end

-- A quiet breath, mirrored in the small pool of light below the user.
function paints.CALM_MIND(back,r,u,t)
  local f=out(t)
  local a=unit(u*2.3)*unit(2.35-2.35*t)
  if back then
    local d=24-17*u+18*f
    oval(dusk,a*.22,0,r*.86,d,5)
    for i=0,2 do
      local k=d-i*5
      if k>1 then
        g.push();g.translate(0,r*.86)
        arc(dusk,lilac,a,k,k*.35,1.4*i+3*f,5.65,2.8-i*.42)
        arc(pink,white,a,k,k*.35,pi*i-3*f,1.38,2)
        g.pop()
      end
    end
  end
  for i=0,1 do
    local angle=pi*i+u*2.9+f*3.2
    local x,y=cos(angle),sin(angle)
    if (y<0)==back then
      local d=25-13*u+7*f
      local py=6-u*12-f*13
      g.push();g.translate(0,py);g.rotate((1-f)*.27)
      arc(dusk,pink,a,d,6,angle,2.78,3.1*(1-t))
      arc(lilac,white,a,d+1,6,angle,1.35,1.8)
      glint(x*d,y*6,4*a,a)
      g.pop()
    end
  end
  if not back then
    local y=-r-6-4*f
    oval(dusk,a,0,y,4*u*(1-f),4*u*(1-f))
    oval(pink,a,0,y,3*u*(1-f),3*u*(1-f))
    glint(0,y,(4+4*(1-f))*a,a)
    for i=1,4 do
      local v=unit(t*1.4-.08*i)
      glint(sin(i*4)*(r+6),10-v*24,3*pulse(v),a)
    end
  end
end

-- A tilted spiral with one arm in front of the sprite. Stars fall in
-- along the outer rim, wind inward and leave in a last spray of sparks.
function paints.COSMIC_POWER(back,r,u,t)
  local f=out(t*.86)
  local a=unit(2.5*u)*unit(2.5-2.5*t)
  local d=13+12*u+3*pulse(t)
  g.translate(0,-8*u*(1-out(3*t)))
  if back then
    for i=1,12 do
      local v=i/12
      oval(i<7 and dusk or ink,a*.16*v,0,0,d*(1.7-v),d*(1.42-.86*v))
    end
    for i=1,17 do
      local radius=(.48+.5*abs(cos(i*3)))*d
      local b=i*2.4+f*.39
      local x,y=cos(b)*radius,sin(b)*radius*.86
      local size=.81+.63*cos(i+10*t+u)
      oval(silver,a,x,y,size,size)
      if i%4==0 then glint(x,y,2.5*size,a) end
    end
  end
  g.rotate(-.37+.19*sin(4*t))
  for i=0,2 do
    local b=tau*i/3+1.81*u+f*6.4
    -- Taper each curved arm away from its bright tip.
    for j=0,13 do
      local v=j/13
      local h=b-v*2.45
      if (sin(h)<0)==back then
        local rad=(d-12*f)*(1+v*.61)
        local x,y=cos(h)*rad,sin(h)*rad*.5
        local k=a*(1-v)
        local col=i==1 and lilac or ice
        oval(dusk,k*.45,x,y,4.2,3)
        oval(col,k*.61,x,y,2.55,1.7)
        if j==0 then
          arc(navy,white,a,rad,rad*.5,b,.84,2.3)
          glint(x,y,4.9*a,a)
        else oval(silver,k,x,y,1.18,.83) end
      end
    end
  end
  if not back then
    for i=1,5 do
      local x=sin(i*5)*20
      local y=-31+cos(i*3)*8+(26+12*sin(i*4))*u-21*t
      local light=a*(.64+.36*sin(i+11*t))
      if t==0 then stroke(dusk,ice,white,light,1.8,x+7,y-15,x+1,y-5,x,y) end
      glint(x,y,(3+2*sin(i))*light,light)
    end
  end
end

local function draw(add,a,n,load,t,e,c)
  local r=max(9,min(17,a.hurtRadius+2))
  for i=1,2 do
    local back=i==1
    layer(add,a.x+a.hurtX,a.y+a.hurtY,back,function()
      paints[n](back,r,load,t,e,c)
    end)
  end
end

function M.attach(s)
  local w=s.world
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local n=name(c.key)
    if not durations[n] or not s.vfx.enabled then return end
    local b=c.supportRecipient or a
    local list=s.vfx.rally
    list[#list+1]={target=b,battler=b.battler,name=n,age=0,life=durations[n],
      dx=c.dx,dy=c.dy,sun=n=="GROWTH" and w.weather and w.weather.name=="sun" and w.weather.remaining>0}
    if n=="BELLY_DRUM" or n=="BULK_UP" then
      s.vfx:addTrauma(n=="BELLY_DRUM" and .25 or .19,0,1,2)
    end
  end
end

function M.collect(s,add,visible)
  local w=s.world
  for _,a in ipairs(w.actors) do
    local c=a.attack
    if c and not c.released and c.age>=0 and a.hp>0 and visible(a) then
      local n=name(c.key)
      if durations[n] then draw(add,a,n,unit(c.age/max(.001,c.release)),0,nil,c) end
    end
  end
  for _,e in ipairs(s.vfx.rally) do
    local a=e.target
    if a.battler==e.battler and a.hp>0 and visible(a) then
      draw(add,a,e.name,1,unit(e.age/e.life),e)
    end
  end
  for _,e in ipairs(w.setupFX or {}) do
    if e.kind=="focus" and visible(e.target) then
      local a,t=e.target,unit(e.age/e.duration)
      layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function() flash(t,1-t) end)
    end
  end
end
return M
