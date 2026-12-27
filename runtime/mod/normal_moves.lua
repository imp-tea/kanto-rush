-- Small physical attacks. All coordinates are native field pixels. Use the
-- attack clock for tells and movement, the feedback clock for detached marks.
local kernel,moves,emitters,sound,combo,power,strikes,wild,charged,grip,blast,reserve,art=...
local S,g=kernel.sim,love.graphics
local pi,cos,sin,min,max,abs=math.pi,math.cos,math.sin,math.min,math.max,math.abs
local tau=pi*2
local T={}
local ink={.12,.08,.19}
local ivory={1,.97,.82}
local white={1,1,1}
local rust={.58,.21,.08}
local orange={1,.48,.08}
local gold={1,.84,.29}
local sand={.91,.68,.39}
local pine={.045,.32,.28}
local mint={.36,1,.70}
local lime={.84,1,.48}
local navy={.12,.21,.55}
local blue={.25,.55,1}
local aqua={.49,.97,1}
local violet={.43,.31,.75}
local lilac={.78,.72,1}
local berry={.69,.16,.33}
local peach={1,.59,.46}
local coral={1,.34,.32}
local palette={TACKLE=orange,CUT=mint,POUND=coral,QUICK_ATTACK=aqua,
  TAIL_WHIP=gold,STOMP=sand,HORN_ATTACK=lilac,SWIFT=gold}
local function name(key)
  local r=moves[key]
  if r and r.move_type=="NORMAL" then return (r.borrowedFrom or key):match(":MOVE_(.+)$") end
end
function T.replaces(key)
  local n=name(key)
  return palette[n] or sound.moves[n] or T.replacesContact(key)
end
function T.replacesContact(key)
  local n=name(key)
  return combo.moves[n] or power.moves[n] or strikes.moves[n] or wild.moves[n] or charged.moves[n] or grip.moves[n] or blast.moves[n] or reserve.moves[n]
end
T.hyperBeam=power.beam
T.gifts=wild.gifts
function T.pose(a)
  local n=name(a.attack.key)
  if reserve.moves[n] then return reserve.pose(n,a.attack) end
  if grip.moves[n] then return grip.pose(n,a.attack) end
  if blast.moves[n] then return blast.pose(a.attack) end
  if charged.moves[n] then return charged.pose(n,a) end
  if wild.moves[n] then return wild.pose(n,a) end
  if strikes.moves[n] then return strikes.pose(n,a.attack,moves[a.attack.key]) end
  return power.pose(n,a.attack)
end
local function unit(t) return min(1,max(0,t)) end
local function ease(t) return 1-(1-unit(t))^3 end
local function angle(c) return math.atan2(c.dy,c.dx) end
local layer=art.layer
local function spawn(s,kind,n,x,y,life)
  local e={kind=kind,name=n,x=x,y=y,life=life,age=0}
  local list=s.vfx.normal
  list[#list+1]=e
  return e
end
local function tint(c,a) g.setColor(c[1],c[2],c[3],a) end
local function poly(c,a,...) tint(c,a);g.polygon("fill",...) end
local function line(c,w,a,...) tint(c,a);g.setLineWidth(w);g.line(...) end
local function oval(c,a,x,y,w,h)
  tint(c,a);g.ellipse("fill",x,y,w,h,12)
end
local function glint(x,y,r,c,a)
  poly(c,a,x-r,y,x,y-1.6,x+r,y,x,y+1.6)
  poly(c,a,x,y-r,x-1.6,y,x,y+r,x+1.6,y)
  poly(white,a,x-1.5,y,x,y-1.5,x+1.5,y,x,y+1.5)
end
-- A taper with a blunt leading edge. Joining short strips keeps the inside
-- of the curve transparent even on tight bends and complete circles.
local function arc(c,a,r,width,head,length,squash)
  local steps=max(6,math.ceil(abs(length*r)*.48))
  local x,y=r*cos(head-length),r*sin(head-length)*squash
  local u,v=x,y
  tint(c,a)
  for i=1,steps do
    local t=i/steps
    local h=head+length*(t-1)
    local dx,dy=cos(h),sin(h)*squash
    local core=r-width*t*(2-t)
    local xx,yy,uu,vv=dx*r,dy*r,dx*core,dy*core
    g.polygon("fill",x,y,xx,yy,uu,vv,u,v)
    x,y,u,v=xx,yy,uu,vv
  end
end
local function streak(x,y,length,w,c,a)
  poly(c,a,x,y-w,x+2,y,x,y+w,x-length,y)
end

-- Cut sweeps around the caster's feet. The back half passes behind the
-- sprite and the front half crosses it. The radius comes from the fitted move.
local function cut(e,t,back)
  local a=unit((1-t)*2.5)
  local head=e.angle+.65+tau*1.23*ease(t*.92)
  local r=e.r*(.94+.06*sin(t*pi))
  local lo=back and pi or 0
  for j=0,27 do
    local h=lo+j*pi/28
    local h2=h+pi/28
    local u=((head-h)%tau)/tau
    if u<.8 then
      local width=(1-u/.8)^1.4
      local function band(c,d,w)
        local x,y=cos(h),sin(h)*.71
        local xx,yy=cos(h2),sin(h2)*.71
        poly(c,a,x*d,y*d,xx*d,yy*d,xx*(d-w),yy*(d-w),x*(d-w),y*(d-w))
      end
      band(pine,r+1,7*width+1)
      band(mint,r,6*width)
      band(white,r-.45,3*width)
      if u>.06 and u<.41 then band(lime,r-9*width,1.3) end
    end
  end
  if (sin(head)<0)==back then
    local x,y=r*cos(head),r*.71*sin(head)
    glint(x,y,6*a,ivory,a)
  end
  for i=1,6 do
    local h=e.angle+i*tau/6+.6*t
    if (sin(h)<0)==back then
      local d=r*(.74+.56*ease(t))
      g.push()
      g.translate(d*cos(h),d*.71*sin(h)-7*sin(pi*t))
      g.rotate(h+7*t)
      poly(pine,a,-4,0,1,-3,5,-1,1,2)
      poly(lime,a,-3,0,1,-2,4,-1,0,1)
      g.pop()
    end
  end
end

-- Pound uses a rounded, foreshortened paw. The pads face the camera for
-- a beat at the apex, then squash against the point of contact.
local function paw(x,y,rot,scale,squash,a)
  g.push();g.translate(x,y);g.rotate(rot)
  g.scale(scale*(1+.23*squash),scale*(1-.39*squash))
  for i=0,2 do
    local r=4-i
    local c=i==0 and ink or i==1 and berry or peach
    oval(c,a,0,2,5+r,4+r)
    for j=-1,1 do oval(c,a,j*5,-5+abs(j)*2,r,r+1) end
  end
  oval(coral,a,0,3,4,2.7)
  for j=-1,1 do oval(ivory,a,j*5,-6+abs(j)*2,1.4,1.4) end
  g.pop()
end
local function pound(e,t)
  local f=ease(t*2.1)
  local x,y=e.dx*e.r,e.dy*e.r
  local a=unit(2-2*t)
  for side=-1,1,2 do
    local d=side*(8+9*f)
    streak(x+d,y+4-2*f,d*.48,1.45,peach,a)
  end
  paw(x,y-6*t*t,.2*e.dx,.93-.22*t,1-f+.35*sin(t*pi),a)
end

-- Stomp leaves a small ochre print, then kicks up two spreading banks
-- of grit. Keep the mark on the floor when the victim is knocked back.
local function footprint(c,a,x,y,r)
  oval(c,a,x,y+r*.22,r*.7,r*.5)
  for i=-1,1 do
    oval(c,a,x+i*r*.62,y-r*(.64-.24*abs(i)),r*.25,r*.29)
  end
end
local function stomp(e,t,back)
  local a=unit((1-t)*1.45)
  local f=ease(t*1.85)
  if back then
    local radius=8+17*f
    footprint(rust,.63*a,0,0,9-2*f)
    footprint(sand,.8*a,0,-1,7-2*f)
    for i=1,3 do
      local h=i*tau/3+.4*t
      arc(rust,a,radius,3,h,1.76,.52)
      arc(ivory,a,radius-1,1.6,h,1.73,.52)
    end
    for i=1,9 do
      local h=i*tau/9
      local x,y=cos(h)*radius,sin(h)*radius*.5
      local lift=(i%3+1)*4*(1-t)^3
      poly(rust,a,x-3,y,x+4*cos(h),y-lift-2,x+3,y)
      poly(gold,a,x-2,y,x+3*cos(h),y-lift,x+2,y)
    end
  else
    for side=-1,1,2 do
      for i=1,4 do
        local x=side*(5+(6+3*i)*f)
        local y=(i%2)*4-(8+i*3)*sin(t*pi)
        local r=2.5*a
        poly(ink,a,x-r,y,x,y-r*1.3,x+r,y,x,y+r)
        poly(sand,a,x-r,y,x,y-r,x+r*.55,y)
      end
    end
    if t<.22 then
      local u=1-t/.22
      for i=-1,1 do
        local x=i*6
        poly(ivory,u,x-1.5,-2,x,-(32-8*abs(i))*u-2,x+1.5,-2)
      end
    end
  end
end

-- A drawing pose only. Aim and collision stay put.
local wagBeat=.11
function T.idlePose(a,clip)
  local c=a.attack
  if not moves[c.key] or clip.id~=moves[c.key].body_clip then return end
  local n=name(c.key)
  -- The native drill clip spins the whole body away from the drill point.
  if n=="HORN_DRILL" then return c.facing,0 end
  if n~="TAIL_WHIP" then return end
  local t=c.age-c.release
  local turn,lift
  if t<0 then
    local u=unit(1+t/min(.23,c.release))
    turn=3*unit(u*1.5)
    lift=3*sin(pi*unit(u*1.5))
  elseif t<2*wagBeat then
    turn=4-cos(t*pi/wagBeat)
    lift=1.5*abs(sin(t*pi/wagBeat))
  else
    local u=unit((t-2*wagBeat)/.15)
    turn=3*(1-u)
    lift=2*sin(pi*u)
  end
  return (c.facing-math.floor(turn+.5))%8,math.floor(lift+.5)
end

-- Short, detached swishes echo the two beats of the wag. Keep the center
-- open so even a small user's own tail stays visible.
local function wag(c,reach,half,width)
  if reach<10 then return end
  local t=c.age-c.release
  local r=min(reach,max(16,width*.54+6))
  g.rotate(angle(c))
  if t<0 then
    local u=unit(1+t/wagBeat)
    g.rotate(-half)
    for i=-1,1,2 do
      local h=.24*i
      local x,y=r*cos(h),r*sin(h)
      local tip=r+5*ease(u)
      line(rust,3,u,x,y,tip*cos(h),tip*sin(h))
      line(ivory,1.5,u,x,y,tip*cos(h),tip*sin(h))
    end
    return
  end
  for i=0,1 do
    local u=t/wagBeat-i
    if u>0 and u<2 then
      local f=unit(u)
      local side=i==0 and 1 or -1
      local h=-side*half*cos(f*pi)
      local trail=side*half*min(1.2,2*f)*(1-unit(u-1))
      local a=unit(u*5)*unit((2-u)*1.4)
      local d=r+min(reach-r,6+4*i)*ease(u*.8)
      arc(rust,a*.9,d,3.5,h,trail,1)
      arc(gold,a,d,2.5,h,trail,1)
      arc(ivory,a,d,1.4,h,trail,1)
      arc(ivory,.85*a,d-5,1.5,h-.16*side,trail*.72,1)
      if u>.72 then
        local flash=sin((u-.72)*pi/1.28)
        glint((d+2)*cos(half),(d+2)*sin(half)*side,5*flash,gold,flash)
      end
    end
  end
end
-- Only a confirmed Defense drop gets the split shield.
local function shield(t)
  local a=unit((1-t)*3)
  local split=ease((t-.18)*1.9)
  g.translate(0,-13-6*ease(t*2)+6*split)
  for side=-1,1,2 do
    g.push();g.scale(side,1);g.translate(4*split,0);g.rotate(.43*split)
    poly(ink,a,0,-7,7,-5,6,2,0,7)
    poly(blue,a,0,-5,5,-4,4,1,0,5)
    poly(aqua,a,0,-5,4,-3,0,0)
    g.pop()
  end
  if t>.18 then
    local y=-6+11*split
    line(ink,4,a,-3,y,0,y+3,3,y)
    line(ivory,2,a,-3,y,0,y+3,3,y)
  end
end

-- The short bright ridge down the ivory point stays visible on pale floors.
local function horn(length,t,a)
  if length<5 then return end
  local h=min(length*.35,6)
  poly(ink,a,1,-h,length*.43,-h*.8,length,0,length*.43,h*.8,1,h)
  poly(lilac,a,2,-h+1,length-2,0,2,h-1)
  poly(violet,a,2,0,length-2,0,2,h-1)
  poly(white,a,3,-h+1,length-1,0,4,-1)
  for i=1,3 do
    local u=(t*1.7+i/3)%1
    local x=length*u
    local d=h*(1-u)+2
    line(navy,2.6,a,x-2,-d,x+1,0,x-1,d)
    line(ivory,1,a,x-2,-d,x+1,0,x-1,d)
  end
  glint(length-1,0,4,lilac,a)
end

-- Swift's wake records the curved route, including emitter offsets. The
-- satellite sparks are decoration, never additional projectiles.
local function star(x,y,r,h,a)
  g.push();g.translate(x,y);g.rotate(h)
  for i=1,5 do
    g.rotate(tau/5)
    local function point(c,size)
      local d=size*.42
      poly(c,a,0,0,-d*.59,-d*.81,0,-size,d*.59,-d*.81)
    end
    point(ink,r+2)
    point(orange,r+1)
    point(gold,r)
    poly(ivory,a,0,0,-r*.21,-r*.32,0,-r)
  end
  g.pop()
  glint(x,y,r*.52,white,a)
end
function T.shot(s,p,x,y,progress)
  local n=name(p.key)
  if n=="SPIT_UP" then return reserve.shot(p,x,y) end
  if wild.moves[n] then return wild.shot(s.world,n,p,x,y,progress) end
  if strikes.moves[n] then return strikes.shot(s.world,n,p,x,y,progress) end
  if power.shot(n,p,x,y) then return true end
  if p.shockwave and n=="COMET_PUNCH" then return combo.shot(p,x,y) end
  if sound.shot(n,p,x,y) then return true end
  if n~="SWIFT" then return false end
  g.push("all");g.setLineStyle("rough")
  local path=s.vfx.swift[p]
  if path then
    local u,v=x,y
    for i=#path,1,-1 do
      local point=path[i]
      local dx,dy=point.x-p.fxX,point.y-p.fxY
      local f=1-(#path-i)/14
      local px,py=x+dx,y+dy
      line(violet,6*f,.76*f,u,v,px,py)
      line(lilac,3*f,f,u,v,px,py)
      line(white,f,f,u,v,px,py)
      if point.spark then
        local offset=point.side*(3+5*(1-f))
        glint(px-p.dy*offset,py+p.dx*offset,2+2*f,gold,f)
      end
      u,v=px,py
    end
  end
  star(x,y,7.4+.7*sin(p.age*22),p.age*5,1)
  g.pop()
  return true
end
local function nova(e,t)
  local f=ease(t)
  local a=unit(2-2*t)
  local r=e.miss and 12 or 21
  for i=1,5 do
    local h=e.angle+i*tau/5+1.1*t
    local x,y=cos(h)*r*f,sin(h)*r*f+9*t*t
    if e.miss then glint(x,y,4*(1-t),gold,a)
    else star(x,y,3.5*(1-t),i+t*6,a) end
  end
  if not e.miss then
    glint(0,0,14*(1-f),ivory,1-f)
    for i=1,2 do
      arc(lilac,a,3+f*14,2,i*pi+t*5,1.9,1)
    end
  end
end
local function dash(e,t)
  local u,v=e.owner.x-e.x,e.owner.y+e.owner.emitterY-e.y
  local d=math.sqrt(u*u+v*v)
  if d<3 or e.owner.attack~=e.cast then return end
  g.rotate(math.atan2(v,u))
  local a=unit((1-t)*3)
  for side=-1,1,2 do
    local y=side*5
    local h=y*(1+.48*sin(t*pi))
    line(navy,3,.84*a,0,y,d*.48,h,d,y)
    line(aqua,1.5,a,0,y,d*.48,h,d,y)
    streak(d*.74,side*10,d*.7,1,white,a)
  end
end
local function echo(e,t,drawClip,clips)
  -- Use the attacker's native sprite, including alternate forms. Each echo
  -- is anchored to a past position, so a wall shortens the trail naturally.
  g.scale(e.scale,e.scale)
  kernel.combat_feedback.tintAmount(e.returning and lilac or aqua,.7)
  drawClip(clips[e.clip],e.facing,e.pose,0,0,false,.54*(1-t),0,e.shiny,e.form)
end

local function strike(e,t)
  local n=e.name
  if n=="SWIFT" then return nova(e,t) end
  local f=ease(t)
  local a=unit((1-t)*2)
  g.rotate(e.angle)
  if n=="CUT" then
    g.rotate(-.92)
    local d=16*(1-t)
    poly(pine,a,-d,0,0,-3,d,0,0,3)
    poly(white,a,-d,0,0,-1.5,d,0,0,1.5)
    glint(d,0,4,mint,a)
    return
  elseif n=="QUICK_ATTACK" then
    for side=-1,1,2 do
      local x=side*(3+6*f)
      streak(x+10,side*4,23,2,navy,a)
      streak(x+10,side*4,21,1,aqua,a)
    end
  elseif n=="HORN_ATTACK" then
    for i=1,2 do
      local r=(6+4*i)*(1+.64*f)
      g.push();g.translate(i*4*f,0)
      arc(violet,a,r,3,t*7+i*2,5,.96)
      arc(lilac,a,r,1.4,t*7+i*2,4.6,.96)
      g.pop()
    end
  elseif n=="POUND" then
    for i=1,3 do
      local h=(i-2)*.9
      g.push();g.rotate(h)
      streak(10+10*f,0,7,2.1,berry,a)
      streak(10+10*f,0,6,1,ivory,a)
      g.pop()
    end
  elseif n=="STOMP" then
    for i=1,3 do
      local h=i*tau/3+f*3
      glint(cos(h)*(7+5*f),sin(h)*6-10*f,4,gold,a)
    end
  else
    -- Tackle: a blunt, forward-directed burst, tight during the hit hold.
    for i=-2,2 do
      g.push();g.rotate(i*.65)
      local d=9+(i%2==0 and 10 or 5)*f
      streak(d,0,d*(1-t),2.8,orange,a)
      streak(d,0,d*(1-t)*.85,1.3,ivory,a)
      g.pop()
    end
  end
  if t<.48 then
    local d=(n=="STOMP" and 15 or 11)*(1-t/.48)
    g.rotate(.42)
    glint(0,0,d,palette[n],1)
    glint(0,0,d*.65,white,1)
  end
end

-- Match the active melee sweep's center ray, including physical cover.
local function reach(w,a,c)
  local tune=S.config(moves[c.key])
  local d=c.contactReach or tune.range
  local stop=S.wallTime(w,a.x+a.emitterX,a.y,c.dx*d,c.dy*d,tune.radius or 0)
  return d*(stop or 1)
end
local function tell(n,c,r,t)
  local h=angle(c)
  if n=="STOMP" then
    local x,y=r*c.dx,r*c.dy
    local d=(1-t*t)*20
    footprint(ink,.85*t,x,y-d,9)
    footprint(sand,t,x,y-d,7.5)
    footprint(ivory,t,x,y-d,5)
  elseif n=="POUND" then
    local d=r*(.47+.53*t*t)
    paw(c.dx*d,c.dy*d-11*sin(pi*t),h*.18+.54*(1-t),.5+.48*t,0,t)
  elseif n=="CUT" then
    local head=h+3*t
    arc(mint,t,10+4*t,2,head,3*t,.74)
    glint(cos(head)*(10+4*t),sin(head)*10,4,mint,t)
  elseif n=="SWIFT" then
    star(6*c.dx,6*c.dy,2+4*t,h+t,t)
  else
    g.rotate(h)
    if n=="HORN_ATTACK" then
      horn(r*(.27+.4*t),t*.24,t)
    else
      for side=-1,1,2 do
        streak(-3+5*t,side*(9-4*t),5+10*t,1.6,palette[n],t)
      end
    end
  end
end
local function live(s,a,add)
  local w=s.world
  local c=a.attack
  if not c or a.hp<=0 or c.age<0 then return end
  local n=name(c.key)
  if reserve.moves[n] then return reserve.live(w,n,a,c,add,reach) end
  if grip.moves[n] then return grip.live(s,n,a,c,add,layer,reach(w,a,c)) end
  if blast.moves[n] then return blast.tell(w,n,a,c,add,layer) end
  if charged.moves[n] then return charged.live(n,a,c,add,layer,reach(w,a,c)) end
  if wild.moves[n] then return wild.live(w,a,c,n,add,layer,reach) end
  if strikes.moves[n] then return strikes.live(w,a,c,n,add,layer,reach) end
  if power.moves[n] then return power.live(a,c,n,add,layer,n=="HYPER_FANG" and reach(w,a,c)) end
  if sound.moves[n] then return sound.windup(n,a,c,add,layer) end
  if combo.moves[n] then return combo.live(w,a,c,n,add,layer,reach(w,a,c)) end
  if n=="TACKLE" or not palette[n] then return end
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  if n=="TAIL_WHIP" then
    local t=c.age-c.release
    if t<=-wagBeat or t>=3*wagBeat then return end
    local r=reach(w,a,c)
    local half=math.rad(S.config(moves[c.key]).contact_half_angle)
    local width=w.library.bodies[tostring(a.species)].idle_width
    layer(add,x,y,false,function() wag(c,r,half,width) end)
  elseif not c.released and c.release>0 then
    local r=reach(w,a,c)
    if n=="STOMP" then y=a.y end
    layer(add,x,y,false,function() tell(n,c,r,unit(c.age/c.release)) end)
  elseif n=="HORN_ATTACK" then
    local t=unit((c.age-c.release)/.25)
    if t>=1 then return end
    local r=reach(w,a,c)
    if r<4 then return end
    layer(add,x,y,false,function()
      g.rotate(angle(c))
      horn(r*(1-.82*ease((t-.5)*2)),t,unit(2-2*t))
    end)
  end
end
function T.collect(s,add,visible,drawClip,clips)
  local w=s.world
  for _,a in ipairs(w.actors) do
    if visible(a) then
      live(s,a,add)
      if a.hp>0 and (a.stockpile or 0)>0 then reserve.orbit(w,a,name,add) end
      if a.hp>0 then grip.hold(s,a,add,layer,visible) end
    end
  end
  for _,e in ipairs(s.vfx.normal) do
    local t=unit(e.age/e.life)
    if e.kind=="reserve" then
      reserve.paint(e,t,add,visible)
    elseif e.kind=="grip" then
      layer(add,e.x,e.y,false,function() grip.impact(e,t) end)
    elseif e.kind=="blast" then
      layer(add,e.x,e.y,false,function() blast.paint(e,t) end)
    elseif e.kind=="charged" then
      layer(add,e.x,e.y,false,function() charged.impact(e,t) end)
    elseif e.kind=="wild" then
      wild.paint(e,t,add,layer)
    elseif e.kind=="strike" then
      strikes.paint(e,t,add,layer)
    elseif e.kind=="power" then
      power.paint(e,t,add,layer)
    elseif e.kind=="combo" then
      combo.paint(e,t,add,layer,visible)
    elseif e.kind=="sound" then
      sound.paint(e,t,add,layer,visible)
    elseif e.kind=="mark" then
      local b=e.target
      if b.battler==e.battler and visible(b) then
        layer(add,b.x+b.hurtX,b.y+b.hurtY,false,function() shield(t) end)
      end
    elseif e.kind=="hit" then
      layer(add,e.x,e.y,false,function() strike(e,t) end)
    elseif e.kind=="echo" then
      layer(add,e.x,e.y,true,function() echo(e,t,drawClip,clips) end)
    elseif e.name=="SWIFT" then
      layer(add,e.x,e.y,false,function() nova(e,t) end)
    elseif e.name=="STOMP" then
      layer(add,e.x,e.y,true,function() stomp(e,t,true) end)
      layer(add,e.x,e.y,false,function() stomp(e,t,false) end)
    elseif e.name=="CUT" then
      layer(add,e.x,e.y-4,true,function() cut(e,t,true) end)
      layer(add,e.x,e.y-4,false,function() cut(e,t,false) end)
    elseif e.name=="QUICK_ATTACK" then
      layer(add,e.x,e.y,true,function() dash(e,t) end)
    elseif e.name=="POUND" then
      layer(add,e.x,e.y,false,function() pound(e,t) end)
    end
  end
end

local function track(s)
  local fx=s.vfx
  for i=1,#fx.normal do
    local e=fx.normal[i]
    if e.kind=="release" and (e.name=="QUICK_ATTACK" or e.name=="EXTREMESPEED") then
      local a,c=e.owner,e.cast
      if a.attack==c and ((a.x-e.lastX)^2+(a.y-e.lastY)^2)>=25 then
        local sample=spawn(s,"echo",e.name,e.lastX,e.lastY,.126)
        local r=moves[c.key]
        sample.pose,sample.facing,sample.clip=c.age,c.facing,r.body_clip
        sample.shiny,sample.form,sample.scale=a.shiny,a.unownForm,a.mistyScale or 1
        sample.returning=c.age-c.release>=S.config(r).melee_active_seconds
        e.lastX,e.lastY=a.x,a.y
      end
    end
  end
  for _,p in ipairs(s.world.projectiles) do
    local trail=fx.swift[p]
    if trail then
      local x,y=emitters.projectilePosition(s.world,p,S.config(moves[p.key]),S)
      local last=trail[#trail]
      if not last or (x-last.x)^2+(y-last.y)^2>=5 then
        local k=trail.count+1
        trail.count=k
        trail[#trail+1]={x=x,y=y,spark=k%4==0,side=k%8==0 and 1 or -1}
        if #trail>14 then table.remove(trail,1) end
      end
    end
  end
end
local lives={CUT=.35,POUND=.25,QUICK_ATTACK=.34,EXTREMESPEED=.18,STOMP=.43}
function T.attach(s)
  local w=s.world
  sound.attach(s,name)
  combo.attach(s,name,spawn)
  power.attach(s,name,spawn)
  strikes.attach(s,name,spawn)
  wild.attach(s,name,spawn)
  reserve.attach(s,name,spawn)
  s.vfx.swift=setmetatable({},{__mode="k"})
  local step=w.afterStep
  w.afterStep=function(dt)
    if step then step(dt) end
    if not (w.winner or s.cut or s.transfer) then track(s) end
  end
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local n=name(c.key)
    if blast.moves[n] then return blast.release(s,n,a,r,spawn) end
    if not lives[n] then return end
    local e=spawn(s,"release",n,a.x,a.y,lives[n])
    e.angle=angle(c)
    if n=="CUT" then
      e.r=S.config(r).range
    elseif n=="QUICK_ATTACK" or n=="EXTREMESPEED" then
      e.owner,e.cast,e.lastX,e.lastY=a,c,a.x,a.y
      e.y=a.y+a.emitterY
    elseif n=="POUND" or n=="STOMP" then
      e.r=reach(w,a,c)
      e.x=e.x+a.emitterX
      if n=="STOMP" then
        e.x=e.x+c.dx*e.r
        e.y=e.y+c.dy*e.r
      else
        e.dx,e.dy=c.dx,c.dy
        e.y=e.y+a.emitterY
      end
    end
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
    if status then status(a,b,r,c,applied) end
    if applied and c and name(c.key)=="TAIL_WHIP" then
      local e=spawn(s,"mark","TAIL_WHIP",b.x,b.y,.58)
      e.target,e.battler=b,b.battler
    end
  end
  local launched=w.onProjectileSpawned
  w.onProjectileSpawned=function(a,c,r,p)
    if launched then launched(a,c,r,p) end
    if name(p.key)=="SWIFT" then s.vfx.swift[p]={count=0} end
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,b,connected,obstacle)
    if ended then ended(a,p,r,reason,b,connected,obstacle) end
    if name(p.key)=="SWIFT" and not connected and reason~="clash" then
      local x,y=emitters.projectilePosition(w,p,S.config(r),S)
      local e=spawn(s,"miss","SWIFT",x,y,.26)
      e.angle,e.miss=angle(p),true
    end
  end
end
function T.hit(s,b,c,r,damage,hitIndex)
  local n=name(c.key)
  if reserve.moves[n] then return reserve.hit(s,n,b,c,spawn) end
  if blast.moves[n] then return true end
  if grip.moves[n] then return grip.hit(s,n,b,c,spawn) end
  if charged.moves[n] then return charged.hit(s,n,b,c,spawn) end
  if wild.moves[n] then return wild.hit(s,n,b,c,hitIndex,spawn) end
  if strikes.moves[n] then return strikes.hit(s,n,b,c,hitIndex,spawn) end
  if power.moves[n] then return power.hit(s,n,b,c,hitIndex,spawn) end
  if combo.moves[n] then return combo.hit(s,n,b,c,hitIndex,spawn) end
  if sound.moves[n] then return sound.hit(s,n,b,c) end
  if not palette[n] then return false end
  local e=spawn(s,"hit",n,b.x+b.hurtX,b.y+b.hurtY,n=="SWIFT" and .37 or .28)
  e.angle=angle(c)
  if n=="STOMP" then s.vfx:addTrauma(.21,0,1,2) end
  return true
end
return T
