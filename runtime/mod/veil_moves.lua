-- Decoys use the original sprite and health. These layers only describe
-- where a cast started, which fighter it reached, and when it resolves.
local moves,A,S=...
local M={}
local g=love.graphics
local sin,cos,pi,max,min,abs=math.sin,math.cos,math.pi,math.max,math.min,math.abs
local tau=pi*2
local layer,unit,out,tint=A.layer,A.unit,A.out,A.tint
local stroke,oval,arc,glint,rays=A.stroke,A.oval,A.arc,A.glint,A.rays
local ink={.14,.09,.26}
local iris={.41,.26,.73}
local lilac={.82,.65,1}
local jade={.09,.5,.35}
local lime={.76,1,.53}
local mint={.57,1,.84}
local cream={1,.94,.78}
local rust={.67,.15,.12}
local amber={1,.6,.18}
local rose={1,.39,.59}
local ice={.76,.95,1}
local blue={.19,.47,.84}
local teal={.07,.41,.55}
local white={1,1,1}
local life={CAMOUFLAGE=.48,DOUBLE_TEAM=.35,ENDURE=.38,SUBSTITUTE=.44,
  PAIN_SPLIT=.24,PERISH_SONG=.72,CURSE=.53,SPLASH=.28}
local function name(key)
  local r=moves[key]
  return r and (r.borrowedFrom or key):match(':MOVE_(.+)$')
end
function M.replaces(key) return life[name(key)] end
local function radius(a)return min(17,max(9,a.hurtRadius+2)) end
local function wave(t)return sin(pi*unit(t)) end
local function spark(x,y,c,d,k)
  oval(c,k*.34,x,y,d,d)
  oval(c,k,x,y,d*.52,d*.52)
  glint(x,y,d*1.25,k)
end
function M.pose(c)
  local n=name(c.key)
  local u=unit(c.age/max(.001,c.release))
  local dt=max(0,c.age-c.release)
  if n=='PERISH_SONG' then return 0,-2*wave(.7*u+dt) end
  if n=='ENDURE' or n=='CURSE' then return 0,2*wave(.52*u+dt*2) end
  if n=='SPLASH' then return 0,2*wave(u) end
  return 0,1.5*wave(u)-1.6*wave(dt*4)
end

-- A brush of offset horizontal bands dissolves from the bottom up.
local paint={}
function paint.CAMOUFLAGE(r,u,t)
  local y=r*(1-2*unit(.36*u+.64*t))
  for j=0,7 do
    local a=wave((j+1)/9)*u*(1-t)
    local sign=j%2==0 and -1 or 1
    local x=sign*(r*(.78+.27*cos(j*4))+t*9)
    local py=y+3*(j-4)
    local d=(3+abs(sin(j*8))*8)*a
    tint(jade,a*.86);g.rectangle('fill',x-d,py,d*2,2)
    tint(j%3==0 and mint or lime,a);g.rectangle('fill',x-d+2,py-1,d*1.4,1)
    glint(x+sign*d,py,2.4*a,a)
  end
end

-- Separate along the same axis as the two idle doubles. The copies
-- themselves already follow their own delayed paths in the field view.
function paint.DOUBLE_TEAM(r,u,t,e)
  local a=u*(1-t)
  g.rotate(e.angle)
  for side=-1,1,2 do
    for i=0,2 do
      local y=side*(r*.6+(.4*r+12)*out(t*1.5)+i*3)
      local k=a*(1-.22*i)
      stroke(blue,ice,white,k,2.5*k,-r,y-side*5,-4,y+side*6,r,y-side*3)
    end
  end
end

local function embers(r,k,time)
  for side=-1,1,2 do
    for i=1,3 do
      local v=(time+.31*i+.14*side)%1
      local x,y=side*(r-1+sin(i*3+v*4)*3),r*.79-19*v
      local a=k*wave(v)
      oval(rust,a,x,y,1.7*a,2.6*a)
      spark(x,y-1,amber,2.7*a,a)
    end
  end
end
function paint.ENDURE(r,u,t)
  local a=u*(1-t)
  for side=-1,1,2 do
    local x=side*(r+5-6*u+6*t)
    local y=.65*r
    stroke(rust,amber,cream,a,4*a,x*.28,y,x*1.5,y+3,x,-r-11*out(t))
    spark(x,y-5,amber,a*4,a)
  end
end

-- Tie two crossing seams around the place the substitute is left behind.
function paint.SUBSTITUTE(r,u,t)
  local a=u*(1-t)
  for side=-1,1,2 do
    local th=side*(u*2.3+out(t)*3.2)
    local d=r+7-5*u+4*t
    g.push();g.rotate(side*.66)
    arc(jade,mint,a,d,d*.56,th,side*2.7,3.3*a)
    spark(cos(th)*d,sin(th)*d*.56,mint,3.3*a,a)
    g.pop()
  end
end

-- The cast can whiff. Only a change in HP sends a stream between bodies.
function paint.PAIN_SPLIT(r,u,t,e)
  g.rotate(e.angle)
  local a=u*(1-t)
  local d=r*1.2+e.range*out(t)*.56
  for side=-1,1,2 do
    local y=side*(8-4*out(t))
    stroke(iris,side==1 and rose or mint,white,a,3*a,0,y*.44,d*.54,y*2,d,y*.25)
  end
end
local function stream(dx,dy,t,curse)
  local d=(dx*dx+dy*dy)^.5
  if d<1 then return end
  g.rotate(math.atan2(dy,dx))
  local a=wave(t)
  local c1,c2=curse and ink or rose,curse and lilac or mint
  for side=-1,1,2 do
    stroke(c1,c2,nil,.94*a,3*a,0,0,d*.5,side*12,d,0)
  end
  for i=0,3 do
    local v=unit(1.5*t-i*.15)
    local y=6*(i%2==0 and 1 or -1)*wave(v)
    oval(curse and ink or jade,wave(v),v*d,y,2.7*wave(v),2.7*wave(v))
    spark(v*d,y,c2,3.9*wave(v),wave(v))
  end
end

-- A pair of sound fronts. Only marked fighters carry the collapsing
-- downbeat at their feet. Swapping clears the actual deadline.
function paint.PERISH_SONG(r,u,t,e)
  for i=0,1 do
    local v=unit(t*1.26-.26*i)
    local a=(1-v)*u*(1-i*.26)
    local d=(r+4)*u+(e.range-r-4)*out(v)
    local h=d*(.66+.3*v)
    for side=0,1 do
      local head=side*pi+1.9+v*2
      arc(i==0 and ink or iris,i==0 and lilac or rose,a,d,h,head,2.96,3.6*a)
      if i==0 then
        spark(d*cos(head-.6),h*sin(head-.6),lilac,4*a,a)
      end
    end
  end
end
local function countdown(r,left)
  local beat=left%1
  local k=1-beat
  for i=1,3 do
    local x=(i-2)*6
    local a=unit(left-i+1)
    if a>0 then
      local y=4+.03*r+2*cos((i-2)*1.5)
      local size=(1.85+.8*k)*unit(a*4)
      oval(ink,.8,x,y,size+1,size+1)
      oval(rose,.8,x,y,size,size)
      glint(x,y,3*a,.94)
    end
  end
  arc(ink,lilac,.78,r+5,7,pi,pi*k,2.5)
end

function paint.CURSE(r,u,t,e)
  local k=u*(1-t)
  for side=-1,1,2 do
    local x=side*(r+3+5*(1-u))
    local y=r*.65
    stroke(ink,iris,lilac,k,3*k,x*.45,y,x*1.55,y-6,x*.77,-r+9*t)
    if t>0 and e.boost then
      for i=1,3 do
        local v=unit(t*1.6-.19*(i-1))
        local h=side*(r+2+3*cos(i))
        local b=y-24+out(v)*23
        stroke(ink,iris,rose,wave(v),2.6,h,b-13,h+side,b-6,h,b)
      end
    end
  end
end
local function haunt(r,clock)
  for side=-1,1,2 do
    local x=side*(r+sin(4*clock))
    local y=6*sin(6*clock+side)
    tint(ink,.8);g.setLineWidth(2)
    g.line(x*.4,r*.8,x*.85,r*.63,x*1.13,r*.38,x,y)
    tint(lilac,.78);g.setLineWidth(1)
    g.line(x*.58,r*.79,x*.93,r*.61,x*1.11,r*.42)
  end
end

-- Both ends stay at their own ground position. On wet terrain the second
-- splash is broader and releases small drops toward the new puddle.
function paint.SPLASH(r,u,t,e)
  local a=u*(1-t)
  local d=u*(e.wet and 17 or 11)*(.35+.65*out(t))
  for i=0,1 do
    arc(teal,ice,a,d,.43*d,(i+.5)*pi,pi,2.2*a)
  end
  for i=1,(e.wet and 10 or 6) do
    local v=unit(t*1.35-.08*(i%4))
    if v>0 and v<1 then
      local side=i%2==0 and -1 or 1
      local x=side*(4+(9+(i*.73%1)*10)*out(v))
      local y=-wave(v)*(6+abs(cos(i*2))*8+(e.wet and 5 or 0))
      local size=wave(v)*(1.15+.4*(i%3))
      local k=1-v*v
      oval(teal,k,x,y,size+1,size+1.4)
      oval(ice,k,x,y-.7,size,size+.4)
      glint(x,y-1.5,size,k)
    end
  end
end

function M.attach(s)
  local w=s.world
  local function put(n,x,y,r,duration)
    local list=s.vfx.veil
    local e={name=n,age=0,life=duration or life[n],x=x,y=y,r=r}
    list[#list+1]=e
    return e
  end
  local function burst(a,n,duration)
    return put(n,a.x+a.hurtX,a.y+a.hurtY,radius(a),duration)
  end
  local function connect(a,b,curse)
    local e=burst(a,'stream',curse and .39 or .54)
    e.from,e.to,e.curse=a,b,curse
  end
  local function brace(b,damage)
    if damage>0 and b.statuses.endure and b.hp==1 then burst(b,'brace',.42).target=b end
  end
  local release=w.releaseRevision
  w.releaseRevision=function(a,c,r)
    local result=release and release(a,c,r)
    local n=name(c.key)
    if life[n] and s.vfx.enabled then
      if n=='SPLASH' then
        if a.splashHop then
          local e=put(n,a.x,a.y,radius(a))
          e.wet=a.splashHop.wet
        end
      elseif n~='SUBSTITUTE' or a.substitute then
        local e=burst(a,n)
        e.angle=A.angle(c)
        e.range=S.config(r).range
        if n=='CURSE' then
          if c.curseTarget==a then e.boost=true
          elseif c.curseTarget then connect(a,c.curseTarget,true) end
        end
      end
    end
    return result
  end
  local land=w.onSplashLanding
  w.onSplashLanding=function(a,h)
    if land then land(a,h) end
    if s.vfx.enabled then
      local e=put('SPLASH',a.x,a.y,radius(a),.38)
      e.wet=h.wet
    end
  end
  local hit=w.afterHit
  w.afterHit=function(a,b,r,c,amount,shot)
    local split=name(c.key)=='PAIN_SPLIT'
    local hp,foe=a.hp,b.hp
    if hit then hit(a,b,r,c,amount,shot) end
    if not s.vfx.enabled then return end
    if split then
      if b.hp<foe and a.hp>hp then connect(b,a)
      elseif a.hp<hp and b.hp>foe then connect(a,b) end
    else
      brace(b,amount)
    end
  end
  local periodic=w.onPeriodicDamage
  w.onPeriodicDamage=function(a,b,damage,label)
    if periodic then periodic(a,b,damage,label) end
    if not s.vfx.enabled or damage<=0 then return end
    if label=='Perish Song' or label=='haunted' then
      burst(b,'resolve',.34).haunted=label=='haunted'
    end
    brace(b,damage)
  end
  local hurt=w.damageSubstitute
  w.damageSubstitute=function(a,b,r,c,shot)
    local hp=b.hp
    local result=hurt(a,b,r,c,shot)
    if s.vfx.enabled and b.hp<hp then
      local e=put('decoy',b.x+b.hurtX,b.y+b.hurtY,b.hurtRadius,.32)
      e.broken=b.hp<=0
    end
    return result
  end
end

local function pop(c,k,r)
  local v=out(k)
  for i=1,6 do
    local angle=i*tau/6+.32
    local d=(r+7)*v
    local x,y=d*cos(angle),d*sin(angle)
    spark(x,y,c,3.5*(1-k),1-k)
  end
end
local function draw(e,t)
  local n=e.name
  if n=='brace' then
    rays(amber,1-t,e.r+12,9,out(t))
    for side=0,1 do
      arc(rust,cream,1-t,e.r+2,e.r+4,pi*side+1.24+1.3*t,2.1,3.5*(1-t))
    end
    embers(e.r,1-t,t)
  elseif n=='resolve' then
    if not e.haunted then rays(rose,1-t,e.r+14,8,out(t)) end
    for i=0,2 do
      local d=(e.r+6)*(1-t)
      arc(ink,lilac,1-t,d,d*.8,i*tau/3+3*t,1.65,3*(1-t))
    end
  elseif n=='decoy' then
    if e.broken then rays(jade,1-t,e.r+11,7,out(t)) end
    pop(mint,t,e.broken and e.r+5 or e.r*.7)
  else paint[n](e.r,1,t,e) end
end

function M.collect(s,add,visible)
  local w=s.world
  for _,a in ipairs(w.actors) do
    if a.hp>0 and visible(a) then
      local c=a.attack
      local n=c and c.age>=0 and not c.released and name(c.key)
      local r=radius(a)
      if paint[n] then
        local u=unit(c.age/max(.001,c.release))
        local e={angle=A.angle(c),range=S.config(moves[c.key]).range}
        local x,y=a.x+a.hurtX,a.y+a.hurtY
        if n=='SPLASH' then x,y=a.x,a.y end
        layer(add,x,y,n=='SPLASH',function() paint[n](r,u,0,e) end)
      end
      local st=a.statuses
      if st.endure then
        layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function()
          embers(r,unit(st.endure.remaining*8),w.time*1.8)
        end)
      end
      if a.perishAt then
        local left=max(0,a.perishAt-w.time)
        layer(add,a.x,a.y,false,function() countdown(r,left) end)
      end
      if st.haunted then
        layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function() haunt(r,w.time) end)
      end
    end
  end
  for _,f in ipairs(w.trickFX or {}) do
    if f.kind=='decoy' then
      layer(add,f.x,f.y,false,function() pop(ice,unit(f.age/f.duration),11) end)
    end
  end
  for _,e in ipairs(s.vfx.veil) do
    local t=unit(e.age/e.life)
    if e.name=='stream' then
      local a,b=e.from,e.to
      local x,y=a.x+a.hurtX,a.y+a.hurtY
      local dx,dy=b.x+b.hurtX-x,b.y+b.hurtY-y
      if visible(a) and visible(b) and dx*dx+dy*dy<96*96 then
        layer(add,x,y,false,function() stream(dx,dy,t,e.curse) end)
      end
    elseif e.target then
      local a=e.target
      if visible(a) then layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function() draw(e,t) end) end
    else
      layer(add,e.x,e.y,e.name=='SPLASH' or e.name=='PERISH_SONG',function() draw(e,t) end)
    end
  end
end
return M
