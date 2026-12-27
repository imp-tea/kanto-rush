-- Field-resolution botanical effects. Read persistent shapes from the same
-- simulation objects that decide contact. Detached petals, cast trails and
-- fragments alone run on the hit-stop-aware effects clock.
local kernel,moves,emitters,vines=...
local S,B,g=kernel.sim,kernel.behaviors,love.graphics
local pi,sin,cos,min,max,abs=math.pi,math.sin,math.cos,math.min,math.max,math.abs
local tau=2*pi
local T={}
local function unit(x) return min(1,max(0,x)) end
local function ease(t) return 1-(1-unit(t))^3 end
local function angle(c) return math.atan2(c.dy,c.dx) end
local ink={.095,.055,.19}
local pine={.035,.26,.24}
local jade={.025,.62,.34}
local leaf={.44,.86,.16}
local lime={.82,1,.24}
local mint={.4,1,.81}
local white={1,1,.95}
local yellow={1,.94,.33}
local gold={1,.62,.09}
local umber={.49,.18,.105}
local rose={.94,.08,.37}
local pink={1,.44,.76}
local blush={1,.84,.93}
local violet={.44,.16,.81}
local lilac={.8,.58,1}
local sky={.25,.83,1}
local accents={
  ABSORB=lime,GIGA_DRAIN=leaf,LEECH_SEED=rose,
  RAZOR_LEAF=leaf,MAGICAL_LEAF=lilac,SOLARBEAM=yellow,
  FRENZY_PLANT=rose,PETAL_DANCE=pink,VINE_WHIP=lime,
  SPORE=violet,COTTON_SPORE=white,SLEEP_POWDER=sky,
  AROMATHERAPY=blush,INGRAIN=jade,SYNTHESIS=yellow,
}
local function move(key)
  local r=moves[key]
  if r and r.move_type=="GRASS" then return (r.borrowedFrom or key):match(":MOVE_(.+)$") end
end
function T.replaces(key) return accents[move(key)] end
local function layer(add,x,y,back,paint)
  local e=add(x,y,function(px,py)
    g.translate(px,py);g.setLineStyle("rough");paint()
  end)
  e.kind="combat_vfx"
  e.fixedPriority,e.priority,e.subpriority=true,2,back and 512 or 1
end
local function save(s,e)
  local list=s.vfx.grass
  e.age=0;list[#list+1]=e
  return e
end
local function tint(c,a) g.setColor(c[1],c[2],c[3],a or 1) end
local function poly(c,a,...) tint(c,a);g.polygon("fill",...) end
local function line(c,w,a,...) tint(c,a);g.setLineWidth(w);g.line(...) end
local function disc(x,y,r,c,a) tint(c,a);g.circle("fill",x,y,r,10) end
local function gem(x,y,w,h,c,a) poly(c,a,x-w,y,x,y-h,x+w,y,x,y+h) end
local function star(x,y,r,c,a)
  gem(x,y,r,1.6,c,a);gem(x,y,1.6,r,c,a)
  gem(x,y,1.45,1.45,white,a)
end
local function arc(r,h,length,c,width,a)
  tint(c,a);g.setLineWidth(width)
  g.arc("line","open",0,0,r,h,h+length,max(4,math.ceil(r*length*.6)))
end
local function orb(x,y,r,c,a)
  disc(x,y,r+.7,ink,a);disc(x,y,r,c,a)
  disc(x-.23*r,y-.24*r,.45*r,white,a)
end
local function blade(x,y,h,r,c,a)
  g.push();g.translate(x,y);g.rotate(h);g.scale(r/10)
  poly(ink,a,-2,0,1,-4,6,-5,12,-2,8,3,3,4)
  poly(pine,a,0,0,2,-3,6,-4,10,-2,7,2,3,3)
  poly(c,a,0,0,2,-3,6,-4,10,-2,5,0)
  line(white,1,a,0,0,4,-1,8,-2)
  g.pop()
end
local function petal(x,y,h,r,c,a)
  g.push();g.translate(x,y);g.rotate(h);g.scale(r/8)
  poly(ink,a,-1,0,4,-4,9,-3,8,0,9,2,6,4,2,3)
  poly(c,a,0,0,4,-3,8,-2,6,0,8,2,5,3,2,2)
  poly(white,a,0,0,4,-3,7,-2,4,-1)
  g.pop()
end
local function flower(x,y,h,r,c,a)
  for i=1,5 do petal(x,y,h+i*tau/5,r,c,a) end
  disc(x,y,r*.41,ink,a);disc(x,y,r*.3,yellow,a)
end
local function sun(x,y,r,h,a)
  g.push();g.translate(x,y);g.rotate(h)
  for i=1,10 do
    g.rotate(pi/5)
    local size=r*(1.4+.45*(i%2))
    poly(umber,a,.68*r,-2,size,0,.68*r,2)
    poly(yellow,a,.8*r,-1,size-1,0,.8*r,1)
  end
  disc(0,0,r,umber,a);disc(0,0,r*.88,gold,a);disc(0,0,r*.7,yellow,a)
  disc(-r*.1,-r*.1,r*.5,white,a)
  g.pop()
end
local function crescent(x,y,r,a)
  g.push();g.translate(x,y);g.rotate(.46)
  arc(r,-.74,4.6,ink,4,a)
  arc(r,-.74,4.6,yellow,2,a)
  arc(r-.8,.06,3,white,1,a)
  star(0,-r,3,sky,a)
  g.pop()
end

local function pod(x,y,r,a)
  g.push();g.translate(x,y);g.scale(r/5)
  poly(ink,a,-6,-1,-3,-5,2,-5,6,-1,5,3,1,5,-4,4)
  poly(rose,a,-5,-1,-3,-4,2,-4,5,-1,4,2,1,4,-3,3)
  poly(pink,a,-4,-1,-2,-4,2,-4,4,-1,0,1)
  line(white,1.5,a,-2,-2,1,-3)
  line(umber,1,a,-3,2,1,2,4,0)
  blade(0,-3,-.68,6,leaf,a)
  blade(0,-3,-2.3,5,lime,a)
  g.pop()
end
local spectrum={pink,yellow,mint,sky,lilac}
local shots={LEECH_SEED=true,RAZOR_LEAF=true,MAGICAL_LEAF=true}
local function magic(age)
  for i=1,7 do
    local t=i/7
    local x,y=-22*t,4*sin(25*age-i*.85)
    local c=spectrum[(i-1)%5+1]
    gem(x,y,4,2.6,ink,1-.62*t)
    gem(x,y,3,1.6,c,1-.62*t)
  end
  local h=.33*sin(16*age)
  blade(-6,1,h,12,lilac,1)
  poly(sky,1,-4,1,5,-1,1,3)
  for i=1,3 do
    local f=age*10+i*tau/3
    star(8*cos(f),6*sin(f),4,spectrum[i],1)
  end
end
local function razor(age,powered,alpha)
  local radius=powered and 10 or 7
  local h=age*26
  for i=0,1 do
    local u=h+i*pi
    arc(radius,u,2.27,ink,3,alpha)
    arc(radius,u,2.12,powered and mint or lime,2,alpha)
    arc(radius,u,.92,white,1,alpha)
  end
  g.push();g.rotate(h)
  blade(-radius*.84,2,-.18,radius*1.55,powered and mint or leaf,alpha)
  if powered then
    star(radius,0,4.7,white,alpha);star(-radius,0,4.7,white,alpha)
  end
  g.pop()
end
function T.shot(s,p,x,y,progress)
  local n=move(p.key)
  if not shots[n] then return false end
  g.push("all");g.translate(x,y);g.setLineStyle("rough")
  local h=angle(p)
  g.rotate(h)
  if n=="RAZOR_LEAF" then
    local threshold=S.config(moves[p.key]).projectile_power_threshold
    local powered=progress>=threshold
    if powered then
      for i=-1,1,2 do
        poly(mint,.8,-3,i*8,-24,i*4,-2,i*5)
        line(white,1,1,-5,i*7,-18,i*5)
      end
    end
    razor(p.age,powered,1)
  elseif n=="MAGICAL_LEAF" then magic(p.age)
  elseif n=="LEECH_SEED" then
    for i=1,5 do disc(-i*3,2*sin(p.age*20-i),2.2-i*.25,pink,1-i*.14) end
    g.rotate(-h+.3*sin(p.age*19))
    pod(0,0,5.2,1)
  end
  g.pop()
  return true
end

-- The core, helix and fast travelling flecks share local UVs. Clipping
-- the mesh, including the outer corona, keeps the ray at the wall stop.
local plasma,quad
local function solarRay(length,t,power,a)
  if length<=0 then return end
  if not plasma then
    quad=g.newMesh({{0,0,0,0},{1,0,1,0},{1,1,1,1},{0,1,0,1}},"fan","static")
    plasma=g.newShader([[
      extern float reach;
      extern float age;
      extern float charge;
      vec4 effect(vec4 color,Image tex,vec2 uv,vec2 screen) {
        float x=floor(uv.x*reach)+.5;
        float y=floor(uv.y*28.)-13.5;
        float wave=x*.16-age*18.;
        float radius=(3.+4.*charge)*(1.-.64*smoothstep(.55,1.,age));
        float core=abs(y+.56*sin(2.*wave));
        float braid=(radius+2.)*sin(wave);
        float ray=abs(abs(y)-abs(braid));
        float ember=abs(mod(x-216.*age,29.)-14.5)*.33+abs(abs(y)-radius-4.);
        if(core>radius+1.8 && ray>1.55 && ember>1.5) discard;
        vec3 c=vec3(.07,.35,.18);
        if(core<radius+1.) c=vec3(.54,1.,.08);
        if(core<radius) c=vec3(1.,.66,.06);
        if(core<radius*.82) c=vec3(1.,1.,.34);
        if(ray<1.) c=(y*braid>0.) ? vec3(.45,1.,.7) : vec3(1.,1.,.76);
        if(core<radius*.55 || ember<.9) c=vec3(1.,1.,.96);
        return color*vec4(c,1.);
      }
    ]])
  end
  plasma:send("age",t);plasma:send("reach",length);plasma:send("charge",power)
  g.setShader(plasma);tint(white,a)
  g.draw(quad,0,-14,0,length,28)
  g.setShader()
end
function T.beam(s,b,add)
  if move(b.key)~="SOLARBEAM" then return false end
  local t=unit(b.age/b.duration)
  local power=b.attack.solarPower or 0
  local start=min(b.length,s.world.actors[b.owner].emitterForward)
  local a=unit(3.5-3.5*t)
  layer(add,b.x,b.y,b.dy<-.1,function()
    g.rotate(angle(b));g.translate(start,0)
    solarRay(b.length-start,t,power,a)
    sun(0,0,6+5*power,t*3,a)
    for i=1,3 do
      local x=(b.length-start)*((t*1.4+i/3)%1)
      if x>10 then
        tint(yellow,.86*a);g.setLineWidth(1.5)
        g.ellipse("line",x,0,3,8+power*4)
      end
    end
  end)
  return true
end
local function solarCharge(time,power,held)
  local r=held and 4+power*6 or 2+power*2.1
  if held then
    for i=1,11 do
      local u=(time*1.4+i*.618)%1
      local h=i*2.4+time
      local d=r+(1-u)*20
      local x,y=d*cos(h),d*sin(h)
      star(x,y,2+u*3,i%2==0 and yellow or lime,sin(u*pi))
    end
  end
  sun(0,0,r,time*2,held and 1 or .87)
end

-- The curve and retraction come directly from the two swept contact tips.
local function whip(v,side)
  local phase=v.phase
  local a=unit(v.progress*7+.32)
  local path={}
  for i=0,16 do
    local x,y=vines.point(v,side,v.progress,phase,i/16)
    path[#path+1]=x;path[#path+1]=y
  end
  line(ink,5,a,path);line(jade,3,a,path);line(lime,1,a,path)
  if v.progress>.17 then
    for i=4,12,4 do
      local u=i*2+1
      local h=math.atan2(path[u+3]-path[u+1],path[u+2]-path[u])
      blade(path[u],path[u+1],h+side*.94,5.5,leaf,a)
    end
  end
  local x,y=path[33],path[34]
  local h=math.atan2(y-path[32],x-path[31])
  blade(x-3*cos(h),y-3*sin(h),h,8,v.sweet and yellow or lime,a)
  if phase>=v.tune.vine_snap_start then star(x,y,4+3*v.progress,yellow,a) end
end

-- Thick, hooked roots split upward underneath each actual eruption. Ground
-- rings predict only registered roots; no invented fourth strike behind cover.
local function thorn(x,y,h,side,a)
  g.push();g.translate(x,y);g.scale(side,1)
  poly(ink,a,-5,0,-4,-h*.38,5,-h*.74,3,-h,12,-h*.88,14,-h*.68,6,-h*.38,5,0)
  poly(pine,a,-3,0,-2,-h*.36,7,-h*.73,6,-h*.91,11,-h*.84,12,-h*.7,4,-h*.39,3,0)
  poly(jade,a,-3,0,-2,-h*.36,7,-h*.73,6,-h*.91,10,-h*.79,3,-h*.42,0,0)
  line(lime,1.5,a,-2,-1,-1,-h*.34,8,-h*.73,7,-h*.85)
  poly(ink,a,8,-h*.45,17,-h*.59,10,-h*.56)
  line(yellow,1,a,9,-h*.47,15,-h*.56)
  blade(3,-h*.35,.36,7,leaf,a)
  g.pop()
end
local function roots(f,p,t,back)
  local r=f.tune.radius
  if t<0 then
    local a=unit(1+t/.25)
    tint(umber,.36*a);g.circle("fill",0,0,r)
    tint(lime,a);g.circle("line",0,0,r)
    for i=1,7 do
      local h=i*tau/7
      gem(r*cos(h),r*sin(h),2,2+a*3,umber,a)
    end
    return
  end
  local u=unit(t/.35)
  local a=unit((1-u)*3)
  local h=(26+p.index*3)*ease(.31+u*3)*unit(1.45-u*1.45)
  if back then
    tint(ink,.47*a);g.ellipse("fill",0,0,r,4)
    thorn(-3,1,h,-1,a);thorn(3,1,h,1,a)
    if h>15 then flower(0,-h+3,p.index+u,6+u*3,rose,a) end
  else
    for i=1,8 do
      local theta=i*2.4
      local x=cos(theta)*(r+u*10)
      local y=sin(theta)*6-17*sin(pi*u)
      if i%2==0 then blade(x,y,theta+u*5,5,leaf,a)
      else gem(x,y,2,2.8,umber,a) end
    end
  end
end

-- Powder clouds are single bursts, whereas Spore is a drifting hazard.
-- Only the latter keeps a boundary and an exposure meter on the field.
local powders={SLEEP_POWDER=true,COTTON_SPORE=true}
local function cotton(x,y,r,a)
  line(umber,1,a,x,y,x+2,y+2*r)
  for i=1,3 do
    local h=i*tau/3
    disc(x+r*.6*cos(h),y+r*.6*sin(h),r,ink,a)
  end
  for i=1,3 do
    local h=i*tau/3
    disc(x+r*.6*cos(h),y+r*.6*sin(h),r*.78,white,a)
  end
  disc(x,y,r*.58,blush,a)
end
local function powder(n,t,r)
  local a=unit((1-t)*2)
  local f=ease(t*3)
  local count=n=="COTTON_SPORE" and 26 or 36
  for i=1,count do
    local h=i*2.4+.75*f
    local d=r*f*math.sqrt(.09+.91*i/count)
    local x,y=d*cos(h),d*sin(h)+11*t*t-4*sin(pi*t)
    if n=="COTTON_SPORE" then
      cotton(x+4*sin(t*7+i),y,1.6+i%3*.68,a)
    else
      if i%7==0 then crescent(x,y,3.8,a)
      elseif i%3==0 then star(x,y,3.5,white,a)
      else orb(x,y,1.4+i%2,i%2==0 and sky or lilac,a) end
    end
  end
end
local function mushroom(x,y,h,a)
  line(ink,4,a,x,y,x,y-h)
  line(blush,2,a,x,y,x,y-h)
  y=y-h
  poly(ink,a,x-6,y,x-4,y-5,x,y-7,x+4,y-5,x+6,y,x+3,y+1,x-3,y+1)
  poly(violet,a,x-5,y,x-3,y-4,x,y-6,x+3,y-4,x+5,y)
  disc(x-2,y-3,1.5,white,a);disc(x+2,y-2,1,pink,a)
end
local function field(p)
  local t,r=p.age,p.radius
  local a=unit((p.duration-t)*2.5)
  tint(violet,.24*a);g.circle("fill",0,0,r)
  tint(ink,.6*a);g.setLineWidth(2);g.circle("line",0,0,r)
  arc(r,-pi/2,tau*max(.01,1-t/p.duration),blush,1,a)
  local bloom=ease(t*4)
  for i=1,7 do
    local h=i*tau/7+.25
    mushroom(cos(h)*(r-5),sin(h)*(r-5),bloom*(4+sin(i+t*3)),a)
  end
  for i=1,26 do
    local u=(t*.9+i*.314)%1
    local h=i*2.4+t*.33
    local d=bloom*(r-6)*math.sqrt(i/26)
    local x,y=d*cos(h),d*sin(h)-10*u
    local opacity=sin(pi*u)*a
    disc(x,y,5,violet,opacity*.36)
    orb(x,y,1.6+u,i%2==0 and lilac or pink,opacity)
  end
end
local function pollenMark(n,t)
  local a=unit(2-2*t)
  if n=="SLEEP_POWDER" or n=="SPORE" then
    crescent(6,-8-9*ease(t),6,a)
    for i=1,4 do star(11*cos(i*2+t),-6-16*t+i,3,sky,a) end
  elseif n=="COTTON_SPORE" then
    for i=1,7 do
      local h=i*tau/7+t*2
      cotton(11*cos(h),5*sin(h)+4,3,a)
    end
  end
end

-- Self-support cues use the actual recipient, including Snatch. The
-- aggressive branch tips of Ingrain belong at the feet, even mid-cast.
local function support(n,t)
  local a=unit(2.3-2.3*t)
  if n=="INGRAIN" then
    local f=ease(t*3)
    for i=1,7 do
      local h=i*tau/7
      local x,y=cos(h)*22*f,sin(h)*10*f
      line(ink,4,a,0,0,x*.38,y*.3-4,x*.67,y*.8+1,x,y)
      line(umber,2.4,a,0,0,x*.38,y*.3-4,x*.67,y*.8+1,x,y)
      line(gold,1,a,0,-1,x*.38,y*.3-5,x*.67,y*.8,x,y-1)
      if f>.54 then blade(x,y,-.8+cos(h)*1.6,8*f,leaf,a) end
    end
  elseif n=="AROMATHERAPY" then
    for i=1,14 do
      local u=unit(t*1.4-(i%5)*.105)
      local h=i*2.4+u*3
      local x,y=cos(h)*(12+i%4*3),-30+44*u
      petal(x,y,h*.5+3*u,5+i%3,i%2==0 and blush or pink,a*sin(pi*u))
    end
    flower(0,-13-11*sin(pi*t),t*2,6+4*sin(pi*t),pink,a)
    for i=-1,1,2 do star(i*12,-9*sin(pi*t),5,mint,a) end
  else
    local h=26-18*t
    for i=-2,2 do
      local x=i*11
      poly(yellow,.24*a,0,-h,x-3,8,x+3,8)
      star(x*.73,-h+t*24,4,lime,a)
    end
    sun(0,-h,7+2*sin(t*9),t*pi,a)
    for i=-1,1,2 do blade(i*5,7,i>0 and -.52 or -2.6,10,leaf,a) end
  end
end
local function regen(n,v)
  local u=v.elapsed
  local a=unit(1-u*2)
  if n=="INGRAIN" then
    for side=-1,1,2 do
      blade(side*6,0,side==1 and -.6 or -2.4,6+2*a,leaf,.85)
    end
  else
    sun(-8,-18+sin(v.remaining*4),3+1.7*a,v.remaining*2,.86)
  end
  if a>0 then
    for i=-1,1,2 do
      star(i*9,-6-u*28,3.8,n=="INGRAIN" and mint or yellow,a)
    end
  end
end

-- Absorb closes around the target. Giga Drain keeps the center open
-- and draws the eye back to the caster with a short trail of light.
local function drainStrike(e,t)
  local a=unit(1.6-1.6*t)
  local f=ease(t*2.6)
  g.translate(e.r*cos(e.angle),e.r*sin(e.angle))
  if e.name=="GIGA_DRAIN" then
    local r=15-6*f
    for i=1,5 do
      local h=i*tau/5+t*2.4
      g.push();g.translate(r*cos(h),r*sin(h));g.rotate(h+1.95)
      poly(pine,.83*a,-4,0,0,-3,5,-1,1,2)
      poly(leaf,a,-3,0,0,-2,4,-1,1,1)
      line(lime,1,a,-2,0,1,-1)
      g.pop()
    end
    return
  end
  for i=1,4 do
    local h=i*tau/4+t*2.4
    local reach=12*(1-.5*f)
    blade(cos(h)*reach,sin(h)*reach,h+pi-.32,8*(1-.46*f),lime,a)
  end
  star(0,0,(1-f)*10+2,mint,a)
end
local function transfer(e,t,x,y)
  local giga=e.name=="GIGA_DRAIN"
  local c=giga and lime or mint
  for i=1,3 do
    local u=unit(t*1.45-.43*i/3)
    local h=sin(pi*u)
    local dx=x*u+sin(3*u+i)*h*6
    local dy=y*u-(7+3*(i%3))*h
    if giga then
      disc(dx,dy,1.2+h,leaf,h)
      disc(dx,dy,1.3,c,h)
    else
      orb(dx,dy,1.6+2*h,i%2==0 and lime or mint,h)
    end
  end
  if t>.65 then star(x,y,giga and 4 or 7,c,sin(pi*(t-.65)/.35)) end
end
local function sweep(e,t)
  local last=e.index==2
  local count=last and 17 or 12
  local a=unit(2-2*t)
  local f=ease(t*1.7)
  local from=-1.5+2*f
  arc(e.r,from,.95,rose,4,a);arc(e.r-1,from,.95,blush,1,a)
  for i=1,count do
    local u=i/count
    local h=-1.75+u*1.9+1.65*f
    local d=e.r*(.65+.35*u)+sin(2*i+3*t)*5
    local x,y=d*cos(h),d*sin(h)
    petal(x,y,h+2+4*t,last and 7 or 5,i%2==0 and blush or pink,a)
  end
  if last then flower(e.r*.72,0,t*4,9,rose,a) end
end

local supportLife={SYNTHESIS=.89,INGRAIN=.77,AROMATHERAPY=.95}
local function windup(n,t,r)
  if n=="RAZOR_LEAF" then
    g.translate(r,0);g.scale(.38+t*.54);razor(t*.38,false,t)
  elseif n=="MAGICAL_LEAF" then
    for i=1,5 do
      local h=t*4+i*tau/5
      star(r+(16-9*t)*cos(h),(16-9*t)*sin(h),4,spectrum[i],t)
    end
    blade(r-5,0,-.25,10*t,lilac,t)
  elseif n=="LEECH_SEED" then
    for side=-1,1,2 do blade(r,0,side*(1.6+t),7+3*t,leaf,t) end
    pod(r,0,2+3*t,t)
  elseif n=="VINE_WHIP" then
    for side=-1,1,2 do
      local y=side*(11-6*t)
      line(pine,4,t,0,side*3,3,y,r,y)
      line(lime,2,t,0,side*3,3,y,r,y)
      blade(r,y,-side*.5,6,lime,t)
    end
  elseif n=="FRENZY_PLANT" then
    thorn(-3,4,6+16*t,-1,t);thorn(3,4,6+16*t,1,t)
  elseif n=="INGRAIN" then
    for i=-1,1,2 do blade(i*4,7,i>0 and -.7 or -2.4,14*t,leaf,t) end
  elseif n=="SYNTHESIS" then sun(0,-16,2+5*t,t*2,t)
  elseif n=="SPORE" then
    for i=-1,1 do mushroom(i*10,cos(i*2)*5,3+t*6,t) end
  elseif n=="AROMATHERAPY" or n=="PETAL_DANCE" then
    for i=1,6 do
      local h=i*tau/6+2*t
      petal(12*cos(h),10*sin(h),h,4+4*t,n=="AROMATHERAPY" and blush or pink,t)
    end
  elseif powders[n] then
    for i=1,8 do
      local h=i*pi/4+t*2
      local x,y=cos(h)*(21-12*t),sin(h)*(21-12*t)
      if n=="COTTON_SPORE" then cotton(x,y,2,t)
      else star(x,y,4,accents[n],t) end
    end
  else
    local giga=n=="GIGA_DRAIN"
    local count=giga and 3 or 5
    local d=(giga and 13 or 11)*(1-t*.7)
    for i=1,count do
      local h=t*3+i*tau/count
      orb(r+d*cos(h),d*sin(h),giga and 1.7 or 2.5,accents[n],t)
    end
  end
end
local function scatter(e,t)
  local n=e.name
  local f=ease(t)
  local a=unit(2-2*t)
  local size=e.r
  if n=="RAZOR_LEAF" then
    g.push();g.rotate(e.angle+.72)
    local h=1.9+(e.powered and 22 or 12)*f
    poly(pine,a,-h,1,0,-4,h,-1,0,4)
    poly(mint,a,-h,0,0,-2,h,0,0,2)
    if e.powered then
      poly(white,a,-h,0,0,-1,h,0,0,1)
      g.rotate(-1.44)
      poly(pine,a,-h,1,0,-4,h,-1,0,4)
      poly(lime,a,-h,0,0,-2,h,0,0,2)
    end
    g.pop()
  end
  if n=="SOLARBEAM" then sun(0,0,(1-f)*12+2,3*t,a) end
  if n=="VINE_WHIP" and e.sweet then flower(0,0,4*t,13*(1-t),yellow,a) end
  local count=e.big and 12 or 6
  for i=1,count do
    local h=i*tau/count+e.angle
    local d=(.45+.59*f+.18*cos(i*3))*size
    local x,y=cos(h)*d,sin(h)*d+10*t*t-6*sin(pi*t)
    if n=="MAGICAL_LEAF" then
      gem(x,y,3,5,ink,a);gem(x,y,2,4,spectrum[i%5+1],a)
    elseif n=="PETAL_DANCE" then
      petal(x,y,h+4*t,5,i%2==0 and blush or pink,a)
    elseif n=="LEECH_SEED" then
      gem(x,y,2,2.5,umber,a);gem(x,y-1,1.5,1.6,gold,a)
    elseif n=="SOLARBEAM" then
      line(gold,3,a,x*.65,y*.65,x,y);line(white,1,a,x*.65,y*.65,x,y)
    elseif n=="ABSORB" then
      orb(x*(1-f),y*(1-f),2+t,mint,a)
    else
      blade(x,y,h+5*t,3.5,i%2==0 and leaf or mint,a)
    end
  end
  if not e.miss and t<.35 then star(0,0,size*(.61-t),accents[n],1-t/.35) end
end
local function event(e,t)
  if e.kind=="hit" then scatter(e,t)
  elseif e.kind=="support" then support(e.name,t)
  elseif e.kind=="powder" then powder(e.name,t,e.r)
  elseif e.kind=="mark" then pollenMark(e.name,t)
  elseif e.kind=="drain" then drainStrike(e,t)
  elseif e.kind=="swing" then
    g.rotate(e.angle)
    if e.index==1 then g.scale(1,-1) end
    sweep(e,t)
  elseif e.kind=="launch" then
    g.rotate(e.angle)
    for side=-1,1,2 do blade(-3*t,side*6*t,side*2,6,leaf,1-t) end
    star(0,0,6-4*t,accents[e.name],1-t)
  end
end
local function actor(w,a,add)
  local c=a.attack
  local n=c and not c.released and c.age>=0 and c.release>0 and move(c.key)
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  if accents[n] and n~="SOLARBEAM" then
    layer(add,x,y,false,function()
      if shots[n] or n=="VINE_WHIP" or n=="ABSORB" or n=="GIGA_DRAIN" then
        g.rotate(angle(c))
      end
      windup(n,unit(c.age/c.release),a.emitterForward)
    end)
  end
  local charge=a.chargingHydro
  local held=charge and charge.age>=0 and move(charge.key)=="SOLARBEAM"
  if held or (a.solarCharge or 0)>0 then
    layer(add,a.x,a.y+a.hurtY*2-7,false,function()
      solarCharge(w.time,a.solarCharge or 0,held)
    end)
  end
  local v=a.statuses.regenerate
  local source=v and move(v.moveKey)
  if source=="INGRAIN" or source=="SYNTHESIS" then
    layer(add,a.x,a.y,false,function() regen(source,v) end)
  end
end

-- Each drain briefly grows two shoots at the edges of the victim's feet.
local function sprout(x,y,t)
  if t<=0 or t>=1 then return end
  local a=unit((1-t)*4)
  local h=math.floor(3*ease(t*3)+.5)
  tint(pine,a);g.rectangle("fill",x-1,y-h,3,h+1)
  tint(leaf,a);g.rectangle("fill",x,y-h,1,h)
  for side=-1,1,2 do
    local u=x+2*side
    local v=y-h-(side==1 and 2 or 1)
    tint(pine,a);g.rectangle("fill",u-1,v,3,3)
    tint(leaf,a);g.rectangle("fill",u-1,v,3,1)
    tint(lime,a);g.rectangle("fill",u,v,1,1)
    tint(jade,a);g.rectangle("fill",u,v+1,1,1)
  end
end
function T.collect(s,add,visible)
  local w=s.world
  for _,a in ipairs(w.actors) do
    if a.hp>0 and visible(a) and B.trackable(a) then actor(w,a,add) end
  end
  for _,v in ipairs(w.vines or {}) do
    if v.actor.hp>0 and visible(v.actor) then
      layer(add,v.x,v.y,false,function() whip(v,-1);whip(v,1) end)
    end
  end
  for _,f in ipairs(w.finishers or {}) do
    if f.kind=="frenzy" then
      for _,p in ipairs(f.roots) do
        local age=f.age-p.at
        local y=p.y-f.emitterY
        if age>=-.25 and age<.35 then
          layer(add,p.x,y,true,function() roots(f,p,age,true) end)
          if age>=0 then layer(add,p.x,y,false,function() roots(f,p,age,false) end) end
        end
      end
    end
  end
  for _,p in ipairs(w.qSporePatches or {}) do
    layer(add,p.x,p.y,true,function() field(p) end)
    for _,b in ipairs(w.actors) do
      local exposure=p.exposure[b]
      if exposure and not p.attempted[b] and visible(b) then
        layer(add,b.x,b.y,false,function()
          arc(b.hurtRadius+4,-pi/2,tau*unit(exposure/.45),blush,2,.93)
        end)
      end
    end
  end
  for _,e in ipairs(w.earlyFX or {}) do
    if e.kind=="seed" and visible(e.target) then
      local b=e.target
      local v=e.victim
      local u=e.age/e.duration
      if v.battler==e.battler and v.hp>0 and visible(v) then
        layer(add,v.x,v.y,false,function()
          local d=math.floor(max(6,min(13,v.hurtRadius+1)))
          sprout(-d,2,u)
          sprout(d,3,(u-.12)/.88)
        end)
      end
      layer(add,e.x,e.y,false,function()
        local x,y=(b.x+b.hurtX-e.x)*u,(b.y+b.hurtY-e.y)*u-5*sin(pi*u)
        orb(x,y,2,mint,1-u*.6)
      end)
    end
  end
  for _,e in ipairs(s.vfx.grass) do
    local b=e.target
    if not b or visible(b) and b.battler==e.battler then
      local t=unit(e.age/e.life)
      if e.kind=="return" then
        local dx,dy=b.x+b.hurtX-e.x,b.y+b.hurtY-e.y
        layer(add,e.x,e.y,false,function() transfer(e,t,dx,dy) end)
      else
        local x,y=e.x,e.y
        if b then x,y=b.x+b.hurtX,b.y+(e.name=="INGRAIN" and 0 or b.hurtY) end
        layer(add,x,y,false,function() event(e,t) end)
      end
    end
  end
end
local function reach(w,a,c,r)
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  local tune=S.config(r)
  local range=c.contactReach or tune.range
  local stop=S.wallTime(w,x,y,c.dx*range,c.dy*range,tune.radius,-a.emitterY)
  return x,y,range*(stop or 1)
end
function T.attach(s)
  local w=s.world
  local released=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if released then released(a,c,r) end
    local n=move(c.key)
    if supportLife[n] then
      local b=c.supportRecipient or a
      save(s,{name=n,kind="support",target=b,battler=b.battler,life=supportLife[n]})
    elseif powders[n] then
      save(s,{name=n,kind="powder",x=a.x+a.emitterX,y=a.y+a.emitterY,r=S.config(r).range,life=.68})
    elseif n=="ABSORB" or n=="GIGA_DRAIN" then
      local x,y,d=reach(w,a,c,r)
      if d>3 then
        save(s,{name=n,kind="drain",x=x,y=y,r=d,angle=angle(c),cast=c,life=.45})
      end
    end
  end
  local observe=w.observeMelee
  w.observeMelee=function(a,c)
    if observe then observe(a,c) end
    if move(c.key)~="PETAL_DANCE" then return end
    -- The sim calls this every tick during a contact window. Capture the
    -- committed angle exactly once per pulse, including whiffs.
    for _,e in ipairs(s.vfx.grass) do
      if e.cast==c and e.index==c.pulse then return end
    end
    local x,y,d=reach(w,a,c,moves[c.key])
    save(s,{name="PETAL_DANCE",kind="swing",x=x,y=y,r=d,angle=angle(c),cast=c,index=c.pulse,life=.37})
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
    if status then status(a,b,r,c,applied) end
    local n=applied and c and move(c.key)
    if powders[n] or n=="SPORE" then
      save(s,{name=n,kind="mark",target=b,battler=b.battler,life=.68})
    end
  end
  local spawn=w.onProjectileSpawned
  w.onProjectileSpawned=function(a,c,r,p)
    if spawn then spawn(a,c,r,p) end
    local n=move(p.key)
    if not shots[n] then return end
    local x,y=emitters.projectilePosition(w,p,S.config(r),S)
    save(s,{name=n,kind="launch",x=x,y=y,angle=angle(p),life=.18})
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,b,connected,obstacle)
    if ended then ended(a,p,r,reason,b,connected,obstacle) end
    local n=move(p.key)
    if not shots[n] or reason=="clash" then return end
    if connected and n=="RAZOR_LEAF" then
      local tune=S.config(r)
      if p.distance>=tune.range*tune.projectile_power_threshold then
        for _,e in ipairs(s.vfx.grass) do
          if e.kind=="hit" and e.cast==p.attack then
            e.powered,e.big,e.r,e.life=true,true,22,.38
          end
        end
      end
    end
    local seed=n=="LEECH_SEED"
    if connected and not seed then return end
    local x,y=emitters.projectilePosition(w,p,S.config(r),S)
    if seed and reason=="expiry" then x,y=p.x,p.y+S.projectileGroundOffset(w,p) end
    save(s,{kind="hit",name=n,x=x,y=y,angle=angle(p),r=seed and 9 or 14,life=.3,miss=not connected})
  end
end
function T.hit(s,b,c,r,damage,index)
  local n=move(c.key)
  if not accents[n] then return false end
  local x,y=b.x+b.hurtX,b.y+b.hurtY
  local sweet=false
  if n=="VINE_WHIP" then
    for _,v in ipairs(s.world.vines) do if v.cast==c then sweet=v.sweet end end
  end
  local big=sweet or n=="SOLARBEAM" or n=="FRENZY_PLANT" or n=="PETAL_DANCE" and index==3
  if n~="GIGA_DRAIN" then
    save(s,{kind="hit",name=n,x=x,y=y,angle=angle(c),sweet=sweet,big=big,cast=c,
      r=big and 24 or 16,life=big and .42 or .31})
  end
  if big then s.vfx:addTrauma(.21,c.dx,c.dy,2) end
  local fraction=S.config(r).drain_fraction
  if fraction then
    for _,e in ipairs(s.vfx.grass) do
      if e.cast==c and e.kind=="drain" then
        local dx,dy=x-e.x,y-e.y
        e.angle,e.r=math.atan2(dy,dx),math.sqrt(dx*dx+dy*dy)
      end
    end
    local a=c.surfaceOwner
    if a and a.hp>0 and a.hp<a.maxHP and damage*fraction>=1 then
      save(s,{name=n,kind="return",x=x,y=y,target=a,battler=a.battler,life=.41})
    end
  end
  return true
end
return T
