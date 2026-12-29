-- Lightweight status tells. A release blooms at the caster or travels
-- with the real projectile. Only an admitted status plays a reaction.
local moves,A,S=...
local M={}
local g=love.graphics
local pi,cos,sin,min,max,abs=math.pi,math.cos,math.sin,math.min,math.max,math.abs
local tau=2*pi
local layer,unit,out,tint=A.layer,A.unit,A.out,A.tint
local arc,stroke,glint,oval=A.arc,A.stroke,A.glint,A.oval
local white={1,1,1}
local wine,rose,blush={.63,.075,.29},{1,.32,.52},{1,.83,.86}
local amber,honey,cream={.73,.21,.08},{1,.73,.15},{1,1,.78}
local dusk,iris,lavender={.23,.16,.47},{.62,.42,.94},{.92,.81,1}
local jade,mint={.14,.56,.4},{.76,1,.66}
local smoke,ash,pearl={.16,.12,.23},{.34,.31,.43},{.76,.79,.89}
local times={ATTRACT=.23,CHARM=.54,LOVELY_KISS=.62,SWEET_KISS=.46,
  SWAGGER=.31,SWEET_SCENT=.35,SMOKESCREEN=.29,FLASH=.38}
local function name(key)
  local r=moves[key]
  return r and (r.borrowedFrom or key):match(':MOVE_(.+)$')
end
function M.replaces(key) return times[name(key)] end
local function pulse(v) return sin(pi*unit(v)) end
local function spark(x,y,d,col,a)
  oval(col,a*.25,x,y,d,d)
  oval(col,a,x,y,.53*d,.53*d)
  glint(x,y,d*1.35,a)
end

-- A thin turning fleck. Its apparent width changes as it drifts down.
local function petal(x,y,dir,size,a,dark,light)
  if size<.5 then return end
  g.push();g.translate(x,y);g.rotate(dir)
  local h=size*(.24+.24*abs(sin(dir*2)))
  tint(dark,a)
  g.polygon("fill",-size,0,0,-h,size,0,size*.2,h)
  tint(light,a)
  g.polygon("fill",-size,0,0,-h,size,0)
  g.pop()
end
local function puff(x,y,r,a)
  if r<.55 then return end
  oval(smoke,.58*a,x,y,r+1,r+.8)
  oval(ash,.78*a,x,y-.5,r,r*.9)
  oval(smoke,.6*a,x+.2*r,y+.2*r,.72*r,.58*r)
  oval(pearl,.55*a,x-.25*r,y-.62*r,.44*r,.2*r)
end
local function bubble(x,y,r,a)
  if r<.6 then return end
  oval(wine,.55*a,x,y,r+.65,r+.65)
  oval(rose,.84*a,x,y,r,r)
  oval(blush,a,x-r*.3,y-r*.4,r*.5,r*.35)
end

function M.pose(c)
  local u=unit(c.age/max(.001,c.release))
  local t=max(0,c.age-c.release)
  local n=name(c.key)
  if n=="CHARM" then return 2*sin(tau*u),-2*pulse(u)-2*pulse(t/.29) end
  if n=="FLASH" then return 0,u*(1-out(12*t))-3*pulse(t/.19) end
  local lean=(n=="SWAGGER" and 3 or n=="SMOKESCREEN" and -2 or 1.5)*pulse(t/.2)
  return c.dx*lean,c.dy*lean-1.6*pulse(u)
end

local function gather(n,r,u,angle)
  if n=="FLASH" then
    for i=0,3 do
      local th=i*pi*.5+.4
      local d=r+16-14*out(u)
      spark(d*cos(th),d*sin(th),4*u,honey,u)
    end
  elseif n=="SWAGGER" then
    for side=-1,1,2 do
      local d=side*(r+2)
      stroke(wine,rose,cream,u,2*u,d*.55,6,d*1.5,0,d,-14*u)
    end
  elseif n=="ATTRACT" or n=="SMOKESCREEN" or n=="SWEET_SCENT" then
    local x,y=r*cos(angle),r*sin(angle)
    if n=="SMOKESCREEN" then puff(x,y,4*u,u)
    elseif n=="ATTRACT" then spark(x,y,5*u,rose,u)
    else
      for i=1,4 do
        local th=i*pi*.5+u*3
        petal(x+6*cos(th),y+6*sin(th),th,3*u,u,jade,mint)
      end
    end
  else
    for i=1,4 do
      local th=i*pi*.5+u*3
      local x,y=(r+2)*cos(th),(r+2)*sin(th)
      if n=="LOVELY_KISS" then petal(x,y,th,3*u,u,iris,lavender)
      elseif n=="SWEET_KISS" then bubble(x,y,2*u,u)
      else
        arc(wine,blush,u,r+2,r+2,th,.68*u,1.8)
        spark(x,y,3.5*u,honey,u)
      end
    end
  end
end

-- Two very different silhouettes travelling along the actual shot vector.
function M.shot(s,p,x,y,progress)
  local n=name(p.key)
  if n~="ATTRACT" and n~="SMOKESCREEN" then return false end
  g.push("all");g.translate(x,y);g.setLineStyle("rough")
  g.rotate(math.atan2(p.dy,p.dx))
  local length=min(p.distance,20)
  if n=="ATTRACT" then
    local wave=sin(p.age*23)
    for side=-1,1,2 do
      stroke(wine,rose,blush,.88,2.1,-length,side*4*wave,-length*.45,-side*(6-2*wave),1,0)
    end
    oval(wine,.9,0,0,5,3.8)
    oval(rose,1,.5,-.5,4.5,3)
    spark(1,-.5,3+wave,blush,1)
  else
    for i=6,0,-1 do
      local t=i/6
      local th=p.age*13+i*3.7
      puff(-length*t,3*sin(th)*t,5-t*2+sin(th),1-.75*t)
    end
  end
  g.pop()
  return true
end

local cast,hit={},{}
function cast.ATTRACT(e,t)
  g.rotate(e.angle)
  for side=-1,1,2 do spark(7+out(t)*8,side*8*t,3*(1-t),rose,1-t) end
end
function hit.ATTRACT(r,t)
  local d=r+7-5*out(t)
  for i=0,1 do
    local h=pi*i+t*4
    arc(wine,blush,1-t,d,d*.77,h,1.8,2.5)
    spark(cos(h)*d,sin(h)*d*.77,3.8*(1-t),rose,1-t)
  end
end
function cast.SMOKESCREEN(e,t)
  for i=0,3 do
    local th=e.angle+.32*sin(i*4)
    puff(14*cos(th)+sin(i)*6*t,14*sin(th)-t*9,2+4*t,.72*(1-t))
  end
end
local function scatter(r,t)
  for i=1,6 do
    local th=tau*i/6+.3
    local d=(r+3*sin(i*4))*out(.05+t*2.4)
    puff(d*cos(th),d*.72*sin(th)-8*t,2+3.25*pulse(t),.81*(1-t))
  end
end
function hit.SMOKESCREEN(r,t) scatter(r+7,t) end

-- Area fronts check the same ground-space occlusion as contact.
function cast.CHARM(e,t,cover)
  local d=6+(e.range-6)*out(t*1.55)
  for i=0,7 do
    local th=t*1.05+tau*i/8
    local x,y=d*cos(th),d*sin(th)
    local k=1-t*t
    if not cover(x,y) then
      arc(wine,cream,k,d,d,th,.55,3.1*k)
      spark(x,y,3.6*k,rose,k)
      spark(x*.81,y*.81,2.1*k,rose,k)
    end
  end
end
function hit.CHARM(r,t)
  for i=1,5 do
    local x=sin(i*5)*(r+5)
    local y=-(r+5)+t*(r*2+6)+3*cos(i*3)
    local k=pulse(t)
    oval(amber,k,x,y,1.6*k,2*k)
    spark(x,y,3.3*k,honey,k)
  end
end
function cast.LOVELY_KISS(e,t,cover)
  for i=0,12 do
    local u=unit(1.4*t-.13*(i%3))
    local d=6+(e.range-6)*out(u*1.35)
    local th=2.4*i+.9*u
    local x,y=d*cos(th),d*sin(th)
    if not cover(x,y) then
      local k=pulse(u)
      if i%3==0 then
        arc(dusk,lavender,k,d,d,th,.62,2.4*k)
        spark(x,y,4.8*k,iris,k)
      else
        local fall=6*u*u
        petal(x,y+fall,th+4*u,k*5.3,1-u*u,dusk,lavender)
        oval(iris,k,x-2,y+3+fall,1.4,1.4)
      end
    end
  end
end
function hit.LOVELY_KISS(r,t)
  for i=0,1 do
    local th=pi*i-3*t
    g.push();g.translate(0,-r+2*r*t)
    arc(dusk,lavender,1-t,r+4,6,th,-2.45,2.8)
    spark((r+4)*cos(th),6*sin(th),3*(1-t),iris,1-t)
    g.pop()
  end
end
function cast.SWEET_KISS(e,t,cover)
  for i=1,10 do
    local u=unit(t*1.27-.1*(i%3))
    local d=5+(e.range-5)*out(u*1.4)
    local th=i*tau/10-.37*u
    local x,y=d*cos(th),d*sin(th)
    if not cover(x,y) then
      bubble(x,y,(2+sin(i*4))*pulse(u*1.25),1-u*u)
      glint(x,y,4*pulse((u-.55)*2.25),1-u*u)
    end
  end
end
function hit.SWEET_KISS(r,t)
  for i=0,4 do
    local th=i*tau/5+t*pi
    local d=r+8-5*t
    bubble(d*cos(th),d*.79*sin(th),2.6*(1-t),1-t)
    glint(d*cos(th),d*.79*sin(th),3*pulse(t),1-t)
  end
end
function cast.SWAGGER(e,t)
  g.rotate(e.angle)
  local d=e.range*out(t*2)
  for side=-1,1,2 do
    local y=side*(10-7*out(t))
    stroke(wine,honey,cream,1-t,3,d*t,y,d*.69,y*2,d,0)
  end
end
function hit.SWAGGER(r,t)
  for side=-1,1,2 do
    local x=side*(r+3)
    local y=r-2*r*out(t)
    stroke(wine,rose,honey,1-t,3.8,x*.6,y+11,x*1.56,y+2,x,y-7)
    spark(x,y-6,3*(1-t),honey,1-t)
    petal(x+side*6,-2*r*t,side*.42-pi*.5,4*pulse(t),1-t*t,wine,honey)
  end
end
function cast.FLASH(e,t)
  local k=1-out(t*1.4)
  oval(honey,.22*k,0,0,28,18)
  oval(cream,.76*k,0,0,58*(1-t),1.8)
  oval(white,.69*k,0,0,1.3,22*(1-t))
  A.rays(honey,1-t,35,10,out(t),.18)
end
function hit.FLASH(r,t)
  for i=0,4 do
    local th=i*tau/5-.5
    local d=r+4+6*out(t)
    spark(d*cos(th),d*sin(th),4*(1-t),honey,1-t)
  end
end

-- The scent attaches to the placed patch, even if a closer locked target or
-- an obstruction shortened the cast. Only the short opening plume travels.
function cast.SWEET_SCENT(e,t,cover,w)
  for _,f in ipairs(w.combatZones or {}) do
    if f.cast==e.cast then
      local d=math.sqrt((f.x-e.x)^2+(f.y-e.y)^2)
      g.rotate(e.angle)
      for i=1,7 do
        local u=unit(t*1.65-i*.085)
        local k=pulse(u)
        local x,y=d*u*(1.4-.4*u),sin(8*i+u*4)*7*k
        oval(rose,.24*k,x,y,5*k,3*k)
        petal(x,y,2*i+u*6,5*k,k,wine,blush)
      end
      break
    end
  end
end
local function scent(w,f,add)
  local x,y=f.x,f.y-f.emitterY
  local t,r=f.age,f.radius
  local floor=add(x,y,function(px,py)
    local cover=S.coverQuery(w,f.x,f.y,r,-f.emitterY)
    local fade=unit(t*8)*unit((f.duration-t)*3)
    local bloom=out(t*3.5)
    g.translate(px,py)
    for i=1,36 do
      local th=tau*i/36+.21*t
      local dx,dy=r*cos(th),r*sin(th)
      if not cover(dx,dy) then
        local k=.62+.28*sin(i*tau/9+t*3)
        if i%9==0 then arc(jade,mint,.75*fade,r,r,th,.48,1.6) end
        oval(jade,k*fade,dx,dy,1.3,1.1)
        oval(mint,k*fade,dx,dy-.75,1,.9)
      end
    end
    for i=1,18 do
      local th=2.4*i+t*.45
      local d=r*(.1+.83*bloom)*math.sqrt(i/18)
      local dx,dy=d*cos(th),d*sin(th)
      if not cover(dx,dy) then
        local u=(i*.327+t*.63)%1
        local k=pulse(u)*fade
        local green=i%3==0
        petal(dx,dy-7*u,th+t*4,(5-1.2*bloom)*k,k,green and jade or wine,green and mint or blush)
      end
    end
  end,-math.huge)
  floor.kind='combat_ground';floor.fixedPriority,floor.priority,floor.subpriority=true,2,math.huge
end

function M.attach(s)
  local w=s.world
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local n=name(c.key)
    if not cast[n] or not s.vfx.enabled then return end
    local t=S.config(r)
    local x,y=a.x+a.emitterX,a.y+a.emitterY
    local d=t.range
    if n=="SWAGGER" then d=d*(S.wallTime(w,x,y,c.dx*d,c.dy*d,0,-a.emitterY) or 1) end
    local list=s.vfx.allure
    list[#list+1]={name=n,cast=c,age=0,life=times[n],x=x,y=y,angle=A.angle(c),
      range=d,offset=-a.emitterY,area=t.kind=="area"}
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
    if status then status(a,b,r,c,applied) end
    if not applied or not c or not s.vfx.enabled then return end
    local n=name(c.key)
    if not hit[n] then return end
    local list=s.vfx.allure
    list[#list+1]={name=n,target=b,battler=b.battler,age=0,life=n=="SMOKESCREEN" and .47 or .34}
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,victim,connected,obstacle)
    if ended then ended(a,p,r,reason,victim,connected,obstacle) end
    if connected or reason=="clash" or not s.vfx.enabled then return end
    local n=name(p.key)
    if n~="ATTRACT" and n~="SMOKESCREEN" then return end
    local list=s.vfx.allure
    list[#list+1]={name=n,spent=true,age=0,life=.24,x=p.x,y=p.y}
  end
end
local function radius(a) return max(8,min(15,a.hurtRadius+1)) end
-- A spent wisp separates and dims during the actual startup penalty.
-- Stored Hydro Pump charge counts up from a negative age instead.
local function hesitation(a,c)
  local delay=c and c.qStartupModifiers and c.qStartupModifiers['q:attract']
  if delay and c.age<delay then return unit(c.age/delay) end
  local charge=a.chargingHydro
  if charge and charge.qStartupDelay and charge.age<0 then
    return unit(1+charge.age/charge.qStartupDelay)
  end
end
function M.collect(s,add,visible)
  local w=s.world
  for _,f in ipairs(w.combatZones or {}) do
    if f.kind=="scent_patch" then scent(w,f,add) end
  end
  for _,a in ipairs(w.actors) do
    if a.hp>0 and visible(a) then
      local c=a.attack
      local n=c and not c.released and c.age>=0 and name(c.key)
      if times[n] then
        layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function()
          gather(n,radius(a),unit(c.age/max(.001,c.release)),A.angle(c))
        end)
      end
      local attraction=a.statuses.q_attract
      local spent=hesitation(a,c)
      local scented=a.statuses.scented
      if attraction or spent or scented then
        layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function()
          local r=radius(a)+4
          if attraction or spent then
            local t=w.time*4
            local x,y=5*cos(t),-r+sin(t)*2
            if attraction then
              spark(x,y,3.2,rose,unit(5*attraction.remaining))
            else
              for side=-1,1,2 do
                spark(x+side*8*out(spent),y-5*spent,3*(1-spent*spent),rose,1-spent*spent)
              end
            end
          end
          if scented then
            local u=(w.time*1.4)%1
            petal(-r,-13*u,w.time*4,3*pulse(u),pulse(u),jade,mint)
          end
        end)
      end
    end
  end
  for _,e in ipairs(s.vfx.allure) do
    local t=unit(e.age/e.life)
    local a=e.target
    if e.spent then
      layer(add,e.x,e.y,false,function()
        if e.name=="SMOKESCREEN" then scatter(6,t)
        else
          for i=1,4 do
            local d=10*out(t)
            spark(cos(2.4*i)*d,sin(2.4*i)*d,3*(1-t),rose,1-t)
          end
        end
      end)
    elseif not a then
      layer(add,e.x,e.y,false,function()
        local cover=e.area and S.coverQuery(w,e.x,e.y,e.range,e.offset)
        cast[e.name](e,t,cover,w)
      end)
    elseif a.hp>0 and a.battler==e.battler and visible(a) then
      layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function() hit[e.name](radius(a),t) end)
    end
  end
end
return M
