-- Keep tells and the contact stroke separate. An empty lane can play
-- the stroke, but only an accepted status gets a reaction on a fighter.
local moves,A,S=...
local M={}
local g=love.graphics
local pi,sin,cos,min,max=math.pi,math.sin,math.cos,math.min,math.max
local tau=2*pi
local layer,unit,out,tint=A.layer,A.unit,A.out,A.tint
local arc,stroke,oval,glint=A.arc,A.stroke,A.oval,A.glint
local white={1,1,.98}
local ochre,amber={.52,.24,.12},{1,.74,.32}
local wine,rose={.52,.05,.21},{1,.42,.58}
local copper,gold={.85,.32,.04},{1,.93,.55}
local plum,lilac={.33,.09,.48},{.85,.55,1}
local teal,ice={.04,.43,.55},{.43,1,1}
local indigo,sky={.2,.26,.67},{.72,.84,1}
local pine,lime={.06,.36,.19},{.47,1,.64}
local duration={BLOCK=.47,DISABLE=.42,ENCORE=.62,IMPRISON=.58,
  LOCK_ON=.47,MIND_READER=.62,ODOR_SLEUTH=.58,PSYCH_UP=.67}
local hostile={BLOCK=true,DISABLE=true,ENCORE=true,IMPRISON=true}
local function name(key)
  local r=moves[key]
  return r and (r.borrowedFrom or key):match(':MOVE_(.+)$')
end
function M.replaces(key) return duration[name(key)] end
local function pulse(t) return sin(pi*unit(t)) end
local function radius(a) return max(9,min(16,a.hurtRadius+2)) end
local function spark(x,y,c,d,a)
  if d<.5 then return end
  oval(c,a*.28,x,y,d*1.2,d)
  oval(c,a,x,y,d*.58,d*.6)
  glint(x,y,d,a)
end

function M.pose(c)
  local n=name(c.key)
  local u=unit(c.age/max(.001,c.release))
  local age=max(0,c.age-c.release)
  if n=="BLOCK" then return 0,-2*pulse(u)+2*pulse(age/.11) end
  if n=="ODOR_SLEUTH" then return 0,-1.5*pulse(u*2)-1.5*pulse((u-.5)*2) end
  if n=="MIND_READER" or n=="PSYCH_UP" then return 0,-2*pulse(u*.7+age*2) end
  local nudge=2*pulse(age/.16)-pulse(u)
  return c.dx*nudge,c.dy*nudge
end

-- Keep the contact lane at emitter height, except Block's trail of dirt.
local function origin(n,a)
  return a.x+a.emitterX,n=="BLOCK" and a.y-1 or a.y+a.emitterY
end
local function tell(n,u,d)
  if n=="BLOCK" then
    for side=-1,1,2 do
      local x,y=d*u*.52,side*(8-6*u)
      oval(ochre,u,x,y,3.6,2)
      oval(amber,u,x,y-.7,3.1,1)
    end
  elseif n=="DISABLE" then
    local h=10*u
    stroke(wine,rose,white,u,2.6,12,-h,6,0,11,h)
  elseif n=="ENCORE" then
    for i=1,2 do
      arc(copper,gold,u,6+i*3+u*4,6+i*3,.86,1.72,2.2*u)
    end
  elseif n=="IMPRISON" then
    for side=-1,1,2 do
      local y=side*(14-6*u)
      stroke(plum,lilac,white,u,2,-4,y*.6,6,y,18*u,y)
    end
  end
end
local function cast(n,t,d)
  local v=out(t*1.8)
  local x=d*v
  local a=1-t
  if n=="BLOCK" then
    for i=1,5 do
      local f=unit(1.6*t-.12*i)
      local size=pulse(f)*2.7
      local y=sin(i*2.6)*5
      oval(ochre,a,d*i/5,y,size+1,size*.7)
      oval(amber,a,d*i/5,y-size,size,size*.46)
    end
  elseif n=="DISABLE" then
    local y=7*(1-v)
    stroke(wine,rose,white,a,3*a,d*t*t,6,x*.75,-y,x,0)
    spark(x,0,rose,4*a,a)
  elseif n=="ENCORE" then
    for i=0,1 do
      local f=unit(t*1.42-i*.4)
      g.push();g.translate((d-8)*out(f),0)
      arc(copper,gold,pulse(f),7,5+8*f,1.25,2.5,3.7*pulse(f))
      g.pop()
    end
  else
    for side=-1,1,2 do
      local h=side*(6+3*sin(t*pi*2))
      stroke(plum,lilac,nil,a,3*a,d*t,h,x*.62,h,x,0)
      spark(x,h*(1-v),lilac,3*a,a)
    end
  end
end

local paint={}
-- Dark stone wedges thrust up from the ground and lean inward. The
-- short crumble is separate from the actual root timer.
function paint.BLOCK(back,r,t)
  local f=out(t*4)
  local a=1-unit((t-.43)/.57)
  for side=-1,1,2 do
    local x=side*(r+9-6*f)
    local y=back and -2 or 3
    local h=(back and 11 or 7)*a*f
    g.push();g.translate(x,y);g.scale(side,1)
    oval(ochre,.52*a,0,0,7*f,2)
    tint(ochre,a)
    g.polygon("fill",-5,1,0,-h-1,5,-h+1,3,1)
    tint(amber,a)
    g.polygon("fill",-4,0,0,-h,3,-h+1,0,-1)
    if not back then
      for i=1,3 do
        local v=unit((t-.08*i)*1.5)
        oval(ochre,pulse(v),4+6*v,2-10*pulse(v),1.4,1)
      end
    end
    g.pop()
  end
end
function paint.DISABLE(back,r,t)
  -- The bands close with a snap, then recoil in opposite directions.
  local f=out(4*t)
  local a=1-t*t
  g.push();g.rotate(-.51)
  for side=-1,1,2 do
    local y=side*(.61*r+11*(1-f)+6*t*t)
    if back then
      oval(wine,a*.4,0,y,r+5,4)
    else
      local d=(r+7)*(1-t^3)
      local x=side*11*t*t
      stroke(wine,rose,white,a,2.25*a,x-d,y,x,y-side*2,x+d,y)
      spark(x+side*d*.77,y,rose,5*pulse(t*1.6),a)
    end
  end
  g.pop()
end
function paint.ENCORE(back,r,t)
  -- Two successive beats rise up the flanks of the marked foe.
  for i=0,1 do
    local v=unit((t-i*.36)*1.56)
    local a=pulse(v)
    local d=r+3+7*out(v)
    if back then
      oval(copper,a*.3,0,0,d,d*.85)
    else
      for side=-1,1,2 do
        local x=side*d
        local y=r*.6-v*r*1.3
        stroke(copper,gold,white,a,2.4*a,x*.72,y-9,x*1.11,y,x*.72,y+10)
        spark(x*.86,y-9,gold,a*4,a)
      end
    end
  end
end
function paint.IMPRISON(back,r,t)
  local a=1-unit((t-.44)/.56)
  for i=0,2 do
    local v=unit(t*3.4-i*.29)
    local h=(r+4-2*i)*out(v)
    local d=r+3+i*3+7*(1-out(v))
    for side=-1,1,2 do
      local x=side*d
      if back then
        oval(plum,.46*a*v,x,0,4,h)
      elseif h>.5 then
        -- A pair of straight bevels keeps the six closing edges cheap.
        local top,bottom=x-side*2,x+side*2
        tint(plum,a)
        g.polygon("fill",top,-h,x+2,0,bottom,h,x-2,0)
        tint(lilac,a)
        g.polygon("fill",top,-h,x+1.15,0,bottom,h,x-1.15,0)
        tint(white,a*.88)
        g.setLineWidth(1);g.line(top,-h,bottom,h)
        spark(x+side*2,h,lilac,3*pulse(v),a)
      end
    end
  end
end

local function focus(back,r,u,t)
  local a=u*(1-t)
  local d=r+4+(1-u)*10+6*t
  if back then
    oval(indigo,.21*a,0,-5,d,d)
  else
    for i=0,2 do
      local v=i*tau/3+1.3*u+1.05*t
      arc(teal,ice,a,d,d,v,.92,2.7*a)
      spark(d*cos(v),d*sin(v),ice,3.8*a,a)
    end
  end
end
local function read(back,r,u,t)
  local a=u*(1-t)
  local y=-r-7-7*t
  if back then
    oval(indigo,.42*a,0,y,13*u,6)
  else
    g.push();g.translate(0,y)
    for i=0,1 do
      local d=3+11*(1-u)+6*i+11*out(t)
      arc(indigo,sky,a,d,2+i*2,pi*.72+3*t+i*pi,4,2.7*a)
    end
    spark(0,0,sky,a*(4+3*pulse(t*2)),a)
    g.pop()
  end
end
-- Two currents of pollen are pulled toward the user, against the aim.
local function sniff(r,u,t,angle)
  g.rotate(angle)
  local time=.27*u+.73*t
  for i=0,6 do
    local v=unit(time*1.75-i*.12)
    local a=u*pulse(v)
    local x=r*.76+(1-v)*(21+6*cos(i))
    local y=(1-.77*v)*sin(i*3.95+2*v)*13
    if i%2==0 then
      stroke(pine,lime,nil,a,2.15*a,x+10,y+6*cos(i),x+5,y-4*cos(i),x,y)
    end
    oval(pine,.82*a,x,y,2.5*a,2.5*a)
    spark(x,y,lime,a*(2.6+i%3),a)
  end
end

-- Draw in world space along the line from the boosted foe back to the
-- copier. The source point is sampled once when the copy is awarded.
local function copy(r,t,dx,dy,e)
  local d=(dx*dx+dy*dy)^.5
  g.push();g.rotate(math.atan2(dy,dx))
  for i=0,2 do
    local v=unit(1.65*t-i*.23)
    local a=pulse(v)
    local side=i%2==0 and -1 or 1
    local x=d*(1-v)
    local y=side*9*a
    local warm=e.physical and (not e.special or i==1)
    local color=warm and gold or lilac
    stroke(warm and copper or plum,color,white,a,3*a,x,y,x+7,y+side*4,x+min(16,v*d),y-3*side)
    spark(x,y,color,5*a,a)
  end
  g.pop()
  for side=-1,1,2 do
    local v=unit((t-.4)*1.67)
    local a=pulse(v)
    local x=side*(r+2+3*v)
    local y=8-18*v
    local warm=e.physical and (not e.special or side==-1)
    stroke(warm and copper or plum,warm and gold or lilac,white,a,3*a,x,y+8,x+side*3,y,x,y-9)
    spark(x,y-8,warm and gold or lilac,a*4,a)
  end
end

local function draw(add,a,n,u,t,e)
  local r=radius(a)
  local x,y=a.x+a.hurtX,a.y+a.hurtY
  if n=="BLOCK" then x,y=a.x,a.y end
  local frontOnly=n=="ODOR_SLEUTH" or n=="PSYCH_UP"
  for i=frontOnly and 2 or 1,2 do
    local back=i==1
    layer(add,x,y,back,function()
      if hostile[n] then paint[n](back,r,t)
      elseif n=="MIND_READER" then read(back,r,u,t)
      elseif n=="LOCK_ON" then focus(back,r,u,t)
      elseif n=="ODOR_SLEUTH" then sniff(r,u,t,e.angle)
      elseif n=="PSYCH_UP" then
        if e then copy(r,t,e.x-x,e.y-y,e)
        else
          for side=-1,1,2 do spark(side*(r+7-u*4),5-12*u,lilac,4*u,u) end
        end
      end
    end)
  end
end

local function distance(w,a,c)
  local d=c.contactReach or S.config(moves[c.key]).range
  return d*(S.wallTime(w,a.x+a.emitterX,a.y+a.emitterY,c.dx*d,c.dy*d,0,-a.emitterY) or 1)
end
function M.attach(s)
  local w=s.world
  local function push(n,a,life)
    local list=s.vfx.feint
    local e={name=n,target=a,battler=a and a.battler,age=0,life=life or duration[n]}
    list[#list+1]=e
    return e
  end
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    local n=name(c.key)
    local stage,atk,def,spAtk,spDef
    if n=="PSYCH_UP" and s.vfx.enabled then
      stage=w.mistyStats.stage
      atk,def=stage(a,"attack"),stage(a,"defense")
      spAtk,spDef=stage(a,"spAtk"),stage(a,"spDef")
    end
    if release then release(a,c,r) end
    if not s.vfx.enabled then return end
    if hostile[n] then
      local e=push(n,nil,n=="ENCORE" and .31 or .2)
      e.x,e.y=origin(n,a)
      e.d,e.angle=distance(w,a,c),A.angle(c)
    elseif stage then
      -- Use the actual gains. Copying a weaker stage or losing the lock
      -- before release must not light the path.
      local physical=stage(a,"attack")>atk or stage(a,"defense")>def
      local special=stage(a,"spAtk")>spAtk or stage(a,"spDef")>spDef
      local b=S.target(w,a)
      if b and (physical or special) then
        local e=push(n,a)
        e.physical,e.special=physical,special
        e.x,e.y=b.x+b.hurtX,b.y+b.hurtY
      end
    elseif n=="MIND_READER" or n=="ODOR_SLEUTH" then
      push(n,c.supportRecipient or a).angle=A.angle(c)
    end
  end
  local revision=w.releaseRevision
  w.releaseRevision=function(a,c,r)
    local prior=a.statuses.missile_lock
    local result=revision and revision(a,c,r)
    local mark=a.statuses.missile_lock
    if s.vfx.enabled and mark and mark.foe and mark~=prior and name(c.key)=="LOCK_ON" then
      push("LOCK_ON",mark.foe)
    end
    return result
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,ok)
    if status then status(a,b,r,c,ok) end
    if not ok or not c or not s.vfx.enabled then return end
    local n=name(c.key)
    if hostile[n] then push(n,b) end
  end
end
function M.collect(s,add,visible)
  local w=s.world
  for _,a in ipairs(w.actors) do
    local c=a.attack
    if c and not c.released and c.age>=0 and visible(a) and a.hp>0 then
      local n=name(c.key)
      if duration[n] then
        local u=unit(c.age/max(.001,c.release))
        if hostile[n] then
          local d=distance(w,a,c)
          local x,y=origin(n,a)
          layer(add,x,y,false,function()
            g.rotate(A.angle(c));tell(n,u,d)
          end)
        elseif n=="LOCK_ON" then
          local b=S.target(w,a)
          -- A lost player lock must not move the tell to the next foe.
          local manual=a.id==1 or s.unionSeat
          if b and (not manual or a.lockTarget==b.id) and visible(b) and b.hp>0 then
            draw(add,b,n,u,0)
          end
        else draw(add,a,n,u,0,n=="ODOR_SLEUTH" and {angle=A.angle(c)} or nil) end
      end
    end
  end
  for _,e in ipairs(s.vfx.feint) do
    local t=unit(e.age/e.life)
    local a=e.target
    if not a then
      if e.d>1 then
        layer(add,e.x,e.y,false,function() g.rotate(e.angle);cast(e.name,t,e.d) end)
      end
    elseif visible(a) and a.hp>0 and a.battler==e.battler then
      draw(add,a,e.name,1,t,e)
    end
  end
end
return M
