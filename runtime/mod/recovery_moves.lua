-- Healing tells build on the caster. The finish belongs to the recipient,
-- who may have stolen the move or switched into the slot holding a Wish.
local moves,A=...
local M={}
local g=love.graphics
local pi,sin,cos,min,max,abs=math.pi,math.sin,math.cos,math.min,math.max,math.abs
local tau=pi*2
local layer,unit,out,tint=A.layer,A.unit,A.out,A.tint
local arc,oval,stroke,glint,rays=A.arc,A.oval,A.stroke,A.glint,A.rays
local white={1,1,1}
local spruce={.02,.35,.34}
local jade={.07,.82,.55}
local mint={.61,1,.77}
local navy={.09,.11,.35}
local iris={.31,.29,.7}
local lilac={.73,.64,1}
local silver={.83,.94,1}
local blue={.09,.49,.85}
local aqua={.29,.96,1}
local amber={.91,.37,.07}
local gold={1,.8,.21}
local ivory={1,.98,.78}
local rose={.78,.29,.31}
local peach={1,.73,.5}
local duration={RECOVER=.6,SOFTBOILED=.69,MORNING_SUN=.86,MOONLIGHT=.78,
  REFRESH=.62,REST=.55,WISH=.64,RECYCLE=.54}
local paint={}
local function name(key)
  local r=moves[key]
  if r then return (r.borrowedFrom or key):match(':MOVE_(.+)$') end
end
function M.replaces(key) return duration[name(key)] end
local function pulse(t) return sin(pi*unit(t)) end

function M.pose(c)
  local n=name(c.key)
  local u=unit(c.age/max(.001,c.release))
  local t=max(0,c.age-c.release)
  if n=="RECOVER" or n=="MOONLIGHT" then
    return 0,-3*pulse(u*.82)*(1-out(t/.22))
  elseif n=="REST" then return 0,2*u end
  return 0,1.6*u*(1-out(t/.07))-2.8*pulse(t/.25)
end

local function glow(col,a,x,y,r,h)
  for i=1,4 do
    local k=.25*i
    oval(col,a*(.31-.05*i),x,y,r*k,h*k)
  end
end
local function light(x,y,col,d,a)
  oval(col,a*.24,x,y,d,d)
  oval(col,a,x,y,d*.5,d*.5)
  glint(x,y,d*1.25,a)
end
local function ripple(col,edge,a,r,h)
  arc(col,edge,a,r,h,pi*.5,pi,2.1*a)
  arc(col,edge,a,r,h,pi*1.5,pi,2.1*a)
end

-- Narrow strands stitch together on the way in. A second, upright wave
-- breaks through the strands at the exact frame the heal is awarded.
function paint.RECOVER(back,r,u,t)
  local fade=1-t
  local f=out(t*2)
  local d=r+5+15*(1-u)^2+9*f
  if back then
    glow(jade,u*fade,0,0,r*2,r*2)
    if t>0 then rays(mint,1-f,r+21,11,f,.2) end
  end
  for i=0,2 do
    local angle=i*tau/3+u*4.2+t*4
    local h=d*.49
    if (sin(angle)<0)==back then
      g.push();g.rotate(-.55)
      local width=unit(u*4)*fade
      arc(spruce,mint,width,d,h,angle,1.22+u*.68,3.2*width)
      light(d*cos(angle),h*sin(angle),mint,3.6*width,width)
      g.pop()
    end
  end
  if back then return end
  if t==0 then
    for i=1,11 do
      local v=(u*1.6+i*.38)%1
      local q=i*2.4+.48*u
      local l=4+28*(1-v)
      local x,y=l*cos(q),l*sin(q)
      stroke(spruce,jade,mint,pulse(v),1.25,x*1.7,y*1.7,x*1.32,y*1.16,x,y)
      oval(white,pulse(v),x,y,1.2,1.2)
    end
  else
    glow(mint,1-f,0,0,1.5*r,2*r)
    for i=-3,3 do
      local x=i*5
      local v=unit(t*1.3-.12*(i%3))
      local y=9-out(v)*(28+10*cos(i*3))
      if v>0 then
        stroke(jade,mint,white,pulse(v),1.7,x,y+19*(1-v),x-.7,y+6,x,y)
        glint(x,y,4*pulse(v),pulse(v))
      end
    end
  end
end

-- Thin porcelain shell, lined with apricot. Each side tips around its
-- own base, with the lit rim just in front of the body.
local function shell(side,d,f,a,back)
  g.push();g.scale(side,1);g.translate(3+f*10,3+9*f*f);g.rotate(.88*f)
  local w=d-3
  if back then
    stroke(rose,peach,ivory,a,d*.49,0,-d*1.65,1.68*w,-.5*d,0,d*.7)
    stroke(peach,ivory,white,a,2.7,1,-d*1.58,1.67*w,-.5*d,0,d*.67)
  else
    stroke(rose,peach,ivory,a,2.8,w*.97,-d*.27,w*.82,d*.47,-3,d*.62)
  end
  g.pop()
end
function paint.SOFTBOILED(back,r,u,t)
  local f=out(t*1.42)
  local d=r+5
  local a=unit(u*3)*(1-unit(t*1.6))
  if back then
    glow(amber,u*(1-t),0,0,2*d,2*d)
    if t>0 then rays(gold,1-f,32,9,f,.33) end
  end
  for side=-1,1,2 do
    if a>0 then shell(side,d*(.55+.45*out(u)),f,a,back) end
  end
  if not back then
    local y=-r-18+14*out(u)-14*f
    light(0,y,gold,5*(1-f)*pulse(u*.64),a)
    if t>0 then
      glow(ivory,1-f,0,-3,d,2*d)
      for i=0,8 do
        local v=unit(t*1.28-.12*(i%3))
        local x=sin(i*5)*(d+8)*out(v)
        local py=-r-(12+4*cos(i))*sin(pi*v)+v*v*23
        local size=pulse(v)*(2+.76*sin(i))
        oval(amber,1-v,x,py,size+1,size+1)
        oval(ivory,1-v,x,py-.6,size,size)
        glint(x,py,size*1.8,1-v)
      end
    end
  end
end

-- Slanted shafts arrive from one side and break into warm dust. The
-- horizontal flare marks the ground actually reached by the thaw.
local function shaft(x,y,w,h,a)
  tint(gold,a*.19)
  g.polygon("fill",x-w,y,x+w,y,x+w*.36+h*.42,y-h,x-w*.36+h*.42,y-h)
  tint(ivory,a*.38)
  g.polygon("fill",x-w*.52,y,x+w*.25,y,x+h*.42,y-h)
end
function paint.MORNING_SUN(back,r,u,t)
  local f=out(t*1.8)
  local a=unit(u*3)*(1-t)
  local y=r*.69
  if back then
    glow(amber,a,0,y,33,14)
    glow(gold,a,0,-7,22,36)
    for i=-2,2 do
      local v=unit(u*1.4-.18*abs(i))
      shaft(i*(8-2*u+5*t),y-54*(1-v),i==0 and 11 or 5,94+12*sin(i*2),a*v)
    end
    if t>0 then
      g.push();g.translate(0,y)
      ripple(amber,ivory,1-t,8+16*f,3+8*f)
      g.pop()
    end
  else
    local x=16*(1-u)
    local py=y-40*(1-u)-20*f
    local b=a*(1-f*.75)
    glow(gold,b,x,py,19,12)
    oval(ivory,b,x,py,(9+17*unit(t*15))*b,1.35)
    light(x,py,gold,(5+5*unit(t*16))*b,b)
    if t>0 then
      for i=1,13 do
        local v=unit(t*1.42-.13*(i%4))
        local px=22*sin(i*3.5)-5*v
        local h=20+21*(.5+.5*cos(i*7))
        local s=pulse(v)
        oval(amber,s,px,y-h*v,1.8*s,1.8*s)
        light(px,y-h*v,gold,3.6*s,s)
      end
    end
  end
end

-- One silver sweep before the roll. Shape as well as color identifies the
-- outcome, so the four results are distinguishable against bright terrain.
local moonColor={mint,aqua,lilac,gold}
function paint.MOONLIGHT(back,r,u,t,c)
  local roll=c.moonOutcome
  local color=moonColor[roll] or silver
  local f=out(t*1.46)
  local a=unit(u*3)*(1-t)
  if back then
    glow(navy,a,0,-4,36,33)
    glow(iris,a,0,-6,24,24)
    g.push();g.rotate(.66)
    local d=r+9+6*f
    local th=pi*(2.1+out(u)*1.12+t*.7)
    arc(iris,silver,a,d,d,th,3.5*u,7*a)
    arc(lilac,white,a,d+2,d+2,th,3.2*u,2*a)
    light(d*cos(th),d*sin(th),color,4*a,a)
    g.pop()
    for i=1,7 do
      local v=(u*.67+t+i*.24)%1
      glint(sin(i*2)*20,-9-13*cos(i*3)-7*v,3*pulse(v),a)
    end
    return
  end
  if not roll then return end
  glow(color,1-f,0,-3,26,20)
  for i=0,2 do
    local v=unit(1.52*t-.18*i)
    local k=pulse(v)^.55
    if roll==1 then
      -- Healing spirals up the body.
      g.push();g.translate(0,r-v*(2*r+9))
      arc(spruce,color,k,r+6,5,.6+v*2.9,2.25,3.2*k)
      light((r+6)*cos(.6+v*2.9),5*sin(.6+v*2.9),white,2.9*k,k)
      g.pop()
    elseif roll==2 then
      -- Wind slips horizontally through the light.
      for side=-1,1,2 do
        local x=side*(out(v)*33-10)
        local y=(i-1)*10+side*3
        stroke(blue,color,white,k,3*k,x-side*24,y+5,x-side*13,y-2,x,y)
      end
    elseif roll==3 then
      -- Two layers of armor close in.
      if i<2 then
        local d=r+5+11*(1-out(v))+i*4
        for side=0,1 do
          arc(iris,color,k,d,d+3,side*pi+1.16,2.32,5*k)
          arc(lilac,white,k,d+1,d+4,side*pi+.9,1.8,k*1.8)
        end
      end
    else
      -- Stamina rises in repeated pulses.
      for side=-1,1,2 do
        local x=side*(r+4+sin(i*4)*4)
        local y=r*1.5-(r*2+18)*v
        stroke(amber,color,white,k,3*k,x,y+15,x+side*2,y+5,x,y-4)
        light(x,y-3,color,3*k,k)
      end
    end
  end
end

local function bubble(x,y,d,a)
  if d<.5 then return end
  oval(blue,a*.74,x,y,d+1,d+1)
  oval(aqua,a*.8,x,y,d,d)
  oval(silver,a,x-.28*d,y-.36*d,d*.44,d*.31)
end
function paint.REFRESH(back,r,u,t)
  local f=out(t*1.9)
  local a=unit(4*u)*(1-t)
  if back then
    glow(blue,a,0,0,r+10,r+9)
    g.push();g.translate(0,r*.65)
    ripple(blue,silver,a,4+u*8+4*f,2+u*4)
    g.pop()
  end
  for i=0,2 do
    local th=i*tau/3+5*u+4*t
    if (sin(th)<0)==back then
      local d=r+9-6*u+4*f
      g.push();g.translate(0,-r+(1.4*r)*u-14*f);g.rotate(.34)
      arc(blue,aqua,a,d,d*.61,th,1.72,4*a)
      arc(aqua,white,a,d-1,d*.61-1,th,1.4,1.7*a)
      bubble(d*cos(th),d*.61*sin(th),2.7*a,a)
      g.pop()
    end
  end
  if not back and t>0 then
    glow(silver,1-f,0,2,18,17)
    for i=1,11 do
      local v=unit(1.43*t-.12*(i%4))
      local x=sin(2.4*i)*(8+17*out(v))
      local y=r*.55-(13+16*abs(cos(i*4)))*sin(v*pi*.87)
      local k=pulse(v)
      bubble(x,y,k*(1.9+sin(i)),k)
      glint(x,y-4,3*pulse((v-.4)*1.7),k)
    end
  end
end

-- Track the pending rest directly. Losing sleep early removes the entire
-- breathing loop, including the next bubble, on that simulation tick.
local function sleep(back,r,left)
  local age=max(0,2-left)
  local k=unit(age*6)
  local breath=.5-.5*cos(age*tau)
  if back then
    glow(navy,k,0,2,r+12+4*breath,r+6)
    g.push();g.translate(0,r*.55)
    oval(iris,.36*k,0,0,r+6+breath*2,6)
    arc(navy,lilac,k,r+7+breath*3,6,2*pi,pi,2)
    g.pop()
  else
    g.push();g.translate(0,r*.55)
    arc(iris,silver,.75*k,r+7+breath*3,6,pi,pi,2)
    g.pop()
    for i=0,1 do
      local v=(age*.89+i*.5)%1
      local d=pulse(v)*k
      bubble(r+sin(v*tau)*3+i*4,-1-24*v,3.6*d,d)
    end
  end
end
function paint.REST(back,r,u,t)
  if t==0 then
    if back then glow(navy,u,0,r*.4,r+11,r+5)
    else arc(iris,lilac,u,r+6,6,pi*u,pi*u,2) end
  elseif back then
    glow(mint,1-t,0,0,27,26)
    rays(aqua,1-t,36,9,out(t),.5)
  else
    for i=1,8 do
      local v=unit(1.4*t-.1*(i%4))
      local x,y=sin(i*4)*(r+9)*out(v),r*.6-(22+15*abs(cos(i)))*out(v)
      light(x,y,mint,(1.8+1.7*abs(sin(i)))*pulse(v),pulse(v))
    end
  end
end

-- Follow the active slot, including during switches. The last 260 ms are
-- a dive into the recipient, synchronized with the real Wish countdown.
local function wish(back,r,left)
  if back then return end
  local age=max(0,2-left)
  local up=out(age/.36)
  local down=unit(1-left/.26)^2
  local x=sin(age*pi)*8
  local h=30+r*.65
  local y=-h*(up-down)+sin(4*pi*age)*2
  local d=4+.8*cos(age*6*pi)+2*(1-up+down)
  if age<.36 then
    stroke(amber,gold,ivory,pulse(age/.36),3,0,0,-5,y*.6,x,y)
  elseif left<.26 then
    stroke(amber,gold,ivory,pulse(down),3.5,-7,-h,0,-h+5,x,y)
  end
  glow(amber,.9,x,y,d*2.5,d*2.5)
  oval(ivory,.93,x,y,d*1.65,.7)
  oval(ivory,.93,x,y,.7,d*1.65)
  light(x,y,gold,d,1)
  for i=1,3 do
    local v=(age*2+.33*i)%1
    glint(x+7*cos(i*2+age*4),y+8*v,2.8*pulse(v),.9)
  end
end
function paint.WISH(back,r,u,t)
  if t==0 then
    if not back then
      for i=-1,1,2 do
        light(i*17*(1-u),-14*pulse(u),gold,u*4,u)
      end
    end
  elseif back then
    rays(gold,1-t,r+21,11,out(t),-.17+t*.5)
    glow(amber,1-t,0,0,r+16,r+16)
  else
    glow(ivory,1-out(t*2),0,0,r+8,r+9)
    for i=1,8 do
      local v=unit(1.3*t-.08*(i%4))
      local th=tau*i/8+.28*v
      local d=(r+10+cos(i*3)*4)*out(v)
      light(d*cos(th),d*sin(th)-12*v,gold,4*pulse(v),1-v)
    end
  end
end

-- Segmented wakes spool back in. Scale the final pulse to the amount
-- actually returned, including the cap and the user's missing HP.
function paint.RECYCLE(back,r,u,t,c,maxHP)
  local a=unit(u*4)*(1-t)
  local v=out(t*1.72)
  local gain=unit((c.recycledHP or 0)/(.15*maxHP))
  local d=r+6+5*(1-u)-v*(r+3)
  if back then
    glow(spruce,a,0,0,d+7,d+7)
    if gain>0 then rays(mint,pulse(t),14+19*gain,7,out(t),t) end
  else
    g.push();g.rotate(.35)
    for i=0,2 do
      local th=i*tau/3+u*1.8+v*3.6
      for j=0,3 do
        local q=th-.4*j
        local h=d+.9*j
        local k=a*(1-.18*j)
        arc(spruce,j==0 and mint or jade,k,h,h,q,.35,4*k)
      end
      light(d*cos(th),d*sin(th),mint,3*a,a)
    end
    g.pop()
    if gain>0 then
      local k=pulse((t-.18)*1.3)
      glow(mint,k,0,0,11+gain*7,11+gain*7)
      glint(0,0,k*(3+7*gain),k)
    end
  end
end

local function draw(add,a,fn,u,t,c)
  local r=max(9,min(17,a.hurtRadius+2))
  for i=1,2 do
    local back=i==1
    layer(add,a.x+a.hurtX,a.y+a.hurtY,back,function() fn(back,r,u,t,c,a.maxHP) end)
  end
end
function M.attach(s)
  local w=s.world
  local function finish(a,n,c)
    if not s.vfx.enabled then return end
    local list=s.vfx.remedy
    list[#list+1]={target=a,battler=a.battler,age=0,life=duration[n],name=n,cast=c}
  end
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local n=name(c.key)
    if duration[n] and n~="REST" and n~="WISH" then
      -- Moonlight rolls after this callback, before the next draw.
      finish(c.supportRecipient or a,n,c)
    end
  end
  local delayed=w.onDelayedHeal
  w.onDelayedHeal=function(a,n,healed)
    if delayed then delayed(a,n,healed) end
    if healed>0 or n=="REST" then finish(a,n) end
  end
end

function M.collect(s,add,visible)
  local w=s.world
  for _,a in ipairs(w.actors) do
    if a.hp>0 and visible(a) then
      local c=a.attack
      if c and not c.released and c.age>=0 then
        local fn=paint[name(c.key)]
        if fn then draw(add,a,fn,unit(c.age/max(.001,c.release)),0,c) end
      end
      if a.restPending then draw(add,a,sleep,a.sleep) end
      local left=w.wishRemaining and w.wishRemaining(a)
      if left and left>0 then draw(add,a,wish,left) end
    end
  end
  for _,e in ipairs(s.vfx.remedy) do
    local a=e.target
    if a.battler==e.battler and a.hp>0 and visible(a) then
      draw(add,a,paint[e.name],1,max(.001,unit(e.age/e.life)),e.cast)
    end
  end
end
return M
