-- Ground attacks, drawn in field pixels. The rules own the seams, patches
-- and pits. Only brief movement, release and impact accents live in fx.ground.
local kernel,moves,_,groundZones=...
local S,g=kernel.sim,love.graphics
local cos,sin,pi,min,max,floor=math.cos,math.sin,math.pi,math.min,math.max,math.floor
local T={}
local shots={BONE_RUSH=true,BONEMERANG=true,MUD_SHOT=true,MUD_SLAP=true}
local fields={SPIKES=true,FISSURE=true,MUD_SPORT=true,SAND_TOMB=true}
local seismic={EARTHQUAKE=true,MAGNITUDE=true,DIG=true}
local function move(key)
  local r=key and moves[key]
  if r and r.move_type=='GROUND' then return (r.borrowedFrom or key):match(':MOVE_(.+)$') end
end
function T.replaces(key)
  local n=move(key)
  return shots[n] or fields[n] or seismic[n] or n=='BONE_CLUB' or n=='SAND_ATTACK'
end
local ink={.16,.07,.12}
local earth={.36,.16,.12}
local rust={.67,.30,.13}
local amber={.98,.55,.14}
local sand={1,.82,.38}
local cream={1,.95,.72}
local white={1,1,.98}
local blue={.23,.45,.68}
local tide={.25,1,.91}
local hot={1,.28,.12}
local function unit(t) return min(1,max(0,t)) end
local function ease(t) return 1-(1-unit(t))^3 end
local function color(c,a) g.setColor(c[1],c[2],c[3],a or 1) end
local function line(c,w,a,...)
  color(c,a);g.setLineWidth(w);g.line(...)
end
local function fill(c,a,...)
  color(c,a);g.polygon('fill',...)
end
local function dot(x,y,r,c,a)
  color(c,a);g.circle('fill',x,y,r,12)
end
local function ring(x,y,r,c,w,a,n)
  color(c,a);g.setLineWidth(w);g.circle('line',x,y,r,n or 40)
end
local function glint(x,y,r,c,a)
  fill(ink,a,x-r,y,x,y-2,x+r,y,x,y+2)
  fill(ink,a,x,y-r,x+2,y,x,y+r,x-2,y)
  line(c,1,a,x-r+1,y,x+r-1,y)
  line(c,1,a,x,y-r+1,x,y+r-1)
  color(white,a);g.rectangle('fill',x-1,y-1,2,2)
end
local function layer(add,x,y,back,draw)
  local e=add(x,y,function(px,py)
    g.translate(px,py)
    g.setLineStyle('rough')
    draw()
  end)
  e.kind='combat_vfx'
  e.fixedPriority,e.priority,e.subpriority=true,2,back and 512 or 1
end
local function rock(x,y,r,b,a)
  g.push()
  g.translate(x,y);g.rotate(b);g.scale(r*.2)
  fill(ink,a,-6,-1,-2,-6,4,-4,6,2,2,6,-4,5)
  fill(earth,a,-5,-1,-2,-5,3,-3,5,2,2,5,-3,4)
  fill(rust,a,-5,-1,-2,-5,3,-3,1,2,-3,4)
  fill(sand,a,-5,-1,-2,-5,3,-3,0,-2)
  g.pop()
end
local function mud(x,y,r,a)
  dot(x,y,r+1,ink,a)
  dot(x,y,r,earth,a)
  dot(x-r*.16,y-r*.29,r*.69,rust,a)
  color(cream,a);g.rectangle('fill',x-r*.5,y-r*.67,max(1,r*.62),1)
end

-- Bone Club drags a broad ivory crescent. The billet and its end lobes
-- use separate silhouettes, so the shaft stays readable while spinning.
local function bone(x,y,b,z,band,a)
  g.push()
  g.translate(x,y);g.rotate(b);g.scale(z)
  line(ink,7,a,-9,0,9,0)
  for i=-1,1,2 do
    dot(i*9,-2,4.5,ink,a);dot(i*9,2,4.5,ink,a)
  end
  line(amber,5,a,-9,0,9,0)
  line(cream,3,a,-9,-1,9,-1)
  for i=-1,1,2 do
    dot(i*9,2,3.2,sand,a);dot(i*9,-2,3.2,white,a)
    line(cream,3,a,i*9,-2,i*9,2)
  end
  for i=-1,1 do
    line(ink,3,a,2*i-1,-3,2*i+1,3)
    line(band,1,a,2*i-1,-3,2*i+1,3)
  end
  g.pop()
end
local function club(t,r,charging)
  local scale=min(1.2,r/26)
  local b=charging and -.48-1.1*t or 1.55*ease((t-.13)*1.3)
  local a=charging and 1 or unit(2-2*t)
  if not charging then
    local start=b-1.8*(1-t)
    for i=0,16 do
      local q=i/16
      local theta=start+(b-start)*q
      local x,y=cos(theta),sin(theta)
      local w=(3+8*q)*scale
      line(ink,4,a,x*(r-w),y*(r-w),x*r,y*r)
      line(amber,3,a,x*(r-w),y*(r-w),x*r,y*r)
      line(cream,3,a,x*(r-3),y*(r-3),x*r,y*r)
    end
  end
  bone((r-11*scale)*cos(b),(r-11*scale)*sin(b),b,scale,hot,a)
end
local function mudHand(x,y,angle,z,a)
  g.push()
  g.translate(x,y);g.rotate(angle);g.scale(z)
  for i=-2,2 do
    local h=8-1.1*i*i
    line(ink,4,a,0,i*2,h,i*3)
    line(rust,2,a,0,i*2,h,i*3)
    dot(h,i*3,1,cream,a)
  end
  mud(-1,0,4.5,a)
  g.pop()
end
-- Coarse grit with one lit edge, small enough to read as separate grains
-- even where the spray overlaps a fighter.
local function grain(x,y,size,a)
  x,y=floor(x+.5),floor(y+.5)
  color(earth,.86*a);g.rectangle('fill',x,y,size,size+1)
  color(size==1 and sand or cream,a);g.rectangle('fill',x,y,size,1)
  if size>1 then color(amber,a);g.rectangle('fill',x,y+1,size-1,1) end
end

-- Clip each part of the fan independently. A rock in the middle can
-- leave both edges open. The reduced-effects view still shows the cast.
function T.sandBlast(w,beam,tune,add,fx)
  local lift=-w.actors[beam.owner].emitterY
  local rays=beam.sandRays
  if not rays then
    rays={}
    local angle=math.atan2(beam.dy,beam.dx)
    for i=-10,10 do
      local b=angle+math.rad(tune.cone_degrees)*(i+.26*sin(i*7.5))/10.25
      local dx,dy=cos(b),sin(b)
      local stop=S.wallTime(w,beam.x,beam.y,dx*tune.range,dy*tune.range,0,lift)
      rays[#rays+1]={dx=dx,dy=dy,reach=tune.range*(stop or 1)}
    end
    beam.sandRays=rays
  end
  layer(add,beam.x,beam.y,false,function()
    local t=unit(beam.age/beam.duration)
    for i,ray in ipairs(rays) do
      for j=1,fx and 5 or 2 do
        local k=i*2.4+j*1.7+i*j*.39
        local delay=.03*(j-1)+.028*(1+sin(k*9))
        local u=unit((t-delay)/(.74+.12*cos(k*5)))
        local a=unit(u*15)*unit((1-u)*3)
        local d=ray.reach*(1-.135*(j-1)-.095*(1+sin(k)))*ease(u*1.36)
        if a>0 and d>3 then
          local x=d*ray.dx
          local y=d*ray.dy+lift*u*u-(2+3*sin(k*3))*sin(pi*u)
          if fx and j<=2 and u<.68 then
            local trail=min(d-2,(9+4*sin(k*7))*(1-u)^2)
            line(rust,2,.43*a,x-ray.dx*trail,y-ray.dy*trail,x,y)
            line(sand,1,.84*a,x-ray.dx*trail,y-ray.dy*trail,x,y)
          end
          grain(x,y,(i+j)%3==0 and 2 or 1,a)
        end
      end
    end
  end)
end
local function curl(r,start,len,c,a)
  local path={}
  for i=0,14 do
    local b=start+len*i/14
    path[#path+1]=r*cos(b);path[#path+1]=r*sin(b)
  end
  line(ink,4,a,path);line(c,2,a,path)
end
function T.shot(s,p,x,y)
  local name=move(p.key)
  if not shots[name] then return false end
  g.push('all')
  g.setLineStyle('rough')
  g.translate(x,y);g.rotate(math.atan2(p.dy,p.dx))
  local d=min(21,p.distance)
  local age=p.age
  if name=='BONEMERANG' then
    local c=p.returnLeg and tide or sand
    local b=age*21
    for i=0,1 do curl(11,b+i*pi,-1.84,c,.91) end
    for i=1,4 do
      local u,v=-d*i/4,sin(2*i-7*age)*5
      line(ink,3,1,u+3,v,u,v);line(c,1,1,u+3,v,u,v)
    end
    bone(0,0,b,.79,c,1)
    if p.returnLeg and d<20 then ring(0,0,11+d*.5,tide,2,1-d/20) end
  elseif name=='BONE_RUSH' then
    local c=p.shot==3 and hot or p.shot==2 and amber or sand
    for side=-1,1,2 do
      line(ink,3,1,-d,side*4,0,side*2)
      line(c,1,1,-d,side*4,0,side*2)
    end
    bone(0,0,sin(23*age)*.28,.63,c,1)
  elseif name=='MUD_SHOT' then
    for i=5,1,-1 do mud(-d*i/5,i*.7*sin(i+age*26),5-.81*i,.92) end
    mud(0,0,6,1)
    curl(7.5,-age*16,.98,sand,1)
  elseif name=='MUD_SLAP' then
    for i=1,3 do
      local h=(i-2)*4
      line(earth,2,.85,-d+i*2,h-3,0,h)
    end
    mudHand(0,0,sin(age*21)*.6,1.18,1)
  end
  g.pop()
  return true
end
local function prepare(a,c,name,t)
  local d=a.emitterForward+6
  g.rotate(math.atan2(c.dy,c.dx))
  if name=='BONE_CLUB' then
    club(t,c.contactReach or S.config(moves[c.key]).range,true)
  elseif name=='BONE_RUSH' then
    for i=1+(c.shots or 0),3 do
      local b=(i-2)*.75
      bone(cos(b)*d,sin(b)*d,b+1.6*(1-t),.55,i==3 and hot or amber,1)
    end
  elseif name=='BONEMERANG' then
    local b=t*5
    bone(d,0,b,.45+t*.33,tide,1)
    for i=0,1 do
      local q=b+i*pi
      glint(d+cos(q)*11,sin(q)*11,3,sand,t)
    end
  elseif name=='MUD_SHOT' then
    for i=1,5 do
      local b=i*2*pi/5+t*3
      mud(d+cos(b)*(13-10*t),sin(b)*(13-10*t),1+t,1)
    end
    mud(d,0,1+5*t,1)
  elseif name=='MUD_SLAP' then mudHand(d,-5*t,-1.3*t,.7+.46*t,1)
  elseif name=='SAND_ATTACK' then
    for i=1,13 do
      local u=(i*.618+t)%1
      grain(d-6+u*7,sin(i*9)*(3+4*t),i%4==0 and 2 or 1,t*(1-u*u))
    end
  elseif name=='SAND_TOMB' then
    for i=0,2 do curl(4+i*4,i*2+t*4,1.78,sand,1) end
    glint(d,0,6,sand,t)
  end
end

-- A caltrop has a three-legged foot, contrasting edges and a long
-- central point. The planted cluster is always centred on the 8px trap.
local function spike(x,y,b,z,a)
  g.push()
  g.translate(x,y);g.rotate(b);g.scale(z)
  fill(ink,a,-7,3,-2,-1,0,-11,2,-1,7,3,1,2,0,6,-1,2)
  fill(blue,a,-5,2,0,-2,5,2,0,1)
  fill(white,a,-1,0,0,-8,1,0,0,3)
  dot(0,0,1.6,sand,a)
  g.pop()
end
local function plant(t)
  for i=-1,1 do
    local f=unit((t-.13*math.abs(i))*1.25)
    spike(i*(5+11*(1-f)),i==0 and -2-17*(1-f) or 3-12*sin(pi*f),i*.45+4*f-4,.9,1)
  end
end
local function tomb(w,f)
  local r=f.radius
  local cover=S.coverQuery(w,f.x,f.y,r,-f.emitterY)
  local a=unit((f.duration-f.age)*4)
  -- Broken, circling sandstone ribs leave the underlying native streams
  -- visible. The hooked tips point at the dangerous five-pixel core.
  for i=1,16 do
    local b=i*pi/8-f.age*.54
    local d=r-1.6+1.3*sin(i*3+f.age*6)
    local x,y=cos(b)*d,sin(b)*d
    if not cover(x,y) then
      local h=3+5*(1-ease(f.age*2))
      g.push()
      g.translate(x,y);g.rotate(b)
      fill(ink,a,1,-5,2,3,-h,5,-2,0)
      fill(sand,a,0,-3,1,2,1-h,4,-1,0)
      g.pop()
    end
  end
  for i=1,6 do
    local t=(f.age*1.5+i*.62)%1
    local b=i*pi/3+4*(1-t)-f.age*2.8
    local d=5+(r-7)*(1-t)
    local x,y=cos(b)*d,sin(b)*d
    if not cover(x,y) then rock(x,y-4*sin(t*pi),1.6+sin(pi*t),b,a) end
  end
  local pulse=sin(f.age*pi*4)
  ring(0,0,5,ink,3,a,12)
  ring(0,0,5,amber,1,a,12)
  for i=1,5 do
    local b=i*pi*.4-f.age*3
    local u,v=cos(b),sin(b)
    line(cream,2,a,u*5,v*5,u*(3+pulse),v*(3+pulse))
  end
end
local function patch(p)
  local r,t=p.radius,p.age
  local a=unit(t*6)
  g.setLineWidth(1)
  for i=1,14 do
    local b=i*pi/7
    local u,v=cos(b),sin(b)
    local f=(i*.615+t*.72)%1
    local d=r*(.33+.57*((i*.38)%1))
    local x,y=u*d,v*d
    if f>.48 then
      local q=(f-.48)/.52
      color(sand,a*(1-q)*.94);g.ellipse('line',x,y,3+4*q,1.6+2*q)
    else
      color(earth,a);g.ellipse('fill',x,y,5,2)
      mud(x,y-2*f,1+f*4,a*.85)
    end
    if t<.46 then
      local q=t/.46
      mud(u*r*ease(q),v*r*ease(q)-sin(q*pi)*(10+i%4*2),4-3*q,1-q*q)
    end
  end
  -- Broken bolts fall into the mud when an Electric hit is attenuated.
  if p.pulse>0 then
    for i=1,7 do
      local b=i*2*pi/7
      local x,y=r*cos(b)*.78,r*sin(b)*.78
      local h=p.pulse*61
      line(ink,4,a,x-3,y-h-5,x+2,y-5,x-2,y-5,x,y)
      line(sand,2,a,x-3,y-h-5,x+2,y-5,x-2,y-5,x,y)
    end
    ring(0,0,r,sand,2,a)
  end
end

-- Use the fixed vertices drawn by surge_finale for both the glowing
-- fault and its eruption. Nothing resamples the cast or extends the seam.
local function fracture(f,count,age)
  local t=f.openAge and unit(f.openAge/.32)
  local a=t and 1-t*t or 1
  local lift=t and sin(t*pi) or 0
  for i=2,count do
    local p,q=f.nodes[i-1],f.nodes[i]
    local wave=.53+.44*sin(age*8-i*.65)
    if t then
      line(hot,3+lift*4,a,p.x,p.y,q.x,q.y)
      line(cream,1+lift*2,a,p.x,p.y,q.x,q.y)
      if i%2==0 then
        local side=i%4-1
        local x,y=q.x-f.dy*side*lift*6,q.y+f.dx*side*lift*6
        local h=lift*(10+i%5*2)
        fill(ink,a,x-5,y,x-1,y-h,x+4,y-3)
        fill(amber,a,x-3,y-1,x-1,y-h+3,x+2,y-3)
        rock(x,y-h-2,3,side*5*t,a)
      end
    else
      line(hot,1,wave,p.x,p.y,q.x,q.y)
      if i==count and count<#f.nodes then glint(q.x,q.y,5,sand,1)
      elseif q.branch~=0 then dot(q.x,q.y-3*wave,1.1,sand,wave) end
    end
  end
end

local function burrow(a,c,t)
  local phase=kernel.behaviors.phaseAmount(a)
  local age=c.age
  color(ink,.86*phase)
  g.ellipse('fill',0,0,11,5)
  for i=1,10 do
    local b=i*pi*.2
    local x,y=cos(b)*10,sin(b)*4.5
    local lift=math.abs(sin(age*13+i*3))*phase
    rock(x,y-3*lift,2+1.2*lift,b,phase)
  end
  if t>.77 then
    local r=S.config(moves[c.key]).range
    local f=(t-.77)/.23
    for i=1,10 do
      local b=i*pi*.2
      local x,y=cos(b),sin(b)
      line(ink,3,f,x*r,y*r,x*(r-6),y*(r-6))
      line(sand,1,f,x*r,y*r,x*(r-6),y*(r-6))
    end
  end
end
local function charging(name,r,t,age)
  local magnitude=name=='MAGNITUDE'
  local n=magnitude and 8 or 12
  if magnitude then
    ring(0,0,r,ink,3,.78)
    ring(0,0,r,sand,1,.9)
    ring(0,0,r*.75,amber,1,t,8)
  end
  for i=1,n do
    local b=i*pi*2/n+(magnitude and age*2 or 0)
    local u,v=cos(b),sin(b)
    if magnitude then
      local d=r*(.42+.33*t)
      local h=t*9+sin(age*33+i)*2
      color(ink,.45);g.ellipse('fill',u*d,v*d,4,2)
      rock(u*d,v*d-h,2+t*3,b+age*5,1)
      if t*8>=i then glint(u*r,v*r,4,amber,1) end
    else
      local d=13+23*(1-t)
      local x,y=u*d,v*d
      color(ink,t*.45);g.ellipse('fill',x,y,3,1.5)
      rock(x,y-3*math.abs(sin(age*26)),2+t,b,t)
    end
  end
end
-- At this draw priority the canvas still holds just the map and its surfaces.
-- Read from a separate copy so the wave can lift a plank, ripple water or
-- buckle a path without ever sampling a fighter, its shadow, or the HUD.
local waveShader,copy
local waveSource=[[
  extern vec2 viewport;
  extern vec2 center;
  extern float front;
  extern float breadth;
  extern float height;
  vec4 effect(vec4 tint, Image floorTex, vec2 uv, vec2 screen) {
    vec2 delta = uv*viewport - center;
    float distancePx = length(delta * vec2(1.0, 1.19));
    float d = (distancePx - front) / breadth;
    // A steep leading ridge, a trough and a smaller rebound in its wake.
    float crest = exp(-d*d*2.8);
    float valley = exp(-pow(abs(d+0.94),2.0)*3.6);
    float echo = exp(-pow(abs(d+1.86),2.0)*3.2);
    float lift = height * (crest - 0.52*valley + 0.40*echo);
    vec2 edge = 0.5 / viewport;
    vec2 sampleUV = uv + vec2(0.0, floor(lift+0.5)) / viewport;
    vec4 tile = Texel(floorTex, clamp(sampleUV,edge,vec2(1.0)-edge));
    // Light the ridge and cast a narrow moving shadow on its downhill side.
    float slope = (d*crest - 0.66*(d+0.94)*valley + 0.46*(d+1.86)*echo);
    float light = (0.17*crest - 0.24*valley + 0.07*echo -
                   0.76*slope*delta.y/max(1.0,distancePx)) * height/7.0;
    tile.rgb *= 1.0 + light;
    tile.rgb += vec3(0.28,0.24,0.16) * max(0.0,light) * tile.a;
    return tile;
  }
]]
local function ripple(x,y,front,breadth,height)
  local current=g.getCanvas()
  if not current or waveShader==false then return end
  if not waveShader then
    local ok,shader=pcall(g.newShader,waveSource)
    if not ok then
      waveShader=false
      print("Terrain wave unavailable",shader)
      return
    end
    waveShader=shader
  end
  -- In tilted views the engine collects upright sprites on a separate layer.
  local renderer=package.loaded["src.render.Renderer"]
  local split=renderer and renderer.uprightActive and current==renderer.uprightCanvas
  local floorCanvas=split and renderer.worldCanvas or current
  local width,h=floorCanvas:getDimensions()
  local dpi=floorCanvas:getDPIScale()
  if not copy or copy:getWidth()~=width or copy:getHeight()~=h or copy:getDPIScale()~=dpi then
    copy=g.newCanvas(width,h,{dpiscale=dpi})
    copy:setFilter("nearest","nearest")
  end
  g.push("all")
  g.origin();g.setScissor();g.setShader()
  g.setColor(1,1,1,1)
  g.setBlendMode("replace","premultiplied")
  g.setCanvas(copy)
  g.draw(floorCanvas)
  g.setCanvas(floorCanvas)
  waveShader:send("viewport",{width,h})
  waveShader:send("center",{x,y})
  waveShader:send("front",front)
  waveShader:send("breadth",breadth)
  waveShader:send("height",height)
  g.setShader(waveShader)
  g.draw(copy)
  g.setCanvas(current)
  g.pop()
end
local function crest(e,t)
  local width=e.name=='MAGNITUDE' and 9+4*e.power or 17
  return (e.r+1.8*width)*t*(1.3-.3*t),width
end
function T.floorWaves(fx,add)
  for _,e in ipairs(fx.ground) do
    if e.slam or e.quake and e.name~='DIG' then
      local t=unit(e.age/e.life)
      local front,width=crest(e,t)
      local height=(e.name=='MAGNITUDE' and 3+3.5*e.power or 8)*unit(t*9)*unit((1-t)*3)
      if e.slam then
        front,width,height=e.r*ease(t),7,4.5*unit(t*8)*unit((1-t)*2)
      end
      local layer=add(e.x,e.y,function(x,y)
        ripple(x,y,front,width,height)
      end,-math.huge)
      layer.kind='combat_ground'
      layer.fixedPriority,layer.priority,layer.subpriority=true,2,math.huge
    end
  end
end

-- A few stones rise just as the crest passes each location, then fall back
-- into the trough. Keep the center open so the terrain stays legible.
local function tremor(e,t)
  local front,width=crest(e,t)
  local magnitude=e.name=='MAGNITUDE'
  local n=magnitude and 8 or 13
  for i=1,n do
    local b=i*2*pi/n+(magnitude and e.age0*2 or .31)
    local d=e.ends[i]*(.58+.29*sin(i*5))
    local q=unit((front-d+width*.75)/(width*3.1))
    if q>0 and q<1 and d>8 then
      local x,y=cos(b)*d,sin(b)*d*.84
      local h=4*q*(1-q)*(9+i%5*2+4*e.power)
      local a=unit(8*q)*unit(5-5*q)
      color(ink,.45*a);g.ellipse('fill',x,y,3,1.5)
      rock(x,y-h,1.6+i%3+e.power*.6,b+q*5,a)
    end
  end
end

local function eruption(e,t)
  if e.name~='DIG' then return tremor(e,t) end
  local f=ease(t*1.9)
  local a=unit(1.8-1.8*t)
  for i=1,10 do
    local b=i*2*pi/10+.31
    local u,v=cos(b),sin(b)
    local d=e.ends[i]*(.35+.65*f)
    if d>8 then
      local path={}
      for j=0,3 do
        local along=5+(d-5)*j/3
        local side=sin(j*11+i*5)*min(6,d*.1)
        path[#path+1]=u*along-v*side
        path[#path+1]=v*along+u*side
      end
      line(earth,6,a,path)
      line(ink,4,a,path)
      line(sand,1,a,path)
      local q=unit(t*(1+.09*(i%3)))
      local x,y=u*d,v*d
      color(ink,a*.5);g.ellipse('fill',x,y,5,2)
      rock(x,y-sin(q*pi)*24,4+(i%4),b+q*5,a)
    end
  end
end

-- Hits use the point of contact and hold with hit stop. Misses use the
-- projectile's real endpoint, including a catch at the end of a return.
local function spray(e,t)
  local a=unit(1.75-1.75*t)
  local f=ease(t)
  local n=e.name
  if n=='MUD_SHOT' or n=='MUD_SLAP' then
    local slap=n=='MUD_SLAP'
    if slap and not e.miss then
      mudHand(0,-3+8*t*t,-1.03,1.53-.46*t,a)
    end
    local count=e.miss and 6 or 9
    for i=1,count do
      local b=i*2*pi/count
      local r=(e.miss and 9 or 17)+sin(i*5)*5
      local u,v=cos(b)*r*f,sin(b)*r*f+15*t*t
      if not slap and t<.55 then
        line(earth,4,a,u*f,v*f,u,v)
        line(amber,1,a,u*f,v*f,u,v)
      end
      mud(u,v,(slap and 3 or 4)*(1-.79*t),a)
    end
    if not slap and not e.miss then
      color(earth,a);g.ellipse('fill',0,8,13*f,4)
      color(amber,a);g.ellipse('line',0,8,12*f,3)
    end
  elseif n=='SAND_ATTACK' then
    for i=1,12 do
      local b=i*2.4
      local d=(4+i%6)*f
      grain(d*cos(b),d*sin(b)*.65+8*t*t-3,i%4==0 and 2 or 1,a)
    end
  elseif n=='SPIKES' then
    for i=-2,2 do
      local b=i*.6
      spike(sin(b)*(8+10*f),-cos(b)*(6+14*f)+t*t*19,b+4*t,1-t*.6,a)
    end
    glint(0,0,10*(1-t),white,a)
  elseif n=='SAND_TOMB' then
    for i=1,3 do
      local b=i*2*pi/3-6*t
      curl((e.tick and 10 or 16)*(1-.8*t),b,1.38,sand,a)
    end
  elseif e.miss then
    if n=='BONEMERANG' and e.returned then
      ring(0,0,9*(1-t),tide,2,a)
      glint(0,0,6,tide,a)
    else
      for i=-1,1 do rock(8*i*f,-(11-3*i)*sin(pi*t),3-t,5*t,a) end
    end
  else
    local heavy=seismic[n] or n=='FISSURE'
    local count=heavy and 9 or 6
    local r=(n=='BONE_RUSH' and 12 or heavy and 23 or 18)
    local accent=e.returned and tide or heavy and hot or sand
    for i=1,count do
      local b=i*2*pi/count+.4
      local d=r*(.73+.5*f)+3*sin(i*7)
      local u,v=cos(b),sin(b)
      local root=d*(.24+.72*f)
      line(ink,5,a,root*u,root*v,d*u,d*v)
      line(accent,3,a,root*u,root*v,d*u,d*v)
      line(white,1,a,root*u,root*v,d*u,d*v)
      if heavy then rock(u*d,v*d-10*sin(pi*t),2.7,5*t,a) end
    end
    glint(0,0,r*.8*(1-t),cream,a)
  end
end
local function stepStone(t)
  local a=1-t
  color(ink,.65*a);g.ellipse('fill',0,0,7,3)
  rock(-4,-3*sin(pi*t),3,t,a);rock(4,-2*sin(pi*t),2,-t,a)
end
local function charge(add,a,c,name)
  local t=unit(c.age/max(.001,c.release))
  if name=='DIG' then
    layer(add,a.x,a.y,true,function() burrow(a,c,t) end)
  elseif name=='EARTHQUAKE' or name=='MAGNITUDE' then
    local r=S.config(moves[c.key]).radius
    if name=='MAGNITUDE' then
      t=c.sChargeFraction or 0
      local _,radius=groundZones.magnitude(t)
      r=radius
    end
    layer(add,a.x,a.y,true,function() charging(name,r,t,c.age) end)
  elseif name=='FISSURE' and c.seam then
    local f=c.seam
    local count=floor((#f.nodes-1)*t)+1
    layer(add,f.x,f.y,true,function() fracture(f,count,c.age) end)
  elseif name=='MUD_SPORT' then
    layer(add,a.x,a.y,false,function()
      for i=1,8 do
        local b=i*pi*.25+3*t
        mud(cos(b)*(10+8*t),sin(b)*(6+7*t)-9*t,2+2*t,1)
      end
    end)
  elseif name=='SPIKES' then
    layer(add,a.x,a.y,false,function()
      for i=-1,1 do spike(i*11,-10-7*t+5*i*i,.83*i+4*(1-t),.62+.45*t,1) end
    end)
  else
    layer(add,a.x+a.emitterX,a.y+a.emitterY,false,function() prepare(a,c,name,t) end)
  end
end
function T.collect(s,add,visible)
  local w=s.world
  for _,a in ipairs(w.actors) do
    local c=a.attack
    if c and c.age>=0 and a.hp>0 and visible(a) and T.replaces(c.key) then
      local name=move(c.key)
      if not c.released or (name=='BONE_RUSH' and (c.shots or 0)<3) then
        charge(add,a,c,name)
      end
    end
  end
  for _,p in pairs(w.mudPatches or {}) do
    layer(add,p.x,p.y,true,function() patch(p) end)
  end
  for _,f in ipairs(w.combatZones or {}) do
    if f.kind=='sand_tomb' then
      layer(add,f.x,f.y-f.emitterY,true,function() tomb(w,f) end)
    end
  end
  for _,f in ipairs(w.fissures or {}) do
    layer(add,f.x,f.y,true,function() fracture(f,#f.nodes,w.time) end)
  end
  for _,p in ipairs(w.rosterSpikes or {}) do
    local age
    for _,e in ipairs(s.vfx.ground) do
      if e.plant==p.castId then age=e.age end
    end
    layer(add,p.x,p.y,true,function()
      color(ink,.82);g.ellipse('fill',0,0,9,6)
      if p.expiresAt then
        local remaining=unit((p.expiresAt-w.time)/3)
        g.push();g.scale(1,.65)
        color(ink,.92);g.setLineWidth(3)
        g.arc("line","open",0,0,11,0,pi,20)
        color(remaining<.25 and hot or sand,1);g.setLineWidth(1.5)
        g.arc("line","open",0,0,11,0,pi*remaining,20)
        g.pop()
      end
      plant(age and unit(age/.34) or 1)
      if sin(w.time*5+p.x)>.8 then glint(5,-3,4,white,1) end
    end)
    if age then
      layer(add,p.x,p.y,false,function()
        for side=-1,1,2 do
          local t=unit(age/.54)
          spike(side*(6+12*sin(pi*t)),-18+23*t,t*side*6,1-t*.25,1-t*t)
        end
      end)
    end
  end
  for _,e in ipairs(s.vfx.ground) do
    local t=unit(e.age/e.life)
    if e.step then layer(add,e.x,e.y,true,function() stepStone(t) end)
    elseif e.lift then
      layer(add,e.x,e.y,false,function()
        local f=ease(t)
        for i=-1,1 do
          local x,y=i*(5+4*sin(pi*t)),(i==0 and -2 or 3)-(20-4*i*i)*f
          spike(x,y,i*(.45+4*t),.9*(1-t*t),unit(3-3*t))
          glint(x,y,3*sin(pi*t),{1,.62,.96},1-t)
        end
      end)
    elseif e.quake then layer(add,e.x,e.y,true,function() eruption(e,t) end)
    elseif e.swing then
      layer(add,e.x,e.y,false,function()
        g.rotate(e.angle)
        club(t,e.r,false)
      end)
    elseif not e.plant and not e.slam then layer(add,e.x,e.y,false,function() spray(e,t) end) end
  end
end
local function push(s,e)
  e.age=0
  local list=s.vfx.ground
  list[#list+1]=e
  return e
end
local function contact(s,name,b,life)
  return push(s,{name=name,x=b.x+b.hurtX,y=b.y+b.hurtY,life=life})
end
function T.hit(s,b,c,r,damage,hitIndex)
  local name=move(c.key)
  if not T.replaces(c.key) then return false end
  local e=contact(s,name,b,name=='BONE_RUSH' and .21 or .39)
  if name=='BONEMERANG' then
    for _,p in ipairs(s.world.projectiles) do
      if p.attack==c then e.returned=p.returnLeg end
    end
  elseif name=='BONE_CLUB' then s.vfx:addTrauma(.21,c.dx,c.dy,1.7) end
  return true
end
local function shock(s,a,c,r,name)
  local dig=name=='DIG'
  local magnitude=name=='MAGNITUDE'
  local x,y=a.x,a.y
  if dig then x,y=x+a.emitterX,y+a.emitterY end
  local radius=c.sRadialRadius or S.config(r).range
  local e=push(s,{name=name,quake=true,x=x,y=y,r=radius,life=dig and .52 or .68,
    age0=c.age,power=magnitude and (c.sChargeFraction or 0) or 1,ends={}})
  -- Fix debris and Dig seam positions against the cover present at release.
  local n=dig and 10 or magnitude and 8 or 13
  for i=1,n do
    local b=i*2*pi/n+(magnitude and c.age*2 or .31)
    local d=radius*(magnitude and 1 or .86+.14*sin(i*7))
    local stop=S.wallTime(s.world,x,y,cos(b)*d,sin(b)*d,0,dig and -a.emitterY or 0)
    e.ends[i]=d*(stop or 1)
  end
end
function T.attach(s)
  local w=s.world
  w.onSpikesLifted=function(p)
    push(s,{lift=true,x=p.x,y=p.y,life=.43})
  end
  local release=w.releaseRevision
  w.releaseRevision=function(a,c,r)
    local handled=release and release(a,c,r)
    local n=move(c.key)
    if seismic[n] then shock(s,a,c,r,n)
    elseif n=='SPIKES' then push(s,{plant=c.id,life=.54})
    elseif n=='BONE_CLUB' then
      local x,y=a.x+a.emitterX,a.y+a.emitterY
      local reach=c.contactReach or S.config(r).range
      local stop=S.wallTime(w,x,y,c.dx*reach,c.dy*reach,0,-a.emitterY)
      push(s,{swing=true,x=x,y=y,angle=math.atan2(c.dy,c.dx),life=.32,r=reach*(stop or 1)})
    end
    return handled
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,ok)
    if status then status(a,b,r,c,ok) end
    if ok and move(c.key)=='SAND_ATTACK' then contact(s,'SAND_ATTACK',b,.31) end
  end
  local periodic=w.onPeriodicDamage
  w.onPeriodicDamage=function(a,b,damage,label)
    if periodic then periodic(a,b,damage,label) end
    if label=='Spikes' then contact(s,'SPIKES',b,.44)
    elseif label=='Sand Tomb' then contact(s,'SAND_TOMB',b,.23).tick=true end
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,victim,connected,obstacle)
    if ended then ended(a,p,r,reason,victim,connected,obstacle) end
    local name=move(p.key)
    if shots[name] and not connected and reason~='clash' then
      push(s,{name=name,x=p.x,y=p.y,miss=true,returned=p.returnLeg and reason=='expiry',life=.31})
    end
  end
  local step=w.afterStep
  w.afterStep=function(dt)
    if step then step(dt) end
    for _,a in ipairs(w.actors) do
      local c=a.attack
      if c and c.phaseKind=='earth' and not c.released and kernel.behaviors.phaseAmount(a)>0 then
        local stamp=true
        for _,e in ipairs(s.vfx.ground) do
          if e.step==c.id and (a.x-e.x)^2+(a.y-e.y)^2<25 then stamp=false;break end
        end
        if stamp then push(s,{step=c.id,life=.45,x=a.x,y=a.y}) end
      end
    end
  end
end
return T
