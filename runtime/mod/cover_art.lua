-- Temporary field obstacles, painted at native resolution. The solid body
-- owns position, remaining time and damage. Only detached fragments persist.
local g=love.graphics
local sin,cos,pi,min,max=math.sin,math.cos,math.pi,math.min,math.max
local tau=2*pi
local T={}
local function unit(t) return min(1,max(0,t)) end
local function ease(t) return 1-(1-unit(t))^3 end
local ink={.09,.06,.17}
local white={1,1,.96}
local lemon={1,.91,.43}
local amber={1,.58,.11}
local crimson={.92,.14,.19}
local ice={.39,.89,1}
local frost={.78,1,1}
local blue={.12,.53,.93}
local indigo={.23,.23,.64}
local violet={.66,.53,1}
local shale={.34,.13,.18}
local rust={.65,.29,.19}
local clay={.93,.48,.24}
local quartz={1,.81,.49}
local pine={.045,.24,.19}
local jade={.05,.5,.29}
local leaf={.44,.78,.16}
local lime={.86,1,.4}
local rim={ice=frost,stone=quartz,hedge=lime}
local function color(c,a) g.setColor(c[1],c[2],c[3],a or 1) end
local function poly(c,a,...) color(c,a);g.polygon("fill",...) end
local function line(c,w,a,...) color(c,a);g.setLineWidth(w);g.line(...) end
local function disc(c,x,y,r,a) color(c,a);g.circle("fill",x,y,r,10) end
local function star(x,y,r,c,a)
  poly(c,a,x-r,y,x,y-1.5,x+r,y,x,y+1.5)
  poly(c,a,x,y-r,x-1.5,y,x,y+r,x+1.5,y)
  color(white,a);g.rectangle("fill",x-1,y-1,2,2)
end
local function shadow(r)
  color(ink,.38);g.ellipse("fill",0,0,r+3,4.5)
end

-- A bevelled transparent face with the three axes of Sheer Cold's seal
-- suspended inside. A lost corner opens a crack through the entire face.
local function block(chipped,age)
  poly(ink,1,-11,-16,-5,-21,8,-21,11,-18,11,-3,5,3,-9,3,-11,1)
  poly(indigo,1,-9,-15,-4,-19,7,-19,10,-17,10,-4,5,1,-8,1)
  poly(blue,1,-10,-15,5,-15,5,1,-8,1,-10,0)
  poly(ice,1,-9,-14,4,-14,4,-2,-1,0,-9,-2)
  poly(frost,1,-9,-14,-3,-14,-9,-3)
  poly(white,1,-8,-9,-6,-14,-4,-14)
  poly(blue,1,6,-14,10,-17,10,-9,6,-4)
  poly(violet,1,7,-4,10,-8,10,-4,6,0)
  poly(indigo,1,-5,0,3,-9,4,-1)
  poly(violet,1,-9,0,-1,-4,-5,0)
  line(frost,1,1,-9,0,4,1,5,-13,9,-16)
  if not chipped then
    poly(frost,1,-10,-16,-4,-20,7,-20,10,-18,5,-14,-9,-14)
    poly(ice,1,-7,-16,-3,-19,6,-19,4,-16)
    line(white,1,1,-9,-15,-3,-15,2,-19)
    for i=0,2 do
      local x,y=sin(i*pi/3)*5,cos(i*pi/3)*5
      line(white,1,1,-2-x,-7-y,-2+x,-7+y)
    end
    star(-2,-7,2.5,white,1)
    local glow=max(0,cos(age*4))
    if glow>.15 then star(5,-15,5*glow,frost,glow) end
  else
    poly(frost,1,-10,-16,-5,-20,7,-20,9,-18,2,-16,-5,-14)
    poly(blue,1,-6,-16,0,-19,6,-19,1,-16)
    line(ink,3,1,-2,-20,0,-16,-4,-10,1,-8,-3,-5,-1,2)
    line(frost,1,1,0,-19,2,-16,-2,-11,3,-8,-1,-5,1,1)
    line(ink,1.5,1,0,-8,6,-11,8,-9,10,-12)
    line(ink,1.5,1,-3,-5,-6,-7,-10,-6)
    poly(ink,1,-12,-1,-7,-6,-6,2,-11,3)
    poly(ice,1,-11,0,-8,-4,-7,1)
  end
end

-- Lower and wider than the carved Rock Tomb keystone. Keep the red
-- sandstone strata from Rock Slide all the way down to loose scree.
local function crag(chipped)
  poly(ink,1,-12,-4,-8,-12,-1,-16,7,-14,11,-8,12,0,7,3,-7,3,-12,1)
  poly(shale,1,-10,-4,-7,-11,-1,-14,6,-13,9,-8,10,-1,6,1,-6,2,-10,0)
  poly(rust,1,-10,-4,-7,-11,-1,-14,4,-12,5,-5,0,0,-6,1)
  poly(clay,1,-10,-4,-7,-11,-1,-14,4,-12,0,-8,-6,-7)
  poly(quartz,1,-8,-8,-6,-11,0,-14,2,-13,-1,-11)
  poly(clay,1,-9,-2,-5,-6,-1,-5,-5,-4,-7,0)
  poly(rust,1,5,-11,9,-7,9,-3,5,-4)
  line(shale,1.5,1,-6,-7,0,-8,5,-6,9,-8)
  line(quartz,1,1,-5,-8,0,-9,4,-8)
  if chipped then
    line(ink,3,1,2,-14,-3,-10,1,-6,-3,-3,0,2)
    line(quartz,1,1,4,-13,-1,-10,3,-6,-1,-3,2,1)
    line(ink,2,1,1,-6,6,-8,10,-7)
    poly(ink,1,4,2,8,-4,13,0,11,3)
    poly(clay,1,7,1,9,-2,11,0)
  else
    poly(ink,1,-6,-12,-4,-18,3,-19,7,-14,2,-11,-2,-10)
    poly(rust,1,-5,-13,-3,-17,3,-17,5,-14,1,-12,-2,-11)
    poly(clay,1,-5,-13,-3,-17,3,-17,1,-14,-3,-12)
    line(quartz,1,1,-4,-14,-3,-17,2,-17)
  end
  poly(ink,1,-13,2,-10,-3,-6,-1,-5,3)
  poly(clay,1,-11,1,-10,-2,-7,0)
end

local function blade(x,y,angle,length,a)
  g.push();g.translate(x,y);g.rotate(angle);g.scale(length/8)
  poly(ink,a,-1,1,0,-5,4,-8,9,-8,9,-3,5,1)
  poly(jade,a,0,0,1,-4,4,-7,8,-7,7,-3,5,0)
  poly(leaf,a,0,-1,1,-4,4,-7,8,-7,4,-4)
  line(lime,1,a,1,-1,5,-5)
  g.pop()
end
local function flower(x,y,a)
  for i=1,5 do
    local u=i*tau/5
    disc(ink,x+3*cos(u),y+3*sin(u),2.6,a)
  end
  for i=1,5 do
    local u=i*tau/5
    disc(crimson,x+3*cos(u),y+3*sin(u),1.8,a)
  end
  disc(lemon,x,y,1.8,a)
end
local function hedge(chipped,age)
  local sway=sin(4*age)*.095
  for side=-1,1,2 do
    g.push();g.scale(side,1)
    line(ink,5,1,9,1,4,-1,0,-8,6,-14)
    line(rust,3,1,9,1,4,-1,0,-8,6,-14)
    line(quartz,1,1,8,0,5,-1,1,-8,6,-14)
    blade(4,-9,1.03+sway*side,8,1)
    blade(2,-11,.25+sway*side,9,1)
    blade(0,-5,.34,10,1)
    poly(ink,1,5,-7,13,-11,8,-4)
    poly(lemon,1,7,-7,11,-9,8,-6)
    blade(3,-2,.84,7,1)
    g.pop()
  end
  if chipped then
    line(ink,5,1,0,-3,-2,-7,0,-12)
    line(rust,3,1,0,-3,-2,-7,0,-12)
    line(quartz,2,1,-2,-12,2,-11)
    blade(0,-6,-2.2,6,1)
    disc(crimson,0,1,1.5,1)
  else
    blade(-1,-12,-1.08+sway,9,1)
    blade(-1,-12,-.33+sway,8,1)
    blade(1,-12,-1.71+sway,7,1)
    flower(sway*8,-12,1)
  end
end

local function paint(material,chipped,age)
  if material=="ice" then block(chipped,age)
  elseif material=="stone" then crag(chipped)
  elseif material=="hedge" then hedge(chipped,age) end
end
-- A thin arc at ground level runs out with the obstacle's actual timer.
-- Keep the collision footprint and broken silhouette visible until removal.
local function clock(body)
  local left=body.remaining
  local t=unit(left/body.life)
  local warn=left<1
  local glow=warn and .75+.25*cos(left*15) or .92
  local r=body.r+2
  g.push();g.scale(1,.64)
  g.setLineWidth(3);color(ink,.75)
  g.arc("line","open",0,0,r,.3,pi-.3,18)
  g.setLineWidth(1.7);color(warn and amber or rim[body.material],glow)
  g.arc("line","open",0,0,r,.3,.3+(pi-.6)*max(.04,t),18)
  g.pop()
  if warn then
    -- The last second has a separate signal after the arc is too short
    -- to read. Keep it low so it never obscures another fighter.
    for side=-1,1,2 do
      local x=side*(r+1)
      disc(ink,x,3,2.4,glow)
      star(x,3,2+1.7*cos(left*15),amber,glow)
    end
  end
end

-- Called without animation in the reduced-effects renderer too.
function T.draw(body,x,y,animated)
  g.push("all");g.translate(x,y);g.setLineStyle("rough")
  shadow(body.r)
  local age=animated and max(0,body.life-body.remaining) or 1
  local mat=body.material
  g.push()
  if age<.32 then
    if mat=="stone" then
      -- Descend, compress at contact, and settle against the ground.
      local t=unit(age/.13)
      local bounce=unit((age-.13)/.19)
      local squash=.21*sin(tau*bounce)*(1-bounce)
      g.translate(0,-19*(1-t*t))
      g.scale(1+squash,1-squash)
    else
      local t=unit(age/(mat=="ice" and .17 or .30))
      local h=.22+.78*ease(t)+.22*sin(pi*t)
      g.scale(.92+.08*t,h)
    end
  end
  paint(mat,body.hp<=1,age)
  g.pop()
  clock(body)
  g.pop()
end

local function fragment(mat,x,y,angle,r,a)
  if mat=="hedge" then blade(x,y,angle,r*1.46,a);return end
  g.push();g.translate(x,y);g.rotate(angle);g.scale(r/4)
  if mat=="ice" then
    poly(indigo,a,-3,-1,0,-6,3,-1,1,6)
    poly(ice,a,-2,-1,0,-5,2,-1,1,4)
    poly(white,a,-2,-1,0,-5,1,3)
  else
    poly(ink,a,-4,1,-2,-4,2,-4,4,1,1,4,-3,3)
    poly(rust,a,-3,1,-1,-3,2,-3,3,1,1,3,-2,2)
    poly(quartz,a,-3,0,-1,-3,2,-3,-1,0)
  end
  g.pop()
end
local function debris(e,t)
  local mat=e.material
  local broken=e.kind=="break"
  local rising=e.kind=="rise"
  local n=broken and 12 or rising and 7 or 5
  local radius=broken and 24 or 13
  if rising and mat=="stone" then
    -- Align dust with the falling rock's landing, even during a hit freeze.
    if e.age<.13 then return end
    t=unit((e.age-.13)/(e.life-.13))
  end
  local a=unit((1-t)*2.6)
  local base=rising and 0 or -10
  for i=1,n do
    local side=i%2==0 and 1 or -1
    local f=(i*.618)%1
    local x=side*((rising and 7 or 2)+ease(t)*radius*(.16+.84*f))
    local y=base*(1-t)+cos(i*2.4)*4-(broken and 88 or 51)*t*(1-t)*(.65+.5*sin(i*1.8))
    local r=(2.5+1.4*sin(i*5))*(broken and 1.2 or .78)
    if rising and mat=="stone" then
      disc(rust,x,y*.31,3,a*.5)
      disc(quartz,x,y*.31-1,2.5,a*.87)
    elseif rising and mat=="ice" then
      star(x,y,2.8+1.2*cos(t*18+i),ice,a)
    else
      fragment(mat,x,y,t*side*6+i,r,a)
    end
  end
  if not rising and t<.36 then
    local h=unit(1-t/.36)
    if broken then
      color(rim[mat],h);g.setLineWidth(2)
      g.ellipse("line",0,base,6+16*ease(1-h),4+8*ease(1-h))
    end
    star(0,base,(broken and 18 or 10)*h,rim[mat],h)
  end
end
local function melt(e,t)
  local a=unit((1-t)*2.2)
  if t<.43 then
    local f=unit(t/.43)
    g.push();g.scale(1+.18*f,1-f)
    block(e.chipped,1);g.pop()
  end
  for i=0,6 do
    local u=unit((t-i*.044)*1.35)
    local x=sin(i*2.4)*(7+5*u)
    local y=-4-23*u
    local opacity=sin(pi*u)*.66
    disc(ice,x,y,3+u*4,opacity)
    disc(white,x-1,y-2,2+u*4,opacity)
  end
  for i=-2,2 do
    local f=unit((t-.06*(i+2))*1.38)
    local x=i*(3+ease(f)*4)
    local y=-35*f*(1-f)
    disc(blue,x,y,2,a)
    disc(frost,x,y-1,1.4,a)
  end
end
local function burn(e,t)
  local a=unit((1-t)*2)
  for i=-2,2 do
    local x=i*4+5*sin(t*17+i*2)
    disc(ink,x,-9-17*t+sin(i*6),4+2*t,.41*a)
  end
  if t<.38 then
    g.push();g.scale(1,1-t/.38);hedge(e.chipped,0);g.pop()
  end
  for i=-2,2 do
    local x=i*4
    local wiggle=sin(t*17+i*2)
    local h=(23+wiggle*6-3*math.abs(i))*unit(1.65-2*t)
    if h>1 then
      poly(crimson,a,x-5,-1,x-4,-h*.58,x+4*wiggle,-h,x+5,-h*.52,x+4,0)
      poly(amber,a,x-4,-1,x-3,-h*.4,x+2*wiggle,-h*.8,x+4,-h*.36,x+3,0)
      poly(lemon,a,x-2,0,x,-h*.53,x+2,-2)
    end
  end
  for i=1,11 do
    local f=unit((t-i*.03)*1.4)
    local x=(i-6)*2+sin(i*5+f*7)*5*f
    local y=-38*f
    color(i%2==0 and amber or lemon,a)
    g.rectangle("fill",x,y,1.4,2.5)
  end
end
local function disperse(e,t)
  -- Timing out is quiet. Flakes fall close to the footprint, with no
  -- impact flash and no remaining silhouette once the path is open.
  local a=1-t
  for i=1,7 do
    local x=cos(i*2.4)*(7+t*8)
    local y=(sin(i*2.4)*8-11)*(1-t*t)
    if e.material=="hedge" then x=x+sin(t*6+i)*4 end
    fragment(e.material,x,y,i+t*3,3*a+1,a)
  end
end

local duration={rise=.4,chip=.28,["break"]=.52,melt=.61,burn=.63,expire=.36}
function T.attach(s)
  local w=s.world
  local before=w.onCoverEvent
  w.onCoverEvent=function(body,kind)
    if before then before(body,kind) end
    if not rim[body.material] or not duration[kind] then return end
    local list=s.vfx.cover
    list[#list+1]={x=body.x,y=body.y,material=body.material,chipped=body.hp<=1,
      kind=kind,age=0,life=duration[kind]}
  end
end
function T.collect(s,add)
  for _,e in ipairs(s.vfx.cover) do
    local draw=e.kind=="burn" and burn or e.kind=="melt" and melt or e.kind=="expire" and disperse or debris
    local entry=add(e.x,e.y,function(x,y)
      g.translate(x,y);g.setLineStyle("rough")
      draw(e,unit(e.age/e.life))
    end)
    entry.kind="combat_vfx"
    entry.fixedPriority,entry.priority,entry.subpriority=true,2,1
  end
end
return T
