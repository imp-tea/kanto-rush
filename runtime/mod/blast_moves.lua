-- Selfdestruct and Explosion. Record the exposed arc before the blast breaks
-- cover. The detonation lives on the feedback clock even if its owner faints.
local K,A=...
local g,S=love.graphics,K.sim
local pi,cos,sin,min,max=math.pi,math.cos,math.sin,math.min,math.max
local unit,out,oval,arc,glint=A.unit,A.out,A.oval,A.arc,A.glint
local tau=pi*2
local white={1,1,.95}
local lemon={1,.94,.34}
local gold={1,.64,.09}
local orange={1,.32,.04}
local soot={.27,.16,.2}
local M={moves={SELFDESTRUCT=true,EXPLOSION=true}}

local count=80
local xs,ys={},{}
for i=1,count do xs[i],ys[i]=cos(tau*i/count),sin(tau*i/count) end
local function limits(w,x,y,r)
  local d={}
  for i=1,count do
    d[i]=r*(S.wallTime(w,x,y,xs[i]*r,ys[i]*r,0) or 1)
  end
  return d
end

-- A broken perimeter shows the reach. The second stroke fills clockwise.
local function timer(mask,r,t,big)
  local a=unit(t*8)*(.6+.4*t)
  for i=1,count do
    local j=i%count+1
    if mask[i]>=r and mask[j]>=r and i%5~=0 then
      local progress=((i+count/4)%count)/count
      local bright=progress<t
      A.tint(bright and (big and orange or gold) or soot,a)
      g.setLineWidth(bright and 2 or 1)
      g.line(xs[i]*r,ys[i]*r,xs[j]*r,ys[j]*r)
      if bright then
        A.tint(white,a*.88)
        g.setLineWidth(1)
        g.line(xs[i]*(r-1),ys[i]*(r-1),xs[j]*(r-1),ys[j]*(r-1))
      end
    end
  end
end

function M.pose(c)
  local t=unit(c.age/c.release)
  return math.floor(1.5*t*t*sin(82*c.age)+.5),-3*t*t
end

function M.tell(w,n,a,c,add,layer)
  if c.released then return end
  local t=unit(c.age/c.release)
  local r=S.config(w.library.moves[c.key]).radius
  local big=n=="EXPLOSION"
  local mask=limits(w,a.x,a.y,r)
  layer(add,a.x,a.y,true,function() timer(mask,r,t,big) end)
  local pulse=sin(t*t*23)
  local edge=big and orange or gold
  layer(add,a.x+a.hurtX,a.y+a.hurtY-3*t*t,false,function()
    local h=math.max(7,a.hurtRadius+2)+pulse*1.4
    local a0=unit(t*5)
    for i=1,(big and 12 or 8) do
      local f=(t*(big and 2.4 or 1.7)+i*.38)%1
      local th=i*2.4+t*.65
      local d=h+(r*.64-h)*(1-f)
      local j=math.floor(th/tau*count+.5)%count
      if d+4<mask[j==0 and count or j] then
        g.push();g.rotate(th)
        A.stroke(edge,lemon,white,sin(pi*f)*a0,1.8,d+5,-1,d+2,1,d-2,0)
        g.pop()
      end
    end
    for side=0,1 do
      arc(edge,white,a0,h,h,t*7+pi*side,1+1.7*t,3+2*t)
    end
    oval(lemon,(.08+.14*(pulse+1))*t,0,0,h,h)
    if t>.77 then glint(0,0,h*1.6*out((t-.77)/.23),unit((t-.77)*5)) end
  end)
end

function M.release(s,n,a,r,spawn)
  local big=n=="EXPLOSION"
  local e=spawn(s,"blast",n,a.x,a.y,big and .67 or .51)
  e.r=S.config(r).radius
  e.mask=limits(s.world,a.x,a.y,e.r)
end

-- Polar bands keep the flash out of a wall's shadow. Jitter belongs to
-- the angular sample, so the crown expands without crawling pixel noise.
local function wave(e,f,width,color,opacity,jagged)
  if opacity<=0 then return end
  A.tint(color,opacity)
  local x,y,u,v
  for j=0,count do
    local i=j==0 and count or j
    local crest=e.r*f+(jagged or 0)*(.5+.5*sin(i*41))
    local d=min(e.mask[i],crest)
    local inner=min(d,max(0,crest-width))
    local xx,yy=d*xs[i],d*ys[i]
    local uu,vv=inner*xs[i],inner*ys[i]
    if j>0 then g.polygon("fill",x,y,xx,yy,uu,vv,u,v) end
    x,y,u,v=xx,yy,uu,vv
  end
end
-- A polar mesh clips the shader to the clear paths measured at release.
-- Evaluate the field on a native-pixel grid, even during a camera zoom.
local fire
local source=[[
extern number age;
extern number radius;
extern number large;
float hash(vec2 p) {
    vec3 v = fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
    v += dot(v,v.yzx+33.33);
    return fract((v.x+v.y)*v.z);
}
float blastNoise(vec2 p) {
    vec2 q=floor(p), k=fract(p);
    k=k*k*(3.0-2.0*k);
    return mix(mix(hash(q),hash(q+vec2(1,0)),k.x),
               mix(hash(q+vec2(0,1)),hash(q+vec2(1,1)),k.x),k.y);
}
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
    vec2 p=(floor((uv*2.0-1.0)*radius)+0.5)/radius;
    float f=1.0-pow(1.0-min(1.0,age*1.9),3.0);
    float size=mix(0.145,0.19,large)+f*mix(0.26,0.36,large);
    // Rising turbulent cap and a faster, smaller scale rolling across its rim.
    vec2 q=p;
    q.y+=0.055+0.29*age*age;
    q.y*=1.16;
    vec2 wind=q*(3.8+1.7*(1.0-f))+vec2(5.1,2.6*age);
    float roll=blastNoise(wind);
    vec2 eddy=wind*2.42+vec2(roll,age*1.76);
    float detail=blastNoise(eddy);
    float gas=roll*0.52+detail*0.33+blastNoise(eddy*2.21+detail)*0.15;
    float d=length(q)/size;
    float density=1.0-d+1.38*(gas-0.48)-max(0.0,age-0.39)*1.9;
    float light=density+0.22-1.08*age+0.20*detail;
    if (large<0.5) {
        // Short, cold spokes reach out ahead of the electric core.
        float h=atan(q.y,q.x);
        float spoke=pow(abs(sin(7.0*h+roll)),6.0)*0.36+0.26*pow(abs(cos(4.0*h)),16.0);
        density+=spoke*(1.0-f);
        light+=0.18+spoke-0.44*age;
    }
    if (density<0.0) discard;
    vec3 ash = gas>0.59 ? vec3(0.73,0.60,0.56) : vec3(0.44,0.34,0.38);
    vec3 c = density<0.057 ? vec3(0.26,0.17,0.24) : ash;
    if (light>0.06) c=vec3(0.62,0.12,0.09);
    if (light>0.19) c=vec3(0.93,0.22,0.05);
    if (light>0.32) c=mix(vec3(1.0,0.74,0.08),vec3(1.0,0.4,0.04),large);
    if (light>0.54) c=mix(vec3(1.0,0.96,0.60),vec3(1.0,0.76,0.12),large);
    if (light>0.72) c=vec3(1.0,0.97,0.63);
    if (light>0.92) c=vec3(1.0,1.0,0.96);
    float a=1.0-smoothstep(0.42,0.93,age);
    return vec4(c,a);
}
]]
local function plume(e,t,big)
  if t>=.93 then return end
  if fire==nil then
    local ok,shader=pcall(g.newShader,source)
    fire=ok and shader or false
    if not ok then print("Blast shader unavailable: "..tostring(shader)) end
  end
  if not fire then
    wave(e,.19+.23*out(t*2),e.r,orange,unit(1-t*1.6),6)
    return
  end
  if not e.mesh then
    local fan={{0,0,.5,.5}}
    for i=1,count do
      local x,y=xs[i]*e.mask[i],ys[i]*e.mask[i]
      fan[i+1]={x,y,.5+x/(2*e.r),.5+y/(2*e.r)}
    end
    fan[#fan+1]=fan[2]
    e.mesh=g.newMesh(fan,"fan","static")
  end
  fire:send("age",t)
  fire:send("radius",e.r)
  fire:send("large",big and 1 or 0)
  g.setShader(fire)
  g.draw(e.mesh)
  g.setShader()
end

local function bolt(e,i,t)
  local a=unit(1-2.5*t)
  if a<=0 then return end
  local d=e.mask[i]*(.54+.43*out(3*t))
  g.push();g.rotate(tau*i/count)
  local j=math.floor(t*22)
  local y=3*sin(4*i+j)
  local z=-4+3*cos(14*i-j)
  for w=3,1,-2 do
    A.tint(w==3 and gold or white,a)
    g.setLineWidth(w)
    g.line(d*.23,0,d*.47,y,d*.53,z,d*.77,-y,d*.81,y,d,0)
  end
  g.pop()
end
function M.paint(e,t)
  local big=e.name=="EXPLOSION"
  local heat=big and orange or gold
  local hot=unit(1-t*2.35)
  local f=.39+.61*out(t*2.8)
  local a=unit(1-(t-.13)*3.4)
  wave(e,f,4*a,heat,.85*a,2)
  wave(e,f,1.65*a,white,a)
  if big then
    wave(e,f-.12,2*a,lemon,a*.58,1)
  else
    for i=2,count,10 do bolt(e,i,t) end
  end
  wave(e,f-.08,e.r,heat,.16*hot)
  plume(e,t,big)
  if hot>0 then glint(0,-4,hot*e.r*.41,hot) end
  local rays=big and 23 or 13
  for k=1,rays do
    local i=(k*31)%count+1
    local p=unit(t*(1+.35*cos(k*17)))
    local d=(.2+.79*out(p*1.55))*e.mask[i]*(.79+.19*cos(3.2*k))
    local len=min(e.mask[i]-d,1+(big and 18 or 11)*(1-p)^4)
    local fade=unit((1-p)*3)
    if len>0 and d>5 then
      local rise=(big and 14 or 8)*4*p*(1-p)*(.7+.4*sin(k*11))
      local x,y=d*xs[i],d*ys[i]-rise
      if not big and t<.19 and k%2==0 then
        -- The shorter fuse has a sharp, fractured electrical fringe.
        A.tint(white,1-t/.19);g.setLineWidth(1)
        g.line(x,y,x+len*xs[i]*.5+3,y+len*ys[i]*.5,x+len*xs[i],y+len*ys[i])
      end
      A.stroke(soot,heat,lemon,fade,2.2*fade,x-4*xs[i],y-4*ys[i],x,y,x+len*xs[i],y+len*ys[i])
      if k%3==0 then glint(x,y,3*fade,fade) end
    end
  end
end
return M
