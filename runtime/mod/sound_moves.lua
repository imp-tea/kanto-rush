-- Normal-type calls. The simulation owns release, contact and flight.
-- Only the short-lived pressure fronts and their echoes use the FX clock.
local K,emitters=...
local S,g=K.sim,love.graphics
local pi,sin,cos,abs,min,max=math.pi,math.sin,math.cos,math.abs,math.min,math.max
local tau=2*pi
local ink={.15,.075,.24}
local white={1,1,.96}
local coral={1,.31,.4}
local pink={1,.55,.82}
local ruby={.68,.07,.29}
local cream={1,.94,.65}
local gold={1,.72,.12}
local amber={1,.41,.08}
local red={.73,.14,.06}
local plum={.41,.16,.59}
local violet={.63,.43,.99}
local blue={.22,.43,.88}
local sky={.55,.85,1}
local cyan={.29,1,.95}
local pine={.02,.33,.34}
local lime={.84,1,.36}
local V={moves={GROWL=true,SCREECH=true,ROAR=true,SING=true,SUPERSONIC=true,
                HYPER_VOICE=true,UPROAR=true,SNORE=true}}
local function unit(t)return min(1,max(0,t))end
local function ease(t)return 1-(1-unit(t))^3 end
local function fade(t)return unit(2-2*t)end
local function angle(c)return math.atan2(c.dy,c.dx)end
local function fill(c,a,...)g.setColor(c[1],c[2],c[3],a);g.polygon("fill",...)end
local function line(c,w,a,...)g.setColor(c[1],c[2],c[3],a);g.setLineWidth(w);g.line(...)end
local function oval(c,a,x,y,r,h,w)
  g.setColor(c[1],c[2],c[3],a)
  if w then g.setLineWidth(w) end
  g.ellipse(w and "line" or "fill",x,y,r,h,24)
end
local function glint(c,a,x,y,r)
  if r<.6 then return end
  fill(c,a,x-r,y,x,y-.32*r,x+r,y,x,y+.32*r)
  fill(c,a,x,y-r,x+.32*r,y,x,y+r,x-.32*r,y)
  oval(white,a,x,y,.2*r,.2*r)
end
local function note(x,y,scale,tilt,c,a)
  g.push();g.translate(x,y);g.rotate(tilt);g.scale(scale)
  line(ink,4,a,2,2,2,-8,7,-5,7,-3)
  line(c,2,a,2,2,2,-8,7,-5,7,-3)
  line(white,1,a,1,0,1,-7)
  g.translate(-1,2);g.rotate(-.35)
  oval(ink,a,0,0,5,4);oval(c,a,0,0,4,3);oval(white,a,-1,-1,1.8,1)
  g.pop()
end
local function crescent(x,y,r,a)
  local ox,oy,ix,iy
  for i=0,16 do
    local h=pi*(.42+1.34*i/16)
    local u,v=x+r*cos(h),y+r*sin(h)
    local p,q=x+r*(cos(h)+.94*sin(pi*i/16)),v
    if i>0 then
      fill(cream,a,ox,oy,u,v,p,q,ix,iy)
      line(plum,1.4,a,ox,oy,u,v)
      line(plum,1.2,a,ix,iy,p,q)
    end
    ox,oy,ix,iy=u,v,p,q
  end
end

-- Projectiles keep a solid core at the collision center. Decorative notes
-- stay upright for every facing, while the sonar rings turn with the shot.
function V.shot(n,p,x,y)
  if n~="SING" and n~="SUPERSONIC" then return false end
  g.push("all");g.translate(x,y);g.setLineStyle("rough")
  if n=="SING" then
    local h=p.age*15
    local d=min(28,p.distance)
    for i=-1,1 do
      local u,v=0,0
      for j=1,9 do
        local f=j/9
        local side=sin(f*pi)*(4*i+4*cos(h-5*f))
        local xx,yy=-p.dx*d*f-p.dy*side,-p.dy*d*f+p.dx*side
        line(i==0 and white or pink,1,.94-.76*f,u,v,xx,yy)
        u,v=xx,yy
      end
    end
    if d>12 then note(-p.dx*d*.73,-p.dy*d*.73-3+4*sin(h),.65,.15,cream,1) end
    glint(cream,1,9*cos(h),-3+10*sin(h),3.5)
    note(0,-1,1.17,.18*sin(h),pink,1)
  else
    g.rotate(angle(p))
    for i=2,0,-1 do
      local d=i*6
      if d<=p.distance then
        local r=9+2*sin(p.age*31+i)-i
        local a=1-i*.3
        oval(ink,.9*a,-d,0,r*.42,r,3)
        oval(i==0 and cyan or sky,a,-d,0,r*.42,r,1.5)
        glint(white,a,-d+cos(p.age*21+i)*r*.42,sin(p.age*21+i)*r,3)
      end
    end
    line(white,1,1,-6,0,-3,0,-1,-3,1,3,3,0,5,0)
  end
  g.pop()
  return true
end

-- Snapshot rays once at release, before ice can be removed. A wave can
-- wrap past the sides of a block without painting the protected space.
local function footprint(w,e,half,groundOffset)
  local count=half==pi and 96 or 56
  local cover=S.coverQuery(w,e.x,e.y,e.r,groundOffset)
  e.rays={}
  for i=0,count do
    local h=half*(2*i/count-1)
    local x,y=cos(h),sin(h)
    local stop=cover(cos(e.angle+h)*e.r,sin(e.angle+h)*e.r)
    e.rays[i+1]={x=x,y=y,d=e.r*(stop or 1),h=h}
  end
end
local function band(e,r,width,c,a,ripple)
  if a<=0 or r<=0 then return end
  local px,py,qx,qy,last
  g.setColor(c[1],c[2],c[3],a)
  for i,v in ipairs(e.rays) do
    local d=max(0,r+(ripple and ripple(i,v.h) or 0))
    local outer,inner=min(d,v.d),min(max(0,d-width),v.d)
    local x,y,u,z=v.x*outer,v.y*outer,v.x*inner,v.y*inner
    if px and (last or outer>inner) then
      g.polygon("fill",px,py,x,y,u,z,qx,qy)
    end
    px,py,qx,qy,last=x,y,u,z,outer>inner
  end
end
local function hyper(e,t)
  local a=fade(t)
  -- Three harmonics chase the broad leading edge. A bright waveform
  -- peaks on the first beat, then unwinds toward the tips of the cone.
  local function ripple(i,h)
    return sin(22*h-16*t)*cos(2.55*h)*4*(1-t)
  end
  local edge=e.r*(.965+.035*ease(t*3))
  band(e,edge,edge-7,plum,.18*a)
  band(e,edge,7,plum,.85*a)
  band(e,edge-1,4,pink,a)
  band(e,edge-2,2,white,a)
  for i=0,2 do
    local u=(t*1.38+i/3)%1
    local d=9+(edge-16)*u
    local f=a*sin(pi*u)^.5
    band(e,d,7,plum,.84*f,ripple)
    band(e,d-1,4,i==1 and cyan or pink,f,ripple)
    band(e,d-2,1.5,white,f,ripple)
  end
  for _,index in ipairs({1,#e.rays}) do
    local v=e.rays[index]
    local r=min(edge,v.d)
    if r>9 then
      line(plum,3,.8*a,v.x*9,v.y*9,v.x*r,v.y*r)
      line(white,1,a,v.x*9,v.y*9,v.x*r,v.y*r)
      glint(cream,a,v.x*r,v.y*r,4*a)
    end
  end
end
local function growl(e,t)
  for i=0,1 do
    local u=(t-.26*i)/.74
    if u>=0 and u<1 then
      local r=8+(e.r-10)*u*(1.65-.65*u)
      local a=(1-u*u)*(1-.18*i)
      local function rasp(_,h)return 1.6*cos(11*h+7*u)end
      band(e,r,4,ruby,.81*a,rasp)
      band(e,r-.8,2.4,coral,a,rasp)
      band(e,r-1,1,cream,a,rasp)
    end
  end
end
local function uproar(e,t)
  local function jag(i,h)
    local tooth=abs((i-1)%6-3)/3
    return -tooth*(9+3*cos(5*h+12*t))
  end
  local a=fade(t)
  local r=e.r*(.92+.08*cos(13*t))
  band(e,r,8,ink,.9*a,jag)
  band(e,r-1,6,red,a,jag)
  band(e,r-2,4,gold,a,jag)
  band(e,r-3,2,white,a,jag)
  for i=0,1 do
    local u=(i*.5+t*1.6)%1
    local d=12+(r-16)*u
    band(e,d,3,amber,a*(1-u))
    band(e,d-1,1,cream,a*(1-u))
  end
end
local function snore(e,t)
  local a=fade(t)
  local r=12+(e.r-12)*ease(.46+1.1*t)
  band(e,r,7,plum,.68*a)
  band(e,r-1,4,sky,.95*a)
  band(e,r-2,1.5,white,a)
  band(e,r-7,3,violet,.62*a)
  g.rotate(-e.angle)
  for i=1,7 do
    local h=i*tau/7
    local d=(r-5)*(1-.33*t)
    local x,y=cos(h)*d,sin(h)*d-10*t
    if i==5 then crescent(x,y,7,a)
    else
      local s=3+1.5*sin(i+9*t)
      glint(plum,a,x,y,s+2)
      glint(cream,a,x,y,s)
    end
  end
end

-- The narrow cries point down the active contact sector. Screech
-- vibrates between two sharp rails. Roar opens a pair of amber jaws.
local function screech(e,t)
  local a=fade(t*1.4)
  for side=-1,1,2 do
    local ox,oy=7,side*2
    for i=1,8 do
      local u=i/8
      local x=7+(e.r-7)*u
      local amplitude=(i%2==0 and .35 or 1)*(.88+.12*cos(37*t+i))
      local y=side*(2+x*.39*amplitude)
      line(pine,3,a,ox,oy,x,y)
      line(lime,1.5,a,ox,oy,x,y)
      ox,oy=x,y
    end
  end
  for i=1,3 do
    local u=(t*1.52+i/3)%1
    local x=7+(e.r-7)*u
    oval(white,a*sin(pi*u),x,0,2+2*u,3+x*.32,1)
  end
end
local function roar(e,t)
  local f=ease(t*2.3)
  local a=fade(t)
  local d=e.r*(.7+.3*f)
  local open=(.74+.26*sin(t*pi))*(1-.33*t)
  for side=-1,1,2 do
    g.push();g.scale(1,side)
    local y=d*.35*open
    fill(red,.88*a,6,2,d-3,y*.4,d,y,d*.54,y*.87)
    fill(amber,a,6,2,d*.6,y*.5,d,y,d*.54,y*.8)
    line(ruby,3,a,6,2,d*.55,y*.72,d,y)
    line(cream,1,a,6,2,d*.55,y*.72,d,y)
    for i=0,2 do
      local x=d*(.92-.14*i)
      local h=y*(.9-.08*i)
      local l=h*(i==0 and .82 or .5)
      fill(red,a,x-6,h-1,x+2,h,x-3,h-l-1)
      fill(cream,a,x-5,h-1,x+1,h,x-3,h-l)
    end
    g.pop()
  end
  for i=0,2 do
    local u=(i/3+t*1.56)%1
    local x=5+u*(d-6)
    local r=2+x*.25
    local f=a*(1-u)
    line(white,2,f,x-r*.3,-r,x,0,x-r*.3,r)
  end
end
local function sing(e,t)
  local f,a=ease(t),fade(t)
  for i=0,2 do
    local h=-1.4+i*1.7
    local x,y=cos(h)*(9+13*f),sin(h)*(8+10*f)-12*t
    note(x,y,.76-.28*t,.25*sin(h+4*t),i==1 and cream or pink,a)
  end
end
local function sonar(e,t)
  for i=0,2 do
    local u=unit(t*1.5-i*.21)
    local a=1-u
    local x=e.r*ease(u)
    oval(ink,a,x,0,1+4*u,3+10*u,3)
    oval(cyan,a,x,0,1+4*u,3+10*u,1.5)
  end
end
local calls={GROWL=growl,UPROAR=uproar,HYPER_VOICE=hyper,SNORE=snore,
             ROAR=roar,SCREECH=screech,SING=sing,SUPERSONIC=sonar}
local durations={GROWL=.49,UPROAR=.44,HYPER_VOICE=.4,SNORE=.45,
                 ROAR=.3,SCREECH=.34,SING=.42,SUPERSONIC=.27}
local function bubble(t)
  local r=2+9*t+sin(12*t)
  local y=-5-8*t
  oval(blue,.38,0,y,r,r)
  oval(plum,.92,0,y,r+1,r+1,2)
  oval(sky,1,0,y,r,r,1.5)
  oval(white,1,-r*.35,y-r*.42,r*.32,r*.2)
  glint(white,1,r*.6,y+r*.54,r*.28)
end
function V.windup(n,a,c,add,layer)
  if c.released or c.release<=0 then return end
  local t=unit(c.age/c.release)
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  if n=="SNORE" then
    layer(add,x+c.dx*9,y,false,function()bubble(t)end)
  elseif n=="GROWL" or n=="ROAR" or n=="SCREECH" or n=="UPROAR" then
    layer(add,x,y,false,function()
      g.rotate(angle(c))
      for side=-1,1,2 do
        local d=12+2*sin(t*19)
        local c=n=="SCREECH" and lime or n=="GROWL" and coral or gold
        local y=side*(6+3*t)
        line(ink,3,t,d,y,d+6,y+side*3)
        line(c,1.5,t,d,y,d+6,y+side*3)
        line(c,2,t,d-4,y+3*side,d-1,y+8*side)
      end
    end)
  end
end

local function mark(e,t)
  local a,f=fade(t),ease(t)
  local n=e.name
  if n=="SING" then
    -- Let stray notes fall away. A crescent only appears on real sleep.
    if not e.miss then
      crescent(0,-14-6*f,8,a)
      glint(white,a,4,-16-6*f,3)
    end
    for i=-1,1,2 do
      note(i*(5+12*f),e.miss and 15*t*t or -4-9*t,.69*(1-.55*t),i*(.3+t),pink,a)
    end
  elseif n=="SUPERSONIC" then
    if e.miss then g.rotate(e.angle);sonar({r=0},t);return end
    local y=-15-3*f
    oval(ink,.8*a,0,y,12,4,3);oval(cyan,a,0,y,12,4,1.5)
    for i=0,2 do
      local h=11*t+tau*i/3
      glint(white,a,12*cos(h),y+4*sin(h),4)
    end
  elseif n=="GROWL" then
    for i=0,1 do
      local y=-24+12*f+i*6
      line(ink,5,a,-6,y,0,y+3,6,y)
      line(i==0 and cream or coral,3,a,-6,y,0,y+3,6,y)
    end
  elseif n=="SCREECH" then
    -- Split shield, with larger flying fragments if Reflect was present.
    for side=-1,1,2 do
      g.push();g.translate(side*(2+9*f),-14+17*t*t)
      g.scale(side,1);g.rotate(.7*t)
      fill(pine,a,0,-6,7,-4,6,3,0,8,2,1)
      line(lime,2,a,0,-6,7,-4,6,3,0,8)
      if e.screen then
        for i=1,3 do
          local x,y=5+i*6*f,(i-2)*16*f
          fill(pink,a,x-3,y,x,y-4,x+3,y+4)
          line(white,1,a,x-3,y,x,y-4)
        end
      end
      g.pop()
    end
  elseif n=="ROAR" then
    g.rotate(e.angle)
    local r=8+6*f
    g.setColor(.76,.15,.07,a);g.setLineWidth(3)
    g.arc("line","open",0,0,r,-1.14,1.14,16)
    g.setColor(1,.84,.35,a);g.setLineWidth(1.5)
    g.arc("line","open",0,0,r,-1.14,1.14,16)
    for side=-1,1,2 do
      local y=side*(6+5*f)
      line(red,3,a,-17,y,-4,y,3,y*.7)
      line(cream,1.5,a,-17,y,-4,y,3,y*.7)
    end
  else
    local c=n=="HYPER_VOICE" and pink or n=="SNORE" and sky or gold
    for i=1,6 do
      local h=i*tau/6+f
      local d=7+13*f
      glint(c,a,d*cos(h),d*sin(h),6*(1-t))
    end
  end
end
function V.paint(e,t,add,layer,visible)
  if e.target then
    local b=e.target
    if b.battler~=e.battler or not visible(b) then return end
    layer(add,b.x+b.hurtX,b.y+b.hurtY,false,function()mark(e,t)end)
  elseif e.call then
    layer(add,e.x,e.y,e.rays~=nil or e.name=="SCREECH",function()
      if e.name~="SING" then g.rotate(e.angle) end
      calls[e.name](e,t)
    end)
  else
    layer(add,e.x,e.y,false,function()mark(e,t)end)
  end
end

local function spawn(s,n,c,x,y,life,b)
  local e={kind="sound",name=n,angle=angle(c),age=0,life=life,x=x,y=y,
           target=b,battler=b and b.battler}
  local list=s.vfx.normal
  list[#list+1]=e
  return e
end
function V.hit(s,n,b,c)
  spawn(s,n,c,b.x+b.hurtX,b.y+b.hurtY,.29)
  return true
end
function V.attach(s,name)
  local w=s.world
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r)end
    local n=name(c.key)
    if not V.moves[n] then return end
    local t=S.config(r)
    local e=spawn(s,n,c,a.x+a.emitterX,a.y+a.emitterY,durations[n])
    e.call,e.r=true,t.range
    if t.kind=="area" then
      footprint(w,e,t.cone_degrees and math.rad(t.cone_degrees/2) or pi,-a.emitterY)
    elseif t.kind=="projectile" then
      e.r=12
    else
      local stop=S.wallTime(w,e.x,a.y,c.dx*e.r,c.dy*e.r,t.radius)
      e.r=e.r*(stop or 1)
    end
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
    local n=c and name(c.key)
    local screen=n=="SCREECH" and b.statuses.reflect
    if status then status(a,b,r,c,applied)end
    if n=="ROAR" and b.knockback and b.knockback.source==a then
      spawn(s,n,c,b.x,b.y,.28,b)
    elseif applied and (n=="GROWL" or n=="SCREECH" or n=="SING" or n=="SUPERSONIC") then
      local e=spawn(s,n,c,b.x,b.y,n=="SING" and .75 or .52,b)
      e.screen=screen~=nil
    end
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,b,connected,obstacle)
    if ended then ended(a,p,r,reason,b,connected,obstacle) end
    local n=name(p.key)
    if (n=="SING" or n=="SUPERSONIC") and not connected and reason~="clash" then
      local x,y=emitters.projectilePosition(w,p,S.config(r),S)
      spawn(s,n,p,x,y,.26).miss=true
    end
  end
end
return V
