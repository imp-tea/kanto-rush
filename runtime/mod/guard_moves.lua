-- The quiet part of each stance reads the actual status, including stolen
-- screens and partially spent Barriers. Only impacts leave a short echo.
local moves,A=...
local M={}
local g=love.graphics
local sin,cos,pi,min,max=math.sin,math.cos,math.pi,math.min,math.max
local unit,out,layer,tint=A.unit,A.out,A.layer,A.tint
local stroke,arc,glint,oval,rays=A.stroke,A.arc,A.glint,A.oval,A.rays
local white={1,1,1}
local green,mint={.02,.56,.38},{.59,1,.76}
local blue,ice={.14,.44,.78},{.62,.96,1}
local copper,fire={.7,.16,.12},{1,.61,.17}
local plum,violet={.47,.18,.69},{.93,.73,1}
local ruby,rose={.78,.19,.42},{1,.67,.79}
local amber,gold={.97,.52,.09},{1,.94,.55}
local teal,pearl={.07,.59,.6},{.81,1,.86}
local guards={
  {"PROTECT","protect",1,green,mint},
  {"DETECT","detect",1,amber,gold},
  {"COUNTER","counter_ready",2,copper,fire},
  {"MIRROR_COAT","mirror_coat",1,plum,violet},
  {"BARRIER","barrier",7,blue,ice},
  {"REFLECT","reflect",7,ruby,rose},
  {"LIGHT_SCREEN","light_screen",7,blue,ice},
  {"SAFEGUARD","safeguard",7,teal,pearl},
}
local style={}
for _,row in ipairs(guards) do style[row[1]]=row end
local function profile(key)
  local r=moves[key]
  if r then return style[(r.borrowedFrom or key):match(':MOVE_(.+)$')] end
end
function M.replaces(key) return profile(key)~=nil end

local function shine(x,y,color,a,r)
  oval(color,.3*a,x,y,r*.88,r*.88)
  glint(x,y,r,a)
end
local function glintLine(dark,light,a,x,y,ex,ey,w)
  stroke(dark,light,white,a,w,x,y,(x+ex)*.5,(y+ey)*.5,ex,ey)
end

-- Readiness animates toward u=1 during the cast. Flares die out with k.
local draw={}
function draw.PROTECT(r,u,k,a,time)
  local d=(r+4)*(.65+.35*out(u))+2*k
  local sweep=1.50*out(u)
  oval(green,.11*a,0,0,d,d)
  for side=0,1 do
    local angle=side*pi+.16
    arc(green,mint,a,d,d,angle+sweep,sweep*2,2.4+1.8*k)
    arc(mint,white,.78*a,d-1,d-1,angle+.67*sweep,1.23*sweep,1.6)
    local th=angle+.7*sin(5*time)
    shine(cos(th)*d,sin(th)*d,mint,a,2.2+2*k)
  end
end

function draw.DETECT(r,u,k,a,time)
  local y=-r*.66
  local d=r+3+4*k
  for side=-1,1,2 do
    local x=side*(d+9*(1-u))
    local w=(4+k*6)*side
    glintLine(amber,gold,a,x-w,y+side,x+w,y-side,1.4+k)
    shine(x,y,gold,a,2.4+2.8*k+sin(8*time)*.55)
  end
  if k>0 then
    glintLine(amber,gold,k,-d*1.55,y+2,d*1.55,y-2,1.25)
  end
end

function draw.COUNTER(r,u,k,a,time)
  -- Heat is pressed down to either side of the stance, then kicked up
  -- along the rush vector when a real physical hit trips the counter.
  for side=-1,1,2 do
    local d=r+3+6*(1-u)
    local y=r*.64
    local h=8+6*k+1.3*sin(time*9)
    stroke(copper,fire,white,a,2.6+k,side*(d+2),y-h,side*d,y+2,side*4,y)
    glintLine(copper,fire,a*.84,side*(d+3),y+2,side*(d+6),y-h*.42,1.5)
    if k>0 then shine(side*(d-2),y-1,fire,k,4) end
  end
end

function draw.MIRROR_COAT(r,u,k,a,time)
  local d=(r+3)*(.7+.3*u)
  g.push();g.rotate(.39)
  for side=-1,1,2 do
    local y=side*sin(time*5)*d*.64
    local x=side*(d-y*y/(2.8*d))
    stroke(plum,violet,white,a,2.6,side*d*.5,-d,side*d*1.53,0,side*d*.5,d)
    shine(x,y,violet,a,3+2*k)
    if k>0 then
      local xx=side*d*(1-k)
      glintLine(plum,violet,k,xx,-d*.9,xx,d*.9,3*k)
    end
  end
  g.pop()
end

function draw.BARRIER(r,u,k,a,time,status)
  -- The two separate edges are the two hits left on the barrier.
  for i=1,(status and status.layers or 2) do
    local d=r+2+3*(i-1)+k*i
    local h=(r+3*i)*unit(u*1.65-.58*(i-1))
    for side=-1,1,2 do
      local x=side*d
      stroke(blue,ice,white,a*(.68+.32*k),1.9+k,x*.62,-h,x*1.46,0,x*.62,h)
      if k>0 then shine(x,-h*k,ice,k,3.4) end
    end
  end
end

function draw.REFLECT(r,u,k,a,time)
  -- Short oblique facets meet in the middle. Keep the center transparent.
  local d=r+5
  for side=-1,1,2 do
    local x=side*(d+7*(1-u))
    local inset=side*6
    local h=(r+3)*out(u)
    tint(ruby,a*(.12+.18*k))
    g.polygon("fill",x,0,x-inset,-h,x-2*inset,0,x-inset,h)
    for sign=-1,1,2 do
      glintLine(ruby,rose,a*.86,x-inset,sign*h,x,-sign,2.3+k)
    end
    local v=sin(time*3+side)*.92
    shine(x-inset*math.abs(v),v*h,rose,a,1.8+3*k)
  end
end

function draw.LIGHT_SCREEN(r,u,k,a,time)
  -- Narrow, ascending bands of refracted light.
  local y=r*.83
  local h=(r*1.95+3)*u
  local scan=(u*.1+.68*(1-k)+time*.83)%1
  local line=y-h*scan
  local intensity=sin(pi*scan)*a
  local width=r+3
  tint(ice,(.05+.08*k)*intensity)
  g.polygon("fill",-width,line,width,line,width-2,line+5,-width-2,line+5)
  glintLine(blue,ice,intensity*(.27+.58*k),-width,line,width,line,1.5)
  for side=-1,1,2 do
    local d=side*width
    tint(blue,a*(.14+.11*k))
    g.polygon("fill",d-3,y,d+3,y,d+6,y-h,d,y-h)
    glintLine(blue,ice,a,d,y,d+3,y-h,2.2+k)
    for j=1,2 do
      local v=(time*.74+j*.5+side*.18)%1
      local x=d+3*v-6+j*4
      glintLine(blue,ice,a*sin(pi*v),x,y-h*v+4,x+1,y-h*v-4,1.5)
    end
    if k>0 then shine(d+3,y-h,ice,k,3.9) end
  end
end

function draw.SAFEGUARD(r,u,k,a,time)
  for side=-1,1,2 do
    local x=side*(r+5)
    local h=r*.98
    for i=1,3 do
      local v=(time*.68+i*.333+side*.14)%1
      local y=h*(1-2*v)
      local px=x+side*2*sin(v*pi*2)
      local alpha=a*sin(pi*v)
      oval(teal,alpha,px,y,1.7+k,1.7+k)
      shine(px,y,pearl,alpha,2.9+k)
    end
    if k>0 or u<1 then
      local y=h*(1-2*u)
      stroke(teal,pearl,white,a,2.7,x*.67,h,x*1.34,0,x*.75,y)
    end
  end
end

local function stance(add,a,style,u,status)
  if u<=0 then return end
  local age=status and style[3]-status.remaining or 0
  local k=status and unit(1-age/.34)^2 or 0
  local fade=status and unit(status.remaining/.21) or u
  local r=max(9,min(16,a.hurtRadius+1))
  layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function()
    draw[style[1]](r,u,k,fade,age,status)
  end)
end

-- A glancing impact at the point facing the attacker. Echoes stay at the
-- contact point even if the user dodges away or rushes through it.
local function paintEcho(e)
  local t=e.age/e.life
  local v=out(t)
  local a=1-t
  local dark,light=e.style[4],e.style[5]
  g.rotate(e.angle)
  if e.reply then
    rays(light,a,19,7,v,.2)
    glint(0,0,5*a,a)
  elseif e.style[1]=="DETECT" then
    for i=-1,1 do
      glintLine(amber,gold,a,-10+i*7,-8+5*v,-6+i*7,13*v,1.9*a)
    end
  elseif e.style[1]=="COUNTER" then
    for i=-1,1 do
      local x=14*v
      glintLine(copper,fire,a,x-18,i*7,x+4,i*5,2.2*a)
    end
  else
    g.translate(e.r,0)
    if not e.shatter then
      local d=6+v*9
      stroke(dark,light,white,a,4*a,-4,-d,5+7*v,0,-4,d)
    end
    local n=e.shatter and 7 or 4
    for i=1,n do
      local th=(i-(n+1)*.5)*.74
      local d=v*(11+4*cos(i*2))
      local x,y=cos(th)*d,sin(th)*d
      glintLine(dark,light,a,x*.4,y*.4,x,y,(e.shatter and 3.8 or 2.5)*a)
    end
    shine(0,0,light,a,6*a)
  end
end

-- Return bolt launched by Mirror Coat. A thin silver core has a lavender
-- edge that stays visible on both pale and dark ground.
function M.shot(p,x,y)
  if not p.attack.reflectedHP or profile(p.key)~=style.MIRROR_COAT then return false end
  g.push("all")
  g.translate(x,y);g.rotate(math.atan2(p.dy,p.dx))
  g.setLineStyle("rough")
  local tail=8+min(11,p.distance or 0)
  glintLine(plum,violet,1,-tail,0,6,0,4.3)
  for side=-1,1,2 do
    local y=side*(5+sin(26*p.age))
    stroke(plum,violet,nil,.82,1.65,-tail-3,y*.62,-6,y,4,0)
  end
  shine(1,0,violet,1,4)
  g.pop()
  return true
end

function M.attach(s)
  local w=s.world
  local function echo(a,n,angle,shatter,reply)
    if not s.vfx.enabled then return end
    local list=s.vfx.guard
    -- Streams can touch a protected target every tick. One glint for a
    -- short cluster keeps the edge from turning into a solid white mass.
    for i=#list,1,-1 do
      local prev=list[i]
      if prev.age<.09 and prev.owner==a and prev.style==style[n] and prev.reply==reply then return end
    end
    list[#list+1]={owner=a,style=style[n],angle=angle,shatter=shatter,reply=reply,
      x=a.x+a.hurtX,y=a.y+a.hurtY,r=max(9,min(16,a.hurtRadius+1))+4,
      life=shatter and .32 or .24,age=0}
  end
  local function guard(b,a,n,shatter)
    if not style[n] then return end
    local angle=type(a)=="table" and a.x and math.atan2(a.y-b.y,a.x-b.x) or 0
    echo(b,n,angle,shatter)
  end
  local previous=w.onGuardTrigger
  w.onGuardTrigger=function(b,a,n,c)
    if previous then previous(b,a,n,c) end
    guard(b,a,n)
  end
  local spawn=w.onProjectileSpawned
  w.onProjectileSpawned=function(a,c,r,p)
    if spawn then spawn(a,c,r,p) end
    if c.reflectedHP and profile(c.key)==style.MIRROR_COAT then
      echo(a,"MIRROR_COAT",math.atan2(p.dy,p.dx))
    end
  end
  -- Screech can shatter Reflect without dealing damage.
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,ok)
    local reflect=b.statuses.reflect
    if status then status(a,b,r,c,ok) end
    if ok and reflect and not b.statuses.reflect then guard(b,a,"REFLECT",true) end
  end
  local after=w.afterHit
  w.afterHit=function(a,b,r,c,amount,shot)
    local st=b.statuses
    local barrier=st.barrier
    local layers=barrier and (barrier.layers or 2)
    local reflect,screen=st.reflect,st.light_screen
    local physicalPulse=reflect and (reflect.pulse or 0)
    local specialPulse=screen and (screen.pulse or 0)
    local rush=b.counterRush
    if after then after(a,b,r,c,amount,shot) end
    if amount<=0 then return end
    if barrier and barrier.layers and barrier.layers<layers then guard(b,a,"BARRIER",true) end
    if reflect and (not st.reflect or (reflect.pulse or 0)>physicalPulse) then
      guard(b,a,"REFLECT",not st.reflect)
    end
    if screen and (not st.light_screen or (screen.pulse or 0)>specialPulse) then
      guard(b,a,"LIGHT_SCREEN",not st.light_screen)
    end
    if b.counterRush and b.counterRush~=rush then guard(b,a,"COUNTER") end
    local reply=c.reflectedHP and profile(c.key)
    if reply then
      echo(b,reply[1],math.atan2(c.dy,c.dx),false,true)
    end
  end
end

function M.collect(s,add,visible)
  for _,a in ipairs(s.world.actors) do
    if a.hp>0 and visible(a) then
      local c=a.attack
      local winding=c and not c.released and c.age>=0 and profile(c.key)
      if winding then stance(add,a,winding,unit(c.age/max(.001,c.release))) end
      for _,guard in ipairs(guards) do
        local status=a.statuses[guard[2]]
        if status and guard~=winding then stance(add,a,guard,1,status) end
      end
      local rush=a.counterRush
      if rush then
        layer(add,a.x+a.hurtX,a.y+a.hurtY,true,function()
          g.rotate(math.atan2(rush.dy,rush.dx))
          local length=7+min(20,rush.elapsed*250)
          for side=-1,1,2 do
            stroke(copper,fire,white,.94,2.8,-length,side*6,-8,side*13,7,side*7)
          end
        end)
      end
    end
  end
  for _,e in ipairs(s.vfx.guard) do
    layer(add,e.x,e.y,false,function() paintEcho(e) end)
  end
end
return M
