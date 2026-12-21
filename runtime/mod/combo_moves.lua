-- Close strikes use the attack clock for the moving weapon and the damage
-- callback for contact. A missed swing still finishes its gesture.
local K,emitters=...
local S,g=K.sim,love.graphics
local sin,cos,pi,min,max=math.sin,math.cos,math.pi,math.min,math.max
local M={moves={COMET_PUNCH=true,WIDE_SLASH=true,FURY_SWIPES=true,VICEGRIP=true,
  DIZZY_PUNCH=true,FURY_ATTACK=true,DOUBLESLAP=true,FALSE_SWIPE=true}}
local ink={.15,.1,.26}
local white={1,1,.96}
local butter={1,.94,.59}
local gold={1,.68,.08}
local orange={.99,.34,.07}
local red={.73,.07,.19}
local rose={1,.29,.44}
local pink={1,.68,.76}
local purple={.52,.28,.86}
local lilac={.83,.69,1}
local blue={.13,.35,.85}
local sky={.29,.85,1}
local jade={.03,.47,.43}
local mint={.36,1,.76}
local function unit(t) return max(0,min(1,t)) end
local function out(t) return 1-(1-unit(t))^3 end
local function color(c,a) g.setColor(c[1],c[2],c[3],a) end
local function poly(c,a,...) color(c,a);g.polygon("fill",...) end
local function line(c,a,w,...) color(c,a);g.setLineWidth(w);g.line(...) end
local function shine(x,y,r,c,a)
  poly(c,a,x-r,y,x,y-2,x+r,y,x,y+2)
  poly(c,a,x,y-r*1.2,x+1.6,y,x,y+r*1.2,x-1.6,y)
  color(white,a);g.rectangle("fill",x-1,y-1,2,2)
end
local function star(x,y,r,h,a)
  for border=1,0,-1 do
    local size=r+border*1.6
    color(border==1 and ink or butter,a)
    local u,v=size*cos(h),size*sin(h)
    for j=1,10 do
      local f=h+j*pi/5
      local d=j%2==1 and .48*size or size
      local dx,dy=d*cos(f),d*sin(f)
      g.polygon("fill",x,y,x+u,y+v,x+dx,y+dy)
      u,v=dx,dy
    end
  end
  color(white,a);g.rectangle("fill",x-1,y-1,2,2)
end

-- Four-tone silhouettes. Merge horizontal runs once at load time.
local function stamp(rows)
  local runs={}
  for y,row in ipairs(rows) do
    local x=1
    while x<=#row do
      local i=x
      repeat x=x+1 until row:sub(i,i)~=row:sub(x,x)
      local k=tonumber(row:sub(i,i))
      if k then runs[#runs+1]={k,i-1-#row/2,y-1-#rows/2,x-i} end
    end
  end
  return function(palette,alpha)
    for _,v in ipairs(runs) do
      color(palette[v[1]],alpha)
      g.rectangle("fill",v[2],v[3],v[4],1)
    end
  end
end
local fist=stamp{
  ".....11111...", "...11344431..", "..1334333331.", "1123433333321",
  "1433333333221", "1423333333321", "1422333333221", "112221113321.",
  "..1123331221.", "....1222211..", ".....1111...."}
local palm=stamp{
  ".......111...", ".....113431..", "...113143311.", "..14314331431",
  "..14334331331", "..14333333321", "...1333333321", "..11333333321",
  ".14343333321.", "..1333333221.", "...12233221..", "....113331...", "......111...."}
local hot={ink,orange,gold,white}
local dizzy={ink,purple,lilac,white}
local glove={ink,rose,pink,white}

local function comet(d,big,phase,a)
  local w=big and 7 or 5
  local l=d*(.88+.12*cos(phase))
  for j=-1,1 do
    local y=j*w*.68
    poly(blue,.93*a,1,y-2,1,y+2,-l*(1-.35*math.abs(j)),y*1.5+sin(phase+j)*2)
  end
  poly(sky,a,2,-w,5,0,2,w,-l,0)
  poly(white,a,0,-w*.65,4,0,0,w*.65,-l*.7,0)
  if big then
    color(orange,a);g.circle("fill",0,0,6)
    color(gold,a);g.circle("fill",0,0,5)
    shine(0,0,6,white,a)
  end
end
function M.shot(p,x,y)
  g.push("all");g.translate(x,y);g.rotate(math.atan2(p.dy,p.dx))
  comet(min(30,6+p.distance),true,p.age*43,1)
  g.pop()
  return true
end
local function punch(n,r,beat,t,a)
  local heavy=n=="DIZZY_PUNCH"
  local side=beat==2 and -1 or 1
  local u=unit(t+1)^2-out((t-.17)*1.28)
  local d=9+(r-15)*u
  g.translate(d,(1-u)*side*7)
  if heavy then
    for j=-1,1,2 do
      local h=j*(.75+4*t)
      local y=sin(h)*8
      line(purple,.92*a,3,-d*.75,j*5,-6,y,1,y*.5)
      line(lilac,a,1,-d*.75,j*5,-6,y,1,y*.5)
    end
  else comet(max(6,d-3),false,11*t,a) end
  g.rotate(side*(1-u)*.55)
  g.scale(1.2,side*1.2)
  fist(heavy and dizzy or hot,a)
end

-- Sample the actual sector against cover. The moving light runs along its
-- rim while the trailing edge narrows, including on a missed swing.
local function sweep(w,x,y,c,tune,offset,t,a)
  local r=c.contactReach or tune.range
  local half=math.rad(tune.contact_half_angle)
  local h=math.atan2(c.dy,c.dx)
  local block=S.coverQuery(w,x,y,r,offset)
  local start=-1+2*unit((t-.24)/.76)^1.4
  local finish=-1+2*out((t+.32)*1.72)
  local px,py,pu,pv
  for i=0,28 do
    local k=i/28
    local theta=half*(start+(finish-start)*k)
    local dx,dy=r*cos(theta+h),r*sin(theta+h)
    local len=r*(block(dx,dy) or 1)
    local width=(2+7*sin(k*pi))*(1-max(0,t)*.55)
    local u,v=cos(theta),sin(theta)
    local bx,by=u*len,v*len
    local ix,iy=u*max(0,len-width),v*max(0,len-width)
    if px then
      poly(jade,.74*a,px,py,bx,by,ix,iy,pu,pv)
      line(mint,a,3,px,py,bx,by)
      line(white,a,1.5,px,py,bx,by)
      if i<22 then line(mint,.76*a,1,pu,pv,ix,iy) end
    end
    px,py,pu,pv=bx,by,ix,iy
  end
  shine(px,py,5,mint,a)
end
local function rake(r,side,t,a)
  g.push()
  g.translate(r-4,0);g.scale(1,side);g.rotate(.54)
  local top=-15+30*unit((t-.11)/.89)
  local tip=-15+30*out((t+.29)*1.72)
  for i=-1,1 do
    local x=i*5
    local y=tip-2*math.abs(i)
    local mid=(top+y)*.5
    if y>top then
      poly(red,a,x+2,top,x+3,mid,x,y+2,x-1,mid)
      poly(rose,a,x+2,top,x+2,mid,x,y,x,mid)
      line(white,a,1.3,x+2,top,x+1,mid,x,y)
    end
  end
  g.pop()
end
local function pincer(r,t,a)
  local open=t<0 and 1-out((t+.48)*2.1) or out((t-.6)*2.5)*.5
  local d=r-3-out((t-.32)*1.6)*7
  g.translate(d,0)
  for j=-1,1,2 do
    g.push();g.scale(1,j*.75);g.translate(0,-3-10*open);g.rotate(-.4*open)
    poly(ink,a,-13,-2,-8,-9,2,-10,9,-6,12,1,5,-2,-8,1)
    poly(red,a,-12,-3,-7,-8,2,-9,8,-5,10,-1,-6,0)
    poly(orange,a,-11,-4,-7,-8,1,-8,8,-5,3,-5,-6,-3)
    line(butter,a,1.6,-8,-6,-5,-8,1,-8)
    for x=-6,4,5 do poly(white,a,x,-3,x+4,-3,x+2,0) end
    g.pop()
  end
end
local function thrust(r,beat,t,a)
  local final=beat==3
  local sign=final and 0 or beat==1 and 1 or -1
  local u=unit(1+t*2)^2-out((t-.36)*1.57)
  local d=r*u
  local width=final and 7 or 5
  g.translate(4,sign*8);g.rotate(-sign*.36)
  poly(ink,a,-1,-width,d+3,0,-1,width)
  poly(gold,a,0,1-width,d+1,0,0,width-1)
  poly(white,a,0,1-width,d,0,4,0)
  for j=0,1 do
    local x=3+j*4
    line(ink,a,2,x,-width*.55,x+2,0,x,width*.55)
  end
  if final then
    for j=-1,1,2 do
      local curl=sin(10*t)*j*5
      line(orange,a,2,0,8*j,d*.5,5*j+curl,d*.9,-curl)
      line(white,a,1,0,9*j,d*.5,6*j+curl,d*.9,-curl)
    end
  end
end
local function slap(r,beat,t,a)
  local sign=beat==2 and -1 or 1
  local theta=(2*unit((t+.34)*1.3)-1)*1.04
  local scale=beat==3 and 1.32 or 1
  g.scale(1,sign);g.rotate(theta)
  for j=-1,1,2 do
    local d=r-3+j*4
    line(rose,.85*a,2,d*.77,-12,d*.95,-6,d,0)
    line(white,.9*a,1,d*.77,-12,d*.95,-6,d,0)
  end
  g.translate(r-2,0);g.rotate(.8);g.scale(scale,scale)
  palm(glove,a)
end
local function feint(r,t,a)
  local start=unit((t-.19)*1.35)
  local stop=out((t+.17)*3.65)
  local x,y=r-2,-15
  g.translate(x,0);g.rotate(-.68)
  local low,high=y+32*start,y+32*stop
  poly(jade,a,0,low,3,(low+high)/2,0,high,-1,(low+high)/2)
  line(white,a,1.6,0,low,1,high)
  shine(0,high,4,mint,a)
end

local duration={FURY_SWIPES=.17,DOUBLESLAP=.18,VICEGRIP=.28,WIDE_SLASH=.23,FALSE_SWIPE=.16}
function M.live(w,actor,c,n,add,layer,reach)
  local tune=S.config(w.library.moves[c.key])
  local beat=(c.pulse or 0)+1
  local elapsed=c.age-c.release-(beat-1)*(tune.hit_interval or 0)
  local life=duration[n] or .18
  local wind=n=="VICEGRIP" and .175 or .085
  -- Start the next windup in the gap between pulses, even after a miss.
  if beat<(tune.hit_count or 1) and elapsed>=tune.hit_interval-wind then
    beat,elapsed=beat+1,elapsed-tune.hit_interval
  end
  if elapsed>=life or elapsed<=-wind or n=="COMET_PUNCH" and beat==3 then return end
  if reach<5 and n~="WIDE_SLASH" then return end
  local t=elapsed/(elapsed<0 and wind or life)
  local a=unit((1+t)*1.7)*unit((1-t)*2.4)
  local x,y=actor.x+actor.emitterX,actor.y+actor.emitterY
  layer(add,x,y,false,function()
    g.rotate(math.atan2(c.dy,c.dx))
    if n=="WIDE_SLASH" then
      if t>-.32 then sweep(w,x,y,c,tune,-actor.emitterY,t,a) end
    elseif n=="FURY_SWIPES" then
      if t>-.29 then
        rake(reach,beat==2 and -1 or 1,t,a)
        if beat==3 then rake(reach,-1,t-.04,a) end
      end
    elseif n=="VICEGRIP" then pincer(reach,t,a)
    elseif n=="FURY_ATTACK" then thrust(reach,beat,t,a)
    elseif n=="DOUBLESLAP" then slap(reach,beat,t,a)
    elseif n=="FALSE_SWIPE" then
      if t>-.17 then feint(reach,t,a) end
    else punch(n,reach,beat,t,a) end
  end)
end

local function flares(c,t,count,r,span)
  local alpha=unit((1-t)*2)
  for j=0,count-1 do
    local h=span*(j/(count-1)-.5)
    local d=r*(.63+.37*out(t))*(j%2==0 and 1 or .78)
    local tail=d*(.35+.65*t)
    local x,y=cos(h),sin(h)
    local w=2.5*(1-t)
    poly(c,alpha,tail*x-w*y,tail*y+w*x,d*x,d*y,tail*x+w*y,tail*y-w*x)
    line(white,alpha,1,tail*x,tail*y,d*x,d*y)
  end
end
local function leaf(t,a)
  g.translate(6+5*sin(t*pi),-5-11*sin(t*pi*.9))
  g.rotate(t*3-.5)
  poly(jade,a,0,-6,3,-1,2,3,-1,5,-3,1)
  poly(mint,a,0,-6,2,-1,-1,4,-2,0)
  line(white,a,1,0,-3,-1,5)
end
local function contact(e,t)
  local n,beat=e.name,e.beat
  local a=unit((1-t)*2)
  local final=beat==3
  g.rotate(e.angle)
  if e.cut then
    for side=-1,1,2 do
      local y=side*(2+14*out(t))
      line(jade,a,3,-6,y-side*5,7,y+side*5)
      line(white,a,1,-6,y-side*5,7,y+side*5)
    end
    shine(0,0,11*(1-t),mint,a)
  elseif e.miss then
    for j=-1,1 do shine(j*4,8*j*t,3*(1-t),sky,a) end
  elseif n=="FALSE_SWIPE" then
    shine(1,1,7*(1-t),mint,a)
    if e.spared then g.rotate(-e.angle);leaf(t,a) end
  elseif n=="WIDE_SLASH" then
    local d=13+out(t)*8
    poly(mint,a,-3,-d,2,0,3,d,-2,0)
    line(white,a,1.5,-3,-d,3,d)
    shine(0,0,9*(1-t),white,a)
  elseif n=="VICEGRIP" then
    flares(butter,t,6,18,5.7)
  elseif n=="FURY_ATTACK" then
    flares(gold,t,5,final and 27 or 19,final and 3 or 2)
    if final then
      color(orange,a);g.setLineWidth(2)
      g.ellipse("line",out(t)*9,0,4,6+10*out(t))
    end
  elseif n=="FURY_SWIPES" then
    g.rotate(beat==2 and -.93 or .93)
    flares(rose,t,3,final and 24 or 20,2.6)
  elseif n=="DOUBLESLAP" then
    g.rotate(beat==2 and -.62 or .62)
    flares(rose,t,4,final and 21 or 16,3.6)
    for j=-1,1,2 do
      star(9+8*out(t),j*(4+5*t),final and 5 or 3,t*4,a)
    end
  elseif n=="DIZZY_PUNCH" then
    flares(purple,t,9,24,5.6)
    shine(1,0,11*(1-t),butter,a)
  else
    flares(final and sky or gold,t,final and 11 or 5,final and 29 or 19,final and 5.8 or 2.5)
    if final then
      g.rotate(-.35+1.6*t)
      shine(0,0,14*(1-t),gold,a)
      for j=-1,1,2 do star(j*(10+10*t),-10*t,5,4*t,a) end
    end
  end
end
function M.paint(e,t,add,layer,visible)
  if not e.target then
    layer(add,e.x,e.y,false,function() contact(e,t) end)
    return
  end
  local b=e.target
  if b.battler~=e.battler or not visible(b) or b.statuses[e.status]~=e.condition then return end
  layer(add,b.x+b.hurtX,b.y+b.hurtY,false,function()
    local a=unit(t*8)*unit((1-t)*4)
    if e.status=="confuse" then
      color(lilac,a);g.setLineWidth(1);g.ellipse("line",0,-13,13,4)
      for j=0,2 do
        local h=t*9+j*2*pi/3
        star(13*cos(h),-13+4*sin(h),4,t*5,a)
      end
    else
      for j=-1,1,2 do
        local x=j*(11+5*(1-a))
        line(red,a,3,x-j*4,-4,x,-4,x,6,x-j*4,6)
        line(butter,a,1,x-j*4,-4,x,-4,x,6,x-j*4,6)
      end
    end
  end)
end
function M.hit(s,n,b,c,beat,spawn)
  local spared=n=="FALSE_SWIPE" and b.hp==1
  local e=spawn(s,"combo",n,b.x+b.hurtX,b.y+b.hurtY,spared and .44 or beat==3 and .29 or .2)
  e.angle,e.beat,e.spared=math.atan2(c.dy,c.dx),beat,spared
  return true
end
function M.attach(s,name,spawn)
  local w=s.world
  w.onShotCut=function(c,x,y)
    local e=spawn(s,"combo","WIDE_SLASH",x,y,.24)
    e.angle,e.cut=math.atan2(c.dy,c.dx),true
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,ok)
    if status then status(a,b,r,c,ok) end
    if not ok or not c then return end
    local n=name(c.key)
    local k=n=="DIZZY_PUNCH" and "confuse" or n=="VICEGRIP" and "root"
    if k and b.statuses[k] then
      local e=spawn(s,"combo",n,b.x,b.y,min(.85,b.statuses[k].remaining))
      e.target,e.battler,e.status,e.condition=b,b.battler,k,b.statuses[k]
    end
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,b,connected,obstacle)
    if ended then ended(a,p,r,reason,b,connected,obstacle) end
    if p.shockwave and not connected and reason~="clash" then
      local x,y=emitters.projectilePosition(w,p,S.config(r),S)
      local e=spawn(s,"combo","COMET_PUNCH",x,y,.19)
      e.angle,e.miss=math.atan2(p.dy,p.dx),true
    end
  end
end
return M
