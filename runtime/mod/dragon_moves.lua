-- All lengths here are native pixels. Use the actual moving beam, projectile
-- and vortex for their silhouettes. Only short-lived flourishes outlive them.
local kernel,moves,emitters=...
local S,g=kernel.sim,love.graphics
local sin,cos,pi,min,max,abs=math.sin,math.cos,math.pi,math.min,math.max,math.abs
local D={}
local function unit(t) return min(1,max(0,t)) end
local function ease(t) return 1-(1-unit(t))^3 end
local function move(key)
  local r=moves[key]
  if r and r.move_type=="DRAGON" then return (r.borrowedFrom or key):match(":MOVE_(.+)$") end
end
local styles={
  DRAGON_CLAW={{.96,1,.88},{.59,1,.36},{.06,.82,.54},{.03,.34,.38}},
  DRAGON_RAGE={{1,1,.91},{1,.79,.21},{1,.29,.24},{.59,.11,.47}},
  DRAGONBREATH={{.96,1,1},{.35,1,.96},{.2,.46,1},{.38,.12,.69}},
  TWISTER={{1,1,1},{.72,.96,1},{.56,.55,1},{.32,.22,.66}},
  OUTRAGE={{1,1,.83},{1,.66,.14},{1,.16,.12},{.57,.05,.31}},
  DRAGON_DANCE={{.98,1,1},{.38,1,.94},{.04,.7,.86},{.16,.32,.71}},
}
local ink={.09,.05,.23}
local white={1,1,1}
local gold={1,.81,.19}
local function color(c,a) g.setColor(c[1],c[2],c[3],a or 1) end
function D.replaces(key) return styles[move(key)] end
local function diamond(x,y,r,h,c,a)
  color(c,a)
  g.polygon("fill",x-r,y,x,y-h,x+r,y,x,y+h)
end
local function spark(x,y,r,c,a)
  diamond(x,y,r,1.35,ink,a)
  diamond(x,y,1.35,r,ink,a)
  diamond(x,y,r*.65,1,c,a)
  diamond(x,y,1,r*.65,c,a)
  diamond(x,y,1.5,1.5,white,a)
end
local function line(c,width,a,...)
  color(c,a)
  g.setLineWidth(width)
  g.line(...)
end
local function layer(add,x,y,back,draw)
  local e=add(x,y,function(px,py)
    g.translate(px,py)
    g.setLineStyle("rough")
    draw()
  end)
  e.kind="combat_vfx"
  e.fixedPriority,e.priority,e.subpriority=true,2,back and 512 or 1
end

-- A horned profile with a forked crest, a bright eye and an open lower jaw.
-- Face the current tangent. Keep the horns on top on a leftward turn.
local function head(x,y,angle,size,p,a)
  g.push()
  g.translate(x,y);g.rotate(angle)
  g.scale(size,cos(angle)<0 and -size or size)
  color(ink,a)
  g.polygon("fill",-9,-3,-14,-10,-2,-6,4,-5,6,-2,10,-2,9,3,1,2,6,5,9,4,7,8,-4,6,-9,2)
  g.polygon("fill",-4,-3,-15,1,-11,-4,-17,-6,-4,-6)
  color(p[4],a)
  g.polygon("fill",-8,-4,-11,-8,-2,-5,4,-4,6,-1,9,-1,8,2,0,1,-4,4,-12,0)
  color(p[3],a)
  g.polygon("fill",-6,-4,-10,-7,0,-4,4,-4,5,0,8,0,8,1,0,1,-6,3,-3,0,-10,0)
  color(p[2],a)
  g.polygon("fill",-12,-9,-3,-5,2,-4,4,-1,-2,-2)
  g.polygon("fill",-5,3,0,2,5,6,7,6,6,7,-1,5)
  color(p[1],a)
  g.polygon("fill",-5,-3,3,-1,0,1,-2,0)
  g.polygon("fill",5,1,8,1,6,4)
  g.rectangle("fill",6,-1,2,1)
  g.pop()
end

-- Dragon Rage leaves a segmented spine on the path the shot actually took.
-- Age samples on simulation steps so the spine holds still during hit stop.
function D.track(s)
  local fx=s.vfx
  for _,p in ipairs(s.world.projectiles) do
    if move(p.key)=="DRAGON_RAGE" then
      local trail=fx.spines[p]
      if not trail then trail={};fx.spines[p]=trail end
      local x,y=emitters.projectilePosition(s.world,p,S.config(moves[p.key]),S)
      local last=trail[#trail]
      if not last or (x-last.x)^2+(y-last.y)^2>=5 then
        trail[#trail+1]={x=x,y=y}
        if #trail>14 then table.remove(trail,1) end
      end
    end
  end
end
function D.shot(fx,p,x,y)
  if move(p.key)~="DRAGON_RAGE" then return false end
  local palette=styles.DRAGON_RAGE
  local angle=math.atan2(p.dy,p.dx)
  local trail=fx.spines[p] or {}
  local n=#trail
  for i,v in ipairs(trail) do
    local t=(n-i)/14
    local wave=sin(27*p.age-t*8)*6*t
    local u=x+v.x-p.fxX-p.dy*wave
    local h=y+v.y-p.fxY+p.dx*wave
    local r=5*(1-t)
    diamond(u,h,r+1,r+1,ink,1-t*.6)
    diamond(u,h,r,r,palette[3],1-t*.6)
    diamond(u,h,r*.61,r*.66,palette[2],1-t*.6)
    if i%2==0 then diamond(u,h,1,1,white,1-t) end
  end
  head(x,y,angle,.91+.08*sin(26*p.age),palette,1)
  return true
end

-- Rasterize one continuous ray, with two strands winding around a hot core.
-- The mouth offset converges at the target. Only the visual origin moves,
-- leaving the collision-clipped endpoint and actual beam width intact.
local plasma,quad
local function beamShader()
  if not plasma then
    -- Use mesh UVs. LOVE may pre-transform rectangle vertices for batching.
    quad=g.newMesh({{0,0,0,0},{1,0,1,0},{1,1,1,1},{0,1,0,1}},"fan","static")
    plasma=g.newShader([[
      extern float age;
      extern float reach;
      extern vec2 mouth;
      extern float focus;
      vec4 effect(vec4 color, Image image, vec2 uv, vec2 screen) {
        vec2 pos=vec2(mix(mouth.x,reach,uv.x),min(0.,mouth.y)-9.+uv.y*(abs(mouth.y)+18.));
        float x=floor(pos.x)+.5;
        float y=floor(pos.y)+.5-mouth.y*(1.-clamp((x-mouth.x)/focus,0.,1.));
        float t=clamp(age,0.,1.);
        float fade=1.-smoothstep(.55,1.,t);
        float phase=x*.26-t*17.;
        float wave=sin(phase)*4.4;
        float core=abs(y-.58*sin(phase*1.7));
        float strand=abs(abs(y)-abs(wave));
        float center=(2.1+.55*cos(phase*1.4))*fade;
        float edge=min(core-center,strand-1.15*fade);
        float dart=abs(mod(x-145.*t,31.)-15.5)*.28+abs(abs(y)-6.);
        if (x<mouth.x || x>reach || (edge>2. && dart>1.3)) discard;
        vec3 c=vec3(.11,.055,.31);
        if (edge<1.) c=vec3(.37,.18,.89);
        if (strand<1.25*fade) c=(y*wave>0.) ? vec3(.22,1.,.98) : vec3(.92,.52,1.);
        if (core<center+.65) c=vec3(.06,.8,1.);
        if (core<center*.7 || dart<.95) c=vec3(.92,1.,1.);
        return vec4(c,fade)*color;
      }
    ]])
  end
  return plasma
end
function D.isBreath(beam) return move(beam.key)=="DRAGONBREATH" end
function D.beam(beam,actor,add)
  local dx,dy=beam.dx,beam.dy
  local ex,ey=emitters.offset(beam.emission,0)
  local x=actor.emitterForward+dx*ex+dy*ey
  local y=dx*ey-dy*ex
  local length=beam.length
  if length<=x then return end
  local t=unit(beam.age/beam.duration)
  local focus=min(length-x,beam.emission and beam.emission.distance or length)
  -- A south-facing shot crosses the caster's own body on its way from
  -- the mouth to the ground plane. North-facing shots go behind the head.
  layer(add,beam.x,beam.y,dy<=.01,function()
    g.rotate(math.atan2(dy,dx))
    local shader=beamShader()
    shader:send("age",t);shader:send("reach",length)
    shader:send("mouth",{x,y});shader:send("focus",max(1,focus))
    g.setColor(1,1,1,1)
    g.setShader(shader)
    g.draw(quad,x,min(0,y)-9,0,length-x,abs(y)+18)
    g.setShader()
    local a=unit(2-2*t)
    local r=7+sin(t*17)*1.5
    color(ink,a);g.setLineWidth(3);g.ellipse("line",x,y,r*.54,r)
    color(styles.DRAGONBREATH[2],a);g.setLineWidth(1.5);g.ellipse("line",x,y,r*.54,r)
    spark(x,y,7,white,a)
  end)
end

-- The vortex has a moving foot and a wider, tilting lip. Split the coils
-- at the midline so fighters caught in the eye remain visible.
function D.vortex(v,add)
  local t=unit(v.age/.7)
  local a=min(1,.4+t*8,5*(1-t))
  local p=styles.TWISTER
  local r=S.config(v.recipe).radius
  local function coil(back)
    if back then
      color(ink,.19*a);g.ellipse("fill",0,0,r,r*.42)
      color(p[2],.65*a);g.setLineWidth(1);g.ellipse("line",0,0,r,r*.42)
      -- A translucent core makes the rotating bands legible over patterned floors.
      for i=1,33 do
        local h=i/33
        local w=3+h*h*r*.72
        local x=4*sin(14*t+h*5)*h
        color(p[4],a*.55)
        g.rectangle("fill",x-w,-i-3,w*2,1)
        color(p[2],a*.42)
        g.rectangle("fill",x-w*.55,-i-3,w*.63,1)
      end
    end
    for i=0,5 do
      local h=((i+t*3.5)%6)/6
      local radius=(4+r*.82*h)*(.73+.27*a)
      local cx=4*sin(14*t+h*5)*h
      local y=-3-33*h
      local fade=a*unit((1-h)*9)
      local angle=i*2.5+t*27
      for j=0,12 do
        local b=angle+j*.32
        if (sin(b)<0)==back then
          local u,w=b-.17,b+.18
          local x0,y0=cx+radius*cos(u),y+radius*.32*sin(u)-j*.24
          local x1,y1=cx+radius*cos(w),y+radius*.32*sin(w)-(j+1)*.24
          local width=1.4+j*.28
          line(ink,width+1.75,fade*.82,x0,y0,x1,y1)
          line(p[back and 4 or 3],width,fade,x0,y0,x1,y1)
          if not back then line(p[2],width*.57,fade,x0,y0-.6,x1,y1-.6) end
          if j>6 then line(white,1,fade,x0,y0-1,x1,y1-1) end
        end
      end
    end
    for i=1,13 do
      local h=(i*.37+t*1.7)%1
      local angle=i*2+t*22
      if (sin(angle)<0)==back then
        local radius=r*(.54+.52*h)
        local x,y=cos(angle)*radius,-42*h+sin(angle)*radius*.42
        diamond(x,y,2.4,1.6,ink,a)
        diamond(x,y,1.5,1,i%3==0 and gold or p[2],a)
      end
    end
  end
  layer(add,v.x,v.y,true,function() coil(true) end)
  layer(add,v.x,v.y,false,function() coil(false) end)
end

-- A hand of three long, hooked talons. The wrist swings with the aim,
-- then the bright cutting edges fade as the wrist follows through.
local function claw(t,r)
  local p=styles.DRAGON_CLAW
  local f=ease(t*1.3)
  local a=unit(1.8-1.8*t)
  g.rotate(-.46+1.14*f)
  for i=-1,1 do
    g.push()
    g.translate(0,i*4.5);g.rotate(.24*i)
    local length=max(6,r-3*abs(i))
    local function point(u)
      local x=6+(length-5)*u+sin(u*pi)*5
      local y=7*u^4-4*sin(u*pi)
      local w=sin(u*pi)^.8*4+.22
      return x,y,w
    end
    local x,y,w=point(0)
    for j=1,12 do
      local u=j/12
      local nx,ny,nw=point(u)
      color(ink,a)
      g.polygon("fill",x-w*.55,y-w-1,nx-nw*.55,ny-nw-1,nx+nw*.55,ny+nw+1,x+w*.55,y+w+1)
      color(p[3],a)
      g.polygon("fill",x-w*.55,y-w,nx-nw*.55,ny-nw,nx+nw*.55,ny+nw,x+w*.55,y+w)
      line(p[2],2.5,a,x,y,nx,ny)
      line(white,1.3,a,x+w*.38,y-w*.26,nx+nw*.38,ny-nw*.26)
      x,y,w=nx,ny,nw
    end
    if t<.42 then spark(x,y,4.4,p[2],a) end
    g.pop()
  end
end

-- Outrage alternates the leading jaw, then snaps both rows of teeth
-- together. Each swing uses the direction committed for that pulse.
local function jaw(r,t,a)
  local p=styles.OUTRAGE
  local x=r*.55
  local tip=r+6
  local y=-8+5*ease(t*2)
  color(ink,a);g.polygon("fill",2,-5,x-3,y-8,tip,y-4,tip-4,y+2,x,y+1,3,1)
  color(p[4],a);g.polygon("fill",4,-5,x-3,y-7,tip-2,y-3,tip-5,y+1,x,y,5,0)
  color(p[3],a);g.polygon("fill",3,-5,x-3,y-7,tip-2,y-3,x,y-2,6,-1)
  color(p[2],a);g.polygon("fill",x-8,y-3,x-2,y-6,tip-2,y-3,x-3,y-4)
  for i=1,4 do
    local u=x-5+i*(tip-x)/4
    local h=i==4 and 9 or 5
    color(ink,a);g.polygon("fill",u-3,y,u+3,y-1,u-3,y+h)
    color(p[1],a);g.polygon("fill",u-2,y,u+2,y-1,u-2,y+h-2)
  end
  diamond(x-4,y-3,3,1.5,p[1],a)
end
local function outrage(t,r,pulse)
  local a=unit((1-t)*1.7)
  local final=pulse==2
  local sweep=ease(t*1.9)
  g.translate(4*sweep,0)
  if pulse==1 then g.scale(1,-1) end
  if final then
    g.scale(1.1,1.25)
    for i=-1,1,2 do
      g.push();g.scale(1,i);g.rotate(-.16+.19*sweep)
      jaw(r,t,a);g.pop()
    end
  else
    g.rotate(-.26+.88*sweep)
    jaw(r,t,a)
  end
  for i=1,5 do
    local y=(i-3)*(final and 7 or 4)
    local x=r+6+4*sin(i*6.7)+t*7
    color(styles.OUTRAGE[3],a)
    g.polygon("fill",x-16,y-5,x,y,x-10,y-1)
    line(gold,1,a,x-10,y-3,x,y)
  end
end

-- Two dragons orbit the body on opposite sides, then spiral skyward.
-- Draw behind and in front separately so the native spin stays legible.
local function dance(add,w,a,t,released)
  local body=a.mistyScale or 1
  local sprite=w.library.bodies[tostring(a.species)]
  local size=max(19,sprite.idle_width*.55+8)*body
  local h=max(14,sprite.idle_height*.52)*body
  local clock=released and 1+t*1.25 or t
  local wide=size+(released and t*7 or (1-t)*6)
  local alpha=released and unit(2.2-2.2*t) or unit(t*5)
  local height=released and h+21*t or 4+(h-4)*t
  local function draw(back)
    for i=1,2 do
      local p=i==1 and styles.DRAGON_DANCE or styles.DRAGON_RAGE
      local theta=clock*pi*2.25+(i-1)*pi
      for j=18,0,-1 do
        local phase=theta-j*.105
        if (sin(phase)<0)==back then
          local x,y=cos(phase)*wide,sin(phase)*wide*.37-height+j*.44
          if j==0 then
            head(x,y,math.atan2(cos(phase)*.37-.25,-sin(phase)),.74,p,alpha)
          else
            local r=3.8-j*.16
            diamond(x,y,r+1,r+.75,ink,alpha)
            diamond(x,y,r,r,p[j%2==1 and 2 or 3],alpha)
          end
        end
      end
    end
    if back then
      color(gold,alpha);g.setLineWidth(1);g.ellipse("line",0,0,wide,wide*.36)
    elseif released then
      for i=1,9 do
        local phi=i*2.4
        spark(cos(phi)*wide,4*sin(phi)-(28+12*sin(i))*ease(t),3.5,gold,alpha)
      end
      for i=-1,1 do
        local x,y=i*10,-h*1.55-4-ease(t)*13+abs(i)*6
        line(ink,5,alpha,x-4,y+4,x,y,x+4,y+4)
        line(i==0 and gold or styles.DRAGON_DANCE[2],2,alpha,x-4,y+4,x,y,x+4,y+4)
      end
    end
  end
  layer(add,a.x,a.y,true,function() draw(true) end)
  layer(add,a.x,a.y,false,function() draw(false) end)
end

local function windup(name,t,r)
  local p=styles[name]
  if name=="DRAGON_CLAW" then
    for i=-1,1 do
      local x=5+8*t-abs(i)*2
      local y=i*6-6*t
      line(ink,3,t,x-5,y+3,x,y)
      line(p[2],1,t,x-5,y+3,x,y)
      spark(x,y,2+3*t,p[2],t)
    end
  elseif name=="TWISTER" then
    for i=1,3 do
      local angle=i*2+t*4
      color(p[4],t);g.setLineWidth(2);g.arc("line","open",0,0,6+8*t,angle,angle+1.5)
      color(white,t);g.setLineWidth(1);g.arc("line","open",0,0,7+8*t,angle,angle+1.5)
    end
  elseif name=="OUTRAGE" then
    for i=-1,1,2 do
      line(ink,4,t,2,i*12,10,i*7,15,i*8)
      line(p[3],2,t,2,i*12,10,i*7,15,i*8)
    end
  else
    for i=0,4 do
      local theta=i*2*pi/5+t
      local x,y=cos(theta),sin(theta)
      local h=14-9*t
      line(p[3],2,t,r+x*h,y*h,r+x*(h+6),y*(h+6))
    end
    spark(r,0,4+5*t,p[2],t)
  end
end
local function burst(e,t)
  local p=styles[e.name]
  local f=ease(t)
  local alpha=unit(1.55-1.55*t)
  local n=e.heavy and 10 or 6
  local reach=e.heavy and 24 or 15
  if e.fizzle then
    color(p[3],alpha);g.setLineWidth(2);g.circle("line",0,0,9*(1-t))
    for i=1,6 do
      local a=i*pi/3+t
      diamond(12*f*cos(a),12*f*sin(a),2*(1-t),2*(1-t),p[2],alpha)
    end
    return
  end
  if e.name=="DRAGON_RAGE" then
    -- Let the head break upward out of the explosion as the fighter recoils.
    local sign=cos(e.angle)<0 and -1 or 1
    head((12*f-6)*sign,-13*f,e.angle-sign*.65*f,1+f*.4,p,alpha*.8)
  end
  for i=1,n do
    local angle=i*2*pi/n+.32
    local r=reach*(.6+.72*f)+4*cos(i*2.3)
    local w=(e.heavy and 3.3 or 2.4)*(1-t)
    local start=r*(.3+.66*f)
    g.push();g.rotate(angle)
    color(ink,alpha);g.polygon("fill",start,-w,r,0,start,w,start-3,0)
    color(p[3],alpha);g.polygon("fill",start,-w+.6,r-1,0,start,w-.6)
    line(p[1],1,alpha,start,0,r-1,0)
    if e.heavy then diamond(r+3*f,0,2,1.5,p[2],alpha) end
    g.pop()
  end
  if t<.4 then spark(0,0,reach*(.55-t),p[2],1-t/.4) end
end
local function strike(fx,w,a,c,name,life)
  local range=c.contactReach or S.config(moves[c.key]).range
  local stop=S.wallTime(w,a.x+a.emitterX,a.y+a.emitterY,c.dx*range,c.dy*range,0,-a.emitterY)
  fx.dragon[#fx.dragon+1]={owner=a,battler=a.battler,name=name,age=0,life=life,
    x=a.x+a.emitterX,y=a.y+a.emitterY,angle=math.atan2(c.dy,c.dx),
    r=range*(stop or 1),pulse=c.pulse or 0}
end
function D.collect(s,add)
  local w=s.world
  for _,a in ipairs(w.actors) do
    local c=a.attack
    local name=c and not c.released and c.age>=0 and c.release>0 and move(c.key)
    if styles[name] and a.hp>0 and not a.withdrawn then
      local t=unit(c.age/c.release)
      if name=="DRAGON_DANCE" then dance(add,w,a,t,false)
      else
        layer(add,a.x+a.emitterX,a.y+a.emitterY,false,function()
          g.rotate(math.atan2(c.dy,c.dx))
          windup(name,t,a.emitterForward)
        end)
      end
    end
  end
  for _,e in ipairs(s.vfx.dragon) do
    local t=unit(e.age/e.life)
    local a=e.owner
    if e.contact or e.fizzle then
      layer(add,e.x,e.y,false,function() burst(e,t) end)
    elseif not a.withdrawn and a.battler==e.battler then
      if e.name=="DRAGON_DANCE" then dance(add,w,a,t,true)
      elseif e.r>6 then
        layer(add,e.x,e.y,false,function()
          g.rotate(e.angle)
          if e.name=="DRAGON_CLAW" then claw(t,e.r)
          else outrage(t,e.r,e.pulse) end
        end)
      end
    end
  end
end

function D.attach(s)
  local w,fx=s.world,s.vfx
  fx.dragon={}
  fx.spines=setmetatable({},{__mode="k"})
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local name=move(c.key)
    if name=="DRAGON_CLAW" then strike(fx,w,a,c,name,.32)
    elseif name=="DRAGON_DANCE" then
      local owner=c.supportRecipient or a
      fx.dragon[#fx.dragon+1]={owner=owner,battler=owner.battler,name=name,age=0,life=.56}
    end
  end
  -- One jaw per active window, including swings that never touch a target.
  local observe=w.observeMelee
  local pulses=setmetatable({},{__mode="k"})
  fx.dragonPulses=pulses -- also rewound by the Union Room display snapshot
  w.observeMelee=function(a,c)
    if observe then observe(a,c) end
    if move(c.key)=="OUTRAGE" and pulses[c]~=c.pulse then
      pulses[c]=c.pulse
      strike(fx,w,a,c,"OUTRAGE",c.pulse==2 and .36 or .23)
    end
  end
  s.surfaces.onUproot=function(x,y)
    fx:emit{x=x,y=y,n=3,kind="leaf",speed={15,38},vz={36,70},gravity=250,life={.32,.52},ramp=fx.palettes.GRASS}
  end
  s.surfaces.onTornWeb=function(x,y)
    fx:emit{x=x,y=y,n=2,kind="streak",speed={12,32},vz={48,86},gravity=110,life={.21,.42},ramp=styles.TWISTER}
  end
end
function D.ended(fx,p,reason,connected)
  if move(p.key)~="DRAGON_RAGE" then return end
  fx.spines[p]=nil
  if connected or reason=="clash" then return end
  fx.dragon[#fx.dragon+1]={name="DRAGON_RAGE",age=0,life=.27,x=p.x,y=p.y,fizzle=true}
end
function D.hit(fx,c,x,y)
  local name=move(c.key)
  local p=styles[name]
  if not p then return false end
  local heavy=name=="DRAGON_RAGE" or name=="OUTRAGE" and c.pulse==2
  fx.dragon[#fx.dragon+1]={name=name,angle=math.atan2(c.dy,c.dx),age=0,life=heavy and .41 or .26,x=x,y=y,contact=true,heavy=heavy}
  fx:emit{x=x,y=y,n=heavy and 15 or 7,kind="streak",speed={55,124},vz={-26,40},
    gravity=164,drag=2.8,life={.19,.41},ramp=p,edge=ink}
  if heavy then
    fx:addTrauma(.24,c.dx,c.dy,2)
    fx:addRing{x=x,y=y,r0=10,r1=34,life=.26,ramp=p,width=2,breakup=.65}
  end
  return true
end
return D
