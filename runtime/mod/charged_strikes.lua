-- Hold the charge at the striking limb. Once released, the cast follows
-- the actual contact sweep. Its impact detaches at the point of contact.
local A=...
local g=love.graphics
local pi,sin,cos,abs,max=math.pi,math.sin,math.cos,math.abs,math.max
local unit,out,stroke,arc,glint=A.unit,A.out,A.stroke,A.arc,A.glint
local M={moves={MEGA_PUNCH=true,MEGA_KICK=true,SLASH=true,SLAM=true}}
local ink={.15,.095,.19}
local dark={.42,.12,.085}
local fire={1,.32,.045}
local sun={1,.78,.16}
local ivory={1,.97,.81}
local white={1,1,1}
local steel={.38,.43,.5}
local silver={.8,.87,.92}
local teal={.03,.42,.4}
local mint={.42,1,.82}
local clay={.61,.29,.12}
local sand={.99,.73,.4}

function M.pose(n,a)
  local c=a.attack
  local dt=c.age-c.release
  local push,lift=0,0
  if c.megaCharge then
    local q=c.megaCharge
    push=-3*q
    if c.released then
      local kick=n=="MEGA_KICK"
      push=(kick and 3 or 5)*unit(1-dt/.16)
      if kick then lift=(4+4*q)*sin(pi*unit(dt/.22)) end
    end
  else
    local wind=unit(c.age/max(.001,c.release))
    push=-2*sin(wind*pi)+3*unit(1-abs(dt)/.11)
    if n=="SLAM" then lift=5*sin(wind*pi)-3*unit(1-abs(dt)/.12) end
  end
  return c.dx*push,c.dy*push-lift
end

-- Two counter-rotating bands close into a bright core at full power.
-- The inner rim stays lit for as long as the player holds the button.
local function charge(c,kick)
  local q=c.megaCharge
  local a=unit(c.age/.12)
  local darkEdge,light=kick and teal or fire,kick and mint or sun
  local th=c.age*5+q*q*4
  local radius=3+q*3
  A.oval(darkEdge,.36*a,0,0,radius+2,radius+2)
  A.oval(light,.9*a,0,0,radius,radius)
  A.oval(white,a,0,0,radius*.68,radius*.68)
  for side=-1,1,2 do
    local dist=radius+2+(1-q)*5
    local head=th+(side==1 and pi or 0)
    arc(darkEdge,ivory,a,dist,dist,head,1.25+1.9*q,2.25+q)
    glint(dist*cos(head),dist*sin(head),1+q*2,a)
  end
  if q>=1 then
    local f=unit((c.age-(c.qStartupDelay or 0)-1.25)/.18)
    local d=8+9*out(f)
    arc(light,white,1-f,d,d,th,2*pi,3)
    glint(0,0,10+2*sin(c.age*18),1)
  end
end

local function punch(dt,r,q,hit)
  local f=out(dt/.14)
  local a=unit(1-dt/(hit and .074 or .18))
  local d=r*(.73+.27*f)
  local h=(5+4*q)*(1+.35*f)
  -- The central knuckle travels the contact ray on a miss.
  for side=-1,1,2 do
    g.push();g.scale(1,side)
    stroke(dark,fire,ivory,a,2*q+2,d*.43,h*.57,d*.8,h*.61,d+2,1)
    stroke(fire,sun,nil,a,2,d*.57,h*.21,d*.85,h*.3,d+3,0)
    g.pop()
  end
  g.translate(d,0)
  arc(fire,ivory,a,h*.48,h,1.9,3.8,3+2*q)
  glint(0,0,h*.6,a)
end

local function kick(c,dt,r)
  local q=c.megaCharge
  local f=unit(dt/.18)
  local a=1-f*f
  if c.hadHit then a=a*unit(1-(dt-.085)/.09) end
  local sweep=out(f*1.7)
  local h=9+6*q
  local d=r*(.72+.28*sweep)
  g.rotate(.6-.8*sweep)
  arc(teal,white,a,d,h,-.5+2.5*sweep,2.1+1.35*q,5)
  arc(mint,white,.9*a,d+3,h+3,-.8+2.5*sweep,1.9+q,2)
  stroke(teal,mint,white,a,2.6,-7,9,d-4,9,d,1)
end

local function slash(dt,r,echo)
  local f=unit((dt+.063)/.22)
  if f==0 or f==1 then return end
  local head=-1.32+2.46*out(f*1.28)
  local span=max(0,(head+1.4)*(1-out((f-.41)/.67)))
  local a=unit((1-f)*2)
  g.rotate(.21)
  arc(ink,silver,a,r,r*.78,head,span,5)
  arc(steel,white,a,r+1,r*.78+1,head+.02,span,3)
  arc(silver,white,a*.9,r-4,r*.78-4,head-.15,span*.77,1.8)
  glint(r*cos(head),r*.78*sin(head),5*a,a)
  if echo then
    g.rotate(-.93)
    arc(fire,ivory,a,r*.92,r*.8,1.6-3*out(f),-span,4)
  end
end

-- An overhead stroke in screen space always lands at foot height, even
-- when aiming towards the camera.
local function slam(c,dt,r)
  local t=unit((dt+.095)/.11)
  if t==0 or dt>.15 then return end
  local a=unit(1-dt/.15)
  local x,y=r*c.dx,r*c.dy
  local side=c.dx<0 and -1 or 1
  -- Keep the three falling lines above the patch of ground being hit.
  -- An overhead arc starting at the caster can cross its entire face.
  local fall=out(dt/.13)
  local length=(1-fall)*(14+19*t)
  local height=28*(1-t*t)
  g.translate(x,y-height)
  g.scale(side,1)
  stroke(ink,silver,white,a,5,-10,-length,3,-length*.54,0,0)
  stroke(clay,ivory,nil,a,3,-16,-length*.82,-5,-length*.42,-4,-2)
  stroke(clay,ivory,nil,a,2,2,-length*.75,6,-length*.37,4,-4)
  if dt>0 and not c.hadHit then
    A.oval(sand,.58*a,0,0,4+11*fall,2.4*a)
  end
end

function M.live(n,a,c,add,layer,r)
  local dt=c.age-c.release
  if dt>.24 then return end
  local kickMove=n=="MEGA_KICK"
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  if c.megaCharge and not c.released then
    local d=max(6,a.emitterForward+2)-2*c.megaCharge
    layer(add,x+c.dx*d,y+c.dy*d+(kickMove and -a.emitterY*.56 or 0),false,
      function() charge(c,kickMove) end)
    return
  end
  if r<2 then return end
  if n=="SLAM" then
    layer(add,x,a.y,false,function() slam(c,dt,r) end)
    return
  end
  layer(add,x,y,false,function()
    g.rotate(A.angle(c))
    if n=="SLASH" then slash(dt,r,c.dodgeSlash)
    elseif kickMove then kick(c,dt,r)
    else punch(dt,r,c.megaCharge,c.hadHit) end
  end)
end

local function stones(t,outer)
  local f,a=out(.09+.91*t),1-t
  local d=outer and 21 or 14
  for side=-1,1,2 do
    g.push();g.scale(side,1)
    local radius=d*(.57+.55*f)
    stroke(clay,sand,ivory,a,4*a,1,-1,radius*.85,-2,radius+5,-9-4*f)
    arc(clay,ivory,a,radius,5+3*f,1.52,3,4*a)
    for i=1,4 do
      local x=(3+i*d/4)*(.32+.78*f)
      local y=(i%2==0 and 2 or -1)-(1-(2*t-1)^2)*(3+4*i)
      A.oval(clay,a,x,y,2*a,1.6*a)
      A.oval(sand,a,x-.5,y-.8,1.4*a,a)
    end
    g.pop()
  end
  glint(0,-2,12*unit(1-2*t),a)
end

function M.impact(e,t)
  local f,a=out(t),1-t
  if e.name=="SLAM" then stones(t,e.outer);return end
  g.rotate(e.angle)
  if e.name=="SLASH" then
    g.rotate(-.7)
    local d=15+11*f
    stroke(steel,silver,white,a,3*a,-2,-d,1,0,3,d)
    glint(0,0,8*a,a)
    for i=-1,1,2 do glint(3*i,d*i*f,4*a,a) end
  elseif e.name=="MEGA_PUNCH" then
    local power=.65+.35*e.charge
    g.scale(power,power)
    local d=11+13*f
    g.translate(13*f,0)
    arc(dark,sun,a,d*.5,d,pi*.76,pi*1.52,6*a)
    arc(fire,ivory,a,d*.69,d*1.17,1.64,3.28,3.1*a)
    A.rays(fire,a,26,9,f,.05)
    glint(0,0,16*a*a,a)
  else
    g.rotate(-.45)
    g.scale(1,.78)
    local d=16+14*f
    arc(teal,mint,a,d,d,1.76+f,3.7,4*a)
    A.rays(teal,a,16+14*e.charge,8,f,.12)
    stroke(teal,mint,white,a,5*a,-d*.6,1,0,6,d,-4)
    glint(0,0,14*a*a,a)
  end
end

function M.hit(s,n,b,c,spawn)
  local ground=n=="SLAM"
  local e=spawn(s,"charged",n,b.x+b.hurtX,ground and b.y or b.y+b.hurtY,n=="SLASH" and .2 or .32)
  e.angle,e.charge,e.outer=A.angle(c),c.megaCharge,c.slamOuter
  if e.outer then s.vfx:addTrauma(.14,0,1,2)
  elseif e.charge==1 then s.vfx:addTrauma(.18,c.dx,c.dy,2) end
  return true
end
return M
