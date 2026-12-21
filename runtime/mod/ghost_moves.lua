-- Spirits are tied to the combat clock. Persistent wards read the status
-- itself so a cleanse, switch or early trigger removes the symbol immediately.
local kernel,moves=...
local S,g=kernel.sim,love.graphics
local sin,cos,pi,min,max=math.sin,math.cos,math.pi,math.min,math.max
local T={}
local swing={LICK=.32,SHADOW_PUNCH=.29,ASTONISH=.34,NIGHTMARE=.41,SPITE=.38}
local wards={GRUDGE='grudge',DESTINY_BOND='destiny_bond'}
local function move(key)
  local r=moves[key]
  if r and r.move_type=='GHOST' then return (r.borrowedFrom or key):match(':MOVE_(.+)$') end
end
function T.replaces(key)
  local name=move(key)
  return wards[name] or swing[name] or name=='NIGHT_SHADE' or name=='CONFUSE_RAY' or name=='SHADOW_BALL'
end
-- Sprite fitting puts the entire body at the tip of a melee attack.
-- Lick now draws the reach itself, so leave the mouth at the root.
function T.skipFit(key) return move(key)=='LICK' end
local function unit(t) return max(0,min(1,t)) end
local function ease(t) return 1-(1-unit(t))^3 end
local function layer(add,x,y,back,paint)
  local e=add(x,y,function(px,py)
    g.translate(px,py)
    g.setLineStyle('rough')
    paint()
  end)
  e.kind='combat_vfx'
  e.fixedPriority,e.priority,e.subpriority=true,2,back and 512 or 1
end
local ink={.07,.025,.16}
local plum={.28,.08,.47}
local violet={.57,.29,1}
local lilac={.84,.67,1}
local pink={1,.23,.57}
local coral={1,.47,.58}
local gold={1,.82,.25}
local jade={.25,1,.88}
local white={1,1,.94}
local function color(c,a) g.setColor(c[1],c[2],c[3],a or 1) end
local function line(c,a,w,...)
  color(c,a);g.setLineWidth(w);g.line(...)
end
local function dot(x,y,r,c,a)
  color(c,a);g.circle('fill',x,y,r)
end
local function ring(x,y,r,c,a,w)
  color(c,a);g.setLineWidth(w or 1);g.circle('line',x,y,r,36)
end
local function star(x,y,r,c,a)
  color(ink,a)
  g.polygon('fill',x-r-1,y,x,y-2,x+r+1,y,x,y+2)
  g.polygon('fill',x,y-r-1,x+2,y,x,y+r+1,x-2,y)
  line(c,a,1,x-r,y,x+r,y)
  line(c,a,1,x,y-r,x,y+r)
  color(white,a);g.rectangle('fill',x-1,y-1,2,2)
end

-- Small hand-pixelled stamps. Keep the outline intact when mirroring a
-- face or rotating the fist from the cast direction.
local colors={X=ink,v=plum,p=violet,l=lilac,h=pink,r=coral,y=gold,w=white,j=jade}
local function stamp(rows)
  local runs={}
  for y,row in ipairs(rows) do
    local x=1
    while x<=#row do
      local k=row:sub(x,x)
      local last=x
      while row:sub(last+1,last+1)==k do last=last+1 end
      if colors[k] then runs[#runs+1]={colors[k],x-1-#row/2,y-1-#rows/2,last-x+1} end
      x=last+1
    end
  end
  return function(x,y,z,a,angle)
    g.push()
    g.translate(x,y)
    if angle then g.rotate(angle) end
    g.scale(z,z)
    for _,v in ipairs(runs) do
      color(v[1],a);g.rectangle('fill',v[2],v[3],v[4],1)
    end
    g.pop()
  end
end
local mask=stamp{
  '..X...XXXXX...X..',
  '..XX.XpppppX.XX..',
  '..XpXpplllppXpX..',
  '..XppvXXXXXvppX..',
  '.XppXXXXXXXXXppX.',
  '.XpXjwXXXXXwjXpX.',
  'XpXXjjwXXXwjjXXpX',
  'XpXXXXXXXXXXXXXpX',
  'XvXjXXXXXXXXXjXvX',
  '.XXjwwXXXXXwwjXX.',
  '..XXwjwwwwwjwXX..',
  '..XvXjXjwjXjXvX..',
  '...XvXXjXjXXvX...',
  '....XvvXXXvvX....',
  '.....XXXXXXX.....',
}
local fist=stamp{
  '......XXXXXX...',
  '.....XllwwllX..',
  '....XlpppppllX.',
  '..XXpvvvXXplX..',
  '.XpppvpppllplX.',
  'XlpppvXXXppplX.',
  'XppvvplllXpvX..',
  'XpvXpppppXppX..',
  'XpvXvvvXXpplX..',
  '.XvvXXXppppX...',
  '..XvvvpXXpvX...',
  '...XvvvvvvX....',
  '....XXXXXX.....',
}
local glass=stamp{
  'XXXXXXXXXXX',
  'XwyyyyyyyrX',
  'XXvvvvvvvXX',
  '.XlXXXXXlX.',
  '.XlXyyyXlX.',
  '..XlXyXlX..',
  '...XlXlX...',
  '....XyX....',
  '...XlXlX...',
  '..XlXyXlX..',
  '.XlXXXXXlX.',
  '.XlyyyyylX.',
  'XXrrrrrrrXX',
  'XwyyyyyyyrX',
  'XXXXXXXXXXX',
}
local skull=stamp{
  '...XXXXX...',
  '..XwwwwwX..',
  '.XwwwwwwlX.',
  'XwwwwwwwllX',
  'XwXXXwXXXlX',
  'XwXhXwXhXlX',
  'XlXXwwwXXlX',
  '.XllwXwllX.',
  '..XlwlwlX..',
  '..XlXlXlX..',
  '...XXXXX...',
}
local function eye(x,y,z,a,iris)
  g.push()
  g.translate(x,y);g.scale(z,z)
  color(ink,a);g.polygon('fill',-11,0,-4,-5,3,-5,11,0,4,5,-3,5)
  color(white,a);g.polygon('fill',-8,0,-3,-3,3,-3,8,0,3,3,-3,3)
  dot(0,0,3.6,iris,a)
  color(ink,a);g.polygon('fill',0,-4,1.6,0,0,4,-1.6,0)
  dot(-1,-1,1,white,a)
  g.pop()
end
local function spiral(x,y,r,angle,a)
  local path={}
  for i=0,24 do
    local b=angle+i*.48
    path[#path+1]=x+cos(b)*r*i/24
    path[#path+1]=y+sin(b)*r*i/24
  end
  line(ink,a,4,path)
  line(gold,a,2,path)
  dot(x,y,1.5,white,a)
  star(path[#path-1],path[#path],2,jade,a)
end
local function orb(x,y,r,t,a)
  dot(x,y,r+1,ink,a)
  dot(x,y,r,violet,a)
  dot(x,y,r*.82,plum,a)
  dot(x,y,r*.62,ink,a)
  for i=1,3 do
    local angle=i*2*pi/3+t
    g.push()
    g.translate(x,y);g.rotate(angle)
    color(i==1 and pink or lilac,a)
    g.polygon('fill',-r*.85,-r*.72,0,-r*1.24,r*.94,-r*.5,0,-r*.95)
    line(violet,a,1,-r*.3,-r*.25,0,-r*.58,r*.55,-r*.37)
    g.pop()
  end
  dot(x,y,r*.18,white,a)
end
function T.shot(s,p,x,y)
  local name=move(p.key)
  if name=='SHADOW_BALL' then
    for i=9,1,-1 do
      local d=min(p.distance,i*3)
      local wave=sin(i*.8-22*p.age)*i*.42
      local u,v=x-p.dx*d-p.dy*wave,y-p.dy*d+p.dx*wave
      dot(u,v,8-i*.76,ink,.85)
      dot(u,v,6-i*.58,i%2==0 and plum or violet,.95)
    end
    orb(x,y,8+sin(p.age*24)*.6,p.age*10,1)
  elseif name=='CONFUSE_RAY' then
    -- Sample the same sine wave as shot_moves.wavePoint. Anchor the
    -- ribbon to the rendered tip, including the muzzle correction.
    local v=p.pWave
    if v then
      local function side(d) return 5*sin(d*pi/18) end
      for i=min(15,math.floor(p.distance/2)),1,-1 do
        local d=i*2
        local offset=side(p.distance-d)-side(p.distance)
        local u,h=x-v.dx*d-v.dy*offset,y-v.dy*d+v.dx*offset
        dot(u,h,3.7-i*.16,ink,1)
        dot(u,h,2.6-i*.13,i%5<2 and jade or gold,1)
      end
    end
    spiral(x,y,7,17*p.age,1)
  else return false end
  return true
end

-- A pair of spirits secures the bond. The same knotted cord binds the
-- attacker only when the knockout actually fires. Grudge uses hourglasses
-- to match the delay applied by Spite.
local function cord(x,y,u,v,bow,c,a)
  local path={}
  for i=0,16 do
    local t=i/16
    path[#path+1]=x+(u-x)*t
    path[#path+1]=y+(v-y)*t+sin(t*pi)*bow
  end
  line(ink,a,3,path)
  line(c,a,1,path)
  for i=5,29,4 do dot(path[i],path[i+1],1.4,c,a) end
end
local function ward(name,r,h,z,a)
  local bond=name=='DESTINY_BOND'
  local c=bond and pink or gold
  cord(-r,h,r,h,6*z,c,a)
  cord(-r,h,r,h,-6*z,c,a)
  for side=-1,1,2 do
    if bond then skull(side*r,h,z,a)
    else glass(side*r,h,.85*z,a,.24*side) end
  end
  star(0,h,3*z,c,a)
end
local function windup(name,t,a,c,r)
  local z=.45+t*.6
  if wards[name] then
    ward(name,19-9*t,-13+9*t,z,.5+.5*t)
    return
  end
  if name=='NIGHT_SHADE' then
    local radius=r*(.84+.16*t)
    ring(0,0,radius,ink,t*.55,2)
    ring(0,0,radius,lilac,t*.8)
    for i=1,6 do
      local b=pi*i/3+.67*t
      eye(cos(b)*radius,sin(b)*radius,.27+.4*t,.5+.5*t,pink)
    end
    return
  end
  local d=a.emitterForward+(name=='SHADOW_BALL' and 12 or 3)
  local angle=math.atan2(c.dy,c.dx)
  g.translate(d*c.dx,d*c.dy)
  if name=='SHADOW_BALL' then
    for i=1,7 do
      local b=i*2*pi/7+t*2
      local u=19-10*t
      star(cos(b)*u,sin(b)*u,2,pink,.5+t*.5)
    end
    orb(0,0,z*7,4*t,1)
  elseif name=='CONFUSE_RAY' then spiral(0,0,8*z,6*t,1)
  elseif name=='NIGHTMARE' then eye(0,0,z,1,jade)
  elseif name=='SPITE' then glass(0,0,z,1,t*pi)
  elseif name=='ASTONISH' then
    for side=-1,1,2 do
      line(ink,1,5,side*(4+3*z),-3*z,side*2,0)
      line(jade,1,2,side*(4+3*z),-3*z,side*2,0)
    end
  elseif name=='SHADOW_PUNCH' then fist(0,0,z,1,angle-.5*(1-t))
  elseif name=='LICK' then
    g.rotate(angle)
    dot(0,0,5*z,ink,1);dot(0,0,4*z,pink,1)
    dot(1,-1,1.6,white,1)
    star(5,-5,2,coral,t)
  end
end
local function tongue(r,t,a)
  -- Curl back from the tip instead of translating a fixed slash.
  local h=sin(t*pi*2)*min(7,.32*r)
  local path={0,0,.3*r,-.5*h,.61*r,h,.85*r,h,r,0}
  line(ink,a,9,path);dot(r,0,6,ink,a)
  line(pink,a,7,path);dot(r,0,5,pink,a)
  line(coral,a,3,0,-1,.3*r,-1-.5*h,.61*r,h-1,.85*r,h-1,r,-2)
  line(plum,a,1,.3*r,1-.5*h,.61*r,h+1,.85*r,h+1)
  dot(r+1,-2,1.5,white,a)
end
local function strike(e,t)
  local f=unit((t-.4)/.6)
  local a=1-f*f
  local r=e.r*(1-.28*f)
  local dx,dy=cos(e.angle),sin(e.angle)
  if e.name=='LICK' then
    g.rotate(e.angle)
    local root=min(e.r*.35,7)
    g.translate(root,0)
    tongue((e.r-root)*(1-f*f),t,a)
  elseif e.name=='SHADOW_PUNCH' then
    g.rotate(e.angle)
    for i=-1,1 do
      line(ink,a,4,4+f*r,i*3,r-4,i*6)
      line(i==0 and violet or lilac,a,2,4+f*r,i*3,r-4,i*6)
    end
    fist(r-6,0,1.52-.4*f,a)
  elseif e.name=='ASTONISH' then
    local q=r*.74
    for i=1,11 do
      local theta=i*2*pi/11
      local h=14+4*sin(i*4)+7*t
      local u,v=cos(theta),sin(theta)
      line(ink,a,4,q*dx+u*(h-4),q*dy+v*(h-4),q*dx+u*h,q*dy+v*h)
      line(jade,a,2,q*dx+u*(h-4),q*dy+v*(h-4),q*dx+u*h,q*dy+v*h)
    end
    mask(q*dx,q*dy-6*t,1.52+.15*sin(t*10)-.5*f,a)
  else
    -- Throw a charm at full reach, whether or not it catches a foe.
    local nightmare=e.name=='NIGHTMARE'
    local u,v=r*dx,r*dy-7*t
    if e.caught then u,v=e.u,e.v end
    local c=nightmare and jade or gold
    cord(0,0,u,v,6+3*sin(7*t),violet,a)
    cord(0,0,u,v,-6-3*sin(7*t),c,a)
    if e.caught then return end
    if nightmare then eye(u,v,1.1-f,a,jade)
    else glass(u,v,1.1-f,a,t*2.4) end
    for i=1,4 do
      local b=i*pi*.5+t*3
      star(u+cos(b)*(9+f*6),v+sin(b)*(9+f*6),2,c,a)
    end
  end
end

-- The wave makes contact in a single tick. Light the *whole* radius
-- on frame one, then peel the rim back and close the eyes.
local function shade(r,t)
  local a=1-t*t
  local radius=r*(1-.3*t*t)
  dot(0,0,radius,ink,.65*a)
  ring(0,0,radius,ink,a,6)
  ring(0,0,radius,violet,a,4)
  ring(0,0,radius+1,lilac,a)
  ring(0,0,radius*(1-ease(t)),pink,.85*a,2)
  for i=1,8 do
    local b=pi*i/4+.67+t*.9
    local u,v=cos(b),sin(b)
    eye(u*radius,v*radius,1.03-.61*t,a,pink)
    star(cos(b+.39)*radius,sin(b+.39)*radius,4,pink,a)
  end
end
local function scatter(n,r,t,c,a)
  for i=1,n do
    local b=i*2*pi/n+.3
    local d=r*(.5+.55*ease(t)+.15*cos(8*i))
    star(cos(b)*d,sin(b)*d,3-2*t,c,a)
  end
end
local function payoff(e,t)
  local a=unit((1-t)*2)
  local f=ease(t)
  local name=e.name
  if e.fizzle then
    local c=name=='CONFUSE_RAY' and gold or violet
    ring(0,0,9*(1-t),ink,a,3)
    ring(0,0,9*(1-t),c,a)
    scatter(5,13,t,c,a)
  elseif name=='SPITE' or name=='GRUDGE' then
    -- Reverse the sands, then slam three bars across the glass.
    local h=-14*f
    if name=='GRUDGE' then cord(e.u,e.v,0,h,13*(1-f),gold,a) end
    glass(0,h,1.53-.36*t,a,pi*ease(t*2))
    for i=-1,1 do
      local x=10*unit(t*8-i-2)
      if x>0 then
        line(ink,a,3,-x,h+5*i+3,x,h+5*i-3)
        line(pink,a,1,-x,h+5*i+3,x,h+5*i-3)
      end
    end
    scatter(6,18,t,gold,a)
  elseif name=='DESTINY_BOND' then
    for side=-1,1,2 do cord(e.u,e.v,0,0,side*14*(1-f),pink,a) end
    skull(e.u,e.v-14*f,1.56,a)
    skull(0,-14*f,1.56,a)
    scatter(8,25,t,pink,a)
  elseif name=='NIGHTMARE' then
    for side=-1,1,2 do
      local h=side*(18-7*f)
      line(ink,a,6,-13,h,13,h)
      line(violet,a,3,-13,h,13,h)
      for i=-2,2 do
        color(white,a)
        g.polygon('fill',i*5-2,h,i*5+2,h,i*5,h-side*(i%2==0 and 7 or 4))
      end
    end
  elseif name=='CONFUSE_RAY' then
    for i=1,3 do
      local b=i*2*pi/3+t*6
      spiral(cos(b)*13,sin(b)*7-13*f,6-2*t,b*2,a)
    end
  elseif name=='ASTONISH' then
    local h=-12-8*f
    line(ink,a,7,-1,h-8,1,h)
    line(gold,a,4,-1,h-8,1,h)
    dot(2,h+5,3,ink,a);dot(2,h+5,2,gold,a)
  elseif name=='LICK' then
    for i=1,8 do
      local b=i*pi/4
      local x,y=cos(b)*17*f,sin(b)*15*f+14*t*t
      dot(x,y,4-2*t,ink,a);dot(x,y,3-2*t,coral,a)
      dot(x+1,y-1,1,white,a)
    end
  elseif name=='SHADOW_BALL' then
    ring(0,0,10+17*f,ink,a,5)
    ring(0,0,10+17*f,pink,a,2)
    for i=1,6 do
      local b=i*pi/3-t*1.8
      local r=(13+16*f)*(1-t*t)
      orb(cos(b)*r,sin(b)*r,6-4*t,b,a)
    end
    star(0,0,14*(1-t),lilac,a)
  elseif name=='SHADOW_PUNCH' then
    g.rotate(e.angle)
    for i=-2,2 do
      local b=i*.68
      local u,v=cos(b),sin(b)
      local d=15+13*f
      line(ink,a,5,u*(d-13),v*(d-13),u*d,v*d)
      line(lilac,a,2,u*(d-13),v*(d-13),u*d,v*d)
    end
    star(0,0,12*(1-t),white,a)
  elseif name=='NIGHT_SHADE' then
    eye(0,-11*f,1.4-t,a,pink)
    scatter(6,17,t,lilac,a)
  end
end

local function conditions(add,a)
  local x,y=a.x+a.hurtX,a.y+a.hurtY
  local function orbit(name,status,duration,r)
    if not status then return end
    local elapsed=duration-status.remaining
    local f=ease(elapsed*1.7)
    local k=unit(status.remaining*4)
    local b=elapsed*3
    layer(add,x,y,false,function()
      local size=1.34-.5*f+.06*sin(2*b)
      ward(name,r+6*(1-f),-6-11*f+sin(b)*2,size,k)
      if f<1 then scatter(8,22,f,name=='GRUDGE' and gold or pink,1-f) end
    end)
  end
  orbit('GRUDGE',a.statuses.grudge,3.5,10)
  orbit('DESTINY_BOND',a.statuses.destiny_bond,3,16)
  local nightmare=a.statuses.nightmare
  if nightmare then
    local pulse=1-ease((nightmare.elapsed or 0)*2)
    layer(add,x,y,false,function()
      eye(0,-15,.75+pulse*.49,1,jade)
      if pulse>0 then
        for side=-1,1,2 do
          local h=12+7*(1-pulse)
          line(ink,pulse,4,side*7,-11,side*h,-5,side*8,5)
          line(violet,pulse,2,side*7,-11,side*h,-5,side*8,5)
        end
      end
    end)
  end
end
function T.collect(s,add,visible)
  for _,a in ipairs(s.world.actors) do
    if a.hp>0 and visible(a) then
      local c=a.attack
      if c and not c.released and c.age>=0 and c.release>0 and T.replaces(c.key) then
        local name=move(c.key)
        local t=unit(c.age/c.release)
        layer(add,a.x+a.emitterX,a.y+a.emitterY,name=='NIGHT_SHADE',function()
          windup(name,t,a,c,S.config(moves[c.key]).range)
        end)
      end
      conditions(add,a)
    end
  end
  for _,e in ipairs(s.vfx.ghost) do
    local t=unit(e.age/e.life)
    if e.contact or e.fizzle then
      layer(add,e.x,e.y,false,function() payoff(e,t) end)
    elseif e.name=='NIGHT_SHADE' then
      layer(add,e.x,e.y,true,function() shade(e.r,t) end)
    else
      local a=e.owner
      if visible(a) and a.battler==e.battler and e.r>4 then
        local x,y=e.x,e.y
        if a.attack and a.attack.id==e.id then x,y=a.x+a.emitterX,a.y+a.emitterY end
        layer(add,x,y,false,function() strike(e,t) end)
      end
    end
  end
end

local function push(s,e)
  local list=s.vfx.ghost
  e.age=0
  list[#list+1]=e
  return e
end
local function contact(s,b,name,life)
  return push(s,{name=name,contact=true,x=b.x+b.hurtX,y=b.y+b.hurtY,life=life})
end
-- On a real catch, let the thrown charm become the target symbol.
-- Rejected charms continue on to the end of the empty swing.
local function catch(s,c,b)
  for _,e in ipairs(s.vfx.ghost) do
    if e.id==c.id and not e.caught then
      e.u,e.v=b.x+b.hurtX-e.x,b.y+b.hurtY-e.y
      e.caught=true
      if e.name=='LICK' then
        e.r=min(e.r,math.sqrt(e.u*e.u+e.v*e.v))
        e.angle=math.atan2(e.v,e.u)
      end
      return
    end
  end
end
function T.hit(s,b,c,r,damage)
  if not T.replaces(c.key) then return false end
  local name=move(c.key)
  if name=='LICK' then catch(s,c,b) end
  local heavy=name=='SHADOW_BALL' or name=='NIGHT_SHADE'
  local e=contact(s,b,name,heavy and .44 or .32)
  e.angle=math.atan2(c.dy,c.dx)
  if heavy then s.vfx:addTrauma(.22,c.dx,c.dy,1) end
  return true
end
function T.attach(s)
  local w=s.world
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local name=move(c.key)
    local life=swing[name]
    if life or name=='NIGHT_SHADE' then
      local x,y=a.x+a.emitterX,a.y+a.emitterY
      local reach=c.contactReach or S.config(r).range
      if life then
        local stop=S.wallTime(w,x,y,c.dx*reach,c.dy*reach,0,-a.emitterY)
        reach=reach*(stop or 1)
      end
      push(s,{name=name,owner=a,battler=a.battler,id=c.id,x=x,y=y,
        angle=math.atan2(c.dy,c.dx),r=reach,life=life or .5})
    end
  end
  -- Read the transition around the actual rules. Spite counts as an
  -- admitted hit with zero damage. Grudge and Bond can fire on *any* type.
  local hit=w.afterHit
  w.afterHit=function(a,b,r,c,n,...)
    local grudge,bond=b.statuses.grudge,b.statuses.destiny_bond
    local alive=a.hp>0
    if hit then hit(a,b,r,c,n,...) end
    if move(c.key)=='SPITE' then catch(s,c,b);contact(s,b,'SPITE',.62) end
    if n>0 and S.hostile(a,b) and alive and not a.withdrawn and w.actors[a.id]==a then
      local function trigger(name)
        local e=contact(s,a,name,.64)
        e.u,e.v=b.x+b.hurtX-e.x,b.y+b.hurtY-e.y
      end
      if grudge and not b.statuses.grudge then trigger('GRUDGE') end
      if bond and not b.statuses.destiny_bond and b.hp<=0 and a.hp<=0 then trigger('DESTINY_BOND') end
    end
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
    if status then status(a,b,r,c,applied) end
    local name=move(c.key)
    if name=='CONFUSE_RAY' or name=='NIGHTMARE' then
      if applied then
        if name=='NIGHTMARE' then catch(s,c,b) end
        contact(s,b,name,.57)
      elseif name=='CONFUSE_RAY' then
        push(s,{name=name,fizzle=true,x=b.x+b.hurtX,y=b.y+b.hurtY,life=.26})
      end
    end
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(owner,p,r,reason,victim,connected,obstacle)
    if ended then ended(owner,p,r,reason,victim,connected,obstacle) end
    local name=move(p.key)
    if (name=='CONFUSE_RAY' or name=='SHADOW_BALL') and not connected and reason~='clash' then
      push(s,{name=name,fizzle=true,x=p.fxX or p.x,y=p.fxY or p.y,life=.26})
    end
  end
end
return T
