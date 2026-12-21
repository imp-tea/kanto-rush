-- Field-pixel effects. Flight, windups and the forecast dial read the live
-- simulation. Only short-lived echoes and confirmed contacts live on the FX clock.
local K,moves,emitters=...
local S,g=K.sim,love.graphics
local pi,sin,cos,abs,min,max=math.pi,math.sin,math.cos,math.abs,math.min,math.max
local tau=2*pi
local ink={.15,.075,.29}
local violet={.49,.27,.95}
local lilac={.79,.61,1}
local rose={1,.27,.68}
local blush={1,.74,.91}
local ice={.33,.97,1}
local blue={.19,.43,.92}
local mint={.49,1,.76}
local gold={1,.74,.2}
local white={1,.99,.94}
local palette={CONFUSION=rose,PSYBEAM=ice,PSYWAVE=blue,PSYCHIC=rose,
  HYPNOSIS=gold,DREAM_EATER=lilac,FUTURE_SIGHT=gold,KINESIS=ice}
local shots={PSYBEAM=true,PSYWAVE=true,HYPNOSIS=true}
local T={}
local function name(key)
  local r=moves[key]
  if r and r.move_type=="PSYCHIC" then return (r.borrowedFrom or key):match(":MOVE_(.+)$") end
end
function T.replaces(key) return palette[name(key)] end
local function unit(t) return max(0,min(1,t)) end
local function ease(t) return 1-(1-unit(t))^3 end
local function angle(c) return math.atan2(c.dy,c.dx) end
local function color(c,a) g.setColor(c[1],c[2],c[3],a) end
local function fill(c,a,...) color(c,a);g.polygon("fill",...) end
local function line(c,a,w,...) color(c,a);g.setLineWidth(w);g.line(...) end
local function ellipse(c,a,w,x,y,r,h)
  color(c,a);g.setLineWidth(w);g.ellipse("line",x,y,r,h,32)
end
local function gem(c,a,x,y,r,h)
  fill(c,a,x-r,y,x,y-h,x+r,y,x,y+h)
end
local function star(c,a,x,y,r)
  if r<.5 then return end
  gem(c,a,x,y,r*.33,r)
  gem(c,a,x,y,r*.82,r*.32)
  gem(white,a,x,y,r*.25,r*.61)
end
local function layer(add,x,y,back,paint)
  local e=add(x,y,function(px,py)
    g.translate(px,py);g.setLineStyle("rough");paint()
  end)
  e.kind="combat_vfx"
  e.fixedPriority,e.priority,e.subpriority=true,2,back and 512 or 1
end
local function spawn(s,kind,n,x,y,life)
  local e={kind=kind,name=n,x=x,y=y,age=0,life=life}
  local list=s.vfx.psychic
  list[#list+1]=e
  return e
end

-- The prism is only as long as the distance the shot has already covered.
local function prism(d,t,a)
  local len=min(34,d)
  local width=3.3+sin(t*25)*.6
  for i=-1,1 do
    local h=i*width
    local c=i==-1 and rose or i==1 and ice or white
    fill(c,a,-len,h*1.6,-len*.34,h-1.45,3,0,-len*.34,h+1.45)
  end
  gem(violet,a,0,0,8,5)
  gem(ice,a,1,0,6,4)
  gem(white,a,2,0,4,2.5)
  for i=0,1 do
    local f=(t*3+i*.5)%1
    local x=-len*f
    ellipse(i==0 and blush or ice,a*(1-f),1,x,0,1.6+2*f,5+6*f)
  end
end
local function wave(d,t,a)
  local len=min(28,d)
  for side=-1,1,2 do
    local points={}
    for j=0,14 do
      local f=j/14
      local y=side*sin(f*tau*1.15-t*19)*sin(f*pi)*7
      points[#points+1]=-len*f;points[#points+1]=y
    end
    line(ink,.62*a,3,points)
    line(side<0 and ice or lilac,a,1.6,points)
  end
  local h=7+sin(t*19)*2
  ellipse(blue,a,3,0,0,4,h)
  ellipse(white,a,1,0,0,4,h)
  star(ice,a,0,0,5)
end
local function spiral(r,t,a)
  local points={}
  for j=0,45 do
    local f=j/45
    local h=t*10+f*tau*1.75
    points[#points+1]=cos(h)*f*r
    points[#points+1]=sin(h)*f*r
  end
  color(ink,a*.86);g.circle("fill",0,0,r+1,20)
  line(gold,a,2,points)
  line(white,a,.85,points)
  gem(white,a,0,0,1.5,1.5)
end
local function projectile(n,d,t,a)
  if n=="PSYBEAM" then prism(d,t,a)
  elseif n=="PSYWAVE" then wave(d,t,a)
  else
    for i=1,2 do
      local f=(t*3+i*.5)%1
      ellipse(gold,(1-f)*a,1,-min(d,15)*f,0,2+3*f,5+5*f)
    end
    spiral(9+sin(t*13),t,a)
  end
end
function T.shot(s,p,x,y)
  local n=name(p.key)
  if not shots[n] then return false end
  g.push("all");g.translate(x,y);g.rotate(angle(p));g.setLineStyle("rough")
  projectile(n,p.distance or 0,p.age or s.world.time,1)
  g.pop()
  return true
end

-- The empty dial is safe. The gold hand counts down to the first live
-- frame, then moving light under the fighters marks the dangerous area.
local function forecast(f)
  local r=f.radius
  if not f.armed then
    local t=unit(f.age/f.delay)
    ellipse(ink,.86,3,0,0,r,r)
    ellipse(lilac,.75,1,0,0,r,r)
    local h=tau*t-pi/2
    color(gold,1);g.setLineWidth(2)
    g.arc("line","open",0,0,r,h,1.5*pi,48)
    for i=0,11 do
      local theta=tau*i/12-pi/2
      local x,y=cos(theta),sin(theta)
      local lit=(i+1)/12>t
      line(lit and white or ink,1,lit and 2 or 1,x*(r-3),y*(r-3),x*r,y*r)
    end
    star(gold,1,cos(h)*r,sin(h)*r,4)
    return
  end
  local t=f.age-f.delay
  local a=f.resolved and unit(1-(f.age-f.triggeredAt)/.2) or f.focus and 1 or .5+.5*unit((f.duration-t)/.28)
  color(ink,.29*a);g.circle("fill",0,0,r,40)
  color(violet,a*(.39+.08*cos(t*6)));g.circle("fill",0,0,r,40)
  ellipse(ink,.8*a,3,0,0,r,r)
  ellipse(lilac,a,1.5,0,0,r,r)
  if f.focus then
    -- The rim stays at blast radius. Four gold marks close on the center.
    local u=f.focus.progress
    local d=r-1-14*u*u
    for i=1,4 do
      local h=(i+.5)*pi/2
      color(gold,1);g.setLineWidth(2)
      g.arc("line","open",0,0,d,h-.48,h+.48,12)
      star(white,1,d*cos(h),d*sin(h),3)
    end
    return
  end
  for i=1,3 do
    local h=i*tau/3+t*1.45
    color(blush,.85*a);g.setLineWidth(1)
    g.arc("line","open",0,0,r-2,h,h+.84,12)
    star(white,a,(r-2)*cos(h),(r-2)*sin(h),2.5+sin(5*t+i))
    local u=(t*.76+i/3)%1
    local d=(r-3)*(1-u)
    local b=h-u*2.1
    gem(blush,a*sin(pi*u),d*cos(b),d*sin(b),1.5,2.5)
  end
  if t<.28 then ellipse(white,a*(1-t/.28),1.5,0,0,2+16*ease(t/.28),2+16*ease(t/.28)) end
end
local function openEye(h,lookX,a)
  fill(ink,a,-13,0,-5,-h,4,-h,13,0,5,h,-4,h)
  fill(gold,a,-10,0,-4,1-h,4,1-h,10,0,4,h-1,-4,h-1)
  gem(violet,a,lookX,0,5,h)
  gem(white,a,lookX,0,1.5,h-1)
end
local function omen(f)
  if not f.resolved then
    local y=-32+sin(f.age*4)*1.6
    g.translate(0,y)
    if not f.armed then
      -- A closed lid, with the whole interior of the dial left clear.
      line(ink,1,4,-11,-2,-5,1,0,2,5,1,11,-2)
      line(gold,1,1.5,-11,-3,-5,0,0,1,5,0,11,-3)
      for i=-1,1 do line(ink,1,2,i*6,1,i*7,5-abs(i)) end
      return
    end
    local t=f.age-f.delay
    if f.focus then
      local c=f.focus
      local u=c.progress
      local dx,dy=c.x-f.x,c.y-f.y-y-5
      -- Keep the gaze pinned to the catch while the eye glides into place.
      local lookX=3*c.dx*(1-u)
      line(ink,.65,3,lookX,0,dx,dy)
      line(gold,1,1,lookX,0,dx,dy)
      openEye(2+4*ease(t/.14)+2*sin(pi*u),lookX,1)
      star(white,1,lookX,0,3+6*u*u)
      return
    end
    local a=.5+.5*unit((f.duration-t)/.28)
    local h=2+4*ease(t/.14)
    local lookX=(f.vx or 0)/f.speed
    line(lilac,.74*a,0.9,0,h,0,-y-4)
    openEye(h,lookX,a)
    if t<.22 then star(white,1-t/.22,0,0,9) end
  else
    local u=unit((f.age-f.triggeredAt)/.2)
    local a=1-u
    local r=(1-u*u)*8
    -- A roaming strike can land anywhere, including the bottom of the view.
    local top=-200
    fill(violet,.82*a,-r,top,r,top,r*.65,0,-r*.65,0)
    fill(gold,a,-r*.45,top,r*.45,top,r*.8,1,-r*.8,1)
    fill(white,a,-r*.22,top,r*.22,top,r*.5,2,-r*.5,2)
    star(white,a,0,0,18*a)
    for i=1,6 do
      local h=i*tau/6
      local d=8+12*ease(u)
      star(gold,a,cos(h)*d,sin(h)*d-8*u,5*a)
    end
    -- Even an immediate trigger shows the eye opening during hit stop.
    local drop=unit(u/.75)
    if drop<1 then
      g.translate(0,(-32+sin(f.triggeredAt*4)*1.6)*(1-drop*drop))
      g.scale(1-.5*drop)
      openEye(6,0,1-drop*drop)
    end
  end
end

-- Bend the bowl toward the side chosen by the volley modifier.
local function spoon(sign,t,a)
  local bend=sign*1.15*ease(t)
  local x,y=sin(bend)*8,-cos(bend)*8
  line(ink,a,4,0,9,0,0,x,y)
  line(ice,a,2,0,9,0,0,x,y)
  g.push();g.translate(x,y);g.rotate(bend)
  color(ink,a);g.ellipse("fill",0,-1,4,5.5,14)
  color(white,a);g.ellipse("fill",0,-1,3,4.5,14)
  color(blue,a);g.ellipse("fill",.5,-.5,2,3,12)
  line(ice,a,1,-1,-2,0,1)
  g.pop()
  star(gold,a,0,0,5*sin(pi*unit(t)))
end
local function pulse(t,reach)
  for i=0,2 do
    local u=unit(t*1.4-i*.2)
    if u>0 and u<1 then
      local d=reach*ease(u)
      local h=4+10*u
      local a=unit(2.2-2.2*u)
      color(violet,a);g.setLineWidth(3);g.arc("line","open",d-h,0,h,-1,1,16)
      color(i==1 and rose or blush,a);g.setLineWidth(1.5);g.arc("line","open",d-h,0,h,-1,1,16)
    end
  end
end
local function field(r,t)
  local d=r*(.4+.6*ease(t*2))
  local a=unit(1.8-1.8*t)
  color(violet,.14*a);g.circle("fill",0,0,d,48)
  for i=0,7 do
    local h=i*pi/4+.4*t
    color(ink,.58*a);g.setLineWidth(3);g.arc("line","open",0,0,d,h-.29,h+.29,10)
    color(i%2==0 and rose or lilac,a);g.setLineWidth(1.5);g.arc("line","open",0,0,d,h-.29,h+.29,10)
    local b=h+pi/8
    star(blush,a,d*cos(b),d*sin(b),3+3*sin(t*pi))
  end
  ellipse(blush,.75*a,1,0,0,d-3,d-3)
end
local function jaws(t)
  local a=unit(2-2*t)
  local gap=1+9*abs(1-2*ease(t*.98))
  for side=-1,1,2 do
    g.push();g.scale(1,side);g.translate(0,gap)
    fill(ink,a,-12,-3,-6,1,6,1,12,-3,7,3,0,5,-7,3)
    for i=-1,1 do
      local x=i*6
      local y=1-abs(i)
      fill(lilac,a,x-2,y+1,x,y-2-abs(i)*3,x+2,y+1)
    end
    line(violet,a,1,-9,1,0,4,9,1)
    g.pop()
  end
end
local function drain(e,t)
  local a=e.owner
  if a.withdrawn or a.battler~=e.battler or a.hp<=0 then return end
  local x,y=a.x+a.hurtX-e.x,a.y+a.hurtY-e.y
  local d=max(1,math.sqrt(x*x+y*y))
  for i=-1,1 do
    local u=unit(t*1.6-.18*(i+1))
    if u>0 and u<1 then
      local h=i*11*sin(u*pi)
      local px,py=x*u-y*h/d,y*u+x*h/d
      local c=i==0 and white or mint
      gem(ink,.76,px,py,3,5)
      star(c,1,px,py,4.5)
    end
  end
  if t>.55 then
    local u=(t-.55)/.45
    local a=1-u
    ellipse(mint,a,1,x,y+4-u*9,7+u*6,3+u*3)
    star(mint,a,x-6,y-5*u,5)
    star(white,a,x+5,y-9*u,4)
  end
end
local function impact(e,t)
  local n=e.name
  local a=unit(2-2*t)
  local d=ease(t)
  if n=="HYPNOSIS" then
    -- Close the spiral into a crescent. Leave the sleep indicator unobscured.
    g.translate(-6*d,-5-10*d)
    g.rotate(.43)
    local r=6*(1-.5*t)
    color(gold,a);g.setLineWidth(3);g.arc("line","open",0,0,r,.05,pi*1.2,16)
    color(white,a);g.setLineWidth(1);g.arc("line","open",0,0,r,.05,pi*1.2,16)
    star(gold,a,4,-3,3)
  elseif n=="KINESIS" then
    g.translate(0,-9-7*d)
    spoon(e.sign,t*2.3,a)
  elseif n=="PSYCHIC" then
    for i=-1,1,2 do
      g.push();g.rotate(i*.38)
      ellipse(i==1 and blush or rose,a,1.5,0,0,10+7*d,2+5*d)
      g.pop()
    end
    star(white,a,0,0,12*(1-t))
  elseif n=="FUTURE_SIGHT" then
    for i=-1,1,2 do
      g.push();g.rotate(i*.75)
      gem(blush,a,0,0,2.5,12+7*d)
      gem(white,a,0,0,1,10+5*d)
      g.pop()
    end
  elseif n=="PSYBEAM" then
    g.rotate(e.h)
    for i=-1,1 do
      g.push();g.rotate(i*.62)
      gem(i==0 and white or i==1 and ice or rose,a,10+11*d,0,9-5*t,2.4)
      g.pop()
    end
    star(white,a,0,0,9*(1-t))
  elseif n=="PSYWAVE" then
    g.rotate(e.h)
    for i=-1,1,2 do
      ellipse(ice,a,1.5,i*(4+4*d),0,4+3*d,9+6*d)
    end
    if e.boost then
      for i=1,6 do
        local h=i*pi/3+t
        star(gold,a,cos(h)*(10+8*d),sin(h)*(10+8*d),5*a)
      end
    end
    star(e.boost and gold or ice,a,0,0,(e.boost and 16 or 10)*(1-t))
  elseif n=="CONFUSION" then
    for i=1,3 do
      local h=tau*i/3+t*3
      star(i==1 and gold or rose,a,cos(h)*(6+8*d),sin(h)*(6+6*d),5*a)
    end
    star(blush,a,0,0,8*(1-t))
  end
end
local function drawEvent(e,t)
  local n=e.name
  if e.kind=="impact" then impact(e,t)
  elseif e.kind=="drain" then drain(e,t)
  elseif e.kind=="falloff" then
    g.rotate(e.h);g.scale(1-t*.85)
    projectile(n,e.d,e.phase+e.age,1-t)
  elseif n=="CONFUSION" then g.rotate(e.h);pulse(t,e.reach)
  elseif n=="PSYCHIC" then field(e.reach,t)
  elseif n=="DREAM_EATER" then
    g.rotate(e.h)
    if e.caught then jaws(t)
    else
      -- Empty jaws recoil short of the target. Late contacts can still
      -- replace this pose during the active melee window.
      g.translate(e.reach*(.32+.24*sin(pi*t)),0)
      g.scale(.72*(1-t))
      jaws(t)
    end
  elseif n=="KINESIS" then
    g.rotate(e.h)
    local x=min(13,e.reach)+(e.reach-min(13,e.reach))*ease(t)
    line(ice,1-t,1,0,0,x,0)
    g.translate(x,0);g.rotate(-e.h)
    if not e.marked then spoon(0,0,1-t) end
  end
end
local function windup(a,c,n,add)
  local t=unit(c.age/max(.001,c.release))
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  if n=="PSYCHIC" then
    layer(add,a.x,a.y,true,function()
      for i=1,6 do
        local h=i*pi/3+t*.85
        local r=30-16*ease(t)
        star(blush,t,r*cos(h),r*sin(h),4*t)
      end
    end)
  elseif n=="KINESIS" then
    layer(add,x+c.dx*13,y+c.dy*13,false,function() spoon(0,0,t) end)
  elseif n=="FUTURE_SIGHT" then
    layer(add,x,y-13,false,function() star(gold,t,0,0,8*t) end)
  else
    local d=a.emitterForward or 0
    layer(add,x+c.dx*d,y+c.dy*d,false,function()
      local c=palette[n]
      star(c,t,0,0,6*t)
      if t>.18 then ellipse(c,t*.83,1,0,0,9-5*t,9-5*t) end
    end)
  end
end
function T.collect(s,add,visible)
  for _,a in ipairs(s.world.actors) do
    local c=a.attack
    if c and not c.released and visible(a) and T.replaces(c.key) then windup(a,c,name(c.key),add) end
  end
  for _,f in ipairs(s.world.futureStrikes or {}) do
    layer(add,f.x,f.y-f.emitterY,true,function() forecast(f) end)
    layer(add,f.x,f.y-f.emitterY,false,function() omen(f) end)
  end
  for _,e in ipairs(s.vfx.psychic) do
    layer(add,e.x,e.y,e.name=="PSYCHIC" and e.kind=="release",function() drawEvent(e,e.age/e.life) end)
  end
end
function T.hit(s,b,c)
  local n=name(c.key)
  if not palette[n] then return false end
  if n~="DREAM_EATER" then
    local e=spawn(s,"impact",n,b.x+b.hurtX,b.y+b.hurtY,.29)
    e.h=angle(c)
    e.boost=n=="PSYWAVE" and b.statuses.confuse~=nil
  end
  return true
end
function T.attach(s)
  local w=s.world
  local pending=setmetatable({},{__mode="k"})
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local n=name(c.key)
    if n=="PSYCHIC" then
      local e=spawn(s,"release",n,a.x,a.y,.46)
      e.reach=S.config(r).range
    elseif n=="CONFUSION" or n=="KINESIS" or n=="DREAM_EATER" then
      local t=S.config(r)
      local x,y=a.x+a.emitterX,a.y+a.emitterY
      local d=c.contactReach or t.range
      local stop=S.wallTime(w,x,y,c.dx*d,c.dy*d,n=="KINESIS" and t.radius or 0,-a.emitterY)
      d=d*(stop or 1)
      local e=spawn(s,"release",n,x,y,n=="CONFUSION" and .27 or .36)
      e.h,e.reach=angle(c),d
      if n~="CONFUSION" then pending[c]=e end
    end
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
    if status then status(a,b,r,c,applied) end
    if not (c and applied) then return end
    local n=name(c.key)
    if n=="KINESIS" and b.statuses.q_kinesis then
      if pending[c] then pending[c].marked=true end
      local e=spawn(s,"impact",n,b.x+b.hurtX,b.y+b.hurtY,.52)
      e.sign=b.statuses.q_kinesis.sign or 1
    elseif n=="HYPNOSIS" and b.sleep>0 then
      spawn(s,"impact",n,b.x+b.hurtX,b.y+b.hurtY,.48)
    end
  end
  local hit=w.afterHit
  w.afterHit=function(a,b,r,c,damage,...)
    if hit then hit(a,b,r,c,damage,...) end
    if c and name(c.key)=="DREAM_EATER" and damage>0 then
      local jaw=pending[c] or spawn(s,"release","DREAM_EATER",0,0,.36)
      pending[c]=nil
      jaw.x,jaw.y,jaw.h=b.x+b.hurtX,b.y+b.hurtY,angle(c)
      jaw.age,jaw.caught=0,true
      local e=spawn(s,"drain","DREAM_EATER",b.x+b.hurtX,b.y+b.hurtY,.53)
      e.owner,e.battler=a,a.battler
    end
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,b,connected,obstacle)
    if ended then ended(a,p,r,reason,b,connected,obstacle) end
    local n=name(p.key)
    if shots[n] and not connected and reason~="clash" then
      local x,y=emitters.projectilePosition(w,p,S.config(r),S)
      local e=spawn(s,"falloff",n,x,y,.16)
      e.h,e.d,e.phase=angle(p),p.distance,p.age
    end
  end
end
return T
