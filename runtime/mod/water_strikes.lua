-- Water melee uses the same contact suppression as other close strikes.
-- Ranged Water attacks keep their native water renderer.
local K,moves,A=...
local S,g=K.sim,love.graphics
local pi,sin,cos,min,max=math.pi,math.sin,math.cos,math.min,math.max
local unit,out,stroke,arc,glint,oval=A.unit,A.out,A.stroke,A.arc,A.glint,A.oval
local navy={.08,.19,.38}
local blue={.1,.49,.94}
local aqua={.26,.93,1}
local white={1,1,1}
local ink={.17,.12,.28}
local pearl={.77,.78,1}
local violet={.42,.38,.76}
local function name(key)
  local r=moves[key]
  return r and (r.borrowedFrom or key):match(":MOVE_(.+)$")
end
local M={}
function M.replaces(key)
  local n=name(key)
  return n=="CRABHAMMER" or n=="CLAMP"
end
M.replacesContact=M.replaces
function M.shot() return false end
function M.attach(s)
  local w=s.world
  local clamps=setmetatable({},{__mode="k"})
  s.vfx.clamps=clamps
  local applied=w.afterStatus
  w.afterStatus=function(a,b,r,c,ok)
    if applied then applied(a,b,r,c,ok) end
    if ok and b.statuses.root and c and name(c.key)=="CLAMP" then
      clamps[b.statuses.root]=w.time
    end
  end
end
function M.pose(a)
  local c=a.attack
  local t=unit(c.age/c.release)
  local hit=unit(1-math.abs(c.age-c.release)/.14)
  local push=4*hit-3*sin(t*pi)
  local lift=name(c.key)=="CRABHAMMER" and 7*sin(t*pi)-3*hit or 2*sin(pi*t)
  return c.dx*push,c.dy*push-lift
end

local function hammer(c,r,dt)
  local f=unit(1+dt/.16)
  local a=unit(f*5)*unit(1-dt/.17)
  local x,y=c.dx*r,c.dy*r
  local fall=f*f
  local side=c.dx<0 and -1 or 1
  local height=28*(1-fall)
  local bend=side*min(18,r*.67)
  -- The leading edge moves from high above the claw to the foot plane.
  -- Two foam ridges lag behind, then collapse at the point of contact.
  local q=out(dt/.17)
  g.translate(x,y-height)
  local length=(1-q)*(9+22*fall)
  local d=bend*(1-q)
  stroke(navy,blue,aqua,a,7,-d,-length,-d*.05,-length*.96,0,0)
  stroke(blue,aqua,white,a,4.1,-d*.74,-length,-d*.05+side*5,-length*.79,1,0)
  stroke(blue,white,nil,a,2,-d-6*side,-length*.9,-side*5,-length*.7,-side*3,-1)
  arc(blue,white,a,7+3*f,4,.24+pi,pi+.42,4)
  for i=1,5 do
    local dy=i*4*(1-q)
    oval(i%2==0 and white or aqua,a,side*(6+4*sin(6*f+i*4)),-dy,1.4,2)
  end
  if dt>0 and not c.hadHit then
    arc(blue,white,a,6+10*q,4+2*q,pi*2,pi*2,2.6)
  end
end

-- Paired, fluted shell edges. Leave the middle open until contact.
local function shell(r,gap,a,width)
  for side=-1,1,2 do
    g.push()
    g.scale(side,1)
    g.translate(gap,0)
    arc(ink,pearl,a,r*.76,r,1.38,2.76,6*width)
    arc(violet,white,a,r*.64,r*.96,1.2,2.4,3*width)
    for i=-1,1 do
      local th=i*.72
      local x,y=cos(th)*r*.74,sin(th)*r
      stroke(ink,pearl,white,a,1.8*width,x+3,y+1,x,y,x-4*width,y-1)
    end
    g.pop()
  end
end
local function snap(c,r,dt)
  local t=unit(1+dt/.14)
  local a=unit(5*t)*unit(1-dt/.14)
  local f=out(dt/.14)
  g.rotate(A.angle(c))
  g.translate(r*(.56+.44*out(t)),0)
  g.rotate(-.25)
  local gap=6*(1-t^3)
  shell(12-f*4,gap,a,1)
  if t==1 then glint(0,0,(1-f)*7,a) end
end

local function spray(t,r)
  local f=out(t)
  local a=unit((1-t)*1.6)
  local d=r*(.54+1.15*f)
  arc(blue,aqua,a,d,5+3*f,pi*2,pi*2,4*a)
  arc(aqua,white,a,d*.87,4+3*f,pi,pi,3*a)
  for side=-1,1,2 do
    g.push();g.scale(side,1)
    -- A split crown with falling individual drops.
    for k=1,4 do
      local x=(5+k*4.5)*(.55+.82*f)
      local h=(7+4*(k%3))*(1-t)*(1+2*sin(pi*t))
      local y=-(3+13*sin(t*pi))*(.75+.3*cos(k*6+side))+7*t*t
      stroke(blue,aqua,white,a,3.2*a,1,1,x-3,-3,x,-h)
      oval(blue,a,x+3,y-5-k,2*a,2.6*a)
      oval(white,a,x+2.5,y-6-k,1.3*a,1.4*a)
    end
    g.pop()
  end
  glint(0,-5,13*unit(1-t*3),a)
end

function M.collect(s,add,visible)
  local w=s.world
  for _,b in ipairs(w.actors) do
    if b.hp>0 and visible(b) then
      local c=b.attack
      if c and M.replaces(c.key) then
        local dt=c.age-c.release
        if dt>=-.16 and dt<.17 and (not c.hadHit or dt<=.055) then
          local n=name(c.key)
          local t=S.config(moves[c.key])
          local r=c.contactReach or t.range
          local x=b.x+b.emitterX
          r=r*(S.wallTime(w,x,b.y,c.dx*r,c.dy*r,t.radius) or 1)
          if r>2 then
            local hit=n=="CRABHAMMER"
            A.layer(add,x,hit and b.y or b.y+b.emitterY,false,function()
              if hit then hammer(c,r,dt) else snap(c,r,dt) end
            end)
          end
        end
      end
      local root=b.statuses.root
      local start=root and s.vfx.clamps[root]
      if start then
        local r=max(8,b.hurtRadius+2)
        local a=unit(root.remaining*6)*unit((w.time-start)*10)
        A.layer(add,b.x+b.hurtX,b.y-4,false,function()
          g.scale(1,.59)
          shell(r,2+unit(1-root.remaining*5)*4,a,.82)
        end)
      end
    end
  end
  for _,e in ipairs(s.vfx.water) do
    local t=unit(e.age/e.life)
    A.layer(add,e.x,e.y,false,function()
      if e.hammer then return spray(t,e.r) end
      local f=out(t)
      for k=1,6 do
        local x,y=cos(k*pi/3),sin(k*pi/3)
        local d=e.r*(1+f)
        oval(blue,1-t,x*d,y*d,2.4,2.4)
        oval(white,1-t,x*d,y*d-1,1.6,1.6)
      end
      glint(0,0,9*(1-f),1-t)
    end)
  end
end
function M.hit(s,b,c)
  if not M.replaces(c.key) then return end
  local hammer=name(c.key)=="CRABHAMMER"
  local list=s.vfx.water
  list[#list+1]={x=b.x+b.hurtX,y=hammer and b.y or b.y+b.hurtY,
    r=max(b.hurtRadius+3,10),age=0,life=hammer and .41 or .23,hammer=hammer}
  return true
end
return M
