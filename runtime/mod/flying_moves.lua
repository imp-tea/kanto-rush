-- Flying moves are drawn in native pixels. Live flight and aiming read the
-- simulator's pose, while detached strokes share the hit-stop clock.
local kernel,moves,emitters=...
local S,B,g=kernel.sim,kernel.behaviors,love.graphics
local pi,sin,cos,abs,min,max,sqrt,floor=math.pi,math.sin,math.cos,math.abs,math.min,math.max,math.sqrt,math.floor
local tau=pi*2
local function unit(t) return max(0,min(1,t)) end
local function ease(t) return 1-(1-unit(t))^3 end
local ink={.055,.052,.20}
local navy={.15,.17,.45}
local blue={.16,.41,.91}
local aqua={.21,.85,1}
local ice={.73,.97,1}
local jade={.07,.64,.61}
local mint={.32,1,.78}
local lime={.79,1,.38}
local plum={.47,.18,.53}
local violet={.55,.39,1}
local lilac={.82,.69,1}
local pink={1,.33,.61}
local peach={1,.75,.76}
local red={.94,.18,.16}
local amber={1,.53,.08}
local gold={1,.85,.15}
local lemon={1,1,.66}
local white={1,1,1}
local accent={PECK=amber,DRILL_PECK=violet,WING_ATTACK=aqua,AERIAL_ACE=pink,SKY_ATTACK=gold,
  FLY=blue,BOUNCE=gold,AIR_CUTTER=mint,AEROBLAST=lilac,GUST=lime,
  MIRROR_MOVE=violet,FEATHERDANCE=peach,VACUUM_CUT=aqua}
local T={}
local function move(key)
  local r=moves[key]
  if r and r.move_type=="FLYING" then return (r.borrowedFrom or key):match(":MOVE_(.+)$") end
end
function T.replaces(key) return accent[move(key)] end
function T.skipFit(key)
  local n=move(key)
  return n=="PECK" or n=="DRILL_PECK"
end
local function layer(add,x,y,back,paint)
  local entry=add(x,y,function(px,py)
    g.translate(px,py);g.setLineStyle("rough")
    paint()
  end)
  entry.kind="combat_vfx"
  entry.fixedPriority,entry.priority,entry.subpriority=true,2,back and 512 or 1
end
local function save(s,kind,name,x,y,life)
  local e={kind=kind,name=name,x=x,y=y,life=life,age=0}
  local list=s.vfx.flying
  list[#list+1]=e
  return e
end
local function color(c,a) g.setColor(c[1],c[2],c[3],a or 1) end
local function line(c,w,a,...) color(c,a);g.setLineWidth(w);g.line(...) end
local function poly(c,a,...) color(c,a);g.polygon("fill",...) end
local function disc(c,x,y,r,a) color(c,a);g.circle("fill",x,y,r,16) end
local function oval(c,w,a,x,y,rx,ry)
  color(c,a);g.setLineWidth(w);g.ellipse("line",x,y,rx,ry,32)
end
local function star(c,x,y,r,a)
  poly(c,a,x-r,y,x,y-2,x+r,y,x,y+2)
  poly(c,a,x,y-r,x-2,y,x,y+r,x+2,y)
  poly(white,a,x-r*.58,y,x,y-1,x+r*.58,y,x,y+1)
  poly(white,a,x,y-r*.58,x-1,y,x,y+r*.58,x+1,y)
end
-- A tapered circular ribbon, split into quads to keep the hollow inner
-- curve intact. The front and the thin trailing edge can move separately.
local function ribbon(c,a,x,y,r,thick,from,to,aspect)
  local count=max(4,math.ceil(abs(to-from)*max(7,r)/4))
  local u,v=x+cos(from)*r,y+sin(from)*r*(aspect or 1)
  local p,q=u,v
  color(c,a)
  for i=1,count do
    local t=i/count
    local angle=from+(to-from)*t
    local dx,dy=cos(angle),sin(angle)*(aspect or 1)
    local inner=r-thick*4*t*(1-t)
    local x1,y1,x2,y2=x+r*dx,y+r*dy,x+inner*dx,y+inner*dy
    g.polygon("fill",u,v,x1,y1,x2,y2,p,q)
    u,v,p,q=x1,y1,x2,y2
  end
end
local function blade(c,a,x,y,r,w,from,to,aspect)
  ribbon(navy,a*.82,x,y,r+1,w+2,from,to,aspect)
  ribbon(c,a,x,y,r,w,from,to,aspect)
  ribbon(white,a,x,y,r,w*.42,from,to,aspect)
end
local function shaft(c,a,x,y,r,w,angle)
  g.push();g.translate(x,y);g.rotate(angle)
  poly(ink,a*.8,-r,0,-r*.21,-w-1,r,0,-r*.21,w+1)
  poly(c,a,-r,0,-r*.21,-w,r,0,-r*.21,w)
  poly(white,a,-r*.7,0,0,-w*.5,r,0,0,w*.5)
  g.pop()
end

-- Individual flight feathers have a notched vane and a separate quill.
local function feather(x,y,angle,size,c,edge,a)
  g.push();g.translate(x,y);g.rotate(angle);g.scale(size)
  poly(edge,a,-5,0,-3,-2,0,-3,4,-3,8,-1,4,1,0,2,-3,2)
  poly(c,a,-4,0,-2,-1,1,-2,6,-2,3,0,-2,1)
  poly(white,a,-4,0,-2,-1,4,-2,1,-1)
  line(white,1,a,-7,2,-3,0,6,-1)
  line(edge,1,a,0,2,2,0)
  g.pop()
end
local function fan(t,a,c,edge)
  -- Wing pointing up and swept back. The primaries open from the wrist.
  local reach=12+13*t
  for i=5,0,-1 do
    local x1,y1=8-i*1.6,-10+i
    local x2,y2=-3-i*3+t*(15-i*2.9),-reach+i*1.55+i*i*.32
    poly(ink,a,x1+2,y1+1,x2+1,y2-1,x2-2,y2+1,x2-4,y2+6,x1-5,y1+4)
    poly(edge,a,x1,y1,x2,y2,x2-3,y2+5,x1-4,y1+3)
    poly(c,a,x1+1,y1,x2,y2,x2-2,y2+4,x1-2,y1+2)
    line(white,1,a,x1,y1,x2,y2+1)
  end
  poly(edge,a,-5,0,0,-12,7,-15,11,-12,10,-7,4,-1)
  poly(c,a,-3,-1,1,-11,7,-14,9,-11,7,-7,2,-1)
  line(white,2,a,0,-9,7,-14,10,-11,6,-5)
end
local function raptor(open,a,c,edge)
  for sign=-1,1,2 do
    g.push();g.scale(1,sign);g.rotate((open-1)*.68)
    fan(open,a,c,edge)
    g.pop()
  end
  poly(ink,a,-19,4,-5,-4,8,-6,14,-3,21,0,10,4,-4,4)
  poly(edge,a,-19,4,3,-4,12,-4,20,0,6,3)
  poly(c,a,-10,0,2,-5,11,-5,18,-1,7,1)
  poly(white,a,0,-3,5,-5,10,-5,17,-2,8,-3)
  poly(ink,a,7,-3,14,-1,8,0)
  color(white,a);g.rectangle("fill",10,-2,2,1)
end
local function plume(t,count,r,c,edge)
  for i=1,count do
    local u=unit((t-i*.018)*1.35)
    local p=i*2.4
    local x=cos(p)*r*ease(u)+sin(u*6+p)*u*7
    local y=sin(p)*r*.67*ease(u)+u*(u*29-17)
    feather(x,y,p+u*(i%2==0 and -4 or 4),.68+.17*(i%3),c,edge,unit((1-u)*3))
  end
end

-- Gust winds a fluted column around a drifting axis. Quantized bands
-- keep the small vortex legible against both grass and water.
local vortex,mesh
local function funnel(age,a)
  if not vortex then
    mesh=g.newMesh({{0,0,0,0},{1,0,1,0},{1,1,1,1},{0,1,0,1}},"fan","static")
    vortex=g.newShader([[
      extern float turn;
      vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 pixel) {
        vec2 p=floor(uv*vec2(42.,38.))+.5;
        float h=p.y/38.;
        float x=p.x-21.-sin(h*7.+turn*.33)*3.;
        float r=3.+14.*(1.-h)*(1.-h);
        float z=x/r;
        float ridge=sqrt(max(0.,1.-z*z));
        float y=p.y-ridge*(2.+(1.-h)*2.)+z*1.8;
        float swirl=mod(y+turn*.82,6.);
        float lip=sin(y*1.03+turn*.88-1.5*z)*1.6;
        float d=abs(x)-r-lip;
        if(y<1. || y>33. || d>1.) discard;
        vec3 c=vec3(.10,.18,.40);
        if(d<0. && y>2. && y<32.) {
          c=vec3(.09,.53,.58);
          if(swirl<4.5) c=vec3(.18,.84,.78);
          if(swirl<2.5) c=vec3(.66,1.,.88);
          if(swirl<1.3 || (swirl<3. && z<-.43)) c=vec3(1.);
          if(d>-.9) c=vec3(.64,1.,.90);
        }
        return vec4(c,tint.a);
      }
    ]])
  end
  local prev=g.getShader()
  vortex:send("turn",age*41)
  color(white,a)
  g.setShader(vortex);g.draw(mesh,-21,-24,0,42,38);g.setShader(prev)
  local x=sin(age*13.53)*3
  oval(navy,4,a,x,-20,13,3)
  oval(mint,2,a,x,-20,13,3)
  ribbon(white,a,x,-20,15,3,age*11,age*11+4.1,.27)
end
local function gust(age,fade)
  local a=1-fade
  for i=1,10 do
    local t=(i*.367+age*1.3)%1
    local r=31-21*t+fade*18
    local p=i*2.4+age*8
    local x,y=cos(p)*r,sin(p)*r*.55-16*t
    local alpha=a*unit(6*t)
    if i%2==0 then
      ribbon(ice,alpha,0,-16*t,r,2,p-.8,p,.55)
    else
      g.push();g.translate(x,y);g.rotate(p*2)
      poly(ink,alpha,-4,0,-1,-2,4,0,0,2)
      poly(lime,alpha,-3,0,-1,-1.5,4,0,0,1)
      g.pop()
    end
  end
  g.push();g.translate(0,-fade*6);g.scale(1+.4*fade,1-.85*fade)
  funnel(age,a);g.pop()
end
local function crescent(a,age,shred)
  for i=2,0,-1 do
    local r=17+i*2
    local x=-r-i*5
    local alpha=a*(1-.29*i)
    local angle=sin(age*15)*.18
    local extent=1.13-.16*i
    local c=i==0 and mint or aqua
    for sign=-1,1,2 do
      local z=x-shred*7
      local y=sign*(shred*9-1)
      blade(c,alpha,z,y,r,5-i,angle-sign*.28,angle+sign*extent)
    end
  end
end
local function lance(age,d,a)
  local r=min(42,d+9)
  for side=-1,1,2 do
    poly(violet,a*.66,-r,side*6,-10,side*7,7,0,-15,side*2)
    poly(aqua,a,-r*.82,side*3,-12,side*5,9,0)
  end
  poly(white,a,-r,0,-10,-3,9,0,-10,3)
  for i=1,3 do
    local t=(age*4+i/3)%1
    local rad=5+9*t
    local x=2-r*t
    local angle=age*13+i*2
    g.push();g.translate(x,0);g.scale(.38,1)
    ribbon(lilac,a,0,0,rad,3,angle,angle+5.4)
    ribbon(white,a,0,0,rad+2,2,angle+2,angle+6)
    g.pop()
  end
  star(gold,5,0,6,a)
end
function T.shot(s,p,x,y)
  local n=move(p.key)
  if n~="AIR_CUTTER" and n~="GUST" and n~="AEROBLAST" then return false end
  g.push("all");g.translate(x,y);g.setLineStyle("rough")
  if n=="GUST" then
    g.scale(.65+.35*ease(p.age*9))
    gust(p.age,0)
  else
    g.rotate(math.atan2(p.dy,p.dx))
    if n=="AIR_CUTTER" then crescent(1,p.age,0)
    else lance(p.age,p.distance,1) end
  end
  g.pop()
  return true
end

-- The mirror takes its enamel from the stored move. The copy still travels
-- as the original attack, including its own impacts and projectile art.
local function enamel(s,c)
  local source=c.mirror and moves[c.mirror.key]
  local ramp=source and s.vfx.palettes[source.move_type]
  return ramp and ramp[3] or violet
end
local function mirror(x,size,turn,c,a)
  g.push();g.translate(x,0);g.scale(size)
  for sign=-1,1,2 do
    g.push();g.scale(1,sign)
    poly(ink,a,-3,8,0,18,3,8)
    poly(gold,a,-2,8,0,16,2,8)
    star(white,0,13,3,a)
    g.pop()
  end
  g.scale(.75,1)
  disc(ink,0,0,13,a);disc(gold,0,0,12,a);disc(amber,0,0,11,a)
  disc(navy,0,0,10,a);disc(c,0,0,8.5,a)
  poly(ice,a,-7,-3,-3,-8,4,-7,8,-2,7,0,0,-2)
  poly(white,a,-7,-2,-1,-8,3,-7,-7,2)
  poly(ice,a,1,7,8,1,6,5,4,7)
  local p=turn*tau
  star(lemon,cos(p)*10,sin(p)*10,4,a)
  g.pop()
end
local function reflect(e,t)
  local a=unit(1.55-1.55*t)
  if t<.4 then mirror(12,1-t*1.5,t,e.color,a) end
  local r=9+ease(t)*16
  for i=1,9 do
    local angle=t*1.5+i*tau/9
    g.push();g.translate(12+cos(angle)*r*.67,sin(angle)*r+t*t*12)
    g.rotate(t*8+i*2.4)
    poly(navy,a,-3,1,0,-6,3,4)
    poly(e.color,a,-2,1,0,-5,2,3)
    poly(white,a,-2,1,0,-5,0,1)
    g.pop()
  end
end

-- Peck is a closing beak. Drill Peck threads a spinning cutting edge
-- along the same thrust instead of just making the beak larger.
local function beak(r,gap,a)
  for side=-1,1,2 do
    g.push();g.translate(6,0);g.rotate(gap*side);g.scale(1,side)
    local d=max(6,r-6)
    poly(ink,a,-2,0,3,7,d*.66,4,d+4,0)
    poly(red,a,0,0,3,6,d*.66,3,d+2,0)
    poly(gold,a,1,0,5,3,d+1,0)
    line(lemon,1,a,2,1,d-2,1)
    g.pop()
  end
end
local function screw(r,angle,a)
  local d=max(5,r-4)
  g.push();g.translate(4,0)
  poly(ink,a,0,-8,d+4,0,0,8)
  poly(violet,a,1,-7,d+2,0,1,7)
  poly(lilac,a,1,-5,d+1,0,1,-1)
  for i=0,3 do
    local t=(i/4+angle)%1
    local x=d*t
    local ry=2+8*(1-t)
    local w=ry*.45
    line(navy,4,a,x-w,-ry,x+w,-ry*.4,x+w,ry*.25,x-w,ry)
    line(i%2==1 and gold or aqua,2.7,a,x-w,-ry,x+w,-ry*.4,x+w,ry*.25,x-w,ry)
    line(white,1,a,x-w,-ry,x+w,-ry*.4,x+w,0)
  end
  star(lemon,d+1,0,4,a)
  g.pop()
end
local function ace(r,t,a)
  local middle=r*.61
  for sign=-1,1,2 do
    local u=unit(t-(sign+1)*.07)
    if u>0 then
      local reach=(r*.6+5)*ease(u*6)
      local angle=sign*.59
      local x=middle+(ease(u*8)-1)*r*.25
      local c=sign==-1 and aqua or pink
      shaft(c,a,x,0,reach,3.5*(1-u)+.6,angle)
      shaft(white,a*.74,x-sign*4,sign*5,reach*.61,1,angle)
    end
  end
end
local function swing(e,t)
  local a=unit((1-t)*2)
  local r=e.r
  if r<3 then return end
  g.rotate(e.angle)
  local n=e.name
  if n=="AERIAL_ACE" then
    ace(r,t+.045,a)
  elseif n=="WING_ATTACK" then
    local sweep=ease(t*1.55)
    local angle=-1.1+sweep*2.3
    blade(aqua,a,0,0,r+6,7,-1.15+t*.94,angle+.32)
    ribbon(white,a,0,0,r+10,2,-.82+t*.85,angle+.13)
    g.rotate(angle+pi/2);g.scale(min(1.35,(r+4)/23))
    fan(1-t*.45,a,ice,blue)
  elseif n=="PECK" then
    local d=r*(.71+.29*ease(t*5)-.13*t*t)
    beak(d,.22*unit(1-t*5),a)
    for sign=-1,1,2 do
      line(ice,1.5,a,4,9*sign,d,4*sign)
      line(white,1,a,8,6*sign,d,3*sign)
    end
    if t>.14 then star(lemon,d+3,0,5*(1-t),a) end
  elseif n=="DRILL_PECK" then
    screw(r*(.63+.37*ease(t*5)-.34*t*t),t*2.4,a)
    for i=1,4 do
      local x=r*(.25+.75*((t*2+i*.25)%1))
      local y=sin(i*4+t*9)*9
      line(ice,1,a,x-6,y,x,y)
    end
  elseif n=="SKY_ATTACK" then
    local u=ease(t*1.26)
    local d=6+(r-6)*(.17+.83*u)
    for i=-3,3 do
      local y=6*i
      local tail=d-21-8*cos(i*9)-13*u
      poly(abs(i)==2 and red or amber,a*.8,tail,y*1.15,d,y-3,d+5,y+1)
      line(lemon,1.5,a,tail+7,y,d+4,y)
    end
    g.translate(d,0);g.scale(1+.19*u,1.28-.4*t*t)
    raptor(1-.35*t,a,gold,red)
  end
end
local function dance(e,t)
  local a=unit(e.contact and 1.6-2*t or 2.8-2.8*t)
  g.rotate(e.angle)
  for i=1,9 do
    local u=unit(t*1.62-i*.046)
    local v=sin(i*2.4)
    local x=e.r*ease(u*1.45)*(.84+.13*cos(i*7))
    local y=v*x*.53+u*u*5
    if u>0 then
      feather(x,y,i*3+u*4,.85+.45*abs(v),i%2==0 and ice or peach,i%2==0 and blue or plum,a)
    end
  end
end
local function wreath(t,front)
  local a=unit((1-t)*3)
  local start=front and 0 or pi
  ribbon(pink,a*.8,0,-12+23*t,16,3,start,start+pi,.47)
  ribbon(white,a,0,-12+23*t,16,1.4,start,start+pi,.47)
  for i=1,8 do
    local p=i*2.4+t*6
    if (sin(p)>0)==front then
      local r=11+cos(i*3+t*3)*3+6*t
      local x,y=r*cos(p),r*.5*sin(p)+t*30-16+(i%3)*3
      feather(x,y,sin(i+t*6)+p,1,i%3==0 and ice or peach,i%3==0 and blue or pink,a)
    end
  end
  if front and t<.72 then
    local y=-18+ease(t*1.55)*12
    for i=0,1 do
      local h=y-i*6
      line(plum,4,a,-5,h,0,h+3,5,h)
      line(peach,2,a,-5,h,0,h+3,5,h)
    end
  end
end

-- Vacuum-Cut sends counter-rotating blades right to the edge of the
-- damage circle. The last wisps curl back into the eye.
local function vacuum(r,t,a)
  local d=r*(.36+.64*ease(t*4))
  for i=0,2 do
    local angle=i*tau/3+t*4.3
    blade(aqua,a,0,0,d,5+3*(1-t),angle,angle+1.97)
    ribbon(white,a,0,0,d+3,1.7,angle+.5,angle+1.81)
    local inner=d*(.78-.55*t)
    blade(mint,a,0,0,inner,4,-angle,-angle+1.78)
    local x,y=cos(angle)*d,sin(angle)*d
    star(ice,x,y,5,a)
    for j=1,3 do
      local p=angle-j*.13
      local r1=d+5+j*1.3
      color(white,a);g.rectangle("fill",cos(p)*r1,sin(p)*r1,2,2)
    end
  end
end

-- The airborne marker stays with the ground footprint, even when steering
-- changes. Its animation separates the vulnerable transitions from full phase.
local function bounceFlight(c,r,phase,fall)
  local u=unit(c.age/c.phaseDuration)
  local h=6+23*sin(pi*u)
  -- The two thin coils stretch with the jump and settle at foot height.
  -- The outer ring marks the landing radius just before contact.
  local radius=10+(r-10)*fall
  oval(ink,2,.45,0,0,radius,radius*.48)
  oval(gold,1,.92,0,0,radius,radius*.48)
  for i=1,2 do
    local y=-h*i*.29
    local width=10-i*1.6
    ribbon(amber,.7*phase,0,y,width,2,c.age*8+i,c.age*8+i+5.3,.36)
    ribbon(lemon,.9*phase,0,y,width,1,c.age*8+i,c.age*8+i+4,.36)
  end
  if phase>=1 then
    g.push();g.translate(0,-h)
    local squash=cos(pi*u)*.35
    g.scale(1+squash*.35,1-squash)
    disc(ink,0,0,6,.9);disc(amber,0,0,5,1);disc(gold,0,-1,4,1)
    disc(lemon,-1,-2,2,1);g.pop()
  end
end
local function flight(a,c,n,r)
  local age=c.age
  local phase=B.phaseAmount(a)
  local rise=age<.2
  local left=max(0,c.release-age)
  local fall=1-unit(left/.29)
  if n=="BOUNCE" then return bounceFlight(c,r,phase,fall) end
  local width=r*(.49+.51*fall)
  if phase>=1 then
    g.push();g.translate(0,-2);g.scale(.83,.67)
    g.rotate(math.atan2(c.dy,c.dx)+sin(age*6)*.18)
    raptor(.76+.21*cos(age*10),.76,navy,ink);g.pop()
  end
  for i=1,6 do
    local p=i*2.4+age*3.8
    local h=(age*1.8+i/6)%1
    local d=width+i%3*3
    feather(cos(p)*d,sin(p)*d*.54-20*(1-h),p+sin(h*5),.8,ice,blue,unit(h*5))
  end
  for i=1,4 do
    local p=i*pi/2+age*3
    ribbon(navy,.83,0,0,width+1,4,p,p+1.32,.47)
    ribbon(aqua,1,0,0,width,2.5,p,p+1.32,.47)
  end
  if rise or fall>0 then
    for i=-2,2 do
      local x=i*6
      local length=rise and 22 or 62
      local y=rise and -22*phase or -length*(1-fall)
      local h=length*(.54+.36*cos(5*i))
      shaft(aqua,.87,x,y-h*.43,h*.61,1.6,pi/2)
    end
  end
  if fall>0 then
    local y=-63*(1-fall)-6
    for i=1,2 do
      line(navy,5,.86,-9,y-10*i,0,y+5-10*i,9,y-10*i)
      line(aqua,3,1,-9,y-10*i,0,y+5-10*i,9,y-10*i)
    end
  end
end
local function landing(e,t,back)
  local a=unit((1-t)*1.7)
  local u=ease(t*2.1)
  if e.name=="BOUNCE" then
    local r=e.r*(.4+.6*u)
    if back then
      oval(amber,2,.75*a,0,0,r,r*.52)
      oval(lemon,1,a,0,0,r,r*.52)
    else
      ribbon(gold,a,0,0,r+1,2,.15,pi-.15,.52)
      for side=-1,1,2 do
        local y=-3-12*sin(pi*t)
        star(lemon,side*(r-4),y,3.5*(1-t),a)
      end
    end
    return
  end
  local r=e.r*(.42+.72*u)
  if back then
    if t<.52 then
      local w=1-t/.52
      for i=-2,2 do
        local x=i*6
        local h=(82-abs(i)*18)*w
        poly(aqua,.35*w,x-6,0,x-2,-h,x+2,-h,x+6,0)
        poly(white,.88*w,x-4,0,x,-h,x+4,0)
      end
    end
    oval(navy,4,.72*a,0,0,r,r*.65)
    oval(aqua,2,a,0,0,r,r*.65)
    for i=1,9 do
      local p=i*tau/9+t*.6
      local x,y=cos(p)*r,sin(p)*r*.65
      local h=(15+i%3*6)*(1-t)^3
      poly(blue,.8*a,x-4,y,x+cos(p)*9,y-h,x+4,y)
      poly(white,.9*a,x-2,y,x+cos(p)*8,y-h*.82,x+2,y)
    end
    return
  end
  blade(aqua,a,0,0,r+3,4,.1,pi-.1,.63)
  for sign=-1,1,2 do
    g.push();g.scale(sign,1);g.translate(7+u*9,-4-6*t)
    g.rotate(.52+u*.85);g.scale(1-t*.5)
    fan(1,a,ice,blue);g.pop()
  end
end

local function load(a,c,n,r,t,back,s)
  local age=c.age
  local a0=unit(t*4)
  local angle=math.atan2(c.dy,c.dx)
  local size=a.hurtRadius
  if n=="SKY_ATTACK" then
    if back then
      local h=16+20*t
      for i=1,11 do
        local p=i*tau/11+age
        local d=h*(1+.2*sin(age*20+i))
        poly(amber,a0*.75,cos(p-.11)*12,sin(p-.11)*12,cos(p)*d,sin(p)*d,cos(p+.11)*12,sin(p+.11)*12)
      end
      disc(red,0,0,h*.75,a0*.24)
      oval(red,4,a0,0,0,h*.74,h*.74)
      oval(gold,2,a0,0,0,h*.74,h*.74)
      for sign=-1,1,2 do
        g.push();g.scale(sign,1);g.translate(9+11*t,-4)
        g.rotate(1.13-.22*t);g.scale(.82+.64*t)
        fan(t,a0,gold,red);g.pop()
      end
    else
      for i=1,7 do
        local p=i*2.4+age*5
        local d=11+19*((1-t+i/7)%1)
        star(i%2==0 and gold or white,cos(p)*d,sin(p)*d,2+t*2.5,a0)
      end
      g.rotate(angle)
      star(gold,12+size*t,0,2+t*7,a0)
    end
    return
  end
  g.rotate(angle)
  if n=="MIRROR_MOVE" then
    mirror(size+6,.4+.6*ease(t),t,enamel(s,c),a0)
  elseif n=="FEATHERDANCE" then
    for i=1,5 do
      local p=i*tau/5+age*8
      feather(cos(p)*13+6*t,sin(p)*13,p+1,.78,peach,plum,a0)
    end
  elseif n=="VACUUM_CUT" then
    for i=0,2 do
      local p=i*tau/3+age*12
      blade(mint,a0,0,0,r*(.5-.26*t),3,p,p+1.86)
    end
  elseif n=="GUST" then
    g.rotate(-angle)
    for i=0,2 do
      local p=i*2.4+age*11
      blade(mint,a0,0,6-i*5,14-t*6+i*2,4,p,p+4,.5)
    end
  elseif n=="AEROBLAST" then
    g.translate(size+7,0)
    for i=1,12 do
      local d=24*((1-t+i*.24)%1)
      local p=i*tau/12+age*3
      line(i%2==0 and white or aqua,1.8,a0,cos(p)*d,sin(p)*d,cos(p)*(d+5),sin(p)*(d+5))
    end
    disc(violet,0,0,3+8*t,a0);disc(ice,0,0,2+6*t,a0)
    star(white,0,0,3+12*t,a0)
    oval(blue,2,a0,0,0,3+9*t,7+11*t)
  elseif n=="AIR_CUTTER" then
    blade(mint,a0,0,0,9+5*t,4,-1.4+t*.6,.7+t*.6)
  elseif n=="DRILL_PECK" then
    screw(10+7*t,age*10,a0)
  elseif n=="PECK" then
    beak(11+7*t,.47-t*.22,a0)
  elseif n=="WING_ATTACK" then
    g.rotate(.43-t*.4);g.scale(.46+t*.44);fan(t,a0,ice,blue)
  elseif n=="AERIAL_ACE" then
    for sign=-1,1,2 do
      local x=9+5*t
      shaft(sign==1 and pink or aqua,a0,x,sign*(1-t)*7,3+t*6,1.5,sign*.58)
    end
  end
end

-- Contact effects start on the frozen frame. Misses break apart in the
-- direction of travel, without the impact star or a second launch flash.
local function impact(e,t)
  local n=e.name
  local a=unit(1.7-1.7*t)
  local u=ease(t)
  local c=accent[n]
  local size=n=="PECK" and 9 or (n=="SKY_ATTACK" or n=="AEROBLAST") and 21 or 15
  g.rotate(e.angle)
  if n=="BOUNCE" then
    star(lemon,0,0,8*(1-t),a)
    for i=-1,1 do
      local d=7+10*u
      disc(gold,d*cos(i),d*sin(i),1.7,a)
    end
    return
  elseif n=="AERIAL_ACE" then
    shaft(pink,a,0,0,size*(.73+u),3-2*t,.82)
    shaft(aqua,a,0,0,size*(.82+u),3-2*t,-.82)
  elseif n=="DRILL_PECK" or n=="AEROBLAST" then
    for i=1,3 do
      local r=(i*3+5)*(1+.83*u)
      local x=i*6*u
      local p=t*5+i*2
      ribbon(i==2 and gold or c,a,x,0,r,3,p,p+5.1)
      ribbon(white,a,x,0,r+1,1.5,p,p+4.6)
    end
    shaft(ice,a,12*u,0,13+10*u,3*(1-t),0)
  elseif n=="AIR_CUTTER" or n=="VACUUM_CUT" then
    for sign=-1,1,2 do
      local p=sign*pi*.5+t*2
      blade(mint,a,0,0,10+14*u,4,p,p+2.2)
    end
    shaft(white,a,0,0,16+9*u,3*(1-t),-1.04)
  elseif n=="GUST" then
    for i=1,3 do
      local r=7+14*u
      blade(mint,a,0,(i-2)*8-12*t,r,4,i+t*8,i+t*8+4,.58)
    end
  elseif n=="SKY_ATTACK" or n=="FLY" or n=="WING_ATTACK" then
    plume(t,n=="SKY_ATTACK" and 8 or 5,size+4,n=="SKY_ATTACK" and lemon or white,
      n=="SKY_ATTACK" and amber or blue)
  end
  for i=1,7 do
    local p=(i-4)*.67+sin(i*6)*.27
    local d=size*(.56+.9*u)*(.83+.24*sin(i*7))
    local x,y=d*cos(p),d*sin(p)
    g.push();g.translate(x,y);g.rotate(p)
    local h=(1-t)*size*.43
    poly(i%2==0 and c or white,a,-h,0,0,-1.9,h,0,0,1.9)
    g.pop()
  end
  if t<.52 then
    local r=size*(1-t/.52)
    g.rotate(.42)
    shaft(n=="PECK" and amber or c,1,0,0,r*1.12,4,pi/2)
    shaft(n=="PECK" and gold or white,1,0,0,r,3.5,0)
    star(white,0,0,r*.64,1)
  end
end
local function endShot(e,t)
  if e.name=="GUST" then
    gust(e.spin+e.age,t)
  else
    g.rotate(e.angle)
    if e.name=="AIR_CUTTER" then
      crescent(1-t,e.spin+e.age,ease(t))
    else
      for i=0,2 do
        local p=2*i+t*3
        blade(i==0 and aqua or lilac,1-t,-5*i,0,7+ease(t)*11,3,p,p+2.7)
      end
    end
  end
end
local function launch(e,t)
  g.rotate(e.angle)
  local c=accent[e.name]
  for i=-2,2 do
    local p=i*.43+pi
    local r=6+ease(t)*14
    line(i%2==0 and c or white,2,1-t,r*.48*cos(p),r*.48*sin(p),r*cos(p),r*sin(p))
  end
  oval(ice,2,1-t,0,0,4+5*t,7+10*t)
end
local strokes={PECK=.23,DRILL_PECK=.29,WING_ATTACK=.32,AERIAL_ACE=.31,SKY_ATTACK=.42}
local releaseLife={FLY=.51,BOUNCE=.34,MIRROR_MOVE=.42,FEATHERDANCE=.72,VACUUM_CUT=.44}
function T.collect(s,add,visible)
  local w=s.world
  for _,a in ipairs(w.actors) do
    local c=a.attack
    local n=c and move(c.key)
    if accent[n] and a.hp>0 and visible(a) and not c.released and c.age>=0 then
      local r=c.contactReach or S.config(moves[c.key]).range
      local t=unit(c.age/max(.001,c.release))
      local x,y=a.x+a.emitterX,a.y+a.emitterY
      if n=="FLY" or n=="BOUNCE" then
        layer(add,a.x,a.y,true,function() flight(a,c,n,r) end)
      else
        if n=="SKY_ATTACK" then
          layer(add,x,y,true,function() load(a,c,n,r,t,true,s) end)
        end
        layer(add,x,y,false,function() load(a,c,n,r,t,false,s) end)
      end
    end
  end
  for _,e in ipairs(s.vfx.flying) do
    local t=unit(e.age/e.life)
    if e.kind=="wreath" then
      local b=e.target
      if visible(b) and b.battler==e.battler and b.weaken>0 and B.trackable(b) then
        local x,y=b.x+b.hurtX,b.y+b.hurtY
        layer(add,x,y,true,function() wreath(t,false) end)
        layer(add,x,y,false,function() wreath(t,true) end)
      end
    elseif e.kind=="release" and (e.name=="FLY" or e.name=="BOUNCE") then
      layer(add,e.x,e.y,true,function() landing(e,t,true) end)
      layer(add,e.x,e.y,false,function() landing(e,t,false) end)
    else
      layer(add,e.x,e.y,false,function()
        if e.kind=="hit" then impact(e,t)
        elseif e.kind=="launch" then launch(e,t)
        elseif e.kind=="miss" then endShot(e,t)
        elseif e.name=="MIRROR_MOVE" then g.rotate(e.angle);reflect(e,t)
        elseif e.name=="FEATHERDANCE" then dance(e,t)
        elseif e.name=="VACUUM_CUT" then vacuum(e.r,t,unit(1.75-1.75*t))
        else swing(e,t) end
      end)
    end
  end
end
local function aimContact(s,c,b)
  for _,e in ipairs(s.vfx.flying) do
    if e.cast==c then
      local dx,dy=b.x+b.hurtX-e.x,b.y+b.hurtY-e.y
      local r=sqrt(dx*dx+dy*dy)
      e.r,e.cast,e.contact=r,nil,true
      if r>1 then e.angle=math.atan2(dy,dx) end
      return e.angle
    end
  end
end
function T.attach(s)
  local w=s.world
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local n=move(c.key)
    local life=strokes[n] or releaseLife[n]
    if not life then return end
    local x,y=a.x+a.emitterX,a.y+a.emitterY
    local tune=S.config(r)
    local reach=c.contactReach or tune.range
    if n=="FLY" or n=="BOUNCE" then x,y=a.x,a.y end
    local e=save(s,"release",n,x,y,life)
    e.angle=math.atan2(c.dy,c.dx)
    if strokes[n] or n=="FEATHERDANCE" then
      reach=reach+(tune.lunge_distance or 0)
      local stop=S.wallTime(w,x,y,c.dx*reach,c.dy*reach,0,-a.emitterY)
      reach=reach*(stop or 1)
      e.cast=c
    elseif n=="MIRROR_MOVE" then e.color=enamel(s,c) end
    e.r=reach
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
    if status then status(a,b,r,c,applied) end
    if move(c.key)=="FEATHERDANCE" then
      aimContact(s,c,b)
      if applied and b.weaken>0 then
        local e=save(s,"wreath","FEATHERDANCE",0,0,1.06)
        e.target,e.battler=b,b.battler
      end
    end
  end
  local spawn=w.onProjectileSpawned
  w.onProjectileSpawned=function(a,c,r,p)
    if spawn then spawn(a,c,r,p) end
    local n=move(p.key)
    if accent[n] then
      local x,y=emitters.projectilePosition(w,p,S.config(r),S)
      local e=save(s,"launch",n,x,y,.21)
      e.angle=math.atan2(p.dy,p.dx)
    end
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,b,connected,obstacle)
    if ended then ended(a,p,r,reason,b,connected,obstacle) end
    local n=move(p.key)
    if accent[n] and not connected and reason~="clash" then
      local x,y=emitters.projectilePosition(w,p,S.config(r),S)
      local e=save(s,"miss",n,x,y,n=="GUST" and .34 or .25)
      e.angle,e.spin=math.atan2(p.dy,p.dx),p.age
    end
  end
end
function T.hit(s,b,c,r)
  local n=move(c.key)
  if not accent[n] then return false end
  local x,y=b.x+b.hurtX,b.y+b.hurtY
  local angle=strokes[n] and aimContact(s,c,b)
  local e=save(s,"hit",n,x,y,n=="PECK" and .22 or n=="SKY_ATTACK" and .49 or .36)
  e.angle=angle or math.atan2(c.dy or 0,c.dx or 1)
  return true
end
return T
