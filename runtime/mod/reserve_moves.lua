-- These strikes show their power during the swing. Only a confirmed hit
-- produces the second accent. Charge motes belong to the fighter, while
-- projectiles keep their own count even after a switch.
local A,emitters,S=...
local M={moves={RETURN=true,FRUSTRATION=true,FACADE=true,ENDEAVOR=true,COVET=true,
  STOCKPILE=true,SPIT_UP=true,SWALLOW=true}}
local g=love.graphics
local pi,cos,sin,min,max,abs=math.pi,math.cos,math.sin,math.min,math.max,math.abs
local tau=2*pi
local unit,out,angle,tint=A.unit,A.out,A.angle,A.tint
local layer,arc,stroke,oval,glint,rays=A.layer,A.arc,A.stroke,A.oval,A.glint,A.rays
local white={1,1,1}
local ink={.18,.085,.24}
local wine={.48,.07,.22}
local rose={1,.38,.56}
local blush={1,.84,.79}
local brick={.52,.09,.08}
local scarlet={1,.2,.07}
local honey={1,.62,.08}
local gold={1,.83,.29}
local cream={1,.98,.74}
local plum={.39,.13,.66}
local lilac={.86,.59,1}
local steel={.15,.23,.46}
local blue={.38,.66,1}
local deep={.015,.27,.32}
local cyan={.22,.96,1}
local green={.08,.51,.32}
local mint={.59,1,.65}

local function pearl(x,y,r,base,rim,a)
  oval(base,a,x,y,r+.8,r+.8)
  oval(rim,a,x,y,r,r)
  oval(white,a,x-.19*r,y-.25*r,r*.59,r*.56)
end

local function bond(a,n)
  local m=a.battler and a.battler.mon
  local f=unit((tonumber(m and (m.friendship or m.happiness)) or 70)/255)
  return n=="RETURN" and f or 1-f
end
local function boosted(a)
  local v=a.statuses
  local st=a.battler and a.battler.mon and a.battler.mon.status
  return v.poison or v.toxic or v.burn or v.numb or v.paralyze
    or st=="PSN" or st=="TOX" or st=="BRN" or st=="PAR"
end

function M.pose(n,c)
  local dt=c.age-c.release
  local load=sin(pi*unit(c.age/max(.001,c.release)))
  local snap=unit(1-abs(dt)/.13)
  local x,y=3*snap-2*load,0
  if n=="RETURN" then y=-4*load-2*snap
  elseif n=="FRUSTRATION" then x=4*snap-4*load;y=2*load
  elseif n=="FACADE" then x=5*snap-2*load
  elseif n=="ENDEAVOR" then y=3*load-2*snap
  elseif n=="COVET" then y=-3*load
  elseif n=="SPIT_UP" then x=-4*snap
  else x=0;y=2*load-2*sin(pi*unit(dt/.23)) end
  return c.dx*x,c.dy*x+y
end

-- Two silk strands sweep in from behind, crossing on the forward beat.
local function returning(r,load,t,a,q)
  local u=out(load*.59+.41*unit(t*3))
  local d=r*(.12+.88*u)-r*.42*out((t-.42)*1.8)
  for side=-1,1,2 do
    local h=side*(7+q*6)*(1-t*.49)
    local y=h*(1.2-1.33*load-.83*t)
    stroke(wine,side>0 and rose or gold,cream,a,(2.6+q*2)*(1-t),
      -7+24*t,h*.54,d*.42,h*1.53,d,y)
    glint(d,y,(2+q*2)*(1-t),a)
  end
end

-- Three ragged strokes bunch against the leading shoulder, then
-- split at the tips as the lunge runs out.
local function frustration(r,load,t,a,q)
  local wind=load*load
  local f=out(t*1.32)
  local x=r*(.35+.6*wind+.11*f)
  local w=(2.2+2.4*q)*(1-t)
  local y=(6+4*q)*(.4+.6*wind)+7*f
  local tail=x-(9+q*9)*(1-f*.66)
  stroke(wine,scarlet,cream,a,w,tail-3,-y,x-3,-2,x+1,-y*.42)
  stroke(ink,scarlet,gold,a,w*1.28,tail-5,2,x-5,4,x+4,-2)
  stroke(wine,scarlet,gold,a,w*.82,tail+4,y+3,x-3,y*.32,x-1,y*.4)
  if q>.55 then
    stroke(brick,honey,cream,a,w*.51,tail,-y-3,x-6,-6,x+4,-y*.78)
    stroke(brick,honey,cream,a,w*.48,tail-3,y,x-6,4,x+6,3)
  end
end

-- A curved shell of reflective slivers separates from the core.
-- The hot layer only shows for ailments that actually power up Facade.
local function facade(r,load,t,a,hot)
  local f=out(t)
  local x=r*(.38+.56*load*load+.06*f)
  local h=(hot and 14 or 11)*out(load)
  local edge,face=hot and wine or steel,hot and honey or blue
  if hot then
    for side=-1,1,2 do
      stroke(brick,scarlet,cream,a,4*(1-t),4,8*side,x-10,-side*3,x+2,side*(3+f*4))
    end
    glint(x-3,0,6*(1-t),a)
  end
  for side=-1,1,2 do
    g.push();g.translate(x-4*f,side*(1+f*6));g.scale(1,side)
    g.rotate(.52*f)
    stroke(edge,face,white,a,5*(1-t),-9,h,0,h*.69,2,0)
    stroke(edge,hot and cream or cyan,white,a,2.1*(1-t),-13,h*.81,-3,h*.69,-2,3)
    glint(-3,h*.56,2*(1-t),a)
    g.pop()
  end
end

-- Two thin planes close like a shutter. With no HP advantage to take
-- away they simply slide past one another and fade.
local function endeavor(r,load,t,a)
  local d=r*(.3+.7*load)
  for side=-1,1,2 do
    local h=side*(11*(1-load*load)-9*out(t))
    stroke(deep,cyan,white,a,2.9*(1-t),3,h*.75,d*.6,h,d+3,h)
    glint(d,h,3*(1-t),a)
  end
end

local function covet(r,load,t,a)
  local u=load*.62+t*.38
  local d=r*(.15+.85*out(u*1.45))*(1-.66*out((t-.33)*1.5))
  local h=sin(u*tau)
  stroke(plum,lilac,white,a,3.5*(1-t),4,4,d*.7,14*h,d,-6*h)
  g.translate(d,-6*h);g.rotate(u*tau)
  arc(plum,blush,a,6,8,1.3,4.4,4*(1-t))
  pearl(1,-7,2.1,plum,gold,a)
end

-- One orbit per stored charge. Scale the far side down and
-- gather the same motes at the mouth or the center before consumption.
local function position(a,time,i)
  local h=2.72*time+(i-1)*tau/3
  local r=max(14,a.hurtRadius+7)
  return cos(h)*r,sin(h)*r*.65-2*cos(h),sin(h)<0
end
function M.orbit(w,a,name,add)
  local c=a.attack
  local n=c and not c.released and name(c.key)
  local shot=n=="SPIT_UP"
  local u=(shot or n=="SWALLOW") and unit(c.age/max(.001,c.release))^2 or 0
  local dx=shot and a.emitterX-a.hurtX+c.dx*a.emitterForward or 0
  local dy=shot and a.emitterY-a.hurtY+c.dy*a.emitterForward or 0
  for i=1,a.stockpile do
    local x,y,back=position(a,w.time,i)
    layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function()
      local px,py=x+(dx-x)*u,y+(dy-y)*u
      if u>0 then stroke(brick,honey,cream,.83,1.6,x,y,x*.7,y*.7,px,py) end
      local r=back and 1.45 or 2.05
      pearl(px,py,r+u*.8,brick,gold,1)
    end)
  end
end

local function gather(load,count)
  local r=25-21*load
  for i=0,2 do
    local b=i*tau/3+2.7*load
    arc(brick,gold,load,r,r,b,1.34,3.3)
    pearl(r*cos(b),r*sin(b),1.65,brick,cream,load)
  end
  glint(0,0,(4+count)*load*load,load)
end

function M.live(w,n,a,c,add,reach)
  local dt=c.age-c.release
  local load=unit(c.age/max(.001,c.release))
  if n=="STOCKPILE" or n=="SWALLOW" or n=="SPIT_UP" then
    if c.released then return end
    local count=a.stockpile or 0
    if n=="SPIT_UP" then
      local x,y=a.x+a.emitterX,a.y+a.emitterY
      layer(add,x+c.dx*a.emitterForward,y+c.dy*a.emitterForward,false,function()
        pearl(0,0,(2+count)*load,brick,gold,load)
        glint(0,0,9*load*load,load)
      end)
    elseif n=="STOCKPILE" then
      layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function() gather(load,count) end)
    end
    return
  end
  local t=unit(dt/.215)
  if t>=1 then return end
  local r=reach(w,a,c)
  if r<3 then return end
  local opacity=unit(load*3)*unit((1-t)*1.6)
  if c.hadHit then opacity=opacity*unit(1-t*3) end
  if opacity<=0 then return end
  layer(add,a.x+a.emitterX,a.y+a.emitterY,false,function()
    g.rotate(angle(c))
    if n=="RETURN" then returning(r,load,t,opacity,bond(a,n))
    elseif n=="FRUSTRATION" then frustration(r,load,t,opacity,bond(a,n))
    elseif n=="FACADE" then facade(r,load,t,opacity,boosted(a))
    elseif n=="ENDEAVOR" then endeavor(r,load,t,opacity)
    elseif n=="COVET" then covet(r,load,t,opacity) end
  end)
end

-- A strand from each charge winds around the same moving core. Shorten
-- the wake at emission so it never reaches back through the caster.
function M.shot(p,x,y)
  local n=p.attack.stockCount or 1
  local r=2.2+n*1.36
  local d=min(p.distance or 0,10+6*n)
  local h=p.age*21
  g.push("all")
  g.translate(x,y);g.rotate(angle(p));g.setLineStyle("rough")
  for i=1,n do
    local b=h+tau*i/n
    stroke(brick,honey,cream,.96,r*.47,-d,.68*r*sin(b-1),-d*.56,-r*1.85*sin(b+.75),0,r*.7*sin(b))
  end
  oval(honey,.32,0,0,r*1.5,r*1.45)
  pearl(0,0,r,brick,honey,1)
  oval(cream,.85,0,0,.73*r,.72*r);oval(white,1,r*.07,0,.48*r,.52*r)
  if n>=2 then arc(scarlet,cream,1,r+1,r+1,h,3.5,2.6) end
  if n==3 then
    arc(brick,gold,1,r+3,r+3,h+pi,2.45,2.3)
    glint(r*.35,-r*.44,4+sin(h),1)
  end
  g.pop()
  return true
end

local function chargePulse(e,t,a)
  local f=out(t)
  if e.name=="STOCKPILE" then
    local x,y=position(e.target,e.time+e.age,e.count)
    local u=out(t*2)
    local d=13+e.count*2
    stroke(brick,honey,cream,a,4*(1-u),0,0,x*.7,y*.67-11,x*u,y*u)
    glint(x*u,y*u,7*a,a)
    for i=1,2 do
      arc(brick,gold,a,d*f,d*.65*f,i*pi+f*3,2.45,4*a)
    end
    if e.count==3 then
      for i=0,5 do glint(cos(i*1.05)*d*f,sin(i*1.05)*d*f,3*a,a) end
    end
  else
    -- Swallow draws the spiral up through the body. Each banked charge
    -- adds another pass, with a small delay between the bands.
    for i=1,e.count do
      local u=unit((t-.105*(i-1))*1.26)
      local r=(11+i*2)*max(0,sin(pi*u))^.5
      g.push();g.translate(0,10-29*u)
      arc(green,mint,a,r,4,5.6*u+i*2,4.9,3.7*(1-u))
      glint(r*cos(5.6*u+i*2),4*sin(5.6*u+i*2),4*sin(pi*u),a)
      g.pop()
    end
    for i=1,3+e.count*2 do
      local u=unit((t-.05*(i%4))*1.18)
      local x,y=sin(i*11)*(9+e.count*2),8-u*(18+9*cos(i*5)+e.count*4)
      oval(green,a,x,y,1.45*sin(pi*u),1.45*sin(pi*u))
      glint(x,y,3*sin(pi*u),a)
    end
    glint(0,1,11*unit(1-3*t),a)
  end
end

local function bloom(t,a,q)
  local f=out(t)
  local r=(.56+f*.5)*(12+9*q)
  for side=-1,1,2 do
    g.push();g.scale(1,side)
    arc(wine,rose,a,r,r*.78,.88+2.68*f,2.8,5*a)
    arc(honey,cream,a,r*.79,r*.61,1.64+f*2.3,2.1,2.9*a)
    for i=1,3 do
      local b=.94*i-.54+f*.45
      glint(cos(b)*r*1.2,sin(b)*r*1.2,(5-i)*a*(.6+q),a)
    end
    g.pop()
  end
  glint(0,0,14*unit(1-3*t),a)
end

local function rupture(t,a,q,wall)
  local f=out(t)
  if wall then g.rotate(pi) end
  for i=-3,3 do
    local h=i*.43+.15*sin(i*5)
    local r=(10+q*14)*(1+.22*cos(i*7))
    g.push();g.rotate(h)
    local x=r*(.69+.62*f)
    stroke(ink,scarlet,gold,a,(6+2*sin(i*2))*a,x*f*.92,0,x*.81,-3,x,0)
    if i%2==0 then stroke(brick,gold,white,a,2*a,x*.84,2,x,4,x+5,5) end
    g.pop()
  end
  local w=unit(1-t*3)
  oval(cream,w,0,0,6*w,11*w)
  arc(brick,gold,a,6+4*f,13+7*f,1.63,3.26,5*a)
end

local function splinter(t,a,hot)
  local f=out(t)
  rays(hot and honey or blue,unit(1-2*t),hot and 23 or 17,7,f,.25)
  for i=1,hot and 10 or 6 do
    local b=2.4*i
    local d=(7+f*(hot and 17 or 11))*(.86+.2*cos(i*4))
    g.push();g.translate(d*cos(b),d*sin(b)+t*t*6);g.rotate(b+4*t*sin(i*8))
    g.scale(a,a)
    tint(hot and brick or steel,a);g.polygon("fill",-5,0,0,-2,5,0,1,3)
    tint(hot and honey or blue,a);g.polygon("fill",-4,0,0,-1,5,0,1,2)
    tint(white,a);g.polygon("fill",-4,0,0,-2,5,0)
    g.pop()
  end
  glint(0,0,10*(1-f),a)
end

local function cleave(t,a)
  local f=out(t)
  for side=-1,1,2 do
    local x=side*(13+12*f)
    local y=side*(2+11*f)
    stroke(deep,cyan,white,a,4*a,-x*.7,y*f,x*.56,0,x,y)
    glint(x,y,4*a,a)
    arc(deep,cyan,a,6+10*f,12+7*f,side*1.55-f*2,1.7,3*a)
  end
  stroke(steel,cyan,white,unit(1-2*t),4*a,-19,0,0,0,33,0)
  glint(0,0,15*(1-f),a)
end

local function burst(t,a,e)
  local f=out(t)
  local r=(7+6*e.count)*(.45+f*.66)
  if e.miss then r=r*.63 end
  for i=1,e.count+1 do
    local b=tau*i/(e.count+1)+3.5*f
    arc(brick,honey,a,r,r,b,4.3/(e.count+1),4*a)
    local x,y=cos(b)*r,sin(b)*r
    stroke(brick,gold,cream,a,3*a,x*.66,y*.66,x-y*.24,y+x*.24,x*1.26,y*1.26)
  end
  if not e.miss then
    rays(honey,unit(1-2*t),r*1.3,6,f,.26)
    oval(cream,a,0,0,r*(1-f),r*(1-f))
    glint(0,0,r*a,a)
  end
end

function M.paint(e,t,add,visible)
  local x,y=e.x,e.y
  local b=e.target
  if b then
    if not visible(b) or b.hp<=0 or b.battler~=e.battler then return end
    x,y=b.x+b.hurtX,b.y+b.hurtY
  end
  layer(add,x,y,false,function()
    local n,a=e.name,unit((1-t)*1.47)
    if e.angle then g.rotate(e.angle) end
    if n=="RETURN" then bloom(t,a,e.q)
    elseif n=="FRUSTRATION" then rupture(t,a,e.q,e.wall)
    elseif n=="FACADE" then splinter(t,a,e.hot)
    elseif n=="ENDEAVOR" then cleave(t,a)
    elseif n=="COVET" then
      if b then
        -- Pinch out the gold glint on the holder. Nothing changes hands.
        local r=(b.hurtRadius+6)*(1-out(t*.93))
        for i=0,1 do
          local h=i*pi+6*t
          arc(plum,lilac,a,r,r*.87,h,2.5,3)
          pearl(cos(h)*r,sin(h)*r*.87,2.35*a,ink,gold,a)
        end
      else
        rays(lilac,a,15,5,out(t),.42)
        glint(0,0,9*(1-out(t)),a)
      end
    elseif n=="SPIT_UP" then burst(t,a,e)
    else chargePulse(e,t,a) end
  end)
end

local function follow(e,b)
  e.target,e.battler=b,b.battler
  return e
end
function M.attach(s,name,spawn)
  local w=s.world
  w.onStockChanged=function(a,c,before,after)
    if not s.vfx.enabled then return end
    local n=name(c.key)
    local e=follow(spawn(s,"reserve",n,a.x,a.y,after>0 and .32 or .56),a)
    e.count,e.time=max(before,after),w.time
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,ok)
    if status then status(a,b,r,c,ok) end
    if ok and c and name(c.key)=="COVET" and (b.battler.item or 0)>0 and s.vfx.enabled then
      follow(spawn(s,"reserve","COVET",b.x,b.y,.39),b)
    end
  end
  w.onWallStagger=function(b,slide)
    if name(slide.key)~="FRUSTRATION" or not s.vfx.enabled then return end
    local e=spawn(s,"reserve","FRUSTRATION",b.x+b.hurtX+slide.dx*b.r,b.y+b.hurtY+slide.dy*b.r,.23)
    e.angle,e.q,e.wall=angle(slide),.42,true
    s.vfx:addTrauma(.24,slide.dx,slide.dy,2)
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,why,b,connected,obstacle)
    if ended then ended(a,p,r,why,b,connected,obstacle) end
    if connected or why=="clash" or name(p.key)~="SPIT_UP" or not s.vfx.enabled then return end
    local x,y=emitters.projectilePosition(w,p,S.config(r),S)
    local e=spawn(s,"reserve","SPIT_UP",x,y,.25)
    e.count,e.miss=p.attack.stockCount or 1,true
  end
end
function M.hit(s,n,b,c,spawn)
  local e=spawn(s,"reserve",n,b.x+b.hurtX,b.y+b.hurtY,n=="SPIT_UP" and .38 or .29)
  e.angle=angle(c)
  if n=="RETURN" or n=="FRUSTRATION" or n=="FACADE" then
    e.q=.5
    for _,a in ipairs(s.world.actors) do
      if a.attack==c then
        if n=="FACADE" then e.hot=not not boosted(a) else e.q=bond(a,n) end
        break
      end
    end
  elseif n=="SPIT_UP" then
    e.count=c.stockCount or 1
    if e.count==3 then s.vfx:addTrauma(.26,c.dx,c.dy,2) end
  end
  return true
end
return M
