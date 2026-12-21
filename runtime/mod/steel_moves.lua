-- Steel attacks are drawn in aim space at native resolution. The windup
-- belongs to the live cast. Only released swings and real contacts can
-- leave trails, which advance on the same frozen clock as the sparks.
local kernel,moves=...
local g,S=love.graphics,kernel.sim
local sin,cos,pi,min,max,abs=math.sin,math.cos,math.pi,math.min,math.max,math.abs
local function unit(x) return min(1,max(0,x)) end
local Steel={}
local life={METAL_CLAW=.26,STEEL_WING=.37,IRON_TAIL=.32,METEOR_MASH=.34,METAL_SOUND=.48,IRON_DEFENSE=.56}
local function move(key)
  local r=moves[key]
  if r and r.move_type=="STEEL" then return (r.borrowedFrom or key):match(":MOVE_(.+)$") end
end
function Steel.replaces(key) return life[move(key)] end

local ink={.09,.12,.28}
local blue={.18,.39,.72}
local silver={.48,.74,1}
local ice={.62,1,1}
local white={1,1,.98}
local gold={1,.78,.18}
local orange={1,.33,.08}
local violet={.66,.31,1}
local function color(c,a) g.setColor(c[1],c[2],c[3],a or 1) end
local function point(x,y,r,c,a)
  color(c,a)
  g.polygon("fill",x-r,y,x,y-r,x+r,y,x,y+r)
end
local function glint(x,y,r,c,a)
  point(x,y,r*.61,ink,a)
  color(c,a)
  g.polygon("fill",x-r,y,x,y-1.6,x+r,y,x,y+1.6)
  g.polygon("fill",x,y-r,x-1.6,y,x,y+r,x+1.6,y)
  point(x,y,r*.28,white,a)
end
-- A tapered, faceted strip through an arc. The bright cutting edge is
-- narrower than its blue underside, even at the crest of the swing.
local function blade(x,r,start,stop,thickness,a,edge)
  local n=math.ceil(abs(stop-start)*r/2)
  local function vertex(i)
    local t=i/n
    local angle=start+(stop-start)*t
    local dx,dy=cos(angle),sin(angle)
    local width=thickness*sin(pi*t)^.65
    local u,v=x+dx*r,dy*r
    return u,v,u-dx*width,v-dy*width
  end
  local x0,y0,u0,v0=vertex(0)
  for i=1,n do
    local x1,y1,u1,v1=vertex(i)
    color(ink,a)
    g.polygon("fill",x0,y0,x1,y1,u1,v1,u0,v0)
    color(edge or blue,a)
    g.polygon("fill",x0,y0,x1,y1,u1*.75+x1*.25,v1*.75+y1*.25,u0*.75+x0*.25,v0*.75+y0*.25)
    color(white,a)
    g.polygon("fill",x0,y0,x1,y1,u1*.33+x1*.67,v1*.33+y1*.67,u0*.33+x0*.67,v0*.33+y0*.67)
    x0,y0,u0,v0=x1,y1,u1,v1
  end
end

local function claws(t,r)
  g.rotate(-.18)
  for i=-1,1 do
    local f=unit(t*1.3-(i+1)*.11)
    local head=.33+1.24*unit(f*2)-i*.12
    local tail=-1.16+2.42*f*f
    local a=unit((1-f)*2.2)
    local x=r-14+i*4.5
    blade(x,17,tail,head,3.7-i*.3,a,blue)
    if f<.62 then glint(x+17*cos(head),17*sin(head),4.5,ice,a) end
  end
end
local function feather(x,y,length,width,angle,a)
  g.push()
  g.translate(x,y);g.rotate(angle)
  color(ink,a)
  g.polygon("fill",0,0,length*.44,-width,length,0,length*.28,width)
  color(blue,a)
  g.polygon("fill",1,0,length*.44,1-width,length-2,0,length*.28,width-1)
  color(silver,a)
  g.polygon("fill",2,0,length*.44,1-width,length-2,0)
  color(white,a)
  g.polygon("fill",2,0,length*.49,-1.7,length-1,0,length*.38,.8)
  g.pop()
end
local function wing(t,r)
  local f=1-(1-t)^3
  local a=unit(3.1-5*t)
  g.push()
  g.rotate(-.34+.98*f)
  blade(0,r+4,-.77,.55,3,a,ice)
  for i=-2,2 do
    feather(9,0,r-6-1.6*abs(i),3.7,i*(.29-.08*f),a)
  end
  point(10,0,4,ink,a);glint(10,0,4,gold,a)
  g.pop()
  for i=-1,1,2 do
    feather(r*.55+f*9,i*(4+f*10)+8*t*t,10,2.2,i*(.6+t*3),sin(pi*t))
  end
end
local function tail(t,r)
  local f=1-(1-t)^3
  local head=.13+1.62*f
  local back=-1.88+3.43*t*t
  local a=unit(2-2*t)
  blade(0,r-6,back-.25,head-.18,3,a*.8,silver)
  blade(0,r+3,back,head,8,a)
  -- Catch the light on the tail's overlapping scales as it swings.
  for i=1,5 do
    local angle=head-(head-back)*i/7
    point(r*cos(angle),r*sin(angle),1.4,i%2==0 and gold or ice,a)
  end
  g.push()
  g.rotate(head-.15)
  feather(r-5,-12,17,5,.97,a)
  glint(r+1,0,7,ice,a)
  g.pop()
end

local function star(x,y,r,angle,a)
  g.push();g.translate(x,y);g.rotate(angle)
  for i=1,5 do
    g.rotate(.4*pi)
    color(ink,a);g.polygon("fill",0,-r, .45*r,-.30*r, 0,.32*r, -.45*r,-.30*r)
    color(orange,a);g.polygon("fill",0,-.81*r,.34*r,-.25*r,0,.21*r,-.34*r,-.25*r)
  end
  for i=1,5 do
    g.rotate(.4*pi)
    color(gold,a);g.polygon("fill",0,-.72*r,.28*r,-.2*r,0,.24*r,-.28*r,-.2*r)
    color(white,a);g.polygon("fill",0,-.68*r,.18*r,-.18*r,0,.18*r)
  end
  point(0,0,r*.32,white,a)
  g.pop()
end
local function comet(t,r)
  local a=unit((1-t)*2.5)
  local length=14+25*unit(t*2)
  for i=-1,1 do
    local y=i*5
    local x=r-length+abs(i)*7
    color(ink,a*.84);g.polygon("fill",x,y*1.7,r,y-4,r,y+4)
    color(i==0 and orange or violet,a)
    g.polygon("fill",x+3,y*1.7,r,y-3,r,y+3)
    color(i==0 and gold or ice,a)
    g.polygon("fill",x+5,y*1.7,r,y-1,r,y+1)
  end
end
local function meteor(t,r) star(r+3,0,10-4*t,2*t,unit((1-t)*2.5)) end

-- A serrated wavefront and a smooth echo. The cry is instantaneous, so
-- show its full extent on release before the smaller fronts chase it.
local function sound(t,r)
  for i=0,3 do
    local f=i==0 and 1 or (t*1.6-(i-1)*.25)
    local a=i==0 and unit(1-t*3) or unit((1-f)*4)*unit(1.7-t*1.7)
    if f>0 and f<=1 and a>0 then
      local d=4+(r-4)*f
      local h=d*.34+3
      for pass=1,3 do
        local col=pass==1 and ink or pass==2 and violet or ice
        color(col,a)
        g.setLineWidth(4-pass)
        local u,v
        for k=-8,8 do
          local y=k*h/8
          local x=d-y*y/(2*d)+(k%2==1 and 2*sin(t*39+k) or 0)
          if u then g.line(u,v,x,y) end
          u,v=x,y
        end
      end
    end
  end
end

-- Guard plates approach from outside. On release they interlock, catch
-- a travelling glint and peel away, leaving the game's Defense badge.
local function plates(t,r,closing)
  local a=closing and unit(t*3) or unit((1-t)*2.4)
  local radius=r+(closing and (1-t)^2*12 or 8*t^3)
  local span=radius*.56*(closing and (.3+t*.65) or 1-.65*t*t)
  g.push()
  g.rotate(closing and -.65*(1-t) or .6*t*t)
  for i=1,6 do
    g.rotate(pi/3)
    color(ink,a);g.polygon("fill",radius-3,-span*.77,radius+1,-span,radius+3,0,radius+1,span,radius-3,span*.77)
    color(blue,a);g.polygon("fill",radius-2,-span*.72,radius,-span*.9,radius+2,0,radius,span*.9,radius-2,span*.72)
    color(ice,a);g.polygon("fill",radius,-span*.85,radius+2,0,radius,span*.85,radius-1,0)
    point(radius,0,1.6,white,a)
    if not closing and (i-1)/6<=t and t<(i+1)/6 then glint(radius,0,6,gold,a) end
  end
  g.pop()
end

local swing={METAL_CLAW=claws,STEEL_WING=wing,IRON_TAIL=tail,METEOR_MASH=meteor,METAL_SOUND=sound,IRON_DEFENSE=plates}
local function windup(name,t,r)
  if name=="IRON_DEFENSE" then plates(t,r,true)
  elseif name=="METAL_CLAW" then
    for i=-1,1 do glint(7+i*4,-5-5*t+i*2,2+t*3,ice,t) end
  elseif name=="STEEL_WING" then
    for i=0,3 do feather(2,0,7+10*t,3,-1.9+.29*i+t*.48,t) end
  elseif name=="IRON_TAIL" then
    local angle=-3+1.7*t*t
    blade(0,r*.78,angle-.85,angle,5,t)
    glint(r*.78*cos(angle),r*.78*sin(angle),6,ice,t)
  elseif name=="METEOR_MASH" then star(9,-3,3+t*6,t*1.6,t)
  elseif name=="METAL_SOUND" then
    for i=-1,1,2 do glint(4,i*7,2+3*t,violet,t) end
  end
end

local function impact(e,t)
  local f=1-(1-t)^3
  local a=unit(1.5-1.5*t)
  if e.name=="METAL_SOUND" then
    for i=-1,1,2 do
      for j=0,1 do
        local x=i*(9+5*j+6*f)
        color(ink,a);g.setLineWidth(4);g.line(x,-8,x+i*4,-2,x,2,x+i*3,7)
        color(j==0 and ice or violet,a);g.setLineWidth(2);g.line(x,-8,x+i*4,-2,x,2,x+i*3,7)
      end
    end
    return
  end
  local mash=e.name=="METEOR_MASH"
  local heavy=mash or e.name=="IRON_TAIL"
  local n=heavy and 10 or 6
  for i=1,n do
    local theta=i*2*pi/n+.27
    local r=(heavy and 21 or 14)+4*sin(i*8)
    local x=cos(theta)*r*(.66+.7*f)
    local y=sin(theta)*r*(.66+.7*f)
    local width=(heavy and 2.8 or 1.6)*(1-t)
    local base=.33+.66*f
    local u,v=x*base,y*base
    color(ink,a);g.polygon("fill",u-width*sin(theta),v+width*cos(theta),x,y,u+width*sin(theta),v-width*cos(theta))
    color(i%2==0 and gold or ice,a)
    g.polygon("fill",u,v,x,y,u+width*sin(theta),v-width*cos(theta))
  end
  if mash then
    for i=1,5 do
      local angle=i*.4*pi+t+.35
      star(cos(angle)*(17+14*f),sin(angle)*(17+14*f)+8*t*t,5-2*t,angle,a)
    end
  end
  if t<.45 then glint(0,0,(heavy and 11 or 7)*(1-t),mash and gold or ice,1-t/.45) end
end

-- Quantize the body's highlights using its own atlas coordinates. This
-- keeps the travelling reflection pixel-aligned at every camera zoom.
local chrome
function Steel.sheen(c,frame,image)
  local name=move(c.key)
  if not life[name] or name=="METAL_SOUND" or c.age<0 then return end
  local age=c.age-c.release
  local finish=name=="IRON_DEFENSE" and .29 or .14
  if age>=finish or c.supportRecipient then return end
  if not chrome then
    chrome=g.newShader([[
      extern vec2 atlasSize;
      extern vec2 anchor;
      extern float sweep;
      vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec4 sprite=Texel(tex,uv);
        vec2 p=floor(uv*atlasSize)-anchor;
        float y=dot(sprite.rgb,vec3(.25,.6,.15));
        float d=abs(p.x+.62*p.y+6.0-sweep);
        vec3 metal=mix(vec3(.10,.14,.32),vec3(.75,.93,1.),floor(y*5.)*.2);
        if (d<4.0) metal=vec3(.43,.86,1.);
        if (d<1.6) metal=vec3(1.);
        return vec4(metal, sprite.a*smoothstep(.08,.29,y))*color;
      }
    ]])
  end
  local t=age<0 and .5*c.age/c.release or .5+.5*age/finish
  chrome:send("atlasSize",{image:getDimensions()})
  chrome:send("anchor",{frame.rect[1]+frame.origin[1],frame.rect[2]+frame.origin[2]})
  chrome:send("sweep",42*t-21)
  g.setShader(chrome)
  return sin(pi*t)*(name=="IRON_DEFENSE" and .97 or .68)
end

local function reach(w,a,c,name)
  if name=="IRON_DEFENSE" then
    local body=w.library.bodies[tostring(a.species)]
    return max(13,math.ceil(max(body.idle_height,body.idle_width)*.61))
  end
  local t=S.config(moves[c.key])
  local r=c.contactReach or t.range
  local wall=S.wallTime(w,a.x+a.emitterX,a.y+a.emitterY,c.dx*r,c.dy*r,0,-a.emitterY)
  return r*(wall or 1)
end

-- Camera shake can move the emitter and fighter across separate tile rows.
-- Pin the comet trail below the fighters and the weapon above them.
local function layer(add,x,y,behind,draw)
  local entry=add(x,y,draw)
  entry.kind="combat_vfx"
  entry.fixedPriority,entry.priority,entry.subpriority=true,2,behind and 512 or 1
end
function Steel.collect(s,add)
  local w=s.world
  for _,a in ipairs(w.actors) do
    local c=a.attack
    local name=c and not c.released and c.age>=0 and c.release>0 and move(c.key)
    if life[name] and a.hp>0 and not a.withdrawn then
      layer(add,a.x+a.emitterX,a.y+a.emitterY,false,function(x,y)
        g.translate(x,y)
        if name~="IRON_DEFENSE" then g.rotate(math.atan2(c.dy,c.dx)) end
        windup(name,unit(c.age/c.release),reach(w,a,c,name))
      end)
    end
  end
  for _,e in ipairs(s.vfx.steel) do
    local a=e.owner
    local x,y=e.x,e.y
    if a and a.battler==e.battler and not a.withdrawn then x,y=a.x+a.emitterX,a.y+a.emitterY end
    local t=e.age/e.life
    if e.name=="METEOR_MASH" and not e.contact then
      layer(add,x,y,true,function(px,py)
        g.translate(px,py);g.rotate(e.angle);comet(t,e.reach)
      end)
    end
    layer(add,x,y,false,function(px,py)
      g.translate(px,py);g.rotate(e.angle);g.setLineStyle("rough")
      if e.contact then impact(e,t) else swing[e.name](t,e.reach) end
    end)
  end
end
local function contact(fx,name,c,x,y)
  local list=fx.steel
  list[#list+1]={contact=true,name=name,age=0,life=name=="METEOR_MASH" and .43 or .29,
    x=x,y=y,angle=math.atan2(c.dy,c.dx)}
end

function Steel.attach(s)
  local w,fx=s.world,s.vfx
  fx.steel={}
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local name=move(c.key)
    if not life[name] then return end
    a=c.supportRecipient or a
    fx.steel[#fx.steel+1]={name=name,age=0,life=life[name],owner=a,battler=a.battler,
      x=a.x+a.emitterX,y=a.y+a.emitterY,reach=reach(w,a,c,name),
      angle=name=="IRON_DEFENSE" and 0 or math.atan2(c.dy,c.dx)}
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
    if status then status(a,b,r,c,applied) end
    if applied and move(c.key)=="METAL_SOUND" then
      contact(fx,"METAL_SOUND",c,b.x+b.hurtX,b.y+b.hurtY)
    end
  end
  local obstacle=w.hitObstacle
  if obstacle then
    w.hitObstacle=function(rock,r,c,...)
      local hit=obstacle(rock,r,c,...)
      if hit and move(c.key)=="METEOR_MASH" then
        contact(fx,"METEOR_MASH",c,rock.x,rock.y-6)
        fx:addTrauma(.63,c.dx,c.dy,2)
      end
      return hit
    end
  end
  s.surfaces.onSteelCut=function(x,y,frozen)
    fx:emit{x=x,y=y,n=3,speed={15,46},vz={36,74},gravity=300,life={.26,.46},
      size=frozen and 2 or 1,ramp=frozen and fx.palettes.ICE or fx.palettes.STEEL}
  end
end
function Steel.hit(fx,c,x,y)
  local name=move(c.key)
  if not life[name] then return end
  contact(fx,name,c,x,y)
  local heavy=name=="IRON_TAIL" or name=="METEOR_MASH"
  fx:emit{x=x,y=y,n=heavy and 14 or 7,kind="streak",speed={72,152},dir={c.dx,c.dy},spread=1.7,
    vz={-24,48},gravity=225,drag=3,life={.18,.39},ramp=fx.palettes.GOLD,edge=orange}
  if heavy then fx:addTrauma(.22,c.dx,c.dy,1) end
  return true
end
return Steel
