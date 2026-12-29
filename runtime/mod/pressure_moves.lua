-- Short-range utility moves. Keep the tell on the caster and the reaction
-- on the actual recipient, even when the target moves after release.
local moves,A,S=...
local M={}
local g=love.graphics
local pi,cos,sin,min,max,abs=math.pi,math.cos,math.sin,math.min,math.max,math.abs
local tau=2*pi
local layer,unit,out,tint=A.layer,A.unit,A.out,A.tint
local arc,stroke,glint,oval=A.arc,A.stroke,A.glint,A.oval
local white={1,1,1}
local wine={.49,.07,.19}
local coral={1,.31,.28}
local gold={1,.69,.16}
local cream={1,.97,.74}
local ink={.16,.08,.29}
local plum={.51,.26,.68}
local lilac={.88,.69,1}
local dusk={.26,.3,.62}
local sky={.61,.8,1}
local teal={.04,.42,.51}
local mint={.66,1,.91}
local umber={.66,.32,.13}
local duration={LEER=.25,GLARE=.29,SCARY_FACE=.5,MEAN_LOOK=.38,
  FORESIGHT=.39,TICKLE=.31,YAWN=.56,WHIRLWIND=.42}
local function name(key)
  local r=moves[key]
  return r and (r.borrowedFrom or key):match(':MOVE_(.+)$')
end
function M.replaces(key) return duration[name(key)] end
local function pulse(v) return sin(pi*unit(v)) end
local function spark(x,y,c,a,d)
  oval(c,.25*a,x,y,1.3*d,d)
  oval(c,.84*a,x,y,.73*d,.64*d)
  glint(x,y,1.22*d,a)
end

function M.pose(c)
  local n=name(c.key)
  local t=max(0,c.age-c.release)
  local u=unit(c.age/max(.001,c.release))
  if n=="YAWN" then return 0,-1.6*pulse(u) end
  if n=="TICKLE" then return 0,-2*pulse(t/.18) end
  local shift=(n=="WHIRLWIND" and -3 or 2)*pulse(t/.19)-u*(1-out(t/.09))
  return c.dx*shift,c.dy*shift
end

local function breath(x,y,d,a)
  if d<.5 then return end
  oval(dusk,a*.46,x,y,d+1,d+1)
  oval(sky,a*.62,x,y,d,d)
  arc(dusk,white,a,d,d,5.5,2.3,1.85)
  oval(white,a,x-d*.31,y-d*.39,d*.4,d*.28)
end

-- The light gathers along the same lane that Glare and Mean Look test.
local function windup(n,r,d,u)
  local x=min(r,d)
  if n=="GLARE" or n=="MEAN_LOOK" then
    local edge=n=="GLARE" and gold or lilac
    local shade=n=="GLARE" and wine or ink
    for side=-1,1,2 do
      local y=side*10
      stroke(shade,edge,nil,.66*u,1.55,1,y,d*.6,y,d,y)
      local a=x+(d-x)*(1-u)
      spark(a,y,edge,u,2.4*u)
    end
    spark(x,0,edge,u,4.6*u)
  elseif n=="TICKLE" then
    for i=-1,1 do
      spark(x+sin(10*u+i)*2,i*5+cos(9*u+i)*3,gold,u,2.5*u)
    end
  elseif n=="YAWN" then
    breath(x,-u*3,4.7*u,.85*u)
  elseif n=="WHIRLWIND" then
    for side=-1,1,2 do
      local y=side*(r+8-4*u)
      stroke(teal,mint,white,pulse(u*.8)*.82,2.3,-15,y,0,y+side*6,r*u,side*3)
    end
  elseif n=="FORESIGHT" then
    stroke(teal,mint,white,u,2*u,x,-15*u,x+4,0,x,15*u)
    spark(x+2,0,mint,u,3*u)
  elseif n=="SCARY_FACE" then
    for side=-1,1,2 do
      stroke(ink,wine,coral,u,3.3*u,-3,side*15,x,side*10,x+1,side*5)
    end
  else
    oval(wine,u*.65,x,0,9*u,2.5*u)
    oval(coral,u,x,0,12*u,1.2*u)
    spark(x,0,gold,u,3*u)
  end
end

local cast,hit={},{}
-- A needle of red light snaps shut. The defense loss sheds flecks downward.
function cast.LEER(d,t)
  local a=1-t
  local x=d*out(4*t)
  local tail=d*unit((t-.25)*1.33)
  stroke(wine,coral,cream,a,3.8*a,tail,0,(tail+d)*.5,0,d,0)
  spark(x,0,coral,a,4*a)
end
function hit.LEER(r,t)
  for side=-1,1,2 do
    local x=side*(r-3+8*out(t))
    stroke(wine,coral,cream,1-t,3.6*(1-t),x,-r+9*t,x+side*6,1,x,6+9*t)
    for i=1,3 do
      local v=unit(t*1.34-.1*i)
      local y=i*4-10+24*v*v
      oval(wine,pulse(v),x+i*side,y,1.45,1.8)
      oval(coral,pulse(v),x+i*side,y-1,1.1,1.25)
    end
  end
end

local function crackle(x,y,d,a,phase)
  if d<1 or a<=0 then return end
  local bend=3.7*sin(phase)
  g.setLineWidth(2)
  tint(wine,.84*a)
  g.line(x,y,x+d*.32,y+bend,x+d*.61,y-bend*.5,x+d,y)
  g.setLineWidth(1)
  tint(cream,a)
  g.line(x,y,x+d*.32,y+bend,x+d*.61,y-bend*.5,x+d,y)
end
function cast.GLARE(d,t)
  local a=1-t
  for side=-1,1,2 do
    local y=side*(8-7*out(t*2))
    stroke(wine,gold,cream,a,3*a,0,0,d*.38,1.7*y,d,y*.8)
    crackle(d*t,y,d*a,a,side*math.floor(6*t)*2.2)
  end
  spark(8,0,gold,a,5*a)
end
function hit.GLARE(r,t)
  for i=1,4 do
    local th=i*pi/2+.6
    g.push();g.rotate(th)
    crackle(r-1,0,9*(1-t)+3,1-t,math.floor(t*8)*2+i)
    spark(r+6,0,gold,1-t,2.8*abs(sin(i+8*t)))
    g.pop()
  end
end

-- Tighten in proportion to unbroken exposure. Sidestepping immediately
-- opens the gap again, even when the caster keeps watching the same lane.
function cast.SCARY_FACE(d,t,c)
  local load=unit((c.gazeExposure or 0)/.3)
  local a=unit((1-t)*4)*(1-.6*load^3)
  local h=14-11*load+sin(t*15)
  for side=-1,1,2 do
    local y=side*h
    stroke(ink,wine,coral,a*.78,3.1,6,side*6,d*.57,y*1.45,d,y)
    local x=8+(d-8)*((t*2)%1)
    stroke(ink,wine,nil,a*.6,2.5,x,y*1.6,x+4,y,x,y*.68)
  end
end
function hit.SCARY_FACE(r,t)
  for side=-1,1,2 do
    local x=side*(r+2+3*(1-out(t)))
    local y=(r+9)*out(t)-r
    local a=pulse(t)^.6
    stroke(ink,wine,coral,.84*a,3*a,x,y-14,x+side*3,y,x-3*side,y+4)
    stroke(ink,wine,nil,.57*a,2*a,x+4*side,y-11,x+7*side,y,x+5*side,y+6)
  end
end

-- The two plumes knot around the feet. Leave just a low, dim trace while
-- the actual line-of-sight restriction is active.
function cast.MEAN_LOOK(d,t)
  for side=-1,1,2 do
    local y=side*7
    stroke(ink,plum,lilac,.85*(1-t),3.2*(1-t),d*t,y*cos(7*t),d*.55,-2*y*cos(5*t),d,y*sin(7*t))
    spark(d*out(t*2),y*cos(t*10),lilac,1-t,2.7*(1-t))
  end
end
local function bind(r,t,a)
  for side=-1,1,2 do
    local b=t*6+side*pi*.5
    arc(ink,lilac,a,r,4,b,2.4,3.2*a)
    oval(plum,a,r*cos(b),4*sin(b),1.65,1.4)
  end
end
function hit.MEAN_LOOK(r,t)
  g.translate(0,r*.75*out(t*2))
  bind(r+9*(1-out(t*2)),t,1-t*.58)
end

-- A travelling plane of light resolves into a thin scan down the body.
function cast.FORESIGHT(d,t)
  local x=out(t*1.6)*d
  local h=4+.21*x
  tint(mint,.145*(1-t));g.polygon("fill",0,0,x,-h,x,h)
  for side=-1,1,2 do
    stroke(teal,mint,white,.64*(1-t),1.4,3,0,x*.5,side*h*.27,x,side*h)
  end
  stroke(teal,mint,white,1-t,2.7,x-2,-h,x+2,0,x-2,h)
end
function hit.FORESIGHT(r,t)
  local y=(t*2-1)*(r+4)
  local a=pulse(t)^.5
  for i=1,4 do
    oval(mint,.1*a,0,y-i*1.5,r*.9,1)
  end
  stroke(teal,mint,white,a,2.3,-r-4,y,0,y+1,r+4,y)
  for side=-1,1,2 do spark(side*r,y,mint,a,3*a) end
end

function cast.TICKLE(d,t)
  for i=-1,1 do
    local v=unit(t*1.5-.2*(i+1))
    local a=pulse(v)
    local y=i*4+sin(v*10+i)*3
    local x=d*out(1.4*v)
    stroke(umber,gold,cream,.75*a,1.85,x*.45,i*4,x*.8,y+9*cos(v*8),x,y)
    spark(x,y,gold,a,2.6*a)
  end
end
function hit.TICKLE(r,t)
  for side=-1,1,2 do
    local a=pulse(t)
    local x=side*(r+2+2*sin(22*t))
    local y=sin(t*16+side*1.4)*6
    stroke(umber,gold,cream,a,2.3,x,y-6,x+side*7,y,x,y+6)
    spark(x+side*5,y+3,gold,a,a*3.4)
    spark(x-side*2,y-6,gold,a,a*2.7)
  end
end

function cast.YAWN(d,t)
  for i=0,3 do
    local v=unit(1.45*t-.14*i)
    local x=6+(d-6)*out(v)
    local y=sin(i*4+v*5)*4-8*v
    breath(x,y,(6-i)*pulse(v)^.54,1-v*.8)
  end
end
local function drowsy(left)
  local u=unit(1-left/1.5)
  for i=0,2 do
    local t=(u*1.8+i/3)%1
    local d=(2.4+1.8*u)*pulse(t)
    breath(3+6*cos(i*2+t*2),-9-14*t,d,.8)
  end
end

-- A shallow fan bursts out from the user. Only a displaced target carries
-- the compact second spiral, and it follows the actual spin to a stop.
function cast.WHIRLWIND(d,t)
  for i=0,2 do
    local v=unit(1.4*t-i*.2)
    local x=d*(1-(1-v)^2)
    local k=pulse(v)^.56
    local span=1.91-.14*i
    g.push();g.rotate((i%2==0 and 1 or -1)*(.16+.18*sin(v*6)))
    arc(teal,mint,.73*k,x,x,span*.5,span,3.8*k)
    arc(teal,white,.62*k,x-3,x-3,.47,.94,1.6*k)
    g.pop()
  end
  for i=1,7 do
    local v=unit(1.34*t-.04*i)
    local th=i*.29-1.16
    local x=d*out(v)
    local k=pulse(v)
    g.push();g.rotate(th)
    stroke(teal,mint,white,k,1.5,x*.4,4,x*.79,-5,x,0)
    g.pop()
  end
end
local function spin(r,t)
  for i=0,2 do
    local v=(i/3+t*1.4)%1
    local h=r+v*7
    g.push();g.translate(0,r-v*r*2);g.rotate(-.18)
    arc(teal,white,.79*pulse(v),h,h*.36,t*13+i*2.4,3.7,3)
    g.pop()
  end
end

local function reach(w,a,c,n)
  local t=S.config(moves[c.key])
  local d=c.contactReach or t.range
  local radius=(n=="GLARE" or n=="MEAN_LOOK") and t.radius or 0
  local wall=S.wallTime(w,a.x+a.emitterX,a.y+a.emitterY,c.dx*d,c.dy*d,radius,-a.emitterY)
  return d*(wall or 1)
end

function M.attach(s)
  local w=s.world
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local n=name(c.key)
    -- The sustained gaze is sampled from the live attack so it can be
    -- interrupted and so moving the caster moves the contact lane.
    if not duration[n] or n=="SCARY_FACE" or not s.vfx.enabled then return end
    local list=s.vfx.pressure
    list[#list+1]={name=n,x=a.x+a.emitterX,y=a.y+a.emitterY,angle=A.angle(c),
      distance=reach(w,a,c,n),age=0,life=duration[n]}
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
    if status then status(a,b,r,c,applied) end
    if not applied or not c or not s.vfx.enabled then return end
    local n=name(c.key)
    if not hit[n] then return end
    local list=s.vfx.pressure
    list[#list+1]={name=n,target=b,battler=b.battler,age=0,life=n=="MEAN_LOOK" and .49 or .36}
  end
end

local function radius(a) return max(8,min(16,a.hurtRadius+1)) end
function M.collect(s,add,visible)
  local w=s.world
  for _,a in ipairs(w.actors) do
    if a.hp>0 and visible(a) then
      local c=a.attack
      if c and c.age>=0 and (not c.released or c.gazeLast) then
        local n=name(c.key)
        if n=="SCARY_FACE" and c.released and c.age<c.release+duration[n] then
          local d=reach(w,a,c,n)
          layer(add,a.x+a.emitterX,a.y+a.emitterY,false,function()
            g.rotate(A.angle(c))
            cast.SCARY_FACE(d,unit((c.age-c.release)/duration[n]),c)
          end)
        elseif duration[n] and not c.released then
          local d=reach(w,a,c,n)
          layer(add,a.x+a.emitterX,a.y+a.emitterY,false,function()
            g.rotate(A.angle(c))
            windup(n,radius(a),d,unit(c.age/max(.001,c.release)))
          end)
        end
      end
      local yawn=a.statuses.yawn
      if yawn and yawn.qOwned then
        layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function() drowsy(yawn.remaining) end)
      end
      local mark=a.statuses.t_mean
      if mark then
        layer(add,a.x,a.y,false,function() bind(radius(a),w.time*.53,.48*unit(mark.remaining*4)) end)
      end
      local k=a.knockback
      if k and k.key and name(k.key)=="WHIRLWIND" then
        layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function() spin(radius(a),1-k.remaining/k.duration) end)
      end
    end
  end
  for _,e in ipairs(s.vfx.pressure) do
    local t=unit(e.age/e.life)
    local a=e.target
    if not a then
      if e.distance>1 then
        layer(add,e.x,e.y,false,function()
          g.rotate(e.angle)
          cast[e.name](e.distance,t)
        end)
      end
    elseif visible(a) and a.hp>0 and a.battler==e.battler then
      layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function() hit[e.name](radius(a),t) end)
    end
  end
end
return M
