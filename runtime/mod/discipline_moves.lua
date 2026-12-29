-- Compact tells for techniques that change the user's own body. Only the
-- tell follows the caster when Snatch redirects a successful release.
local moves,A=...
local M={}
local g=love.graphics
local sin,cos,pi,min,max,abs=math.sin,math.cos,math.pi,math.min,math.max,math.abs
local unit,out,layer,tint=A.unit,A.out,A.layer,A.tint
local glint,stroke,oval,arc=A.glint,A.stroke,A.oval,A.arc
local white={1,1,1}
local iron={.18,.29,.45}
local steel={.47,.72,.89}
local ice={.84,.96,1}
local copper={.63,.26,.09}
local amber={1,.64,.17}
local cream={1,.95,.69}
local dusk={.29,.18,.58}
local violet={.63,.47,.98}
local lilac={.89,.79,1}
local rose={.84,.23,.5}
local pink={1,.69,.8}
local teal={.02,.57,.58}
local mint={.58,1,.88}
local scarlet={.79,.12,.13}
local flame={1,.39,.12}
local life={HARDEN=.49,DEFENSE_CURL=.54,AMNESIA=.74,MEDITATE=.61,
  SHARPEN=.49,RAGE=.54,MINIMIZE=.42,TELEPORT=.39}
local paint={}
local function name(key)
  local r=moves[key]
  if r then return (r.borrowedFrom or key):match(':MOVE_(.+)$') end
end
function M.replaces(key) return life[name(key)] end
local function pulse(v) return sin(pi*unit(v)) end
local function spark(color,x,y,d,a)
  oval(color,a*.4,x,y,d*.84,d*.84)
  glint(x,y,d,a)
end

-- A straight glint needs only two facets, even in a cluster of sparks.
local function streak(shade,face,a,w,x,y,bx,by)
  local dx,dy=bx-x,by-y
  local l=(dx*dx+dy*dy)^.5
  if a<=0 or l<.5 or w<.2 then return end
  local mx,my=(bx+x)*.5,(by+y)*.5
  local nx,ny=dy*w/l,-dx*w/l
  tint(shade,a)
  g.polygon("fill",x,y,mx+nx,my+ny,bx,by,mx-nx,my-ny)
  tint(face,a)
  g.polygon("fill",x,y,mx+nx*.61,my+ny*.61,bx,by,mx-nx*.61,my-ny*.61)
  tint(white,a*.87)
  g.setLineWidth(1)
  g.line(x,y,bx,by)
end

function M.pose(c)
  local n=name(c.key)
  local u=unit(c.age/max(.001,c.release))
  local t=max(0,c.age-c.release)
  if n=="MEDITATE" or n=="AMNESIA" then return 0,-3*out(u)*(1-out(t/.3)) end
  if n=="DEFENSE_CURL" then return 1.5*sin(2*pi*u),2*u*(1-out(t/.2)) end
  if n=="RAGE" then return 1.3*sin(16*u)*u,2*u*(1-out(t/.08)) end
  if n=="SHARPEN" then return -c.dx*1.6*u*(1-out(t/.09)),0 end
  return 0,1.7*u*(1-out(t/.15))
end

-- Facets lock from the bottom up, then a single reflection travels across.
function paint.HARDEN(back,r,u,t)
  local a=unit(u*3)*(1-unit(t*1.25))
  if back then
    oval(iron,.45*a,0,0,r+3,r+2)
    for side=-1,1,2 do
      for i=-1,1 do
        local v=unit(u*2.2+.6*i-.16)
        local x=side*(r+1+6*(1-v)-3*abs(i))
        local y=i*r*.63
        local w=side*(4+v*2)
        local h=r*.46
        tint(iron,.86*a*v)
        g.polygon("fill",x-w,y-h,x,y-h*.7,x+side,y+h*.64,x-w,y+h)
        tint(i==1 and steel or ice,.78*a*v)
        g.polygon("fill",x-w,y-h,x,y-h*.7,x+side,y-h*.21,x-w,y+.33*h)
      end
    end
  elseif t>0 then
    local v=unit(t*1.4)
    local x=r*(2*v-1)
    local h=r*(.4+.62*pulse(v))
    tint(ice,pulse(v)*.55)
    g.polygon("fill",x-7,h,x-2,h,x+6,-h,x+1,-h)
    stroke(steel,ice,white,pulse(v),1.6,x,h,x+4,0,x+8,-h)
    spark(steel,x+6,-h*.7,5*pulse(v),pulse(v))
    for i=-1,1 do glint(r+i*2,8*i,4*pulse(t*2-i*.2-.45),1) end
  end
end

-- A broad rolling band folds back over its own tail and tucks underneath.
function paint.DEFENSE_CURL(back,r,u,t)
  local f=out(t*1.32)
  local a=unit(u*3)*(1-t*t)
  local th=-1.14+u*4.8+f*4.1
  local d=r+3+6*(1-u)-5*f
  if back then
    oval(copper,.28*a,0,2,d+4,d+4)
    arc(copper,amber,a,d+2,d+2,th-.2,4.4*u,6*a)
    arc(amber,cream,a,d+5,d+5,th-.2,3.4*u,2.2*a)
  else
    arc(copper,cream,a,d,d,th,1.45,4.8*a)
    arc(copper,amber,a,d+2,d+2,th-.76,.13,5*a)
    arc(copper,amber,a,d+2,d+2,th-1.07,.13,4*a)
    spark(amber,d*cos(th),d*sin(th),3*a,a)
    if t>0 then
      for side=-1,1,2 do
        local x=side*(r+8*f)
        local y=r*.85-3*pulse(t)
        oval(copper,.6*a,x,y,3*a,1)
        oval(cream,.93*a,x,y-1,2*a,1)
      end
    end
  end
end

-- Layers of soft haze drift apart in opposing directions, leaving pale
-- motes that rise briefly and then blink out at different heights.
function paint.AMNESIA(back,r,u,t)
  local a=unit(3*u)*(1-t)
  if back then
    oval(dusk,a*.2,0,-4,r+6,r+4)
    oval(violet,a*.35,0,-6,r+3,r)
  end
  for i=1,7 do
    if (i%3~=0)==back then
      local side=i%2==0 and -1 or 1
      local v=unit(t*1.45-(i%3)*.18)
      local x=side*((r+4)*(1-u*.55)+12*out(v))+4*sin(i*2+u*2)
      local y=-r*.32-9*cos(i*3.7)-u*6-16*v
      local w=(3+2*sin(i*3.7))*a
      oval(dusk,.53*a,x,y,w+2*a,2.7*a)
      oval(lilac,.79*a,x,y-1,w,1.9*a)
      oval(white,.86*a,x+side,y-1.5,w*.58,.85*a)
      glint(x+side*3,y-3,pulse(v)*4.3,pulse(v))
    end
  end
end

-- Two low, level currents meet under the fighter and a narrow column
-- rises behind it. The front of the sprite stays clear during the lift.
function paint.MEDITATE(back,r,u,t)
  local a=unit(3*u)*(1-t)
  local f=out(1.45*t)
  local y=r*.78
  if back then
    oval(rose,.25*a,0,y,19,4)
    oval(cream,.66*a,0,y,12,1.8)
    for i=-1,1 do
      local h=2*r*u+(18-abs(i)*9)*f
      local x=i*(6+f*6)
      streak(rose,pink,a,3.6*a,x,y,x,y-h)
      glint(x,y-h,4*pulse(t),a)
    end
  else
    for side=-1,1,2 do
      local x=side*(r*(1-u)+3+f*10)
      stroke(rose,pink,cream,a,2.3,x+side*18,y-4*f,x+side*9,y+3,x,y)
      spark(pink,x,y,4*a,a)
      if t>0 then
        for i=1,3 do
          local v=unit(t*1.5-i*.14)
          local px=side*(r+3+3*sin(3*i+v))
          local py=y-(19+i*4)*v
          oval(rose,pulse(v),px,py,1.45,1.45)
          oval(cream,pulse(v),px,py-1,1,1)
        end
      end
    end
  end
end

-- A steel edge catches light, with the sparks trailing the moving point.
function paint.SHARPEN(back,r,u,t,c)
  if back then return end
  local a=unit(3*u)*(1-t)
  local v=out(t*1.8)
  local d=r+3
  local x=d*(.62+.35*u)
  g.push()
  g.rotate(math.atan2(c.dy,c.dx))
  g.rotate(.49)
  stroke(iron,steel,white,a,2.5,x,d,x-1,0,x,-d)
  stroke(iron,ice,nil,.7*a,1.35,x+3,d*.67,x+3,-d*.16,x+3,-d*.85)
  local y=d*(1-u*.48-v*1.48)
  spark(ice,x,y,a*(2+5*pulse(t*1.8)),a)
  if t>0 then
    for i=1,5 do
      local q=unit(t*1.55-.1*i)
      local dx,dy=9+6*cos(i*5),11*sin(i*2)
      local px,py=x+out(q)*dx,d*(1-i*.38)+q*dy+5*q*q
      streak(copper,amber,pulse(q),1.25,px-dx*.56,py-dy*.56,px,py)
    end
  end
  g.pop()
end

-- A second, shorter flare only when an incoming attack adds a real stack.
function paint.RAGE(back,r,u,t,c)
  local a=unit(u*3)*(1-t*t)
  local f=out(t)
  local strength=c.stacks or 0
  if back then
    oval(scarlet,.43*a,0,2,r+5,r+2)
    oval(flame,.51*a,0,3,r+2,r)
  end
  for i=1,6 do
    if (i~=2 and i~=5)==back then
      local side=i<=3 and 1 or -1
      local x=side*(r+5*sin(i*2.2)+4*f)
      local y=r-3+2*sin(i*3)
      local h=(9+u*10+strength*2+4*sin(i*3.6))*(.77+.23*sin(i+12*u+9*t))
      stroke(scarlet,flame,cream,a,4*a,x-side*3,y-h*f,x+side*6,y-h*.5-h*f,x,y-h-h*f)
      oval(flame,a,x+side*3,y-h-5-h*f,1.3*a,1.8*a)
    end
  end
end

-- Tiny broken trails accelerate inwards until the body's new silhouette
-- catches them. The simulation owns the animation of the actual hitbox.
function paint.MINIMIZE(back,r,u,t)
  local a=unit(3*u)*(1-t*t)
  local f=out(t*1.7)
  if back then
    oval(teal,.27*a,0,0,r+8-5*f,r+8-5*f)
  else
    for i=1,9 do
      local th=i*2*pi/9+u*.27
      local d=r+5+9*(1-u)-5*f
      local x,y=d*cos(th),d*sin(th)
      local extra=(5+2*sin(i))*a
      local dx,dy=extra*cos(th),extra*sin(th)
      streak(teal,mint,a,1.45*a,x+dx,y+dy,x,y)
      oval(teal,a,x+dx*1.5,y+dy*1.5,1.1*a,1.1*a)
      glint(x,y,2.5*pulse(t*1.35),a)
    end
  end
end

-- A vertical fold pinches shut at the old spot, then opens at the new one.
local function column(r,u,t,arrival)
  local a=unit(u*2)*(1-t)
  local open=arrival and out(.73*u+1.3*t) or 1-out(.31*u+1.4*t)
  local width=(r+4)*open
  local height=(r+10)*(1-.36*open)
  local y=(arrival and 1 or -1)*10*t
  oval(dusk,a*.32,0,y,7+width,height)
  oval(violet,a*.51,0,y,4+width*.76,height*.83)
  streak(violet,lilac,a,4*a,0,y+height,0,y-height)
  for side=-1,1,2 do
    local x=side*width
    stroke(dusk,violet,lilac,a,4*a,x*.7,y+height*.86,x*1.31,y,x*.15,y-height)
    local v=unit(t*1.3)
    local d=side*(width+2+7*v)
    local py=y+side*height*(1-v*1.8)
    spark(lilac,d,py,4*a,a)
  end
  oval(lilac,a,0,y,(r+6)*a,1.15)
end
function paint.TELEPORT(back,r,u,t)
  if back then column(r,u,t,false) end
end

local function radius(a) return max(9,min(17,a.hurtRadius+2)) end
local function body(add,a,n,u,t,c)
  local r=radius(a)
  for i=1,2 do
    local back=i==1
    layer(add,a.x+a.hurtX,a.y+a.hurtY,back,function()
      paint[n](back,r,u,t,c)
    end)
  end
end

function M.attach(s)
  local w=s.world
  local function add(a,n,c)
    local list=s.vfx.discipline
    local e={target=a,battler=a.battler,name=n,age=0,life=life[n],cast=c}
    list[#list+1]=e
    return e
  end
  -- Capture the endpoints after Teleport has resolved collision. A blocked
  -- blink that never left the spot must not project a second column.
  local release=w.releaseRevision
  w.releaseRevision=function(a,c,r)
    local x,y=a.x,a.y
    local result=release and release(a,c,r)
    local n=name(c.key)
    if life[n] and s.vfx.enabled then
      if n=="TELEPORT" then
        if a.teleport then
          local e=add(a,n,c)
          e.ox,e.oy=x+a.hurtX,y+a.hurtY
          e.x,e.y=a.x+a.hurtX,a.y+a.hurtY
          e.delay=a.teleport.remaining
        end
      else
        add(a,n,c)
      end
    end
    return result
  end
  local hit=w.afterHit
  w.afterHit=function(a,b,r,c,amount,shot)
    local rage=b.statuses.rage
    local stacks=rage and rage.stacks
    local edge=c.sharpenTarget==b and a.statuses.sharpen
    if hit then hit(a,b,r,c,amount,shot) end
    if not s.vfx.enabled or amount<=0 then return end
    if stacks and rage.stacks>stacks then
      add(b,"RAGE",{stacks=rage.stacks}).life=.33
    end
    if edge and not a.statuses.sharpen then
      local e=add(b,"SHARPEN",c)
      e.edge=true;e.life=.26
    end
  end
end
function M.collect(s,add,visible)
  for _,a in ipairs(s.world.actors) do
    local c=a.attack
    if c and not c.released and c.age>=0 and a.hp>0 and visible(a) then
      local n=name(c.key)
      if life[n] then body(add,a,n,unit(c.age/max(.001,c.release)),0,c) end
    end
  end
  for _,e in ipairs(s.vfx.discipline) do
    local a=e.target
    local t=max(.001,unit(e.age/e.life))
    if a.battler==e.battler and e.name=="TELEPORT" then
      local r=radius(a)
      local depart=unit(e.age/.24)
      if depart<1 then
        layer(add,e.ox,e.oy,true,function() column(r,1,depart,false) end)
      end
      local intro=unit(e.age/e.delay)
      local arrival=unit((e.age-e.delay)/(e.life-e.delay))
      layer(add,e.x,e.y,true,function() column(r,intro,arrival,true) end)
    elseif a.battler==e.battler and a.hp>0 and visible(a) then
      if e.edge then
        layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function()
          local d=18*(1-t)
          stroke(iron,ice,white,1-t,2.4,-d,d*.7,0,0,d,-d*.7)
          spark(steel,5,-4,6*(1-t),1-t)
        end)
      else
        body(add,a,e.name,1,t,e.cast)
      end
    end
  end
end
return M
