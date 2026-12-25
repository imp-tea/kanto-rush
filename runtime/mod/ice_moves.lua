-- Ice is painted at field resolution. Long-lived effects read the live
-- weather, links and clouds. Brief releases and chips use the hit-stop clock.
local kernel,moves,emitters=...
local S,B,g=kernel.sim,kernel.behaviors,love.graphics
local pi,sin,cos,min,max,abs=math.pi,math.sin,math.cos,math.min,math.max,math.abs
local tau=2*pi
local function unit(t) return max(0,min(1,t)) end
local function ease(t) return 1-(1-unit(t))^3 end
local T={}
local ink={.06,.08,.24}
local night={.18,.19,.49}
local indigo={.31,.29,.83}
local sapphire={.09,.46,.91}
local ice={.38,.86,1}
local frost={.76,.98,1}
local white={1,1,1}
local jade={.09,.75,.73}
local mint={.27,1,.78}
local lilac={.76,.59,1}
local rose={1,.42,.79}
local lemon={1,.95,.44}
local accents={AURORA_BEAM=mint,BLIZZARD=frost,HAIL=ice,HAZE=lilac,
  ICE_BEAM=ice,ICE_PUNCH=lemon,ICICLE_SPEAR=ice,ICY_WIND=mint,
  MIST=frost,POWDER_SNOW=white,SHEER_COLD=lilac}
local function move(key)
  local r=moves[key]
  if r and r.move_type=="ICE" then return (r.borrowedFrom or key):match(":MOVE_(.+)$") end
end
function T.replaces(key) return accents[move(key)] end
local function layer(add,x,y,back,paint)
  local e=add(x,y,function(px,py)
    g.translate(px,py)
    g.setLineStyle("rough")
    paint()
  end)
  e.kind="combat_vfx"
  e.fixedPriority,e.priority,e.subpriority=true,2,back and 512 or 1
end
local function save(s,kind,name,x,y,life)
  local e={kind=kind,name=name,x=x,y=y,age=0,life=life}
  local list=s.vfx.ice
  list[#list+1]=e
  return e
end
local function follow(e,b) e.target,e.battler=b,b.battler end
local function color(c,a) g.setColor(c[1],c[2],c[3],a or 1) end
local function poly(c,a,...) color(c,a);g.polygon("fill",...) end
local function line(c,w,a,...) color(c,a);g.setLineWidth(w);g.line(...) end
local function disc(x,y,r,c,a) color(c,a);g.circle("fill",x,y,r,12) end
local function gem(x,y,r,h,c,a) poly(c,a,x-r,y,x,y-h,x+r,y,x,y+h) end
local function star(x,y,r,c,a)
  gem(x,y,r,1.8,c,a);gem(x,y,1.8,r,c,a)
  gem(x,y,r*.68,1,white,a);gem(x,y,1,r*.68,white,a)
end
local function flake(x,y,r,angle,c,a)
  g.push();g.translate(x,y);g.rotate(angle)
  for pass=1,2 do
    local w=pass==1 and 3 or 1.25
    local tint=pass==1 and night or c
    for i=1,3 do
      g.rotate(pi/3)
      line(tint,w,a,-r,0,r,0)
      if r>=7 then
        for side=-1,1,2 do
          local u=r*side
          line(tint,w,a,u*.8,-r*.24,u*.54,0,u*.8,r*.24)
        end
      end
    end
  end
  gem(0,0,r*.4,r*.4,white,a)
  g.pop()
end
-- Hexagonal point with a bright bevel. The base stays fixed as it grows.
local function shard(x,y,h,w,angle,c,a)
  g.push();g.translate(x,y);g.rotate(angle)
  poly(ink,a,-w,0,-w,-.63*h,0,-h,w,-.68*h,w,0)
  local d=w*.78
  poly(indigo,a,-d,0,-d,-.63*h,0,-.92*h,d,-.68*h,d,0)
  poly(c,a,-d,0,-d,-.63*h,0,-.92*h,0,-.16*h)
  poly(white,a,-d,-.63*h,0,-.92*h,d,-.68*h,0,-.55*h)
  poly(ice,a,0,-.55*h,d,-.68*h,d,-.49*h,0,-.23*h)
  g.pop()
end

-- Both beams are continuous clipped rays. A sharp zigzag of splintering
-- ice for Ice Beam, and an undulating curtain of light for Aurora Beam.
local mesh,rayShader,fogShader
local function quad()
  if not mesh then
    mesh=g.newMesh({{0,0,0,0},{1,0,1,0},{1,1,1,1},{0,1,0,1}},"fan","static")
  end
  return mesh
end
local function ray(length,lift,focus,age,alpha,aurora)
  if length<=0 then return end
  if not rayShader then
    rayShader=g.newShader([[
      extern float reach;
      extern float lift;
      extern float focus;
      extern float clockTime;
      extern float aurora;
      vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        float x=floor(uv.x*reach)+.5;
        float y=floor(uv.y*(abs(lift)+20.))+.5-10.+min(0.,lift)
               -lift*(1.-min(x/focus,1.));
        float u=x-clockTime*94.;
        vec3 c=vec3(.11,.12,.37);
        if (aurora>.5) {
          float wave=4.2*sin(u*.115);
          float curtain=4.1+sin(.21*u)+1.8*cos(.34*u);
          float d=abs(y-wave*.38);
          if(d>curtain+1.3 && abs(y+wave)>1.3) discard;
          float h=x*.082-clockTime*6.+y*.33;
          if(d<curtain) c=.62+.38*cos(h+vec3(0.,4.8,3.2));
          if(abs(y+wave)<1.1) c=vec3(.3,1.,.87);
          if(abs(y-wave)<1.1) c=vec3(1.,.64,.94);
          if(abs(y)<1.15) c=vec3(.95,1.,1.);
        } else {
          float split=abs(mod(u,22.)-11.);
          float branch=abs(abs(y)-split*.64);
          float center=abs(y-(abs(mod(u,12.)-6.)-3.)*.47);
          float d=min(center-2.,branch-.9);
          if(d>1.5) discard;
          if(d<.65) c=vec3(.12,.4,1.);
          if(d<0.) c=vec3(.16,.94,1.);
          if(center<1.18 || (branch<.65 && mod(u,22.)<11.)) c=vec3(.94,1.,1.);
        }
        return vec4(c,1.)*color;
      }
    ]])
  end
  rayShader:send("reach",length);rayShader:send("lift",lift)
  rayShader:send("focus",max(1,min(length,focus or length)))
  rayShader:send("clockTime",age);rayShader:send("aurora",aurora and 1 or 0)
  color(white,alpha);g.setShader(rayShader)
  g.draw(quad(),0,min(0,lift)-10,0,length,20+abs(lift));g.setShader()
end
local function prism(r,t,a)
  for i=1,3 do
    local u=t+i*tau/3
    local x,y=cos(u)*r*.6,sin(u)*r
    gem(x,y,3.8,5,ink,a)
    gem(x,y,2.8,4,i==1 and rose or i==2 and mint or lilac,a)
    gem(x,y-1,1,2,white,a)
  end
  star(0,0,6,mint,a)
end
local function aurora(link,add)
  local a=link.owner
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  local t=link.cast.age
  layer(add,x,y,link.dy<-.1,function()
    -- The simulation clips the entire swept sector against cover.
    local points=link.sector
    if points and abs(link.delta or 0)>1e-6 then
      for i=2,#points do
        local u,v=points[i-1],points[i]
        poly(i/#points<.5 and rose or mint,(u.alpha+v.alpha)*.44,0,0,u.x,u.y,v.x,v.y)
      end
    end
    g.rotate(math.atan2(link.dy,link.dx))
    local start=min(link.length,a.emitterForward)
    g.translate(start,0)
    ray(link.length-start,0,nil,t,1,true)
    prism(7+sin(t*30),t*8,1)
  end)
end
function T.beam(s,b,add)
  if move(b.key)~="ICE_BEAM" then return false end
  local dx,dy=b.dx,b.dy
  local ex,ey=emitters.offset(b.emission,0)
  local start=min(b.length,s.world.actors[b.owner].emitterForward+dx*ex+dy*ey)
  local lift=dx*ey-dy*ex
  local t=unit(b.age/max(.001,b.duration))
  local a=unit(3-3*t)
  layer(add,b.x,b.y,dy<-.1,function()
    g.rotate(math.atan2(dy,dx));g.translate(start,0)
    ray(b.length-start,lift,b.emission and b.emission.distance,b.age,a,false)
    flake(0,lift,9+1.5*sin(t*13),t*3,ice,a)
    star(0,lift,9,white,a)
    for i=1,3 do
      local d=((2*t+i/3)%1)*(b.length-start)
      if d>8 then star(d,5*sin(d*.3),4,ice,a) end
    end
  end)
  return true
end

-- Icicle Spear carries a different coloured core in each of the three
-- crystals. Wind has a rolled leading edge, Blizzard individual flakes.
local cores={ice,mint,lilac}
local function spear(i,t,a)
  local c=cores[i] or ice
  local h=4+cos(13*t)*.8
  poly(ink,a,-15,0,-7,-h,10,0,-7,h)
  poly(c,a,-12,0,-7,-h+.8,7,0,-7,h-.8)
  poly(sapphire,a,-11,0,6,0,-7,h-.7)
  poly(white,a,-6,-h+.9,7,0,-2,.6)
  gem(-7,0,2,2,ink,a);gem(-7,0,1,1,white,a)
  star(-12,0,3+sin(t*22),c,a)
end
local function curl(t,a)
  for i=-1,1,2 do
    local path={-19,i*5,-9,i*6}
    for j=0,24 do
      local u=j/24
      local angle=u*pi*2.2
      local r=(1+8*(1-u))*(1+.18*sin(t*17))
      path[#path+1]=-3+r*sin(angle)
      path[#path+1]=i*(4+r*cos(angle)*.7)
    end
    line(night,3.5,a*.88,path);line(i==1 and white or mint,1.65,a,path)
  end
  star(3,0,6,ice,a)
end
function T.shot(s,p,x,y,progress)
  local name=move(p.key)
  if name~="ICICLE_SPEAR" and name~="ICY_WIND" and name~="BLIZZARD" then return false end
  g.push("all");g.translate(x,y);g.rotate(math.atan2(p.dy,p.dx));g.setLineStyle("rough")
  if name=="ICICLE_SPEAR" then
    local c=cores[p.shot] or ice
    for i=1,4 do
      local d=11+i*3
      if p.distance>d then gem(-d,sin(p.age*23-i)*2,3,1.4,c,1-i*.18) end
    end
    spear(p.shot,p.age,1)
  elseif name=="ICY_WIND" then
    for i=-1,1 do
      local y=i*6+sin(20*p.age+i)*2
      poly(i==0 and white or jade,.78,0,y,-26,y+3*i,-6,y+2)
    end
    curl(p.age,1)
  else
    local size=3+p.shot%3
    local a=unit((1-progress)*6+.38)
    gem(-6,0,9,2,sapphire,a*.68)
    line(frost,1,a,-12,0,0,0)
    flake(0,0,size,p.shot+p.age*7,p.shot%2==0 and white or ice,a)
  end
  g.pop()
  return true
end

-- Mist's overlapping trail can include nine coincident discs. Keep just
-- the newest at a stationary footprint and let drifting clouds separate.
local function fog(r,t,a,power)
  if not fogShader then
    fogShader=g.newShader([[
      extern float age;
      extern float charged;
      vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec2 p=uv*2.-1.;
        float d=length(p);
        if (d>1.) discard;
        float w=3.*p.x+age*1.4;
        float y=12.*p.y+1.7*sin(w)+.8*cos(w*2.-age);
        float v=cos(y)+.76*sin(y*.39-w)+.29*sin(3.*y+w);
        vec3 c=mix(vec3(.44,.53,.87),vec3(.17,.85,.84),charged);
        if(v>-.45)c=mix(c,vec3(.9,1.,1.),.5);
        if(v>.58)c=vec3(.91,.98,1.);
        float edge=.96+.03*cos(w*3.+y*.4);
        float alpha=(1.-smoothstep(.72,1.,d))*.38;
        if(abs(d-edge)<.022) alpha=.7;
        return vec4(c,alpha)*color;
      }
    ]])
  end
  fogShader:send("age",t);fogShader:send("charged",power and 1 or 0)
  color(white,a);g.setShader(fogShader)
  g.draw(quad(),-r,-r,0,2*r,2*r);g.setShader()
end
local function mist(w,add)
  local clouds=w.mistClouds or {}
  for i,f in ipairs(clouds) do
    local hidden=false
    for j=i+1,#clouds do
      local b=clouds[j]
      if b.owner==f.owner and (b.x-f.x)^2+(b.y-f.y)^2<25 then hidden=true;break end
    end
    if not hidden then
      local t=w.time
      local a=unit((f.duration-f.age)*2.5)
      local r=f.radius
      layer(add,f.x,f.y,true,function()
        fog(r,t,a,not f.statsSuppressed)
        for j=1,4 do
          local p=j*2.4+t*.48
          local d=r*(.68+.15*cos(j*2.7+t))
          star(d*cos(p),d*sin(p),3+2*sin(t*3+j),f.statsSuppressed and lilac or mint,a)
        end
      end)
    end
  end
end
-- Hail belongs to the active weather, not a local rain of sprites around
-- the caster. The pellets rebound once and split into small chips.
local function hail(s,add,weather)
  local w,cam=s.world,s.fieldCanvas
  local left,top,width,height=0,0,w.w,w.h
  if cam then
    left,top=cam.x-s.ground.ox,cam.y-s.ground.oy
    width,height=cam.width,cam.height
  end
  local t=weather.duration-weather.remaining
  local a=unit(t*6)*unit(weather.remaining*3)
  layer(add,left,top,true,function()
    color(night,.13*a);g.rectangle("fill",0,0,width,height)
    for i=1,48 do
      local f=(t*(1.1+i%3*.3)+i*i*.613)%1
      local x=(i*87+i*i*3.17-left-56*f)%width
      local y=(i*67+i*i*1.93-top+height*1.32*min(f,.76))%height
      if f<.76 then
        local size=1.1+i%3*.52
        line(frost,1,a*.56,x+2,y-7,x,y)
        gem(x,y,size+1,size+1,indigo,a)
        gem(x,y,size,size,white,a)
      else
        local u=(f-.76)/.24
        gem(x,y-20*u*(1-u),2,1.7,ice,a*(1-u))
        gem(x+10*u,y-32*u*(1-u),1,1,white,a*(1-u))
      end
    end
  end)
end

-- Sheer Cold paints the target selected by the strike solver. All six
-- teeth close inward as the warning expires. At release the point is fixed.
local function seal(r,t,opening)
  local a=opening and unit(2-2*t) or unit(t*5)
  local d=opening and r*(1+.42*ease(t*3)) or r
  local spin=opening and pi/6+t or pi/6*t
  color(night,.32*a);g.circle("fill",0,0,d)
  g.push();g.rotate(spin)
  for i=1,6 do
    g.rotate(pi/3)
    local v=opening and 6*ease(t*3) or 6*(1-t)
    local x=d+v
    local u=.866*d
    line(ink,3,a,d,0,d*.5,u)
    line(lilac,1.5,a,d,0,d*.5,u)
    line(ice,1,a,d*.78,0,-d*.39,u*.78)
    gem(x,0,6,4,ink,a);gem(x,0,5,3,indigo,a)
    poly(white,a,x-5,0,x+1,-2,x,1)
  end
  g.pop()
  if not opening then
    for i=-1,1,2 do
      local h=(1-t)*26
      star(i*d*.75,-6-h,5,lilac,a)
      line(ice,1,a,i*d*.75,-5-h,i*d*.75,-13-h)
    end
  end
end
local function spires(e,t,back)
  local a=unit(2.35-2.35*t)
  local f=ease(.3+3*t)
  -- Keep the three tall points behind a caught fighter. The shorter
  -- foreground pair breaks away to reveal the knockback immediately.
  if back then seal(e.r,t,true) end
  for x=-2,2 do
    local d=abs(x)
    if back==(d<2) then
      local h=(48-11*d)*f*(1-t*t)
      local w=(8-1.5*d)*(1-.5*t)
      shard(x*6,7+d*2,h,w,.18*x,d==1 and lilac or ice,a)
      star(x*(6+h*.18),8+d*2-h,7,lilac,a)
    end
  end
  if back then return end
  for i=1,12 do
    local p=i*2.4
    local x=(13+15*f)*cos(p)
    local y=sin(p)*11-22*sin(pi*t)+t*t*19
    gem(x,y,1.6,3,indigo,a);gem(x,y,1,2,frost,a)
  end
end

-- A dark knuckle silhouette with four individually lit ice points.
local function fist(r,t,charging)
  local a=charging and unit(t*5) or unit(1.8-1.8*t)
  local f=charging and .26*t or ease(.54+2*t)*(1-.53*t*t)
  local x=r*f
  if not charging then
    poly(indigo,a,0,-3,x,-9,x,9,0,3)
    poly(ice,a,-3,0,x,-6,x,6)
    for side=-1,1,2 do
      line(white,1.4,a,0,side*6,x-1,side*9)
    end
  end
  g.translate(x,0)
  if charging then g.scale(.44+.43*t) else g.scale(1.2) end
  poly(ink,a,-11,-5,-5,-10,2,-9,6,-4,6,6,-4,10,-11,4)
  poly(sapphire,a,-10,-4,-4,-9,1,-8,5,-3,5,5,-4,8,-10,3)
  poly(frost,a,-10,-3,-5,-8,1,-8,-5,-4)
  for i=1,4 do
    shard(-2,(i-2.5)*4,7+sin((i-1)*pi/3)*2,2.65,pi/2,ice,a)
  end
  gem(-5,-4,3,4,ink,a);gem(-5,-4,2,3,lemon,a)
  poly(ink,a,-9,2,-4,-2,1,-1,0,3,-5,6)
  poly(ice,a,-7,2,-4,-1,0,0,-1,2,-5,5)
  star(2,-6,5,lemon,a)
end
local function powder(r,t)
  local f=ease(t*2.75)
  local a=unit(1.85-1.85*t)
  for i=1,18 do
    local u=i*tau/18+.36*f
    local d=r*f*(.88+.12*sin(i*7))
    local x,y=cos(u)*d,sin(u)*d
    local size=(4+1.9*sin(i*4))*a
    disc(x,y,size+1,indigo,a*.48)
    disc(x,y,size,ice,a*.89)
    disc(x-1,y-2,size*.82,white,a)
    if i%3==0 then flake(x*.81,y*.81,7,u+t*4,ice,a)
    elseif i%2==1 then
      local px,py=cos(u-.19),sin(u-.19)
      line(frost,2,a*.83,px*d*.45,py*d*.45,x,y)
    end
    for j=1,2 do
      local p=(.34+.49*j)*f
      gem(p*x+4*sin(i*j),p*y+15*t-8,1.5,1.5,white,a)
    end
  end
end
-- Haze unravels in two counter-rotating bands. The arrows shatter only
-- over actors whose temporary stats actually changed.
local function haze(r,t)
  local a=unit(2-2*t)
  local d=r*(.32+.68*ease(t*2.65))
  fog(d,t*3,a*.68,false)
  for side=-1,1,2 do
    for i=1,5 do
      local b=i*tau/5+side*t*3
      local path={}
      for j=0,12 do
        local theta=b+j*.095*side
        local u=d*(side==1 and 1 or .79)-5*(1-j/12)
        local x,y=u*cos(theta),u*sin(theta)
        path[#path+1]=x;path[#path+1]=y
        if j%3==0 then disc(x,y,4+j*.39,side==1 and night or lilac,a*.23) end
      end
      line(night,4,a,path);line(side==1 and lilac or ice,2,a,path)
      star(path[25],path[26],6,white,a)
    end
  end
end
local function cleanse(t)
  local a=unit(2-2*t)
  for i=-1,1,2 do
    g.push();g.translate(i*8*t,-8-11*ease(t));g.scale(i,i)
    line(ink,4,a,-6,0,0,-4,6,0);line(i==1 and rose or mint,2,a,-6,0,0,-4,6,0)
    g.pop()
  end
  star(0,-8-11*ease(t),sin(pi*t)*11,white,a)
end
local function crown(t)
  local a=unit(2-2*t)
  for i=-2,2 do
    local u=i*.45
    shard(8*sin(u),-6-8*cos(u)-8*ease(t),13-3*abs(i),3,u,ice,a)
  end
end
local function mistPuff(t,a)
  for i=1,8 do
    local u=i*.785+t*2
    local x,y=cos(u)*(8+8*t),sin(u)*6-9*t
    disc(x,y,4,indigo,a*.58);disc(x-1,y-1,3,frost,a*.86)
  end
end
local function windup(name,t,r)
  local a=unit(t*4)
  if name=="ICE_PUNCH" then fist(r,t,true)
  elseif name=="AURORA_BEAM" then prism(13-5*t,3*t,a)
  elseif name=="ICY_WIND" then g.scale(.4+.54*t);curl(.3*t,a)
  elseif name=="ICICLE_SPEAR" then
    for i=1,3 do
      g.push();g.rotate((i-2)*(.9-.42*t));g.translate(3+4*t,0)
      g.scale(.4+.27*t);spear(i,t,a);g.pop()
    end
  elseif name=="ICE_BEAM" then
    flake(0,0,4+6*t,t*pi*.8,ice,a)
    for i=1,6 do
      local p=t*2+i*pi/3
      local d=26-14*t
      shard(d*cos(p),d*sin(p),5+4*t,2.5,p-pi/2,frost,a)
    end
    star(0,0,3+7*t,mint,a)
  elseif name=="SHEER_COLD" then
    for i=1,3 do
      shard((i-2)*7,3,10+12*t,3,.4*(i-2),lilac,a)
    end
  elseif name=="MIST" then mistPuff(t,a)
  elseif name=="HAIL" then crown(t*.44)
  elseif name=="HAZE" then
    for i=-1,1,2 do
      color(i==1 and lilac or mint,a);g.setLineWidth(2)
      g.arc("line","open",0,0,12+t*4,t*4+i*pi*.5,t*4+i*pi*.5+2.65)
    end
  else
    for i=1,5 do
      local u=i*tau/5+t*1.3
      flake(13*cos(u),11*sin(u),3+2*t,u,white,a)
    end
  end
end

local function actor(add,w,a,c,name)
  local r=S.config(moves[c.key])
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  local t=unit(c.age/max(.001,c.release))
  if name=="SHEER_COLD" then
    local tx,ty=kernel.combat_shapes.strikePoint(w,a,c,r,B.trackable)
    layer(add,tx,ty,true,function() seal(r.radius,t,false) end)
  end
  layer(add,x,y,false,function()
    if r.kind=="beam" or r.kind=="projectile" or r.kind=="melee" then
      g.rotate(math.atan2(c.dy,c.dx))
      if r.kind~="melee" then g.translate(a.emitterForward,0) end
    end
    if c.released then
      flake(0,0,6+sin(c.age*27),c.age*5,frost,.88)
      for i=-1,1,2 do
        local d=6+(c.age*85)%13
        local y=i*(4+d*.28)
        line(ice,2,.79,0,0,d,y)
        star(d,y,4,white,.81)
      end
    else windup(name,t,r.range) end
  end)
end
local function shatter(e,t)
  local miss=e.kind=="miss"
  local light=e.name=="BLIZZARD" or e.name=="AURORA_BEAM" or e.name=="HAIL"
  local n=miss and 4 or light and 5 or 9
  local c=accents[e.name]
  local reach=miss and 9 or light and 12 or 20
  local a=unit(1.8-1.8*t)
  for i=1,n do
    local p=i*tau/n+.2
    local d=reach*(.3+.7*ease(t))*(1+.18*sin(4*i))
    local x=cos(p)*d
    local y=sin(p)*d+11*t*t
    if miss then x=x*.63;y=y*.57 end
    local size=2.5*(1-t)
    gem(x,y,size+1,size+2,night,a);gem(x,y,size,size+1,i%2==0 and c or frost,a)
    if i%3==0 then star(x,y,4,white,a) end
  end
  if not miss then star(0,0,reach*.85*(1-t),c,a) end
end
local function freeze(e,t)
  local r=e.r
  local a=unit(3-3*t)
  local f=ease(.25+t*3)
  for i=-1,1 do
    local x=i*r*.78
    shard(x,r,(i==0 and .78 or 1.62)*r*f,3.5,i*.21,ice,a)
  end
  flake(0,-r-4,7,1-f,white,a)
end
local function actorEffect(e,t)
  if e.kind=="freeze" then freeze(e,t)
  elseif e.kind=="cleanse" then cleanse(t)
  else
    local a=unit(1.75-1.75*t)
    for i=1,5 do
      local x,y=(i-3)*5,11+sin(t*pi)*2
      gem(x,y,3.5,4,ink,a)
      gem(x,y,2.5,3,i<=e.stacks and mint or indigo,a)
    end
  end
end
local function draw(e,t)
  if e.kind=="hit" or e.kind=="miss" then shatter(e,t)
  elseif e.kind=="launch" then
    g.rotate(e.angle)
    if e.name=="ICY_WIND" then curl(t,1-t)
    else star(0,0,10*(1-t),e.c,1-t) end
  elseif e.name=="ICE_PUNCH" then
    g.rotate(e.angle);fist(e.r,t,false)
  elseif e.name=="POWDER_SNOW" then powder(e.r,t)
  elseif e.name=="HAZE" then haze(e.r,t)
  elseif e.name=="HAIL" then crown(t)
  elseif e.name=="MIST" then mistPuff(t,1-t) end
end
function T.collect(s,add,visible)
  local w=s.world
  if w.weather and w.weather.name=="hail" then hail(s,add,w.weather) end
  mist(w,add)
  for _,link in pairs(w.links or {}) do
    if link.kind=="aurora" and visible(link.owner) then aurora(link,add) end
  end
  for _,a in ipairs(w.actors) do
    local c=a.attack
    local name=c and move(c.key)
    if accents[name] and a.hp>0 and visible(a) and c.age>=0 and
      (not c.released and c.release>0 or name=="BLIZZARD" and not c.channelStopped) then
      actor(add,w,a,c,name)
    end
  end
  for _,e in ipairs(s.vfx.ice) do
    local t=unit(e.age/e.life)
    local b=e.target
    if e.kind=="pulse" then
      if not w.links[e.id] then
        layer(add,e.x,e.y,false,function()
          g.rotate(e.angle);g.translate(e.start,0)
          ray(e.length-e.start,0,nil,e.age,1-t,true)
          prism(7,e.age*8,1-t)
        end)
      end
    elseif e.kind=="release" and e.name=="SHEER_COLD" then
      layer(add,e.x,e.y,true,function() spires(e,t,true) end)
      layer(add,e.x,e.y,false,function() spires(e,t,false) end)
    elseif b then
      if visible(b) and b.battler==e.battler and (not e.status or b.statuses[e.status]==e.marker) then
        layer(add,b.x+b.hurtX,b.y+b.hurtY,false,function() actorEffect(e,t) end)
      end
    else
      layer(add,e.x,e.y,e.kind=="release" and e.name=="HAZE",function() draw(e,t) end)
    end
  end
end
local life={ICE_PUNCH=.3,POWDER_SNOW=.56,HAZE=.57,HAIL=.56,MIST=.4,SHEER_COLD=.61}
function T.attach(s)
  local w=s.world
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local name=move(c.key)
    if not life[name] then return end
    local x,y=a.x+a.emitterX,a.y+a.emitterY
    local tune=S.config(r)
    local reach=c.contactReach or tune.range
    if name=="SHEER_COLD" then
      x,y=kernel.combat_shapes.strikePoint(w,a,c,tune,B.trackable)
      reach=tune.radius
    elseif name=="HAZE" or name=="MIST" then x,y=a.x,a.y
    elseif name=="ICE_PUNCH" then
      local wall=S.wallTime(w,x,y,c.dx*reach,c.dy*reach,tune.radius,-a.emitterY)
      reach=reach*(wall or 1)
    end
    local e=save(s,"release",name,x,y,life[name])
    e.r,e.angle=reach,math.atan2(c.dy,c.dx)
    if name=="ICE_PUNCH" then e.cast=c end
  end
  local spawned=w.onProjectileSpawned
  w.onProjectileSpawned=function(a,c,r,p)
    if spawned then spawned(a,c,r,p) end
    local name=move(p.key)
    if name=="ICICLE_SPEAR" or name=="ICY_WIND" then
      local x,y=emitters.projectilePosition(w,p,S.config(r),S)
      local e=save(s,"launch",name,x,y,.16)
      e.angle,e.c=math.atan2(p.dy,p.dx),cores[p.shot] or ice
    end
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,victim,connected,obstacle)
    if ended then ended(a,p,r,reason,victim,connected,obstacle) end
    local name=move(p.key)
    if accents[name] and not connected and reason~="clash" then
      local x,y=emitters.projectilePosition(w,p,S.config(r),S)
      save(s,"miss",name,x,y,.21)
    end
  end
  local periodic=w.onPeriodicDamage
  w.onPeriodicDamage=function(a,b,damage,label)
    if periodic then periodic(a,b,damage,label) end
    if label=="Hail" then save(s,"hit","HAIL",b.x+b.hurtX,b.y+b.hurtY,.33) end
  end
  -- A paid tap can end on the same simulation tick, before a live link
  -- is ever drawn. Keep that last ray through its short fade.
  local pulse=w.onChannelPulse
  w.onChannelPulse=function(a,c,r)
    if pulse then pulse(a,c,r) end
    local link=w.links[a.id]
    if link and link.kind=="aurora" and link.cast==c then
      local e=save(s,"pulse","AURORA_BEAM",a.x+a.emitterX,a.y+a.emitterY,.15)
      e.id,e.start,e.length=a.id,min(a.emitterForward,link.length),link.length
      e.angle=math.atan2(link.dy,link.dx)
    end
  end
  local hit=w.afterHit
  w.afterHit=function(a,b,r,c,n,...)
    local old=b.statuses.slow
    if hit then hit(a,b,r,c,n,...) end
    if n>0 and move(c.key)=="AURORA_BEAM" and b.statuses.slow and b.statuses.slow~=old then
      local e=save(s,"stacks","AURORA_BEAM",0,0,.48)
      follow(e,b)
      e.stacks,e.status,e.marker=b.auroraStacks or 1,"slow",b.statuses.slow
    end
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
    if status then status(a,b,r,c,applied) end
    if not applied then return end
    local name=move(c.key)
    if name=="HAZE" then follow(save(s,"cleanse",name,0,0,.51),b)
    elseif (name=="ICE_BEAM" or name=="ICE_PUNCH" or name=="BLIZZARD") and b.statuses.freeze then
      local e=save(s,"freeze",name,0,0,.68)
      follow(e,b)
      e.r,e.status,e.marker=max(8,b.hurtRadius+3),"freeze",b.statuses.freeze
    end
  end
end
function T.hit(s,b,c,r)
  local name=move(c.key)
  if not accents[name] then return false end
  local x,y=b.x+b.hurtX,b.y+b.hurtY
  if name=="ICE_PUNCH" then
    for _,e in ipairs(s.vfx.ice) do
      if e.cast==c then
        local dx,dy=x-e.x,y-e.y
        e.angle,e.r,e.cast=math.atan2(dy,dx),math.sqrt(dx*dx+dy*dy),nil
        break
      end
    end
  end
  save(s,"hit",name,x,y,S.config(r).channel and .17 or .37)
  return true
end
return T
