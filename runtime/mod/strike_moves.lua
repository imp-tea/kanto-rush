-- Normal attacks with a distinct contact window or a traveling shot.
-- Casts read the simulation clock. Only actual hits and shot endings leave FX.
local K,emitters,needles=...
local S,g=K.sim,love.graphics
local pi,sin,cos,abs,min,max=math.pi,math.sin,math.cos,math.abs,math.min,math.max
local tau=2*pi
local M={moves={HORN_DRILL=true,SKULL_BASH=true,HEADBUTT=true,THRASH=true,FAKE_OUT=true,
  SONICBOOM=true,EGG_BOMB=true,SPIKE_CANNON=true}}
local ink={.105,.065,.21}
local plum={.49,.13,.41}
local ruby={.79,.09,.18}
local fire={1,.33,.07}
local gold={1,.76,.12}
local ivory={1,.96,.72}
local white={1,1,1}
local navy={.075,.20,.48}
local blue={.11,.53,1}
local aqua={.26,.97,1}
local ice={.81,1,1}
local violet={.42,.23,.85}
local pink={1,.39,.87}
local mint={.24,1,.75}
local function unit(t) return max(0,min(1,t)) end
local function out(t) return 1-(1-unit(t))^3 end
local function angle(c) return math.atan2(c.dy,c.dx) end
local function color(c,a) g.setColor(c[1],c[2],c[3],a) end
local function poly(c,a,...) color(c,a);g.polygon("fill",...) end
local function line(c,a,w,...) color(c,a);g.setLineWidth(w);g.line(...) end
local function oval(c,a,x,y,r,h)
  if r>0 and h>0 then color(c,a);g.ellipse("fill",x,y,r,h,18) end
end
local function ring(c,a,w,x,y,r,h)
  if r>0 and h>0 then color(c,a);g.setLineWidth(w);g.ellipse("line",x,y,r,h,32) end
end
local function flash(c,x,y,r,a)
  if r<.3 then return end
  local d=r*.28
  poly(c,a,x-r,y,x,y-d,x+r,y,x,y+d)
  poly(c,a,x,y-r,x-d,y,x,y+r,x+d,y)
  oval(white,a,x,y,d,d)
end
-- A tapered stroke follows an elliptical path. The arc can sweep either way.
local function sweep(c,a,x,y,r,h,head,span,w)
  if abs(span)<.01 or w<.1 then return end
  color(c,a)
  local ax,ay,bx,by
  local count=max(5,math.ceil(abs(span)*7))
  for j=0,count do
    local u=j/count
    local v=head-span*(1-u)
    local dx,dy=cos(v),sin(v)
    local d=w*sin(pi*u)^.65
    local px,py=x+dx*r,y+dy*h
    local qx,qy=px-d*dx,py-d*dy
    if j>0 then g.polygon("fill",ax,ay,px,py,qx,qy,bx,by) end
    ax,ay,bx,by=px,py,qx,qy
  end
end

-- Spin a helix on a tapered surface. Its visible half crosses over the
-- core, and a narrower turn peeks through the gaps from the far side.
local quad,drillShader,sonicShader
local function patch(shader,x,y,w,h,a)
  if not quad then
    quad=g.newMesh({{0,0,0,0},{1,0,1,0},{1,1,1,1},{0,1,0,1}},"fan","static")
  end
  local prev=g.getShader()
  color(white,a)
  g.setShader(shader)
  g.draw(quad,x,y,0,w,h)
  g.setShader(prev)
end
local function drill(c,t,elapsed,r)
  local a=unit(t*5)*unit((.23-elapsed)*9)
  local power=out(1+elapsed/.17)
  local base=min(7,r*.31)
  local length=(r-base)*(.25+.3*t+.45*power)*(1-out((elapsed-.09)/.15))
  if length<1 then return end
  local spin=c.age*21+t*t*14
  local h=4+power*3
  if not drillShader then
    drillShader=g.newShader([[
      extern float phase;
      vec4 effect(vec4 color, Image tex, vec2 uv, vec2 xy) {
        float r=1.-uv.x;
        float y=(uv.y*2.-1.)/max(.001,r);
        if(abs(y)>1.) discard;
        float z=sqrt(max(0.,1.-y*y));
        float band=fract(uv.x*2.25+asin(y)*.15915-phase);
        float back=fract(uv.x*2.25-asin(y)*.15915-phase+.5);
        vec3 steel=vec3(.11,.055,.27);
        if(abs(y)<.33) steel=vec3(1.,.54,.12);
        else if(back<.47) steel=vec3(.37,.26,.69);
        else if(band>.57) discard;
        if(band<.57) {
          steel=mix(vec3(.27,.16,.62),vec3(.68,.78,1.),z*.74-y*.34);
          if(band<.14 || abs(y+.35)<.17) steel=vec3(.95,1.,1.);
        }
        return vec4(steel,1.)*color;
      }
    ]])
  end
  drillShader:send("phase",spin/tau)
  for i=0,1 do
    local d=h+1+i*3
    sweep(i==1 and violet or gold,a,base,0,d*.35,d,spin+i*pi,4,2.2)
    sweep(white,a,base,0,d*.35,d,spin+i*pi,2.5,1)
  end
  patch(drillShader,base,-h,length,h*2,a)
  flash(ivory,base+length,0,1+t+power*2,a)
end

-- The two thinner fronts run outwards from the central compression wave.
local function sonic(age)
  if not sonicShader then
    sonicShader=g.newShader([[
      extern float phase;
      vec4 effect(vec4 color, Image tex, vec2 uv, vec2 xy) {
        vec2 p=uv*vec2(32.,36.)-vec2(24.,18.);
        float y=abs(p.y);
        float d=p.x-3.+.054*y*y;
        float taper=1.-smoothstep(7.,17.,y);
        float core=abs(d)/max(.05,taper);
        float wave=mod(-d-phase,6.);
        float wake=(1.-smoothstep(10.,21.,-d))*smoothstep(1.,4.,-d)*taper;
        float echo=(1.-smoothstep(.45,1.65,abs(wave-3.)))*wake;
        vec3 hue=mix(vec3(.105,.18,.54),vec3(.10,.98,.91),1.-smoothstep(1.,2.4,core));
        hue=mix(hue,vec3(1.),1.-smoothstep(.35,1.2,core));
        float a=1.-smoothstep(2.3,3.3,core);
        vec3 trail=mix(vec3(.05,.32,.69),vec3(.7,1.,1.),echo);
        return vec4(mix(trail,hue,a),max(a*taper,.25*wake+.75*echo))*color;
      }
    ]])
  end
  sonicShader:send("phase",age*44)
  patch(sonicShader,-24,-18,32,36,1)
end
local function egg(age,f)
  g.rotate(age*9)
  oval(ink,1,0,0,6,7.5)
  oval(pink,1,0,0,5,6.5)
  oval(ivory,1,-.5,-1,4.5,5.5)
  oval(white,1,-2,-3,1.5,2)
  if f>.35 then
    line(fire,1,1.5,-4,0,-1,1,0,-1,2,2,4,1)
    flash(gold,0,0,3+sin(36*age),1)
  end
end
function M.shot(w,n,p,x,y,f)
  g.push("all")
  g.translate(x,y)
  g.setLineStyle("rough")
  if n=="EGG_BOMB" then
    local ground=S.projectileGroundOffset(w,p)
    oval(ink,.36,0,ground,5-2*sin(f*pi),2)
    g.translate(0,ground*f*f-13*sin(f*pi))
    egg(p.age,f)
  else
    if n=="SONICBOOM" then
      g.rotate(angle(p));sonic(p.age)
    else
      local fall=p.shot==3 and unit((f-.9)*10)^2 or 0
      g.translate(0,fall*S.projectileGroundOffset(w,p))
      g.rotate(angle(p)+fall*(p.dx>0 and .65 or -.65))
      needles.draw(n,p.shot==3,p.dx,p.age)
    end
  end
  g.pop()
  return true
end

-- Movement here only offsets the body art. The game owns the lunge and
-- the little steps that put the fighter in range before a swing.
function M.pose(n,c,recipe)
  local dt=c.age-c.release
  local offset=0
  if n=="HEADBUTT" then
    offset=-3*unit(1+dt/.11)+8*out(1+dt/.045)-5*out(dt/.14)
  elseif n=="FAKE_OUT" then
    offset=-4*unit(1+dt/.2)+7*out(1+dt/.04)-3*out(dt/.09)
  elseif n=="SKULL_BASH" then
    offset=-4*unit(c.age/.4)*(1-out(dt/.10))
  elseif n=="HORN_DRILL" then
    offset=-3*unit(c.age/.3)+6*out(1+dt/.065)-3*out(dt/.18)
  elseif n=="THRASH" then
    local t=dt-(c.pulse or 0)*S.config(recipe).hit_interval
    offset=4*unit(1-abs(t)/.12)
  end
  return c.dx*offset,c.dy*offset
end

-- Compress the charge into two rims. They break to either side of the
-- moving sprite on launch, leaving the space in front clear.
local function brace(add,layer,a,c,t,dt)
  local lock=unit(1+dt/.27)
  local alpha=unit(t*6)*unit((.20-dt)*10)
  local radius=21-9*lock
  layer(add,a.x,a.y,true,function()
    for j=1,3 do
      local h=j*tau/3+t*5
      sweep(navy,alpha,0,0,radius,radius*.45,h,1.83,3)
      sweep(aqua,alpha,0,0,radius,radius*.45,h,1.78,1.6)
    end
    if dt>0 then ring(ice,alpha,1,0,0,radius+80*dt,6+40*dt) end
  end)
  layer(add,a.x+a.emitterX,a.y+a.emitterY,false,function()
    g.rotate(angle(c))
    local f=out((dt+.025)/.175)
    for side=-1,1,2 do
      g.push();g.scale(1,side)
      for j=1,3 do
        local u=(t*2+j*.33)%1
        local x=3-28*(1-u)
        local y=9+12*(1-u)
        line(ice,alpha*sin(u*pi)*(1-lock),1,x,y,x-6,y+4)
      end
      local x=9+lock*3
      local y=10-3*lock+6*f
      local len=9+6*lock+22*f
      poly(navy,alpha,x,y-3,x-5,y+3,x-len,y+f*6,x-6,y-2)
      poly(blue,alpha,x,y-3,x-5,y+2,x-len,y+f*6,x-5,y-1)
      line(ice,alpha,1.5,x,y-3,x-5,y,x-len,y+f*6)
      if lock>.5 then flash(aqua,x-3,y,5*lock*(1-f),alpha) end
      g.pop()
    end
  end)
end

local function thrash(beat,dt,r)
  local t=unit((dt+.06)/.22)
  local a=unit(t*5)*unit((1-t)*3)
  local last=beat==3
  local span=min(1,t*2.7)*2.2
  -- Opposite sweeps, then both shoulders turn into the final blow.
  for i=1,last and 2 or 1 do
    local side=last and (i==1 and -1 or 1) or (beat==1 and 1 or -1)
    local h=(-1.27+out(t)*3.25)*side
    local d=r
    sweep(plum,a,0,0,d,d*.83,h,span*side,9)
    sweep(last and fire or ruby,a,0,0,d-1,d*.83-1,h,span*side,6)
    sweep(last and ivory or gold,a,0,0,d-1,d*.83-1,h,span*side,2.5)
    sweep(last and gold or fire,a,0,0,d-9,d*.56,h-.21*side,span*.7*side,2)
    sweep(ivory,a,0,0,d-9,d*.56,h-.21*side,span*.7*side,1)
  end
end
local function clap(c,dt,r)
  local t=unit(1+dt/.135)
  local a=unit(t*4)*unit(1-dt/.095)
  local gap=1+11*(1-t*t)
  for side=-1,1,2 do
    g.push();g.scale(1,side)
    local y=gap+9
    local x=r*.78
    sweep(ink,a,x,y,11,9,-.23,2.68,5)
    sweep(violet,a,x,y,10,8,-.23,2.68,3)
    sweep(c.afterRoll and mint or pink,a,x,y,10,8,-.23,2.68,1.7)
    if c.afterRoll then sweep(ice,a,x,y+3,9,7,-.48,2.18,1.4) end
    g.pop()
  end
end

function M.live(w,a,c,n,add,layer,reach)
  local dt=c.age-c.release
  local t=c.release>0 and unit(c.age/c.release) or 1
  if n=="SKULL_BASH" then
    if dt<.2 then brace(add,layer,a,c,t,dt) end
    return
  end
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  if n=="SONICBOOM" or n=="EGG_BOMB" then
    if c.released then return end
    layer(add,x+c.dx*a.emitterForward,y+c.dy*a.emitterForward,false,function()
      if n=="SONICBOOM" then
        g.rotate(angle(c))
        for i=0,1 do
          local r=15-11*t+i*5
          ring(navy,t,2,0,0,r*.45,r)
          ring(aqua,t,1,0,0,r*.45,r)
        end
        flash(ice,0,0,t*6,t)
      else
        g.translate(0,7*sin(pi*t));g.scale(t,t);egg(0,0)
      end
    end)
    return
  end
  if n=="SPIKE_CANNON" then return end
  local beat=(c.pulse or 0)+1
  if n=="THRASH" then
    local interval=S.config(w.library.moves[c.key]).hit_interval
    dt=dt-(beat-1)*interval
    if beat<3 and dt>interval-.06 then dt,beat=dt-interval,beat+1 end
  end
  if dt>.24 then return end
  local r=reach(w,a,c)
  if r<4 then return end
  layer(add,x,y,false,function()
    g.rotate(angle(c))
    if n=="HORN_DRILL" then drill(c,t,dt,r)
    elseif n=="THRASH" then thrash(beat,dt,r)
    elseif n=="FAKE_OUT" then clap(c,dt,r)
    elseif n=="HEADBUTT" then
      local u=out(1+dt/.05)
      local alpha=t*unit(1-dt/.12)
      local d=min(r,8+u*10)
      flash(fire,d,-5*(1-u),6*(1-u),alpha)
      flash(ivory,d,-5*(1-u),4*(1-u),alpha)
      for side=-1,1,2 do
        local y=side*5
        poly(ruby,alpha,d-11*u,y*1.6,d-3,y-2,d,0,d-2,y+2)
        line(gold,alpha,2,d-10*u,y*1.6,d-2,y,d,0)
        line(white,alpha,1,d-10*u,y*1.6,d-2,y,d,0)
      end
    end
  end)
end

local function burst(c,light,t,a,r,count,turn)
  local f=out(t)
  for i=1,count do
    local u=turn+tau*i/count
    local len=r*(.8+.2*sin(i*18))
    local x=len*f*.78
    local tip=x+len*(1-t)
    local w=(3+sin(i*23))*(1-t)
    g.push();g.rotate(u)
    poly(c,a,x,0,x+w,-w,tip,0,x+w,w)
    poly(light,a,x,0,x+w,-w*.52,tip-2*(1-t),0,x+w,w*.52)
    g.pop()
  end
end

-- Shell halves tumble back down while the expanding blast clears webs.
local function bomb(t)
  local f=out(t*1.45)
  local alpha=unit((1-t)*2.4)
  local shock=unit(1-t*1.45)
  ring(ruby,shock,4,0,0,4+16*f,4+16*f)
  ring(gold,shock,2,0,0,5+16*f,5+16*f)
  for i=1,6 do
    local h=i*tau/6
    local x,y=10*f*cos(h),9*f*sin(h)-10*t
    local r=(7+sin(19*i))*shock
    oval(plum,.9*shock,x,y,r+1,r+1)
    oval(fire,shock,x,y,r,r)
    oval(gold,shock,x,y,r-1,r-1)
    local d=7+out(t)*(11+3*sin(18*i))
    g.push()
    g.translate(d*cos(h),d*.55*sin(h)-17*4*t*(1-t)+8*t)
    g.rotate(i+t*(i%2==1 and 7 or -8))
    poly(plum,alpha,-3,-1,0,-3,4,-1,2,3,0,1,-2,2)
    poly(white,alpha,-2,-1,0,-2,3,-1,1,1)
    g.pop()
  end
  burst(fire,ivory,t,shock,21,7,.35)
  flash(white,0,0,17*shock,shock)
end
local function strike(e,t)
  local n=e.name
  if n=="EGG_BOMB" then return bomb(t) end
  local a=unit((1-t)*2.5)
  local f=out(t)
  g.rotate(e.angle)
  if n=="SONICBOOM" then
    for j=0,2 do
      local u=unit(t*1.6-j*.22)
      if u>0 or j==0 then
        local x=out(u)*13-4*j
        local r=6+13*out(u)
        ring(navy,(1-u)*a,2.8,x,0,r*.43,r)
        ring(aqua,(1-u)*a,1.5,x,0,r*.43,r)
      end
    end
    if not e.miss then
      burst(blue,ice,t,a,15,5,0)
      flash(white,0,0,11*(1-f),a)
    end
  elseif n=="SPIKE_CANNON" then
    local last=e.beat==3
    local gleam=last and needles.yellow or needles.silver
    if e.launch then
      local r=3+f*6
      ring(needles.graphite,a,2,0,0,r*.4,r)
      ring(gleam,a,1,1,0,r*.4,r)
    elseif e.miss and not e.plant then
      for j=-1,1 do line(needles.silver,a,1,f*7,j*5*f,2+f*10,j*8*f) end
    else
      burst(needles.graphite,gleam,t,a,last and 16 or 10,last and 7 or 4,.54)
      flash(white,0,0,(last and 11 or 7)*(1-f),a)
    end
  elseif n=="HORN_DRILL" then
    for j=0,2 do
      local r=6+f*(6+3*j)
      local x=(j-1)*(6+f*6)
      local h=t*7+j*2.1
      sweep(violet,a,x,0,r*.42,r,h,5,4)
      sweep(ivory,a,x,0,r*.42,r,h,4,1.6)
    end
    burst(plum,gold,t,a,19,8,t)
    flash(white,2,0,15*(1-t),a)
  elseif n=="SKULL_BASH" then
    for side=-1,1,2 do
      g.push();g.scale(1,side)
      local d=4+f*10
      poly(navy,a,d-6,-3,d+4,4,d-4,18,d-1,5)
      line(aqua,a,2,d-5,-2,d+2,4,d-4,18)
      g.pop()
    end
    burst(blue,ice,t,a,21,7,0)
    flash(white,0,0,13*(1-f),a)
  elseif n=="THRASH" then
    local last=e.beat==3
    g.rotate(e.beat==1 and .83 or -.83)
    burst(ruby,last and ivory or gold,t,a,last and 23 or 13,last and 9 or 5,.5)
    flash(white,0,0,(last and 16 or 9)*(1-f),a)
  elseif n=="HEADBUTT" then
    for j=-2,2 do
      local h=j*.68
      local d=(6+f*12)*(1-.14*abs(j))
      local x,y=d*cos(h),d*sin(h)
      flash(ruby,x,y,6*(1-t),a)
      flash(gold,x,y,4*(1-t),a)
    end
    flash(white,0,0,11*(1-f),a)
  elseif n=="FAKE_OUT" then
    local c=e.bonus and mint or pink
    for j=-1,1,2 do
      local h=pi*.5*j
      sweep(violet,a,0,0,5+f*10,6+f*12,h+1,2,4)
      sweep(c,a,0,0,5+f*10,6+f*12,h+1,2,1.5)
    end
    if e.bonus then
      g.rotate(pi*.25)
      burst(violet,mint,t,a,22,4,0)
    end
    flash(white,0,0,14*(1-t),a)
  end
end
function M.paint(e,t,add,layer)
  layer(add,e.x,e.y,false,function() strike(e,t) end)
end
function M.hit(s,n,b,c,beat,spawn)
  local e=spawn(s,"strike",n,b.x+b.hurtX,b.y+b.hurtY,n=="EGG_BOMB" and .44 or .28)
  e.angle,e.beat,e.bonus=angle(c),beat,c.afterRoll
  if n=="SKULL_BASH" or n=="HORN_DRILL" or (n=="THRASH" and beat==3) then
    s.vfx:addTrauma(.2,c.dx,c.dy,2)
  end
  return true
end
function M.attach(s,name,spawn)
  local w=s.world
  local launch=w.onProjectileSpawned
  w.onProjectileSpawned=function(a,c,r,p)
    if launch then launch(a,c,r,p) end
    if name(p.key)=="SPIKE_CANNON" then
      local x,y=emitters.projectilePosition(w,p,S.config(r),S)
      local e=spawn(s,"strike","SPIKE_CANNON",x,y,.14)
      e.launch,e.angle,e.beat=true,angle(p),p.shot
    end
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,b,connected,obstacle)
    if ended then ended(a,p,r,reason,b,connected,obstacle) end
    local n=name(p.key)
    if connected or reason=="clash" or not M.moves[n] then return end
    local x,y=emitters.projectilePosition(w,p,S.config(r),S)
    local plant=n=="SPIKE_CANNON" and p.shot==3 and reason=="expiry"
    if plant or n=="EGG_BOMB" then y=p.y+S.projectileGroundOffset(w,p) end
    local e=spawn(s,"strike",n,x,y,n=="EGG_BOMB" and .44 or .21)
    e.miss,e.plant,e.angle,e.beat=true,plant,angle(p),p.shot
  end
end
return M
