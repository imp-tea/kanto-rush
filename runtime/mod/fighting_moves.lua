-- Fighting moves draw their windup and each swing from the live attack clock.
-- Only actual contacts leave marks, which can outlast the attacker's pose.
local K,moves,heavy,grapple=...
local S,g=K.sim,love.graphics
local pi,sin,cos,abs=math.pi,math.sin,math.cos,math.abs
local tau=2*pi
local ink={.19,.09,.18}
local cream={1,.95,.76}
local white={1,1,1}
local gold={1,.71,.16}
local ember={1,.35,.09}
local scarlet={.95,.14,.21}
local clay={.71,.24,.14}
local peach={1,.62,.36}
local teal={.10,.72,.76}
local sky={.51,.94,1}
local navy={.14,.24,.52}
local glass={1,.60,.87}
local colors={KARATE_CHOP=ember,CROSS_CHOP=scarlet,LOW_KICK=gold,
  DOUBLE_KICK=teal,TRIPLE_KICK=peach,BRICK_BREAK=clay,MACH_PUNCH=sky,FOCUS_PUNCH=gold}
local T={}
local function name(key)
  local r=moves[key]
  if r and r.move_type=="FIGHTING" then return (r.borrowedFrom or key):match(":MOVE_(.+)$") end
end
function T.replaces(key)
  local n=name(key)
  return colors[n] or heavy.moves[n] or grapple.moves[n]
end
function T.replacesContact(key)
  local n=name(key)
  return heavy.moves[n] or grapple.moves[n]
end
function T.pose(a,age,dir)
  local n=name(a.attack.key)
  if grapple.moves[n] then return grapple.pose(n,a,age,dir) end
  return heavy.pose(n,a.attack,age,dir)
end
T.pivot=grapple.pivot
function T.tossPose(toss,dir,fx)
  if fx and toss.cast.vitalThrowDistance then return grapple.tossPose(toss,dir) end
  return heavy.tossPose(toss,dir,fx)
end
function T.shot() return false end
function T.attach() end
local function unit(v) return math.max(0,math.min(1,v)) end
local function ease(v) return 1-(1-unit(v))^3 end
local function color(c,a) g.setColor(c[1],c[2],c[3],a) end
local function fill(c,a,...) color(c,a);g.polygon("fill",...) end
local function line(c,a,w,...)
  color(c,a);g.setLineWidth(w);g.line(...)
end
local function glint(x,y,r,c,a)
  local h=r*.22
  fill(c,a,x-r,y,x,y-h,x+r,y,x,y+h)
  fill(c,a,x,y-r,x+h,y,x,y+r,x-h,y)
  fill(white,a,x-h,y,x,y-h,x+h,y,x,y+h)
end
local function needle(x,y,d,w,c,a)
  fill(c,a,x-d,y,x-2,y-w,x,y,x-2,y+w)
end
local function layer(add,x,y,back,draw)
  local entry=add(x,y,function(px,py)
    g.translate(px,py)
    g.setLineStyle("rough")
    draw()
  end)
  entry.kind="combat_vfx"
  entry.fixedPriority,entry.priority,entry.subpriority=true,2,back and 512 or 1
end

-- A curved strip with a pointed tail and a bright bevel along its cutting edge.
local function sweep(r,head,length,width,squash,c,a)
  local function band(radius,w,tint)
    local h=head-length
    local x,y=radius*cos(h),radius*sin(h)*squash
    local u,v=x,y
    color(tint,a)
    for i=1,24 do
      local f=i/24
      h=head-length*(1-f)
      local dx,dy=cos(h),sin(h)*squash
      local d=radius-w*f*(2-f)
      local px,py,qx,qy=radius*dx,radius*dy,d*dx,d*dy
      g.polygon("fill",x,y,px,py,qx,qy,u,v)
      x,y,u,v=px,py,qx,qy
    end
  end
  band(r+1,width+2,ink)
  band(r,width,c)
  band(r-.7,width*.38,cream)
end

-- A knife-hand chops straight down. Cross Chop draws both edges inward and
-- briefly holds their intersection. The same strokes continue through a miss.
local function chop(n,r,t)
  local cross=n=="CROSS_CHOP"
  local f=ease(t*1.5)
  local a=unit((1-t)*2)
  g.translate(r-2,0)
  for side=-1,cross and 1 or -1,2 do
    g.push()
    g.rotate(-side*(cross and .83 or 1.13))
    local d=(cross and 17 or 15)*f
    local tail=-16+8*t*t
    local w=(cross and 4 or 3.5)*a
    fill(ink,a,tail,0,d-6,-w-1,d+2,0,d-6,w+1)
    fill(colors[n],a,tail+1,0,d-6,-w,d+1,0,d-6,w)
    fill(cream,a,tail+2,0,d-5,-1.6,d,0,d-5,1.6)
    needle(d-4,-6,10,1,colors[n],a)
    g.pop()
  end
  glint(0,0,5*(1-t),cream,a)
end

local function low(dx,dy,r,t)
  local a=unit((1-t)*2.1)
  local h=math.atan2(dy/.56,dx)
  local radius=math.min(r,22)
  g.translate(dx*r-cos(h)*radius,dy*r-sin(h)*radius*.56)
  local flip=dx<0 and -1 or 1
  local head=h+flip*(ease(t*1.6)*1.23-.28)
  sweep(radius,head,flip*1.79,5,.56,gold,a)
  local x,y=radius*cos(head),radius*sin(head)*.56
  glint(x,y,4*a,cream,a)
end

local function kickColor(n,i)
  if n=="DOUBLE_KICK" then return i==1 and teal or sky end
  return i==1 and peach or i==2 and ember or gold
end
local function kick(n,r,i,t)
  local last=i==3
  local side=i==2 and 1 or -1
  local f=ease(t*1.32)
  local a=unit(2-2*t)
  local c=kickColor(n,i)
  local head=side*(-.38+1.68*f)
  local radius=math.min(19,r*.75)
  g.translate(r-radius,0)
  if last then
    -- A full, tight turn for the finishing heel.
    head=-.1+tau*.86*f
    sweep(radius,head,3.66,6,.8,c,a)
    sweep(radius-5,head-.32,2.7,2,.8,ember,a)
  else
    sweep(radius,head,side*1.65,5,.82,c,a)
  end
  local x,y=cos(head)*radius,sin(head)*radius*.8
  glint(x,y,last and 6 or 3,white,a)
end

-- A single clay tile at the chopping point, split only on contact.
local function brick(r,t)
  local a=unit(2-2*t)
  local f=ease(t*1.75)
  g.translate(r-1,0)
  local y=-3+16*f
  local tail=-16+14*f
  fill(ink,a,-5,tail,2,tail+1,4,y,-1,y-3)
  fill(ember,a,-4,tail+1,1,tail+2,3,y-2,0,y-4)
  fill(cream,a,0,tail+1,3,y-2,1,y-5)
  line(peach,a,1,5,tail+1,6,y-4)
  glint(3,y,4*a,gold,a)
end
local function fragments(e,t)
  local f=ease(t)
  local a=unit((1-t)*2)
  if e.screen then
    -- The two halves of Reflect's pink hexagon peel apart into glass.
    for side=-1,1,2 do
      g.push();g.translate(side*f*15,7*t*t);g.scale(side,1);g.rotate(.9*t)
      fill(glass,.34*a,0,-13,11,-6,11,6,0,13,3,0)
      line(cream,a,2,0,-13,11,-6,11,6,0,13,3,0,0,-13)
      line(glass,a,1,11,-6,3,0,11,6)
      glint(10,-7,4,white,a)
      g.pop()
    end
  else
    for side=-1,1,2 do
      g.push();g.translate(side*(4+11*f),17*t*t-6*sin(pi*t));g.scale(side,1);g.rotate(1.8*t)
      fill(ink,a,-3,-4,6,-4,6,4,-5,4,-2,0)
      fill(clay,a,-2,-3,5,-3,5,3,-3,3,0,0)
      fill(peach,a,-2,-3,5,-3,5,-1,0,-1)
      g.pop()
    end
  end
  for i=1,6 do
    local h=i*2.4
    local x,y=cos(h)*(5+13*f),sin(h)*(5+13*f)+14*t*t
    fill(e.screen and glass or ember,a,x-2,y-2,x+2,y,x-1,y+2)
  end
end

-- Mach Punch snaps open a narrow pressure ring. Focus Punch stores that
-- motion in the windup, then throws a foreshortened fist through the ring.
local function pressure(x,r,wide,c,a)
  color(c,a)
  g.setLineWidth(2)
  g.ellipse("line",x,0,r*wide,r,20)
  color(cream,a)
  g.setLineWidth(1)
  g.ellipse("line",x+1,0,r*wide,r,20)
end
local function fist(x,a)
  g.push();g.translate(x,0)
  fill(ink,a,-12,-5,1,-8,6,-6,7,4,2,8,-10,6)
  fill(ember,a,-11,-4,0,-7,5,-5,6,3,1,7,-9,5)
  for i=-1,1 do
    local y=i*4
    local k=4-abs(i)
    fill(ink,a,-3,y-2,k,y-2,k+2,y,k,y+2,-3,y+2)
    fill(gold,a,-4,y-1,k,y-1,k+1,y,k,y+1,-4,y+1)
    line(cream,a,1,k-2,y-1,k,y-1)
  end
  line(ink,a,2,-7,0,-3,2,-4,6)
  line(gold,a,2,-8,-1,-5,1,-6,4)
  g.pop()
end
local function punch(n,r,t)
  local heavy=n=="FOCUS_PUNCH"
  local a=unit((1-t)*2.4)
  local f=ease(t*1.75)
  local x=r*(.83+.26*f)
  local c=heavy and gold or sky
  pressure(x*(heavy and .6 or .82),(heavy and 10 or 6)+4*f,.38,heavy and ember or navy,a)
  for side=-1,1,2 do
    local y=side*(heavy and 7 or 4)
    needle(x,y,x*.61,2,heavy and ember or navy,a)
    needle(x,y,x*.56,1,c,a)
    needle(x-3,y*1.65,x*.52,1,cream,a)
  end
  if heavy then fist(x-4,a) else glint(x,0,5,sky,a) end
end
local function focus(t)
  local f=unit(t*1.2)
  local r=20-13*f*f
  local a=unit(t*5)
  g.translate(9,0)
  for i=1,4 do
    local h=i*pi*.5+3*t*t
    sweep(r,h,1.32,2.6,1,gold,a)
    g.push();g.rotate(h)
    needle(r+3,0,-5,1.2,cream,a)
    g.pop()
  end
  glint(0,0,2+6*f*f,cream,a)
end

local function swing(n,r,pulse,t)
  if n=="MACH_PUNCH" or n=="FOCUS_PUNCH" then punch(n,r,t)
  elseif n=="KARATE_CHOP" or n=="CROSS_CHOP" then chop(n,r,t)
  elseif n=="BRICK_BREAK" then brick(r,t)
  else kick(n,r,pulse,t) end
end
local function live(w,b,add)
  local c=b.attack
  if not c or b.hp<=0 or c.age<0 then return end
  local n=name(c.key)
  if grapple.moves[n] then return grapple.live(w,b,c,n,S.config(moves[c.key]),add,layer) end
  if heavy.moves[n] then return heavy.live(w,b,c,n,S.config(moves[c.key]),add,layer) end
  if not colors[n] then return end
  local elapsed=c.age-c.release
  local h=math.atan2(c.dy,c.dx)
  local x,y=b.x+b.emitterX,b.y+b.emitterY
  if not c.released then
    if n=="FOCUS_PUNCH" then
      layer(add,x,y,false,function() g.rotate(h);focus(unit(c.age/c.release)) end)
    end
    return
  end
  -- A combo only paints the current pulse. Losing the cast immediately
  -- cancels the remaining kicks, including a KO between hits.
  local tune=S.config(moves[c.key])
  local pulse=(c.pulse or 0)+1
  local dt=elapsed-(pulse-1)*(tune.hit_interval or 0)
  local life=n=="TRIPLE_KICK" and pulse<3 and .17 or n=="MACH_PUNCH" and .16 or .24
  if dt<0 or dt>=life then return end
  local t=dt/life
  local r=c.contactReach or tune.range
  local stop=S.wallTime(w,x,y,c.dx*r,c.dy*r,tune.radius,-b.emitterY)
  r=r*(stop or 1)
  if r<5 then return end
  if n=="LOW_KICK" then
    layer(add,x,b.y-1,false,function() low(c.dx,c.dy,r,t) end)
  else
    layer(add,x,y,false,function()
      g.rotate(h)
      if c.dx<0 then g.scale(1,-1) end
      swing(n,r,pulse,t)
    end)
  end
end

local function burst(r,n,c,a,phase)
  for i=1,n do
    g.push();g.rotate(i*tau/n+phase)
    local d=r*(i%2==0 and 1 or .74)
    needle(d,0,d*.52,2.45,c,a)
    needle(d-2,0,d*.45,1,cream,a)
    g.pop()
  end
end
local function impact(e,t)
  local n=e.name
  local a=unit(2-2*t)
  local f=ease(t)
  if n=="BRICK_BREAK" then fragments(e,t)
  elseif n=="LOW_KICK" then
    for i=-1,1 do
      local x=i*9*f
      local y=-4-9*f+abs(i)*5+7*t*t
      glint(x,y,3.5*a,gold,a)
    end
    color(cream,a);g.setLineWidth(1);g.ellipse("line",0,0,5+12*f,1+4*f,18)
  else
    g.rotate(e.h)
    if n=="KARATE_CHOP" then
      g.rotate(e.flip*1.13)
      local d=16*(1-t)
      fill(ember,a,-d,0,0,-3,d,0,0,3)
      fill(cream,a,-d,0,0,-1,d,0,0,1)
    elseif n=="CROSS_CHOP" then
      for i=-1,1,2 do
        g.push();g.rotate(i*.83)
        for side=-1,1,2 do
          local d=side*(11+10*f)
          needle(d,0,d*.72,2.5,scarlet,a)
          needle(d,0,d*.6,1.25,cream,a)
        end
        g.pop()
      end
    elseif n=="FOCUS_PUNCH" then
      local r=8+19*f
      pressure(4*f,r,.77,ember,a)
      burst(r+3,10,gold,a,.12)
    elseif n=="MACH_PUNCH" then
      for i=-1,1 do
        local x=9+11*f-abs(i)*4
        needle(x,i*5,13,2,navy,a)
        needle(x,i*5,14,1,sky,a)
      end
    else
      local c=kickColor(n,e.pulse)
      local last=e.pulse==e.count
      burst((last and 12 or 8)+8*f,last and 8 or 6,c,a,e.pulse*.5)
      if last then
        color(c,a);g.setLineWidth(1.5);g.circle("line",0,0,5+10*f,20)
      end
    end
  end
  if t<.55 then glint(0,0,(n=="FOCUS_PUNCH" and 15 or 9)*(1-t/.55),cream,1) end
end
function T.collect(s,add,visible)
  for _,b in ipairs(s.world.actors) do
    if visible(b) then
      live(s.world,b,add)
      if b.statuses.vital_throw then grapple.guard(s.world,b,add,layer) end
    end
  end
  for _,t in ipairs(s.world.tosses or {}) do
    if visible(t.target) then
      if t.cast.vitalThrowDistance then grapple.flight(t,add,layer)
      elseif S.config(t.recipe).landing_radius then heavy.flight(t,add,layer) end
    end
  end
  for _,e in ipairs(s.vfx.fighting) do
    local paint=grapple.moves[e.name] and grapple.impact or heavy.moves[e.name] and heavy.impact or impact
    layer(add,e.x,e.y,false,function() paint(e,e.age/e.life) end)
  end
end
function T.hit(s,b,c,r,damage,hitIndex)
  local n=name(c.key)
  -- A throw against startup armor can resolve as an ordinary numbered
  -- melee hit. Only the deferred, unnumbered landing gets the ground wave.
  if n=="SEISMIC_TOSS" and hitIndex then return false end
  if grapple.moves[n] then return grapple.hit(s,b,c,n,hitIndex) end
  if heavy.moves[n] then return heavy.hit(s,b,c,n,S.config(r)) end
  if not colors[n] then return false end
  local events=s.vfx.fighting
  local count=S.config(r).hit_count or 1
  local last=hitIndex==count
  local life=not last and .17 or n=="BRICK_BREAK" and .4 or .28
  events[#events+1]={name=n,age=0,life=life,x=b.x+b.hurtX,
    y=n=="LOW_KICK" and b.y-1 or b.y+b.hurtY,h=math.atan2(c.dy,c.dx),
    flip=c.dx<0 and -1 or 1,pulse=hitIndex,count=count,
    screen=n=="BRICK_BREAK" and (b.statuses.reflect or b.statuses.light_screen)~=nil}
  if n=="FOCUS_PUNCH" or n=="CROSS_CHOP" then
    s.vfx:addTrauma(.14,c.dx,c.dy,1)
  end
  return true
end
return T
