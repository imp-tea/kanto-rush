-- Native-pixel field art. The targeting shapes, cover HP, rush distance and
-- weather clock all belong to the simulation. Only released debris ages here.
local kernel,moves,emitters,cover=...
local g,S,B,Shapes=love.graphics,kernel.sim,kernel.behaviors,kernel.combat_shapes
local sin,cos,pi,min,max=math.sin,math.cos,math.pi,math.min,math.max
local tau=2*pi
local T={draw=cover.draw}
local function unit(t) return min(1,max(0,t)) end
local function ease(t) return 1-(1-unit(t))^3 end
local ink={.115,.064,.155}
local white={1,1,.94}
local gold={1,.78,.21}
local fire={1,.27,.09}
local cyan={.28,1,.94}
local ochre={{1,.94,.73},{.96,.68,.34},{.69,.37,.21},{.39,.19,.18}}
local basalt={{1,.84,.56},{.63,.57,.63},{.37,.29,.38},{.22,.16,.29}}
local jasper={{1,.93,.63},{1,.51,.24},{.72,.20,.12},{.39,.10,.17}}
local jade={{.95,1,.96},cyan,{.10,.53,.57},{.13,.23,.36}}
local sand={{1,.99,.8},{1,.83,.43},{.90,.54,.23},{.59,.34,.19}}
local palettes={
  ROCK_THROW=ochre,ROCK_BLAST=basalt,ROCK_SLIDE=jasper,ROCK_TOMB=ochre,
  ROLLOUT=basalt,ANCIENTPOWER=jade,SANDSTORM=sand,
}
local function name(key)
  local r=moves[key]
  if r and r.move_type=="ROCK" then return (r.borrowedFrom or key):match(":MOVE_(.+)$") end
end
function T.replaces(key) return palettes[name(key)] end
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
local function poly(c,a,...) color(c,a);g.polygon("fill",...) end
local function line(c,w,a,...) color(c,a);g.setLineWidth(w);g.line(...) end
local function arc(r,theta,length,c,w,a)
  color(c,a);g.setLineWidth(w)
  g.arc("line","open",0,0,r,theta,theta+length,max(4,math.ceil(r*length*.55)))
end
local function diamond(x,y,w,h,c,a)
  poly(c,a,x-w,y,x,y-h,x+w,y,x,y+h)
end
local function glint(x,y,r,c,a)
  diamond(x,y,r,1.7,c,a);diamond(x,y,1.7,r,c,a)
  diamond(x,y,1.6,1.6,white,a)
end
-- Split planes keep each stone readable at 5-10 pixels across.
local function chip(x,y,size,angle,p,a)
  g.push();g.translate(x,y);g.rotate(angle);g.scale(size)
  poly(ink,a,-1,0,-.35,-1,1,-.6,.62,.7,-.5,.91)
  poly(p[3],a,-.7,0,-.28,-.77,.7,-.52,.38,.48,-.37,.69)
  poly(p[1],a,-.7,0,-.28,-.77,.62,-.52,.04,.07)
  g.pop()
end
local function stone(x,y,r,angle,p,a)
  g.push();g.translate(x,y);g.rotate(angle);g.scale(r/10)
  poly(ink,a,-11,-2,-7,-9,3,-11,9,-6,11,2,5,10,-5,9,-10,5)
  poly(p[4],a,-9,-2,-6,-8,3,-9,8,-5,9,2,4,8,-4,7,-8,4)
  poly(p[3],a,-9,-2,-6,-8,3,-9,6,-5,3,4,-5,5,-8,2)
  poly(p[2],a,-9,-2,-6,-8,3,-9,6,-5,-3,-3,-6,2)
  poly(p[1],a,-7,-4,-5,-8,3,-9,1,-7)
  poly(p[3],a,4,4,6,-5,9,2)
  poly(p[2],a,-4,7,-8,4,-9,-2,-5,2)
  poly(ink,a,0,-4,4,-3,1,-1,0,2,-1,-1,2,-2)
  g.pop()
end
-- Rock Blast uses a narrower, three-stage volley of heated basalt. The
-- number of glowing seams matches the actual projectile in flight.
local function slug(x,y,shot,t,a)
  g.push();g.translate(x,y)
  local r=4.5+shot*.63
  local heat=shot==3 and fire or gold
  for side=-1,1,2 do
    local flare=(sin(t*28)+1)*3+shot
    poly(ink,.68*a,-4,side*(r+1),-14-flare,side*(r+.5),1,side*(r-1))
    line(heat,1,a,-4,side*r,-13-flare,side*r)
  end
  poly(heat,.87*a,-r,-r,-17-2*shot,0,-r,r)
  poly(white,.9*a,-r,-2,-14,0,-r,2)
  g.scale(1.3,1)
  stone(0,0,r,t*12,basalt,a)
  for i=1,shot do
    local u=1+shot-2*i
    line(heat,1.5,a,u+1,-r*.62,u-1,-.5,u,r*.54)
  end
  glint(r*.6,-r*.5,2+shot*.66,gold,a)
  g.pop()
end
function T.shot(s,p,x,y,progress)
  local n=name(p.key)
  if n~="ROCK_THROW" and n~="ROCK_BLAST" then return false end
  g.push("all");g.translate(x,y);g.setLineStyle("rough")
  local angle=math.atan2(p.dy,p.dx)
  if n=="ROCK_THROW" then
    local tune=S.config(moves[p.key])
    local tangent=pi*(tune.arc_height or 0)*cos(pi*progress)/max(1,p.range or tune.range)
    angle=math.atan2(p.dy-tangent,p.dx)
    g.rotate(angle)
    for i=-1,1,2 do
      local l=12+4*sin(p.age*21+i)
      poly(ochre[1],.86,-l,i*7,-3,i*5,5,i*6)
      chip(-l,i*4,2.3,p.age*10,ochre,.77)
    end
    stone(0,0,7.7,p.age*12-angle,ochre,1)
    arc(8.2,p.age*18,1.62,white,1,1)
  else
    g.rotate(angle);slug(0,0,p.shot or 1,p.age,1)
  end
  g.pop()
  return true
end

-- Rock Tomb's keystone has the same face while falling and as cover.
-- Losing the first HP knocks out the cap and exposes a split in the seal.
local function keystone(y,broken,age)
  g.push();g.translate(0,y)
  poly(ink,1,-12,1,-11,-13,-7,-19,6,-19,11,-14,12,1,5,4,-6,4)
  poly(ochre[4],1,-10,0,-9,-13,-6,-17,5,-17,9,-13,10,0,4,2,-6,2)
  poly(ochre[3],1,-10,0,-9,-13,-6,-17,3,-17,5,0,-6,2)
  poly(ochre[2],1,-10,-3,-9,-13,-6,-17,-4,-12,-6,-4)
  line(ochre[1],1,1,-9,-9,-8,-13,-5,-17,4,-17)
  line(ink,2,1,-9,-4,-3,-3,5,-4,10,-6)
  line(gold,1,1,-9,-5,-3,-4,5,-5,9,-7)
  if broken then
    diamond(-1,-10,5,7,ink,1)
    line(ink,3,1,-4,-18,0,-13,-3,-10,1,-7,-1,-4,3,2)
    line(ochre[2],1,1,-2,-17,2,-13,-1,-10,3,-7,1,-4,5,1)
    chip(9,1,4,.5,ochre,1)
  else
    poly(ink,1,-11,-13,-8,-22,5,-24,11,-16,3,-12,-7,-11)
    poly(ochre[2],1,-9,-14,-7,-20,4,-22,9,-17,3,-14,-6,-13)
    poly(ochre[1],1,-8,-16,-7,-20,4,-22,2,-19)
    poly(ochre[3],1,2,-19,4,-22,9,-17,3,-14)
    diamond(-1,-10,6,8,ink,1)
    diamond(-1,-10,4,6,gold,1)
    diamond(-1,-10,2,4,ochre[4],1)
    glint(-1,-10,2.8+sin(age*7),white,1)
  end
  g.pop()
end
local function warning(r,t,c)
  color(ink,.31);g.ellipse("fill",0,0,r*(.46+.54*t),r*.51)
  color(c,.14+.16*t);g.circle("fill",0,0,r)
  for i=0,3 do
    local theta=i*pi/2+.8*t
    arc(r,theta,1.24,ink,3,.83)
    arc(r,theta,1.24,c,1,1)
    glint(r*cos(theta),r*sin(theta),2+3*t,c,1)
  end
end
local function fallingMark(w,mark,add)
  local tune=S.config(mark.recipe)
  local t=unit(1-(mark.landsAt-w.time)/tune.warning_seconds)
  local h=56*(1-t*t)
  layer(add,mark.x,mark.y,true,function() warning(tune.radius,t,gold) end)
  layer(add,mark.x,mark.y,false,function()
    for i=-2,2 do
      local x=i*5
      line(gold,2,t,x,-12-h,x,-23-h-t*(17+i*3))
      line(white,1,t,x+1,-12-h,x+1,-23-h-t*(11+i*3))
    end
    keystone(-h,false,w.time)
  end)
end
-- Rock Slide's marker follows the live strikePoint until the release tick.
-- Each slab has a different fall angle and size; the apex stone lands last.
local slabs={{-12,-4,6,1},{10,6,7,-1},{-7,7,7,1},{8,-7,8,-1},{0,0,11,1}}
local function avalanche(t)
  for i,v in ipairs(slabs) do
    local f=unit(t*1.32-i*.064)
    local h=56*(1-f*f)
    local x,y=v[1]-v[4]*h*.42,v[2]-h
    local a=unit(t*6)
    line(jasper[2],4,a,x,y,x-v[4]*6,y-16)
    line(white,1,a,x-2,y,x-2-v[4]*8,y-18)
    stone(x,y,v[3],i+f*3,jasper,a)
  end
end

-- Split the weather at the actors' depth. This radial shader keeps the
-- storm's interior translucent and lets the dark gusts break into dunes.
local sandShader,quad
local function gusts(f,a)
  if not sandShader then
    quad=g.newMesh({{0,0,0,0},{1,0,1,0},{1,1,1,1},{0,1,0,1}},"fan","static")
    sandShader=g.newShader([[
      extern float age;
      vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec2 p=uv*2.-1.;
        float r=length(p);
        if(r>1.) discard;
        float angle=atan(p.y,p.x+.00001);
        float h=angle*3.+r*8.-age*4.2;
        float s=sin(h)+.48*cos(3.*h+age*2.)+.62*cos(24.*r+age*6.+sin(2.*h));
        float d=smoothstep(.23,1.,r);
        vec3 c=vec3(.75,.40,.14);
        if(s>-.7) c=vec3(.99,.64,.22);
        if(s>.3) c=vec3(1.,.79,.37);
        if(s>1.2) c=vec3(1.,.94,.65);
        return color*vec4(c,.14+d*(s>1.2 ? .57 : .34));
      }
    ]])
  end
  local r=f.radius
  sandShader:send("age",f.age);g.setShader(sandShader);color(white,a)
  g.draw(quad,-r,-r,0,2*r,2*r)
  g.setShader()
end
local function storm(f,front)
  local t,r=f.age,f.radius
  local a=unit(t*5)*unit((f.duration-t)*2)
  local pulse=unit(1-(t%1)*4)
  if not front then
    gusts(f,a)
    color(ochre[4],.8*a);g.setLineWidth(2);g.circle("line",0,0,r)
    arc(r,-pi/2,max(.01,tau*(1-t/f.duration)),gold,1,a)
    if pulse>0 then arc(r*(1-.4*pulse),0,tau,white,2,pulse*a) end
  end
  for i=1,front and 13 or 33 do
    local h=t*(1.4+i%4*.33)+i*2.4
    local d=front and r*(.82+.12*sin(t*3+i)) or r*(.28+.68*((i*.618)%1))
    local x,y=cos(h)*d,sin(h)*d
    local c=i%2==0 and white or sand[2]
    if front then
      arc(d,h,.19+i%3*.2,ochre[4],2,a*.48)
      arc(d-1,h,.19+i%3*.2,c,1,a*.89)
      if i%3==0 then chip(x,y,2.7,t*6,sand,a) end
    else
      line(c,1,a*.82,x,y,x-sin(h)*4,y+cos(h)*4)
    end
  end
end

-- Teal obelisks rise in succession along the melee sector. The ward
-- orbiting the user is conditional on the real five-second status.
local function obelisk(x,y,h,w,a)
  g.push();g.translate(x,y)
  poly(ink,a,-w,0,-w,-h*.67,0,-h,w,-h*.67,w,0)
  poly(jade[4],a,1-w,-1,1-w,-h*.66,0,2-h,w-1,-h*.66,w-1,-1)
  poly(jade[3],a,1-w,-1,1-w,-h*.66,0,2-h,1,-1)
  poly(cyan,a,1-w,-h*.66,0,2-h,w-1,-h*.66,0,-h*.53)
  line(white,1,a,1-w,-h*.66,0,2-h,0,-h*.53)
  diamond(0,-.32*h,w*.63,h*.17,ink,a)
  diamond(0,-.32*h,w*.34,h*.1,gold,a)
  g.pop()
end
local function ancient(e,t)
  local a=unit(2.6-2.6*t)
  local travel=e.reach*ease(t*3)
  line(jade[4],4,a,0,5,e.dx*travel,e.dy*travel+5)
  line(cyan,2,a,0,5,e.dx*travel,e.dy*travel+5)
  for i=1,3 do
    local f=unit((t+.055-.085*(i-1))*2.4)
    local d=e.reach*(.18+.27*i)
    local x,y=d*e.dx,d*e.dy
    local h=(12+i*6)*min(ease(f*3),a)
    if h>3 then
      color(ink,.56*a);g.ellipse("fill",x,y+5,9,3)
      obelisk(x,y+5,h,5+i,a)
      glint(x,y+5-h,5,cyan,a)
    end
  end
end
local function ward(v,front,r)
  local age=v.remaining
  local a=unit(age*3)
  local born=unit((age-4.56)*2.28)
  local width=r+7*born
  local height=9+2*born
  if not front then
    color(jade[4],.46*a);g.setLineWidth(2)
    g.ellipse("line",0,0,width,height)
    color(cyan,(.44+.5*born)*a);g.setLineWidth(1)
    g.ellipse("line",0,0,width,height)
  end
  for i=1,3 do
    local h=i*tau/3+age*3
    if front==(sin(h)>0) then
      local x,y=cos(h)*width,sin(h)*height
      line(cyan,1,a,x,y,cos(h+.32)*width,sin(h+.32)*height)
      diamond(x,y,4.4,6.4,ink,a)
      diamond(x,y,3,5,cyan,a)
      diamond(x,y,1.8,3.2,jade[4],a)
      diamond(x,y,1.2,1.7,gold,a)
      glint(x,y-4,2+4*born,white,a)
    end
  end
end

-- A rolling stone tyre builds one hot stud per use. Travel, rather than the
-- wall clock, drives its spin so it jams against bodies and walls.
local function wheel(a,c,spec)
  local stage=c.rolloutUse or 1
  local elapsed=c.age-c.release
  local charge=unit(c.age/max(.001,c.release))
  local fade=charge*unit(1-(elapsed-spec.seconds)/.15)
  if fade<=0 then return end
  if c.oStopped then
    local t=unit((c.age-c.oStopAt)/.22)
    if c.oStopReason=="wall" and t<1 then
      g.rotate(math.atan2(c.dy,c.dx))
      glint(a.r,0,12*(1-t),gold,1-t)
      for i=1,7 do
        local h=i*pi/8
        chip(a.r-sin(h)*22*t,cos(h)*22*t,3.1,t*5,ochre,1-t)
      end
    end
    return
  end
  local distance=c.oDistance or 0
  local sign=c.dx<0 and -1 or 1
  local spin=sign*(charge*1.4+distance*.24)
  local heat=stage>=4 and fire or gold
  local r=max(10,min(18,a.hurtRadius/(a.mistyScale or 1)+4))+1.2*stage
  if elapsed>=0 then
    g.push();g.rotate(math.atan2(c.dy,c.dx))
    for i=0,5 do
      local t=unit(i/6)
      local x=-r*.4-t*distance
      local y=sin(i*4.7)*r
      poly(heat,.8*fade,x,y,x-7-stage,y-.3,x,y-2)
      chip(x,y,2.3,t+spin,ochre,fade)
    end
    if c.rollingSand then
      for i=1,12 do
        local t=(i*.583+elapsed*3)%1
        local x=-r*.65-23*t
        local y=sin(i*3.7+t*2)*r
        line(ochre[4],3,fade*(1-t),x,y,x-7,y)
        line(sand[2],2,fade*(1-t),x+1,y-1,x-6,y-1)
        glint(x,y-1,2,white,fade*(1-t))
      end
    end
    g.pop()
    for i=0,2 do
      local h=spin+i*tau/3
      arc(r+3,h,1.1,heat,2,fade)
      arc(r+3,h+.25,.64,white,1,fade)
    end
  end
  for i=0,9 do
    local h=i*tau/10+spin
    arc(r,h,.52,ink,4,fade)
    arc(r,h,.5,i%2==0 and basalt[2] or heat,2,fade)
    if i%2==0 then
      local hot=i/2<stage
      local x,y=r*cos(h),r*sin(h)
      if hot then
        stone(x,y,5.2,h,jasper,fade)
        glint(x,y,3.7,heat,fade)
      else chip(x,y,3.7,h,basalt,fade) end
    end
  end
  if stage==5 then
    for i=1,3 do arc(r+4,spin*1.3+i*tau/3,1.5,fire,2,fade) end
  end
end
-- Sprite fitting can move the visible body a full tile ahead of its feet.
-- Follow the fitted pose inside the actor's current size transform.
function T.roll(w,a,frame,px,py)
  local c=a.attack
  if not c or name(c.key)~="ROLLOUT" then return end
  local scale=a.mistyScale or 1
  g.push("all")
  g.translate(px+frame.origin[1]+a.hurtX/scale,py+frame.origin[2]+a.hurtY/scale)
  g.setLineStyle("rough")
  wheel(a,c,w.oContactMoves.roll)
  g.pop()
end
local function windup(n,t,r)
  if n=="ROCK_THROW" then
    for i=1,5 do
      local h=i*tau/5+3*t
      chip(r+(15-9*t)*cos(h),(15-9*t)*sin(h),2,t*6,ochre,t)
    end
    stone(r,0,2+5.7*t,t*3,ochre,t)
  elseif n=="ROCK_BLAST" then
    for i=-1,1 do
      local x=r+3-6*math.abs(i)
      stone(x,i*(14-5*t),2+2*t,t*3,basalt,t)
      glint(x-1,i*(14-5*t),3,fire,t)
    end
  elseif n=="ROCK_TOMB" then
    for i=0,3 do
      local h=i*pi*.5+1.5*t
      local x,y=cos(h)*14,sin(h)*14
      diamond(x,y,4,6,ink,t)
      diamond(x,y,2,4,gold,t)
      arc(14,h+.27,.92,gold,1,t)
    end
  elseif n=="ANCIENTPOWER" then
    for i=0,2 do
      local h=i*tau/3+t*3
      local x,y=cos(h)*(18-t*4),sin(h)*11
      obelisk(x,y+5,7+6*t,4,t)
      glint(x,y-8,4,white,t)
    end
  elseif n=="SANDSTORM" then
    for i=1,10 do
      local h=i*tau*.1+t*3
      local d=8+t*(8+i%3*3)
      arc(d,h,.51,ochre[4],3,t)
      arc(d-1,h,.51,sand[1],1,t)
      chip(d*cos(h),d*sin(h),2.8,h,sand,t)
    end
  end
end

-- Fractures stay on the floor while rubble follows a short ballistic arc.
local function fissures(t,r)
  local a=unit(1.6-1.6*t)
  g.scale(1,.61)
  for i=1,7 do
    local h=i*tau/7
    local d=r*(.75+.21*sin(3*i))*(.46+.54*ease(3*t))
    g.push();g.rotate(h)
    line(ink,2,a,3,0,d*.4,-2,d*.63,1,d,-1)
    line(gold,1,unit(1-t*3),3,1,d*.4,-1,d*.63,2,d,0)
    g.pop()
  end
end
local function shatter(e,t)
  local a=unit((1-t)*2.5)
  local p=palettes[e.name]
  local r=e.radius
  local f=ease(t)
  local n=e.ground and 13 or 7
  if e.ground then
    for i=1,8 do
      local h=i*pi/4
      local d=r*(.67+.46*f)
      local x,y=d*cos(h),d*sin(h)*.54-5*t
      local opacity=a*unit(8*t)
      color(ochre[3],.54*opacity);g.circle("fill",x,y,3+f*4)
      color(sand[1],.7*opacity);g.circle("fill",x-1,y-3,2+f*3)
    end
  elseif e.name=="ROCK_BLAST" then
    for i=0,2 do
      local h=i*tau/3+t*1.5
      arc(r*f+2,h,1.14,jasper[4],3,a)
      arc(r*f+2,h,.87,fire,2,a)
      arc(r*f+2,h,.47,white,1,a)
    end
  elseif e.name=="ROLLOUT" and r>=27 then
    for i=1,5 do
      local h=i*tau/5
      local d=r*(.5+f)
      glint(d*cos(h),d*sin(h),6*(1-t),fire,a)
    end
  end
  for i=1,n do
    local h=i*tau/n+e.angle
    local d=r*((e.ground and .72 or .48)+.6*f+.19*cos(3*i))
    local x,y=cos(h)*d,sin(h)*d*(e.ground and .6 or 1)-4*r*(.42+i%4*.1)*t*(1-t)
    local size=(2.2+i%3)*(1-.55*t)
    if e.ground and i%3==0 then stone(x,y,size*1.8,h+t*6,p,a)
    else chip(x,y,size,h+t*9,p,a) end
    if t<.42 then
      local u=.45+t*1.25
      line(p[4],2,a,x*u,y*u,x,y)
      line(p[1],1,a,x*u,y*u,x,y)
    end
  end
  if not e.miss and t<.32 then glint(0,0,r*(.68-t),p[2],1-t/.32) end
end
local function release(e,t)
  if e.name=="ANCIENTPOWER" then ancient(e,t)
  elseif e.name=="ROCK_THROW" or e.name=="ROCK_BLAST" then
    g.rotate(e.angle)
    local a=unit(1-t*1.3)
    g.scale(.5,1)
    arc(4+10*ease(t),.2,tau-.4,ink,3,a)
    arc(4+10*ease(t),.2,tau-.4,e.name=="ROCK_THROW" and white or gold,1,a)
    for i=-1,1,2 do
      chip(-13*t,i*(6+9*t),2.6,t*7,ochre,1-t)
    end
  end
end
local function drawCast(w,a,c,n,add)
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  if n=="ROLLOUT" or c.released or c.release<=0 then return end
  local t=unit(c.age/c.release)
  if n=="ROCK_SLIDE" then
    local tune=S.config(moves[c.key])
    local sx,sy=Shapes.strikePoint(w,a,c,tune,B.trackable)
    layer(add,sx,sy,true,function() warning(tune.radius,t,jasper[2]) end)
    layer(add,sx,sy,false,function() avalanche(t) end)
  else
    layer(add,x,y,false,function()
      if n=="ROCK_THROW" or n=="ROCK_BLAST" then g.rotate(math.atan2(c.dy,c.dx)) end
      windup(n,t,a.emitterForward)
    end)
  end
end
function T.collect(s,add,visible)
  local w=s.world
  for _,a in ipairs(w.actors) do
    if a.hp>0 and visible(a) then
      local v=a.statuses.ancient_ward
      if v and B.trackable(a) then
        local x,y=a.x+a.hurtX,a.y+a.hurtY
        local r=min(24,13+a.hurtRadius)
        layer(add,x,y,true,function() ward(v,false,r) end)
        layer(add,x,y,false,function() ward(v,true,r) end)
      end
      local c=a.attack
      local n=c and c.age>=0 and name(c.key)
      if palettes[n] then drawCast(w,a,c,n,add) end
    end
  end
  for _,f in ipairs(w.sGroundFields or {}) do
    if f.kind=="sandstorm" then
      layer(add,f.x,f.y,true,function() storm(f,false) end)
      layer(add,f.x,f.y,false,function() storm(f,true) end)
    end
  end
  for _,mark in ipairs(w.groundMarks) do fallingMark(w,mark,add) end
  for _,rock in ipairs(w.solidBodies) do
    if rock.breakable then
      -- Keep placed cover in normal Y-sort order, like the native boulder.
      add(rock.x,rock.y,function(x,y)
        if rock.material then return cover.draw(rock,x,y,true) end
        g.translate(x,y);g.setLineStyle("rough")
        color(ink,.47);g.ellipse("fill",0,0,rock.r+3,4)
        keystone(0,rock.hp<=1,w.time)
      end)
    end
  end
  cover.collect(s,add)
  for _,e in ipairs(s.vfx.rock) do
    local t=unit(e.age/e.life)
    if e.ground then
      layer(add,e.x,e.y,true,function() fissures(t,e.radius) end)
    end
    layer(add,e.x,e.y,false,function()
      if e.radius then shatter(e,t) else release(e,t) end
    end)
  end
end

local function start(s,n,x,y,life)
  local e={name=n,x=x,y=y,age=0,life=life}
  local list=s.vfx.rock
  list[#list+1]=e
  return e
end
local function burst(s,n,x,y,r,angle,ground,miss)
  local e=start(s,n,x,y,ground and .52 or miss and .32 or .36)
  e.radius,e.angle,e.ground,e.miss=r,angle,ground,miss
  if ground then
    s.vfx:addRing{x=x,y=y,r0=r*.42,r1=r*1.42,life=.32,ramp=palettes[n],squash=.64,width=2,breakup=.5}
    s.vfx:addTrauma(.36,0,1,2)
  end
end
function T.attach(s)
  local w=s.world
  cover.attach(s)
  local released=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if released then released(a,c,r) end
    local n=name(c.key)
    if n=="ROCK_SLIDE" then
      local tune=S.config(r)
      local x,y=Shapes.strikePoint(w,a,c,tune,B.trackable)
      burst(s,n,x,y,tune.radius*1.36,.24,true,false)
    elseif n=="ANCIENTPOWER" then
      local x,y=a.x+a.emitterX,a.y+a.emitterY
      local tune=S.config(r)
      local reach=c.contactReach or tune.range
      local stop=S.wallTime(w,x,y,c.dx*reach,c.dy*reach,tune.radius,-a.emitterY)
      local e=start(s,n,x,y,.48)
      e.dx,e.dy,e.reach=c.dx,c.dy,reach*(stop or 1)
    end
  end
  local landed=w.onTombLanded
  w.onTombLanded=function(mark)
    if landed then landed(mark) end
    burst(s,"ROCK_TOMB",mark.x,mark.y,S.config(mark.recipe).radius*1.52,.12,true,false)
  end
  local spawn=w.onProjectileSpawned
  w.onProjectileSpawned=function(a,c,r,p)
    if spawn then spawn(a,c,r,p) end
    local n=name(p.key)
    if n~="ROCK_THROW" and n~="ROCK_BLAST" then return end
    local x,y=emitters.projectilePosition(w,p,S.config(r),S)
    start(s,n,x,y,.22).angle=math.atan2(p.dy,p.dx)
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,victim,connected,obstacle)
    if ended then ended(a,p,r,reason,victim,connected,obstacle) end
    local n=name(p.key)
    if connected or reason=="clash" or n~="ROCK_THROW" and n~="ROCK_BLAST" then return end
    local x,y=emitters.projectilePosition(w,p,S.config(r),S)
    burst(s,n,x,y,n=="ROCK_THROW" and 16 or 10,math.atan2(p.dy,p.dx),false,true)
  end
end
function T.hit(s,target,attack,recipe,damage,hitIndex)
  local n=name(attack.key)
  if not palettes[n] then return false end
  local x,y=target.x+target.hurtX,target.y+target.hurtY
  -- The ground impact already fills these circles, including on a miss.
  if n=="ROCK_SLIDE" or n=="ROCK_TOMB" then return true end
  local radius=n=="ROCK_BLAST" and 10+2*(hitIndex or 1) or n=="ROLLOUT" and 12+3*(attack.rolloutUse or 1) or 19
  burst(s,n,x,y,radius,math.atan2(attack.dy,attack.dx),false,false)
  return true
end
return T
