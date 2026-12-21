-- Venom, pollen and caustic liquids. All distances in native pixels.
-- Gas and Smog are drawn directly from the field, including displacement by wind.
local kernel,moves,emitters=...
local S,g=kernel.sim,love.graphics
local sin,cos,pi,min,max=math.sin,math.cos,math.pi,math.min,math.max
local tau=2*pi
local T={}
local function unit(t) return min(1,max(0,t)) end
local function ease(t) return 1-(1-unit(t))^3 end
local ink={.14,.045,.23}
local ice={1,1,.95}
local mint={.60,1,.72}
local lime={.85,1,.23}
local pink={1,.44,.86}
local venom={{1,.89,1},pink,{.76,.12,.77},{.37,.04,.56}}
local acid={{1,1,.83},lime,{.33,.84,.12},{.04,.38,.27}}
local armor={{.95,1,.94},mint,{.04,.91,.68},{.04,.39,.48}}
local tar={{1,.92,.99},{.81,.56,1},{.48,.24,.79},{.25,.09,.44}}
local bomb={{1,1,.82},{1,.63,.18},{1,.19,.56},{.56,.025,.38}}
local soot={{1,.92,.66},{1,.55,.23},{.53,.35,.56},{.24,.13,.34}}
local palette={
  ACID=acid,ACID_ARMOR=armor,SLUDGE=tar,SLUDGE_BOMB=bomb,POISON_GAS=venom,
  POISON_STING=venom,POISON_FANG=venom,TOXIC=venom,POISONPOWDER=tar,SMOG=soot,
}
local function move(key)
  local r=moves[key]
  if r and r.move_type=="POISON" then return (r.borrowedFrom or key):match(":MOVE_(.+)$") end
end
function T.replaces(key) return palette[move(key)] end
local function layer(add,x,y,back,draw)
  local e=add(x,y,function(px,py)
    g.translate(px,py)
    g.setLineStyle("rough")
    draw()
  end)
  e.kind="combat_vfx"
  e.fixedPriority,e.priority,e.subpriority=true,2,back and 512 or 1
end
local function color(c,a) g.setColor(c[1],c[2],c[3],a or 1) end
local function disc(x,y,r,c,a)
  color(c,a);g.circle("fill",x,y,r)
end
local function line(c,width,a,...)
  color(c,a);g.setLineWidth(width);g.line(...)
end
local function shine(x,y,r,c,a)
  color(c,a)
  g.polygon("fill",x-r,y,x,y-1.7,x+r,y,x,y+1.7)
  g.polygon("fill",x,y-r,x-1.7,y,x,y+r,x+1.7,y)
  color(ice,a);g.rectangle("fill",x-1,y-1,2,2)
end
local function bead(x,y,r,p,a)
  if r<1.6 then disc(x,y,r,p[2],a);return end
  disc(x,y,r+.7,ink,a)
  disc(x,y,r,p[4],a)
  disc(x,y-r*.18,r*.82,p[3],a)
  disc(x-r*.22,y-r*.38,r*.47,p[2],a)
  disc(x-r*.36,y-r*.45,max(.8,r*.23),p[1],a)
end
-- Small hand-pixelled death's head for *successful* bad poison.
local mask={"   #####   "," ##+++++## "," #+*****+# ","#+*******+#","#+##***##+#",
  "#*###*###*#","#*##***##*#"," #**###**# ","  #*****#  ","  #*#*#*#  ","   # # #   "}
local function skull(x,y,size,c,a)
  g.push();g.translate(x,y);g.scale(size)
  for row,str in ipairs(mask) do
    for col=1,#str do
      local ch=str:sub(col,col)
      if ch~=" " then
        color(ch=="#" and ink or ch=="+" and ice or c,a)
        g.rectangle("fill",col-6.5,row-6.5,1,1)
      end
    end
  end
  g.pop()
end

local function needle(r,a)
  g.push();g.scale(r)
  color(ink,a);g.polygon("fill",-12,-5,-2,-3,9,0,-2,3,-12,5,-7,0)
  color(pink,a);g.polygon("fill",-10,-3,-2,-2,7,0,-2,2,-10,3,-5,0)
  color(ice,a);g.polygon("fill",-6,0,-3,-1.7,7,0,-3,1.4)
  color(venom[3],a);g.polygon("fill",-6,0,6,0,-4,2)
  g.pop()
end
local function warhead(t,r,a)
  -- Tarry casing and incandescent seams. The lobes counter-rotate as it swells.
  for i=0,4 do
    local h=t*7+i*tau/5
    bead(r*.74*cos(h),r*.74*sin(h),r*.46,tar,a)
  end
  bead(0,0,r,bomb,a)
  for i=0,2 do
    local h=-t*11+i*tau/3
    color(ink,a);g.setLineWidth(2)
    g.arc("line","open",0,0,r*.77,h,h+1.37,8)
    disc(r*.77*cos(h),r*.77*sin(h),1.2,ice,a)
  end
end
function T.shot(s,p,x,y,progress)
  local name=move(p.key)
  if not palette[name] then return false end
  local age=p.age
  g.push("all");g.translate(x,y);g.setLineStyle("rough")
  g.rotate(math.atan2(p.dy,p.dx))
  if name=="POISON_STING" then
    color(venom[3],.86);g.polygon("fill",-4,-2,-26,0,-4,2)
    line(pink,1,.85,-24,0,-7,0)
    needle(1,1)
    shine(-4,0,3+sin(age*31),lime,1)
  elseif name=="ACID" then
    for i=10,1,-1 do
      local f=i/10
      local v=sin(age*24-i*.65)*3*f
      bead(-i*2.1,v,4.2-3.3*f,acid,1-.5*f)
    end
    bead(0,0,4.6,acid,1)
    line(ice,1,1,-11,-1,-2,-2,2,-1)
  elseif name=="SLUDGE" then
    for i=1,4 do
      local u=(age*2+i*.25)%1
      local h=sin(age*13+i*2)*4*u
      bead(-u*20,h,4-3*u,tar,1-u*.5)
    end
    g.scale(1.2+.15*sin(21*age),1-.14*sin(21*age))
    bead(-3,3,3.6,venom,1)
    bead(0,0,5.6,tar,1)
    bead(-2,-4,2.3,tar,1)
  else
    warhead(age,6.8+.6*sin(age*23)+progress,1)
    shine(-6,-4,4+2*sin(age*33),bomb[2],1)
  end
  g.pop()
  return true
end

-- Venom hangs from the longer canines until the jaws snap together.
local function jaws(t,charge,bitten)
  local gap=charge and 7+6*t or bitten and 7-4*ease(t*3)+7*t^4 or 13-12*ease(t*2.6)+7*t^4
  local a=charge and t or unit(2-2*t)
  for side=-1,1,2 do
    g.push();g.scale(1,side);g.translate(0,-gap)
    line(ink,5,a,-11,2,-6,-2,5,-3,12,1)
    line(venom[3],3,a,-11,2,-6,-2,5,-3,12,1)
    for i=-2,2 do
      local x=i*4.4
      local h=(i==-2 or i==2) and 10 or 4
      local y=math.abs(i)-2
      color(ink,a);g.polygon("fill",x-3,y,x+3,y,x+1,y+h*.6,x-2,y+h)
      color(mint,a);g.polygon("fill",x-2,y,x+2,y,x,y+h*.6,x-1.5,y+h-2)
      line(ice,1,a,x-1,y,x-1,y+h*.47)
    end
    g.pop()
  end
  if gap>8 then bead(7,10-gap,1.8,acid,a) end
end
local function toxic(t,r)
  local u=ease(t*2.6)
  local a=unit(2-2*t)
  -- Two opposing spirals, tapering toward the caster and peeling off at range.
  for side=-1,1,2 do
    for i=0,12 do
      local f=u*(.2+i/15)
      local y=side*sin(f*8-t*12)*(2+f*9)
      bead(f*r,y,1.4+i/7,side==1 and venom or acid,a*(.38+i/20))
    end
  end
end
local function shell(t,charge)
  local a=charge and t or unit((1-t)*2.4)
  local f=charge and t or ease(t*3)
  local r=12+3*f
  for i=0,9 do
    local h=i*tau/10+t*3
    local y=charge and 8-f*9 or 9-23*f+23*t^3
    bead(cos(h)*r,y+sin(h)*6,2+sin(h*3),armor,a)
  end
  if charge then return end
  g.push();g.translate(0,7-8*f+13*t^4);g.scale(.6+.4*f,.12+.88*f)
  color(armor[3],.21*a)
  g.polygon("fill",-14,-8,0,-13,14,-8,11,7,0,15,-11,7)
  for side=-1,1,2 do
    g.push();g.scale(side,1)
    line(ink,4,a,0,-13,14,-8,11,7,0,15)
    line(armor[2],2,a,0,-13,14,-8,11,7,0,15)
    line(ice,1,a,0,-11,12,-7,10,1)
    line(armor[2],2,a,0,9,7,3,8,-2)
    shine(12,-8,4+sin(t*21)*2,ice,a)
    g.pop()
  end
  g.pop()
end

-- Light seed heads float farther than the heavier clumps of pollen.
local function powder(t,r,cling)
  local a=unit((1-t)*2)
  local f=cling and 1 or ease(3*t)
  local n=cling and 18 or 64
  for i=1,n do
    local h=i*2.39996+.46*f+t*(cling and 4 or .32)
    local d=r*f*(cling and .8+.15*sin(i*7) or .25+.75*math.sqrt(i/n))
    local x,y=d*cos(h),d*sin(h)-7*sin(t*pi)+12*t*t
    if i%5==0 then
      for j=0,3 do
        local ang=j*pi*.5+h+t*3
        disc(x+cos(ang)*2,y+sin(ang)*2,1.45,pink,a)
      end
      disc(x,y,1.2,lime,a)
    elseif i%3==0 then
      shine(x,y,2+1.5*sin(14*t+i),tar[2],a)
    else
      disc(x,y,2.3,tar[4],a)
      disc(x,y-1,1.6,i%2==0 and pink or mint,a)
    end
  end
end

-- Quantized rolling vapour. Use local UVs so wind moves the texture with
-- its field, independent of camera motion, shake and hit stop.
local vapor,quad
local function vaporBody(r,age,smog,a)
  if not vapor then
    quad=g.newMesh({{0,0,0,0},{1,0,1,0},{1,1,1,1},{0,1,0,1}},"fan","static")
    vapor=g.newShader([[
      extern float age;
      extern float ash;
      vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec2 p=2.*uv-1.;
        float d=length(p);
        if (d>1.) discard;
        float t=age*(2.+ash);
        float a=(.58-ash)*sin(3.*d-t);
        p=mat2(cos(a),sin(a),-sin(a),cos(a))*p;
        p.y+=.13*t;
        vec2 q=7.*p+sin(5.*p.yx+t);
        float f=cos(q.x+.5*t)+cos(q.y)+.65*sin(q.x-q.y-t);
        f+=.4*cos(2.4*q.x+sin(3.*q.y+t));
        f+=1.8-3.*d*d;
        vec3 c=mix(vec3(.24,.04,.39),vec3(.15,.10,.22),ash);
        if (f>-.6) c=mix(vec3(.43,.08,.6),vec3(.28,.18,.39),ash);
        if (f>.4) c=mix(vec3(.65,.19,.73),vec3(.46,.31,.51),ash);
        if (f>1.6) c=mix(vec3(.86,.36,.82),vec3(.66,.49,.56),ash);
        if (f>2.6) c=mix(vec3(1.,.66,.92),vec3(.91,.65,.48),ash);
        return color*vec4(c,f< -1.1 ? .25 : .73);
      }
    ]])
  end
  vapor:send("age",age)
  vapor:send("ash",smog and 1 or 0)
  color(ice,a)
  g.setShader(vapor)
  g.draw(quad,-r,-r,0,r*2,r*2)
  g.setShader()
end

-- Smog has a single half-second check. Its shrinking amber ring flashes at
-- that instant, after which only fading ash remains. Gas stays hazardous.
local function cloud(f)
  local age,r=f.age,f.radius
  local smog=f.kind=="smog"
  local p=smog and soot or venom
  local a=unit((f.duration-age)/.48)
  local active=not smog or not f.checked
  local spread=.33+.67*ease(age/.23)
  if not active then a=a*(.22+.78*unit(1-(age-.5)/.42)) end
  disc(0,0,r,p[4],a*.20)
  vaporBody(r*spread,age,smog,a)
  local n=smog and 18 or 14
  for i=1,n do
    local h=i*2.4+age*(smog and -.37 or .41)
    local u=(age*.84+i*.312)%1
    local d=spread*(r-6)*(.65+.35*i/n)
    local x,y=cos(h)*d,sin(h)*d-8*u
    local size=(6+4*sin(u*pi))*(smog and 1.22 or 1)
    local opacity=sin(pi*u)*a*.87
    disc(x,y,size,p[4],opacity*.7)
    disc(x-1,y-2,size*.86,p[3],opacity*.63)
    disc(x-3,y-4,size*.56,smog and tar[2] or pink,opacity*.52)
    if i%3==0 then bead(x+4,y-4,2.1,smog and bomb or acid,opacity) end
  end
  if active then
    color(p[2],.86*a);g.setLineWidth(1);g.circle("line",0,0,r)
    for i=0,15 do
      local h=i*tau/16+age*.26
      disc(r*cos(h),r*sin(h),1.3,i%2==0 and ice or p[2],a)
    end
  end
  if smog then
    if active then
      color(soot[2],a);g.setLineWidth(2);g.circle("line",0,0,max(1,r*(1-age/.5)))
    elseif age<.75 then
      color(ice,unit((.75-age)*4));g.setLineWidth(2);g.circle("line",0,0,2+r*ease((age-.5)*4))
    end
  else
    color(lime,a);g.setLineWidth(2)
    g.arc("line","open",0,0,r,-pi/2,-pi/2+tau*unit(1-age/f.duration),56)
  end
end

local function windup(name,t,r)
  local p=palette[name]
  if name=="ACID_ARMOR" then shell(t,true)
  elseif name=="POISON_FANG" then g.translate(r+4,0);jaws(t,true)
  elseif name=="POISON_STING" then g.translate(r+2,0);needle(.5+.4*t,t);shine(5,0,4*t,lime,t)
  elseif name=="SLUDGE_BOMB" then g.translate(r,0);warhead(t,3+4*t,t)
  elseif name=="POISON_GAS" or name=="SMOG" or name=="POISONPOWDER" then
    for i=0,7 do
      local h=i*pi/4+t*1.7
      local d=22-13*t
      local x,y=d*cos(h),d*sin(h)
      if name=="POISONPOWDER" then shine(x,y,4,pink,t)
      else bead(x,y,2+2*t,p,t) end
    end
  else
    for i=0,4 do
      local h=i*tau/5+t*4
      local d=(1-t)*12+2
      bead(r+d*cos(h),d*sin(h),1.5+1.5*t,name=="TOXIC" and i%2==0 and acid or p,t)
    end
    bead(r,0,1+4*t,p,t)
  end
end

local function splash(e,t)
  local p=palette[e.name]
  local f=ease(t)
  local a=unit(2-2*t)
  local heavy=e.name=="SLUDGE_BOMB"
  local needleHit=e.name=="POISON_STING"
  local n=heavy and 16 or 9
  local size=(heavy and 26 or needleHit and 12 or 17)*(e.miss and .72 or 1)
  if heavy then
    for i=0,5 do
      local h=i*pi/3+t
      local x,y=cos(h)*size*.62*f,sin(h)*size*.62*f
      bead(x,y,8*(1-t),tar,a*.82)
      disc(x*.72,y*.72,7*(1-t),bomb[3],unit(1-2*t))
    end
  end
  for i=1,n do
    local h=i*tau/n+.4
    local r=size*(.45+f*.64+.19*cos(i*7))
    local x,y=cos(h)*r,sin(h)*r+size*(t*t-.56*t)
    if needleHit then
      line(venom[3],2,a,x*f,y*f,x,y)
      line(ice,1,a,x*f,y*f,x,y)
    else
      local q=heavy and i%2==0 and tar or p
      local start=.24+.76*f
      line(q[3],max(1,4-4*t),a,start*x,start*y,x,y)
      bead(x,y,(2+i%3)*(1-.72*t),q,a)
    end
  end
  if not e.miss and t<.45 then shine(0,0,size*(.8-t),p[2],unit(1-t/.45)) end
end

local function cling(e,t)
  if e.name=="POISONPOWDER" then powder(t,12,true);return end
  -- Let impact sparks clear before the successful poison cue rises.
  if t<.15 then return end
  t=(t-.15)/.85
  local bad=e.name=="TOXIC" or e.name=="POISON_FANG"
  local a=unit((1-t)*3)
  for i=1,8 do
    local h=i*pi/4+t*3
    local y=sin(h)*7-18*t
    bead(cos(h)*12,y,2+.8*sin(h*3+t*4),i%2==0 and acid or venom,a)
  end
  if bad then
    -- Poison Fang's damage number rises straight up the centre.
    skull(e.side*17*ease(t*4),-8-12*ease(t),1+ease(t*4),lime,a)
  end
end
local function launch(e,t)
  local p=palette[e.name]
  local a=1-t
  for i=-1,1 do
    local h=1.3*i
    local x,y=-cos(h),sin(h)
    local r=4+11*ease(t)
    if e.name=="POISON_STING" then
      line(ice,1,a,x*r*.45,y*r*.45,x*r,y*r)
    else
      bead(x*r*.7,y*r,3-2*t,p,a)
    end
  end
end
function T.collect(s,add,visible)
  local w=s.world
  for _,a in ipairs(w.actors) do
    local c=a.attack
    local coat=a.statuses and a.statuses.acid_armor
    if coat and visible(a) and kernel.behaviors.trackable(a) then
      -- Keep the liquid coating legible while the wearer crosses sludge.
      local life=coat.remaining
      layer(add,a.x+a.hurtX,a.y+a.hurtY,false,function()
        for side=-1,1,2 do
          local u=(life*1.32+side*.25)%1
          local x=side*(9+3*sin(u*pi))
          local y=9-18*u
          local alpha=sin(u*pi)*unit(life*3)
          bead(x,y,2.2,armor,alpha)
          shine(x,y,4,mint,alpha^3)
        end
      end)
    end
    local name=c and not c.released and c.age>=0 and c.release>0 and move(c.key)
    if palette[name] and a.hp>0 and visible(a) then
      local t=unit(c.age/c.release)
      layer(add,a.x+a.emitterX,a.y+a.emitterY,false,function()
        if name~="ACID_ARMOR" then g.rotate(math.atan2(c.dy,c.dx)) end
        windup(name,t,a.emitterForward)
      end)
    end
  end
  for _,f in ipairs(w.sGroundFields or {}) do
    if f.kind=="gas" or f.kind=="smog" then
      layer(add,f.x,f.y,true,function() cloud(f) end)
    end
  end
  for _,e in ipairs(s.vfx.poison) do
    local t=unit(e.age/e.life)
    local a=e.follow
    if not a or visible(a) and a.battler==e.battler then
      local x,y=e.x,e.y
      if a then x,y=a.x+a.hurtX,a.y+a.hurtY end
      layer(add,x,y,false,function()
        if e.contact or e.miss then splash(e,t)
        elseif e.cling then cling(e,t)
        elseif e.name=="POISONPOWDER" then powder(t,e.reach,false)
        elseif e.name=="ACID_ARMOR" then shell(t,false)
        else
          g.rotate(e.angle)
          if e.name=="TOXIC" then toxic(t,e.reach)
          elseif e.name=="POISON_FANG" then g.translate(e.reach,0);jaws(t,false,e.bitten)
          else launch(e,t) end
        end
      end)
    end
  end
end

local function start(s,name,x,y,life,follow)
  local e={name=name,x=x,y=y,life=life,age=0,follow=follow,battler=follow and follow.battler}
  local list=s.vfx.poison
  list[#list+1]=e
  return e
end
function T.attach(s)
  local w=s.world
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local name=move(c.key)
    if not palette[name] then return end
    local tune=S.config(r)
    local x,y=a.x+a.emitterX,a.y+a.emitterY
    if name=="ACID_ARMOR" then
      start(s,name,x,y,.74,c.supportRecipient or a)
    elseif name=="POISONPOWDER" then
      start(s,name,x,y,.72).reach=tune.range
    elseif name=="POISON_FANG" or name=="TOXIC" then
      local reach=c.contactReach or tune.range
      local stop=S.wallTime(w,x,y,c.dx*reach,c.dy*reach,tune.radius,-a.emitterY)
      local e=start(s,name,x,y,name=="TOXIC" and .43 or .33)
      if name=="POISON_FANG" then e.cast=c end
      e.angle=math.atan2(c.dy,c.dx)
      e.reach=reach*(stop or 1)
    end
  end
  local spawn=w.onProjectileSpawned
  w.onProjectileSpawned=function(a,c,r,p)
    if spawn then spawn(a,c,r,p) end
    local name=move(p.key)
    if not palette[name] then return end
    local x,y=emitters.projectilePosition(w,p,S.config(r),S)
    start(s,name,x,y,.2).angle=math.atan2(p.dy,p.dx)
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,victim,connected,obstacle)
    if ended then ended(a,p,r,reason,victim,connected,obstacle) end
    local name=move(p.key)
    if not palette[name] or connected or reason=="clash" then return end
    local x,y=emitters.projectilePosition(w,p,S.config(r),S)
    start(s,name,x,y,name=="SLUDGE_BOMB" and .44 or .29).miss=true
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
    if status then status(a,b,r,c,applied) end
    if not applied or not c then return end
    local name=move(c.key)
    if name=="POISONPOWDER" or name=="TOXIC" or name=="POISON_FANG" or name=="SMOG"
       or name=="POISON_GAS" or name=="POISON_STING" or name=="SLUDGE_BOMB" then
      local e=start(s,name,b.x,b.y,.7,b)
      e.cling=true
      e.side=name=="POISON_FANG" and ((c.dx or 0)<0 and -1 or 1) or 0
    end
  end
end

function T.hit(s,target,cast,recipe,damage)
  local name=move(cast.key)
  if not palette[name] then return false end
  local x,y=target.x+target.hurtX,target.y+target.hurtY
  if name=="POISON_FANG" then
    -- Freeze the closing jaws over the actual contact, including off-axis
    -- catches at the edge of the cone. A whiff still bites at full reach.
    for _,e in ipairs(s.vfx.poison) do
      if e.cast==cast and not e.bitten then
        e.x,e.y,e.reach,e.bitten=x,y,0,true
      end
    end
  end
  local heavy=name=="SLUDGE_BOMB"
  start(s,name,x,y,heavy and .54 or .34).contact=true
  if heavy then
    s.vfx:addRing{x=x,y=y,r0=6,r1=31,life=.3,ramp=bomb,width=2,breakup=.45}
    s.vfx:addTrauma(.28,cast.dx,cast.dy,2)
  end
  return true
end
return T
