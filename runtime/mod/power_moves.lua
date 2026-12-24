-- Normal moves with a sustained beam, moving bodies or distinct projectiles.
-- Cast poses use combat time. Detached hits and misses use the feedback clock.
local K,emitters=...
local S,g=K.sim,love.graphics
local sin,cos,pi,abs,min,max=math.sin,math.cos,math.pi,math.abs,math.min,math.max
local tau=2*pi
local M={moves={HYPER_BEAM=true,TRI_ATTACK=true,EXTREMESPEED=true,BODY_SLAM=true,
  RAPID_SPIN=true,DOUBLE_EDGE=true,HYPER_FANG=true,PAY_DAY=true}}
local ink={.105,.055,.19}
local ruby={.61,.045,.17}
local red={1,.24,.1}
local orange={1,.52,.06}
local gold={1,.81,.14}
local cream={1,.97,.67}
local white={1,1,1}
local brown={.55,.25,.12}
local sand={.92,.69,.38}
local blue={.12,.28,.67}
local cyan={.15,.82,1}
local frost={.65,.99,1}
local rose={1,.27,.41}
local function unit(t) return min(1,max(0,t)) end
local function out(t) return 1-(1-unit(t))^3 end
local function angle(c) return math.atan2(c.dy,c.dx) end
local function color(c,a) g.setColor(c[1],c[2],c[3],a) end
local function poly(c,a,...) color(c,a);g.polygon("fill",...) end
local function line(c,a,w,...) color(c,a);g.setLineWidth(w);g.line(...) end
local function oval(c,a,x,y,rx,ry)
  if rx>0 and ry>0 then color(c,a);g.ellipse("fill",x,y,rx,ry,20) end
end
local function ring(c,a,w,x,y,rx,ry)
  if rx>0 and ry>0 then color(c,a);g.setLineWidth(w);g.ellipse("line",x,y,rx,ry,24) end
end
local function star(x,y,r,c,a)
  local h=r*.26
  poly(c,a,x-r,y,x,y-h,x+r,y,x,y+h)
  poly(c,a,x,y-r,x-h,y,x,y+r,x+h,y)
  oval(white,a,x,y,r*.14,r*.14)
end
-- A tapered piece of an ellipse. The two sides of a move can be layered
-- independently so a spinning fighter remains visible through the swirl.
local function ribbon(c,a,x,y,rx,ry,from,sweep,width)
  color(c,a)
  local steps=14
  local ax,ay=x+rx*cos(from),y+ry*sin(from)
  local bx,by=ax,ay
  for j=1,steps do
    local t=j/steps
    local h=from+t*sweep
    local w=width*sin(pi*t)^.65
    local u,v=cos(h),sin(h)
    local px,py=x+rx*u,y+ry*v
    local qx,qy=x+(rx-w)*u,y+(ry-w)*v
    g.polygon("fill",ax,ay,px,py,qx,qy,bx,by)
    ax,ay,bx,by=px,py,qx,qy
  end
end
local function rays(c,a,n,phase,r,l,w)
  for j=1,n do
    local h=phase+j*tau/n
    local dx,dy=cos(h),sin(h)
    local len=l*(.74+.26*sin(j*27))
    poly(c,a,dx*r,dy*r,dx*(r+len*.28)-dy*w,dy*(r+len*.28)+dx*w,
      dx*(r+len),dy*(r+len),dx*(r+len*.28)+dy*w,dy*(r+len*.28)-dx*w)
  end
end

-- Hyper Beam. Gather fragments around the actual muzzle. The collapsing
-- annulus closes over the last quarter second when the aim has locked.
local function charge(t)
  local lock=unit((t-.615)/.385)
  local a=unit(t*6)
  local r=2+6*t-3*lock^4
  oval(ruby,.26*a,0,0,r+4,r+4)
  for i=1,13 do
    local f=(i*.38197+t*1.6)%1
    local h=i*2.4+f*.85
    local d=r+24*(1-f)^2*(1-lock)
    local dx,dy=cos(h),sin(h)
    line(i%2==0 and gold or cream,a*sin(pi*f),1,dx*d,dy*d,dx*(d+5),dy*(d+5))
  end
  for i=0,2 do
    local h=t*7+i*tau/3
    local d=11+3*t-lock*7
    ribbon(ruby,.84*a,0,0,d+1,d+1,h,1.58,3)
    ribbon(gold,a,0,0,d,d,h,1.58,1.6)
    star(d*cos(h),d*sin(h),2,white,a)
  end
  oval(ink,a,0,0,r+1.4,r+1.4)
  oval(orange,a,0,0,r+.5,r+.5)
  oval(cream,a,0,0,r-.5,r-.5)
  oval(ruby,a,0,0,r*.66,r*.66)
  star(0,0,2+lock*10,white,a)
  if lock>0 then
    local rad=r+17*(1-lock)
    ring(cream,lock,1,0,0,rad,rad)
    poly(gold,lock,-19*lock,0,0,-1,20*lock,0,0,1)
  end
end

-- Each layer follows the same piecewise ray. Tall species shoot from their
-- mouth, converge on the intended point, then continue along the combat ray.
function M.beam(b,add)
  local t=unit(b.age/b.duration)
  local start=b.muzzle or 8
  if not b.advancing then start=min(start,b.length) end
  local length=max(0,b.length-start)
  local function point(d)
    local ex,ey=emitters.offset(b.emission,d)
    return (start+d)*b.dx+ex,(start+d)*b.dy+ey
  end
  local function paint(x,y)
    g.translate(x,y);g.setLineStyle("rough")
    local a=unit((1-t)*3)
    local f=(1-.16*t)*(1-.95*unit((t-.60)/.4)^1.3)
    local x0,y0=point(0)
    local x1,y1=point(length)
    local mid=b.emission and b.emission.distance or length
    local xm,ym=point(min(length,mid))
    local function band(c,w,alpha)
      if mid>0 and mid<length then line(c,a*alpha,max(1,f*w),x0,y0,xm,ym,x1,y1)
      elseif length>0 then line(c,a*alpha,max(1,f*w),x0,y0,x1,y1) end
    end
    band(red,28,.17);band(ink,19,.84);band(ruby,17,1);band(red,15,1)
    band(orange,13,1);band(gold,11,1);band(cream,8,1);band(white,5,1)
    -- Two bright, irregular wave fronts ride the edges of the white core.
    local steps=math.ceil(length/4)
    for side=-1,1,2 do
      local px,py
      for j=0,steps do
        local d=min(length,j*4)
        local cx,cy=point(d)
        local offset=side*f*(6+2*sin(.23*d-19*t+side)+1.4*sin(1.08*d-t*32))
        cx,cy=cx-b.dy*offset,cy+b.dx*offset
        if px then line(cream,a,1.45,px,py,cx,cy) end
        px,py=cx,cy
      end
      for i=1,math.floor(length/14) do
        local d=length*((i*.382+t*1.4)%1)
        local u,v=point(d)
        local q,r=point(max(0,d-6-i%4*4))
        local off=side*(8*f+2+(i*9%7))
        line(i%2==0 and gold or white,a*.88,1,u-b.dy*off,v+b.dx*off,q-b.dy*off,r+b.dx*off)
      end
    end
    -- Rings travel out of the muzzle at a fixed spacing. Each appears
    -- only once there is room for it behind the leading sphere.
    for d=(b.age*386)%53,length-10,53 do
      local u,v=point(d)
      local radius=f*(13+4*sin(d*.026))
      local opacity=a*unit(d/12)*unit((length-d-10)/12)
      g.push();g.translate(u,v);g.rotate(angle(b)-.16)
      ring(ruby,opacity*.87,3,0,0,radius*.36,radius)
      ring(gold,opacity,2,0,0,radius*.36,radius)
      ring(white,opacity,1,1,0,radius*.36,radius)
      g.pop()
    end
    g.push();g.translate(x0,y0);g.rotate(angle(b))
    oval(ruby,a,0,0,8*f,12*f)
    oval(gold,a,1,0,8*f,10*f)
    star(2,0,11*f,white,a)
    for sign=-1,1,2 do
      poly(cream,a,2,0,-5,sign*19*f,6,sign*6*f,12,0)
    end
    g.pop()
    g.translate(x1,y1)
    if b.advancing then
      g.rotate(angle(b))
      local r=8+5*out(length/38)
      oval(red,.26,-2,0,r+5,r+5)
      oval(ruby,1,-2,0,r+1,r+1)
      oval(orange,1,-2,0,r,r)
      oval(gold,1,-3,0,r-1,r-1)
      for sign=-1,1,2 do
        local tail=min(27,length)
        poly(gold,1,-5,0,-tail,sign*5,-5,sign*(r-1))
        poly(cream,1,-5,0,-tail,sign*3,-5,sign*(r-3))
      end
      oval(cream,1,-4,0,r-2.5,r-2.5)
      oval(white,1,-4,0,r-4,r-4)
      ribbon(white,1,-2,0,r+.3,r+.3,-1.2,2.4,2)
    else
      rays(orange,a,9,t,3*f,15*f,2*f)
      oval(gold,a,0,0,8*f,8*f)
      star(0,0,13*f,white,a)
    end
  end
  local e=add(b.x,b.y,paint)
  e.kind="combat_vfx";e.fixedPriority,e.priority,e.subpriority=true,2,2
end

-- Directional sweeps. The distance covered is measured from the clipped
-- lunge, so the lines and ghosts never run through an enemy or a wall.
local function rush(n,t,r,d)
  local fast=n=="EXTREMESPEED"
  local a=unit((1-t)*2.4)
  local tip=min(r,(fast and 5 or 14)+out(t*2)*12)
  if fast then
    for i=-3,3 do
      local y=i*3
      local x=tip-abs(i)*2
      local l=(d+11)*(.48+.48*cos(i*4+t*2)^2)
      poly(blue,.74*a,x+2,y,x-3,y-1.6,x-l,y,x-3,y+1.6)
      line(i%2==0 and white or cyan,a,1,x,y,x-l*.8,y)
    end
    ribbon(cyan,a,tip-11,0,13,13,-1.42,2.84,3)
    ribbon(white,a,tip-11,0,14,14,-1.3,2.6,1.3)
  else
    for sign=-1,1,2 do
      local y=sign*(10+3*sin(pi*t))
      poly(ruby,a,tip,0,tip-8,y,tip-d-15,y*.78,tip-6,y*.46)
      poly(orange,a,tip,0,tip-9,y*.83,tip-d-10,y*.76,tip-6,y*.42)
      line(cream,a,1.5,tip-1,0,tip-8,y*.65,tip-17,y*.7)
      poly(gold,a,tip-3,0,tip-11,y*.49,tip-16,y*.27)
    end
    ribbon(ruby,a,tip-13,0,16,15,-1.32,2.64,4)
    ribbon(gold,a,tip-13,0,15,14,-1.1,2.2,2)
    star(tip+1,0,4,white,a)
  end
end
local function jaws(r,t,a)
  -- Two opposed sets of ivory fangs overlap for a beat, then snap apart.
  local gap=10*(1-out(t*2.2))+6*out((t-.52)*2.1)
  for sign=-1,1,2 do
    g.push();g.translate(r,sign*gap);g.scale(1,sign)
    ribbon(ink,a,0,-1,13,10,.10,pi-.2,4)
    ribbon(rose,a,0,-1,12,9,.1,pi-.2,2)
    for j=-1,1 do
      local x=j*7
      local y=6-abs(j)*2
      local p=j==0 and 4 or -3
      poly(ink,a,x-4,y,x,y+3,x+4,y,x-j*3,p-1)
      poly(cream,a,x-3,y,x+3,y,x-j*3,p)
      line(white,a,1,x-2,y,x-j*3,p+1)
    end
    g.pop()
  end
end
local function spin(t,r,back)
  local a=unit((1-t)*2)
  local d=r*(.68+.32*out(2.6*t))
  for i=0,2 do
    local h=11*t+i*tau/3
    if (sin(h+.78)<0)==back then
      ribbon(blue,.83*a,0,0,d,d*.57,h,1.58,5)
      ribbon(cyan,a,0,0,d-1,d*.57-.7,h,1.58,3)
      ribbon(white,a,0,0,d-1,d*.57-.7,h+.35,1.2,1.4)
      local q=h+1.44
      star((d-2)*cos(q),(d*.57-1)*sin(q),3,cream,a)
    end
  end
end
local function slam(t,r)
  local a=unit((1-t)*1.85)
  local d=7+out(t*1.5)*r
  ring(brown,.85*a,3,0,1,d,d*.45)
  ring(cream,a,2,0,0,d,d*.45)
  ring(orange,a,1,0,0,d*.7,d*.32)
  for j=1,15 do
    local h=j*2.4
    local x,y=cos(h)*d,sin(h)*d*.44
    local z=(5+j*3%9)*4*t*(1-t)
    oval(brown,.52*a,x,y,2,1)
    poly(brown,a,x-2,y-z,x,y-z-3,x+2,y-z,x,y-z+2)
    line(sand,a,1.5,x-1,y-z,x,y-z-2)
  end
end

local function coin(t,a)
  local w=1+abs(cos(17*t))*4.3
  oval(ink,a,0,0,w+1,6.3);oval(brown,a,0,0,w,5.6)
  oval(gold,a,-.3,-.7,w,4.9)
  ring(cream,a,1,-.3,-.7,w*.76,3.8)
  if w>3.4 then
    poly(brown,a,-2,-.4,0,-3,2,-.4,0,2)
    line(cream,a,1,-1,0,0,-2)
  end
  star(w*.64,-3,1+2*abs(sin(t*12)),white,a)
end
local triImpact={{ruby,red,cream},{blue,cyan,frost},{{.7,.37,.025},gold,white}}
-- The original four poses turn 30 degrees counterclockwise every two
-- frames. Use release as angle zero so the windup becomes the first bolt.
local triShader,triQuad
local function triangle(x,y,age,shot,t)
  if not triShader then
    triQuad=g.newMesh({{-14,-14,0,0},{14,-14,1,0},{14,14,1,1},{-14,14,0,1}},"fan","static")
    triShader=g.newShader([[
      extern float charge;
      extern float bolt;
      vec4 effect(vec4 color, Image tex, vec2 uv, vec2 xy) {
        // Fold the nearest side onto the horizontal edge, then measure
        // distance to the lit segment. Its ends meet at the corners.
        vec2 p=(uv-.5)*28.;
        float side=1.;
        if (abs(p.x)*.866025>1.5*p.y) {
          side=p.x<0. ? 2. : 3.;
          p.x=abs(p.x);
          p=vec2(.5*p.x+.866025*p.y,.866025*p.x-.5*p.y);
        }
        const float radius=8.5;
        float extent=radius*.866025*mix(.22,1.,smoothstep(0.,.7,charge));
        float d=length(vec2(max(0.,abs(p.x)-extent),p.y-radius*.5));
        float hue=bolt>0. ? bolt : side;
        float rim=smoothstep(.72,1.55,d);
        vec3 tint=hue<1.5 ? vec3(1.,.06,.21-.12*rim) :
                  hue<2.5 ? vec3(.02,.63-.24*rim,1.) : vec3(1.,.77-.26*rim,.01);
        float core=1.-smoothstep(.35,1.03,d);
        float glow=exp(-.28*d*d);
        float a=max(1.-smoothstep(1.18,2.,d),.65*glow);
        return vec4(mix(tint,vec3(1.),core),a)*color;
      }
    ]])
  end
  g.push("all")
  triShader:send("charge",t)
  triShader:send("bolt",shot)
  g.setShader(triShader)
  color(white,unit(t*4))
  g.draw(triQuad,x,y,-age*tau*2.5)
  g.pop()
end

function M.shot(n,p,x,y)
  if n=="TRI_ATTACK" then
    triangle(x,y,p.age,p.shot,1)
    return true
  end
  if n~="PAY_DAY" then return false end
  g.push("all");g.translate(x,y);g.rotate(angle(p));g.setLineStyle("rough")
  line(brown,.8,2,-9,0,-3,0)
  for i=1,3 do star(-4-i*3,2*sin(30*p.age+i*4),2-i*.32,cream,1) end
  g.rotate(-angle(p));coin(p.age,1)
  g.pop()
  return true
end

function M.pose(n,c)
  if n=="BODY_SLAM" then
    local t=unit(1+(c.age-c.release)/.19)
    local lift=4*t*(1-t)
    return c.dx*lift*4,(c.dy*4-12)*lift
  elseif n=="HYPER_BEAM" and c.released then
    local kick=1-out((c.age-c.release)/.24)
    return -4*c.dx*kick,-4*c.dy*kick
  end
  return 0,0
end

function M.live(a,c,n,add,layer,r)
  local elapsed=c.age-c.release
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  local t=c.release>0 and unit(c.age/c.release) or 1
  if n=="HYPER_BEAM" and not c.released then
    local ex,ey=emitters.offset(c.pHyperEmission,0)
    local u=unit(1+elapsed/.65)
    layer(add,x+c.dx*a.emitterForward+ex,y+c.dy*a.emitterForward+ey,false,function()
      charge(u)
    end)
  elseif n=="HYPER_FANG" and elapsed>-.12 and elapsed<.135 then
    local u=unit((elapsed+.12)/.255)
    layer(add,x,y,false,function()
      g.rotate(angle(c))
      jaws(r,u,min(1,u*4,(1-u)*2.5))
    end)
  elseif n=="BODY_SLAM" and not c.released then
    layer(add,a.x,a.y,true,function()
      oval(ink,.38,0,0,13+4*t,5+t)
      ring(sand,t,1,0,0,20-6*t,8-3*t)
      for i=-2,2 do
        local yy=-12-9*sin(t*pi)-5*cos(i*5)
        line(cream,sin(pi*t),1,i*6,yy,i*6,yy-11)
      end
    end)
  elseif (n=="TRI_ATTACK" or n=="PAY_DAY") and not c.released then
    layer(add,x+c.dx*a.emitterForward,y+c.dy*a.emitterForward,false,function()
      if n=="PAY_DAY" then
        g.translate(0,-9*sin(t*pi))
        coin(t*.57,unit(t*5))
      else
        triangle(0,0,elapsed,0,t)
      end
    end)
  elseif n=="RAPID_SPIN" and not c.released then
    layer(add,a.x,a.y-3,true,function()
      for j=1,3 do ribbon(frost,t,0,0,15,7,5*t+j*tau/3,1.6,2) end
    end)
  elseif not c.released and (n=="EXTREMESPEED" or n=="DOUBLE_EDGE") then
    layer(add,x,y,true,function()
      g.rotate(angle(c))
      for i=-1,1,2 do
        local h=i*(11+6*(1-t))
        line(n=="EXTREMESPEED" and cyan or orange,t,2,-18,h,6,h*.8,12,h*.28)
        star(6,h*.8,t*3,white,t)
      end
    end)
  end
end

function M.attach(s,name,spawn)
  local w=s.world
  local ready=w.onRecharged
  w.onRecharged=function(a)
    if ready then ready(a) end
    local e=spawn(s,"power","HYPER_BEAM",a.x,a.y+6,.2)
    e.ready=true
  end
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local n=name(c.key)
    if not M.moves[n] then return end
    local p=S.config(r)
    if n=="BODY_SLAM" then
      local d=p.range*.6
      d=d*(S.wallTime(w,a.x,a.y,c.dx*d,c.dy*d,0) or 1)
      local e=spawn(s,"power",n,a.x+d*c.dx,a.y+d*c.dy,.44)
      e.r=p.range*.78
      s.vfx:addTrauma(.14,0,1,2)
    elseif n=="RAPID_SPIN" then
      local e=spawn(s,"power",n,a.x,a.y-4,.42)
      e.r=p.range
    elseif n=="HYPER_BEAM" then
      s.vfx:addTrauma(.22,c.dx,c.dy,2)
    elseif n=="EXTREMESPEED" or n=="DOUBLE_EDGE" then
      local e=spawn(s,"power",n,a.x,a.y,n=="EXTREMESPEED" and .24 or .30)
      e.owner,e.cast,e.r,e.angle=a,c,p.range,angle(c)
    end
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,b,connected,obstacle)
    if ended then ended(a,p,r,reason,b,connected,obstacle) end
    local n=name(p.key)
    if (n=="TRI_ATTACK" or n=="PAY_DAY") and not connected and reason~="clash" then
      local x,y=emitters.projectilePosition(w,p,S.config(r),S)
      local e=spawn(s,"power",n,x,y,.21)
      e.miss,e.shot,e.angle=true,p.shot,angle(p)
    end
  end
end

function M.hit(s,n,b,c,hitIndex,spawn)
  local e=spawn(s,"power",n,b.x+b.hurtX,b.y+b.hurtY,n=="HYPER_BEAM" and .51 or .32)
  e.hit,e.angle,e.shot=true,angle(c),hitIndex
  if n=="DOUBLE_EDGE" then s.vfx:addTrauma(.23,c.dx,c.dy,2)
  elseif n=="BODY_SLAM" then s.vfx:addTrauma(.16,0,1,2) end
  return true
end

local function burst(e,t)
  local n,u,a=e.name,out(t),unit((1-t)*1.7)
  if n=="HYPER_BEAM" then
    local d=11+17*u
    ring(orange,a,3,0,0,d,d)
    ring(cream,a,1,0,0,d+2,d+2)
    rays(ruby,a,11,.2,d*.62,23*(1-t),3)
    rays(gold,a,11,.2,d*.62,20*(1-t),2)
    star(0,0,19*(1-t),white,a)
  elseif n=="TRI_ATTACK" then
    local p=triImpact[e.shot]
    if e.miss then
      rays(p[2],a,5,.14,3+u*6,4,1)
    else
      rays(p[1],a,6,0,4+u*10,11-6*t,2.8)
      rays(p[3],a,6,0,4+u*10,9-6*t,1.4)
      ring(p[2],a,2,0,0,6+u*8,6+u*8)
      star(0,0,9*(1-u),white,a)
    end
  elseif n=="PAY_DAY" then
    if e.miss then
      g.translate(3*u,6*u-8*sin(pi*t));g.scale(1-t,1-t);coin(t,a)
    else
      ring(brown,a*.86,2,0,0,7+13*u,7+13*u)
      ring(gold,a,2,0,0,6+13*u,6+13*u)
      for j=1,7 do
        local h=j*2.4
        local d=5+(10+j%3*4)*u
        star(d*cos(h),d*sin(h)+t*t*10,4+j%3,orange,a)
        star(d*cos(h),d*sin(h)+t*t*10,3+j%3,cream,a)
      end
      star(0,0,12*(1-u),white,a)
    end
  elseif n=="RAPID_SPIN" then
    g.rotate(e.angle+t*3)
    rays(cyan,a,5,0,3+11*u,11-6*t,2)
    star(0,0,10*(1-t),white,a)
  elseif n=="BODY_SLAM" then
    rays(brown,a,9,.16,5+12*u,15-10*t,3.7)
    rays(gold,a,9,.16,5+12*u,13-10*t,2.4)
    star(0,0,14*(1-u),white,a)
  elseif n=="HYPER_FANG" then
    g.rotate(e.angle)
    for side=-1,1,2 do
      for i=-1,1 do
        local x,y=i*(6+u*6),side*(4+u*10)
        poly(ruby,a,x-3,y,x,y+side*(9-5*t),x+3,y,x,y-side*3)
        line(cream,a,1,x,y,x,y+side*5)
      end
    end
    star(0,0,10*(1-t),white,a)
  else
    g.rotate(e.angle)
    local fast=n=="EXTREMESPEED"
    for side=-1,1,2 do
      g.push();g.rotate(side*(fast and .31 or .83))
      local l=16+u*10
      local w=(fast and 3 or 6)*(1-t)
      poly(fast and blue or ruby,a,-l,0,0,-w,l,0,0,w)
      poly(fast and frost or gold,a,-l,0,0,-w*.6,l,0,0,w*.6)
      line(white,a,1.5,-l*.7,0,l*.7,0)
      g.pop()
    end
    star(0,0,14*(1-u),white,a)
  end
end
function M.paint(e,t,add,layer)
  if e.ready then
    layer(add,e.x,e.y,false,function()
      local d=out(t)
      line(cream,1-t,1,-10-6*d,0,10+6*d,0)
      for sign=-1,1,2 do star(sign*(8+d*8),-4*d,4*(1-t),gold,1-t) end
    end)
  elseif e.hit or e.miss then
    layer(add,e.x,e.y,false,function() burst(e,t) end)
  elseif e.name=="BODY_SLAM" then
    layer(add,e.x,e.y,true,function() slam(t,e.r) end)
  elseif e.name=="RAPID_SPIN" then
    layer(add,e.x,e.y,true,function() spin(t,e.r,true) end)
    layer(add,e.x,e.y,false,function() spin(t,e.r,false) end)
  elseif e.owner.attack==e.cast then
    local a=e.owner
    local d=math.sqrt((a.x-e.x)^2+(a.y-e.y)^2)
    layer(add,a.x+a.emitterX,a.y+a.emitterY,true,function()
      g.rotate(e.angle)
      rush(e.name,t,e.r,d)
    end)
  end
end
return M
