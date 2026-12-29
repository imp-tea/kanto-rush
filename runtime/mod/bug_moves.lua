-- Native-pixel Bug effects. Keep the moving shapes on the real actor, ray
-- or projectile. Only the short follow-throughs live on the feedback clock.
local kernel,moves,emitters,needles=...
local S,g=kernel.sim,love.graphics
local pi,sin,cos,min,max,abs=math.pi,math.sin,math.cos,math.min,math.max,math.abs
local function unit(t) return max(0,min(1,t)) end
local function ease(t) return 1-(1-unit(t))^3 end
local T={}
local ink={.09,.055,.22}
local indigo={.24,.19,.51}
local white={1,1,.97}
local gold={1,.82,.16}
local orange={1,.38,.06}
local lime={.76,1,.11}
local jade={.05,.79,.46}
local cyan={.18,1,.95}
local blue={.21,.56,1}
local pink={1,.23,.56}
local purple={.72,.34,1}
local silk={.76,.96,1}
local hues={pink,gold,lime,cyan,blue,purple}
local accents={FURY_CUTTER=lime,MEGAHORN=gold,LEECH_LIFE=pink,
  PIN_MISSILE=needles.silver,TWINEEDLE=needles.silver,SILVER_WIND=silk,SIGNAL_BEAM=purple,
  SPIDER_WEB=silk,STRING_SHOT=cyan}
local function move(key)
  local r=moves[key]
  if r and r.move_type=="BUG" then return (r.borrowedFrom or key):match(":MOVE_(.+)$") end
end
function T.replaces(key) return accents[move(key)] end
function T.replacesContact(key) return move(key)=="LEECH_LIFE" end
local function color(c,a) g.setColor(c[1],c[2],c[3],a or 1) end
local function poly(c,a,...) color(c,a);g.polygon("fill",...) end
local function line(c,width,a,...) color(c,a);g.setLineWidth(width);g.line(...) end
local function gem(c,a,x,y,r,h) poly(c,a,x-r,y,x,y-h,x+r,y,x,y+h) end
local function glint(x,y,c,a,r)
  gem(c,a,x,y,r,1.6);gem(c,a,x,y,1.6,r)
  gem(white,a,x,y,r*.66,.9);gem(white,a,x,y,.9,r*.66)
end
local function layer(add,x,y,back,draw)
  local entry=add(x,y,function(px,py)
    g.translate(px,py)
    g.setLineStyle("rough")
    draw()
  end)
  entry.kind="combat_vfx"
  entry.fixedPriority,entry.priority,entry.subpriority=true,2,back and 512 or 1
end
local function save(s,e)
  e.age=0
  local list=s.vfx.bug
  list[#list+1]=e
end

local function thread(distance,age,alpha)
  local length=min(43,distance)
  if length<1 then return end
  local path={0,0}
  for i=1,14 do
    local t=i/14
    path[#path+1]=-t*length
    path[#path+1]=sin(age*25-t*13)*sin(pi*t)*3
  end
  line(indigo,3,alpha*.82,path)
  line(silk,1.4,alpha,path)
end
local function knot(t,size)
  g.push();g.rotate(t);g.scale(size)
  color(ink);g.circle("fill",0,0,5)
  color(blue);g.circle("fill",0,0,4)
  line(white,1.5,1,-4,1,-2,-3,2,-4,4,-1,2,3,-2,3,-3,0,0,-2,2,0,0,1)
  g.pop()
end
function T.shot(s,p,x,y)
  local name=move(p.key)
  if name~="PIN_MISSILE" and name~="TWINEEDLE" and name~="STRING_SHOT" then return false end
  g.push()
  g.translate(x,y);g.rotate(math.atan2(p.dy,p.dx));g.setLineStyle("rough")
  if name=="STRING_SHOT" then
    thread(p.distance,p.age,1)
    knot(p.age*14,1)
  else
    local last=p.shot==S.config(moves[p.key]).hit_count
    needles.draw(name,last,p.dx,p.age)
  end
  g.pop()
  return true
end

-- Signal Beam. An advancing procession of jewel-coloured facets splits
-- at each chevron. The white spine stays steady throughout the pulse.
local ray,quad
local function facets()
  if not ray then
    quad=g.newMesh({{0,0,0,0},{1,0,1,0},{1,1,1,1},{0,1,0,1}},"fan","static")
    ray=g.newShader([[
      extern vec2 span;
      extern float age;
      extern float lift;
      extern float focus;
      vec4 effect(vec4 color, Image image, vec2 uv, vec2 screen) {
        float x=floor(uv.x*span.x)+.5;
        float y=floor(uv.y*span.y)+.5-8.+min(0.,lift)-lift*(1.-min(x/focus,1.));
        float t=1.-smoothstep(.57,1.,age);
        float wave=x+abs(y)*.82-age*44.;
        float m=mod(wave,10.);
        float dist=abs(y)-t*(4.8+.8*cos(wave*.628));
        float hue=floor(wave/10.)*1.0472;
        vec3 gem=.58+.44*cos(hue+vec3(0.,4.19,2.094));
        if(dist>1.5) discard;
        vec3 c=vec3(.12,.065,.29);
        if(dist<.2) c=gem*(y>0. ? .79 : 1.);
        if(dist<0. && m<2.) c=mix(gem,vec3(1.),.7);
        if(dist<0. && m>8.) c*=.55;
        if(abs(y)<1.22*t) c=vec3(1.,1.,.95);
        return vec4(c,t)*color;
      }
    ]])
  end
  return ray
end
local function lens(t,a)
  for i=1,6 do
    local b=t+i*pi/3
    local x,y=cos(b)*5,sin(b)*8
    gem(ink,a,x,y,3.5,4)
    gem(hues[i],a,x,y,2.5,3)
    gem(white,a,x-.5,y-1,1,1)
  end
  glint(0,0,pink,a,6)
end
function T.beam(s,b,add)
  if move(b.key)~="SIGNAL_BEAM" then return false end
  local ex,ey=emitters.offset(b.emission,0)
  local x=s.world.actors[b.owner].emitterForward+b.dx*ex+b.dy*ey
  local y=b.dx*ey-b.dy*ex
  local length=b.length-x
  local t=unit(b.age/b.duration)
  layer(add,b.x,b.y,b.dy<=.01,function()
    g.rotate(math.atan2(b.dy,b.dx))
    if length>0 then
      local shader=facets()
      shader:send("span",{length,16+abs(y)})
      shader:send("age",t);shader:send("lift",y)
      shader:send("focus",max(1,min(length,b.emission and b.emission.distance or length)))
      color(white);g.setShader(shader)
      g.draw(quad,x,min(0,y)-8,0,length,16+abs(y))
      g.setShader()
    end
    g.translate(min(x,b.length),y)
    lens(pi+t*2,unit(3-3*t))
  end)
  return true
end

-- A forked rhinoceros beetle horn with a ratcheting gold ridge. Its wake
-- shortens immediately on walls or body blocks, using actual rush distance.
local function horn(r,t,distance,alpha)
  g.push();g.scale(max(.1,r/15)*(.85+.15*t),1+.38*t)
  for side=-1,1,2 do
    g.push();g.scale(1,side)
    if distance then
      local wake=min(37,distance+8)
      poly(indigo,alpha*.74,11,5,-wake,10,3,2)
      poly(cyan,alpha,10,5,-wake,9,2,4)
      line(white,1,alpha,-wake*.66,10,0,7)
      for i=1,3 do
        local d=(distance+i*9)%27
        gem(i==1 and white or gold,alpha*(1-d/27),-d,10+d*.18,5,1)
      end
    else
      -- Pull the two arcs towards the gold fork as the rush commits.
      local d=11+12*(1-t)
      local h=6+7*(1-t)
      line(indigo,3,alpha,-9,h*.7,1,h,d,h*.5)
      line(cyan,1.4,alpha,-9,h*.7,1,h,d,h*.5)
      for i=1,3 do
        local x=d-(i-1)*8
        local y=h*(.5+.2*(i-1))
        gem(ink,alpha,x,y,3,2.5)
        gem(i==1 and gold or cyan,alpha,x,y,2,1.5)
      end
    end
    poly(ink,alpha,0,0,1,6,10,4,18,8,13,1,12,-1)
    poly(indigo,alpha,2,0,2,5,10,3,16,6,12,1)
    poly(blue,alpha,4,0,5,4,10,2,16,6,11,0)
    poly(gold,alpha,3,0,6,3,12,2,17,7,12,0)
    line(white,1,alpha,7,1,12,1,15,4)
    g.pop()
  end
  gem(ink,alpha,3,0,6,5);gem(purple,alpha,3,0,5,4)
  gem(cyan,alpha,4,0,3,2)
  glint(4+7*t,0,gold,alpha,2+4*t)
  g.pop()
end
-- Crescent sickle. Alternate the cutting hand and add one tooth per
-- earned Fury tier, without extending the attack's collision range.
local tiers={[10]=1,[20]=2,[40]=3,[80]=4}
local edge={lime,gold,orange,pink}
local bevel={jade,jade,pink,purple}
local function crescent(r,start,finish,width,c,a)
  local x,y=cos(start)*r,sin(start)*r
  local u,v=x,y
  for i=1,16 do
    local f=i/16
    local theta=start+(finish-start)*f
    local size=width*sin(pi*f)^.65
    local dx,dy=cos(theta),sin(theta)
    local px,py=dx*r,dy*r
    local qx,qy=dx*(r-size),dy*(r-size)
    poly(c,a,x,y,px,py,qx,qy,u,v)
    x,y,u,v=px,py,qx,qy
  end
end
local function sickle(r,t,tier,charging)
  if tier%2==0 then g.scale(1,-1) end
  if charging then r=r*(.44+.34*t) end
  local a=charging and unit(t*4) or unit(1.8-1.8*t)
  local f=charging and 0 or ease(t*1.9+.23)
  local tip=-.82+2.36*f
  local tail=charging and -1.56 or -1.42+2*t*t
  local w=5+tier
  if not charging then
    for i=1,tier do
      local d=r-w-3*i
      if d>3 then
        crescent(d,tail-.15*i,tip-.25*i,2.8,ink,a)
        crescent(d-.7,tail-.13*i,tip-.25*i,1.5,edge[tier+1-i],a)
      end
    end
  end
  crescent(r+1.5,tail,tip,w+3,ink,a)
  crescent(r,tail,tip,w,bevel[tier],a)
  crescent(r,tail+.08,tip,w*.64,edge[tier],a)
  crescent(r-1,tail+.14,tip,1.6,white,a)
  for i=1,tier do
    local b=tail+(tip-tail)*(.15+i*.7/(tier+1))
    local d=r-w*.7
    gem(ink,a,d*cos(b),d*sin(b),3,3)
    gem(gold,a,d*cos(b),d*sin(b),1.8,1.8)
  end
  glint(r*cos(tip),r*sin(tip),edge[tier],a,5+tier)
end
-- A bite is a pair of short, upright rows at the point of contact. Aim
-- moves the mouth around the fighter without rotating or stretching it.
local gum={.47,.16,.64}
local lilac={.84,.57,1}
local ivory={1,1,.89}
local amber={.67,.34,.035}
local function fangs(t,charging)
  local alpha=charging and unit(3*t) or unit((1-t)*2.2)
  local gap=charging and 4+ease(t)*3 or 7-4*ease(t*3.4)+2*ease((t-.56)*2.3)
  for side=-1,1,2 do
    local d=side==-1 and 4 or 2
    g.push();g.scale(1,-side);g.translate(0,-math.floor(gap+.5))
    -- The shorter lower pair fit between the longer upper canines.
    for i=-1,1,2 do
      g.push();g.scale(i,1);g.translate(d,0)
      local h=side==-1 and 6 or 4
      poly(ink,alpha,-2,-1,3,-1,2,3,0,h+1,-1,3)
      poly(lilac,alpha,-1,0,2,0,1,3,0,h)
      poly(ivory,alpha,-1,0,1.7,0,0,h)
      g.pop()
    end
    poly(ink,alpha,-8,1,-7,-2,-3,-3,3,-3,7,-2,8,1,0,0)
    poly(gum,alpha,-7,0,-6,-2,-2,-3,2,-3,6,-2,7,0,0,-1)
    line(purple,1,alpha,-5,-2,-1,-3,3,-2)
    g.pop()
  end
end

local function lifeOrbs(e,t)
  local a=e.target
  local dx,dy=a.x+a.hurtX-e.x,a.y+a.hurtY-e.y
  for i=0,1 do
    local u=(t-.10-.19*i)/.7
    if u>0 and u<1 then
      local f=u*u*(3-2*u)
      local lift=sin(pi*f)
      local x,y=f*dx+lift*(i*5-3),f*dy-lift*(12-9*i)
      local k=unit(6*u)*unit(6*(1-u))
      color(amber,k);g.circle("fill",x,y,2.95)
      color(gold,k);g.circle("fill",x,y,2.15)
      color(ivory,k);g.circle("fill",x-.45,y-.7,1.18)
    end
  end
end

-- A scalloped orb web. Pull its spokes apart on a miss, tighten the
-- silk around the victim only when the root or slow actually stuck.
local function web(r,t,a,torn)
  g.rotate(t)
  for i=1,8 do
    g.rotate(pi/4)
    local d=r*(1+.12*cos(i*4))
    local start=torn and r*t or 0
    line(indigo,2,a*.8,start,0,d+2,0)
    line(silk,1,a,start,0,d+2,0)
    if not torn or i%2==0 then
      for j=1,2 do
        local u=r*(.35*j+.12)
        line(indigo,2.5,a*.67,u,0,u*.8,u*.32,u*.71,u*.71)
        line(white,1,a,u,0,u*.8,u*.32,u*.71,u*.71)
      end
    end
    if i%2==1 then glint(d,0,cyan,a,3) end
  end
end
local function bind(e,t)
  local a=unit(2.2-2.2*t)
  local r=e.r*(1.4-.42*ease(4*t))
  if e.name=="SPIDER_WEB" then
    web(r+3,.4*ease(t*4),a,false)
  else
    for i=-1,1,2 do
      g.push();g.translate(0,3*i);g.rotate(i*.42+.45*sin(7*t))
      color(indigo,.86*a);g.setLineWidth(2.6);g.ellipse("line",0,0,r,r*.39)
      color(silk,a);g.setLineWidth(1.5);g.ellipse("line",0,0,r,r*.39)
      glint(r*cos(9*t+i),r*.39*sin(9*t+i),cyan,a,3.5)
      g.pop()
    end
  end
end

-- Silver Wind's wings unfold behind the caster, then split into a flight
-- of tiny moths on the gust. Their return uses trick_moves' real haste cue.
local function moth(size,flap,a)
  for side=-1,1,2 do
    g.push()
    g.scale(side*size*(.72+.28*sin(flap)),size)
    poly(ink,a,0,1,3,-6,13,-10,12,-3,7,1,10,6,6,9,1,5)
    poly(blue,a,1,1,4,-5,12,-9,11,-3,6,1,9,6,6,8,2,5)
    poly(silk,a,1,1,4,-5,12,-9,9,-2)
    poly(white,a,1,1,7,2,8,5,5,7)
    gem(white,a,7,-4,3,2)
    gem(indigo,a,7,-4,1.5,1.5)
    gem(purple,a,6,4,1.5,1.5)
    g.pop()
  end
  gem(ink,a,0,0,1.6*size,5*size)
  gem(white,a,0,0,.8*size,4*size)
end
local function gust(r,t)
  local a=unit(2-2*t)
  local edge=r*(.43+.57*ease(t*3))
  for i=1,6 do
    local theta=i*pi/3+3.8*t
    local d=edge-(i%2)*7
    crescent(d+1,theta-1.5,theta,5,indigo,a*.72)
    crescent(d,theta-1.4,theta,3,cyan,a)
    crescent(d,theta-1.2,theta,2,white,a)
    glint(d*cos(theta),d*sin(theta),silk,a,6)
    for j=1,3 do
      local p=theta+j*.29
      local u=d*.85+7*sin(4*t+j*4+i)
      gem(j==1 and purple or white,a,u*cos(p),u*sin(p),2,1)
    end
    if i%2==0 then
      g.push();g.rotate(theta);g.translate(d-10,0)
      g.rotate(pi);moth(.68,24*t+i,a)
      g.pop()
    end
  end
end
local function returning(e,t)
  local target=e.target
  local dx=target.x+target.hurtX-e.x
  local dy=target.y+target.hurtY-e.y
  local a=unit(4-4*t)
  for i=-1,1 do
    local f=unit(1.33*t-.14*(i+1))
    local x,y=f*dx+sin(pi*f)*i*9,f*dy-sin(pi*f)*(11+5*i)
    if i==0 then
      g.push();g.translate(x,y);g.rotate(math.atan2(dy,dx)+pi/2)
      moth(.68,t*22,a);g.pop()
    else glint(x,y,silk,a,5) end
  end
end
local function burst(e,t)
  local heavy=e.name=="MEGAHORN"
  local rainbow=e.name=="SIGNAL_BEAM"
  local a=unit(1.6-1.6*t)
  local f=ease(t)
  local r=(heavy and 28 or e.finisher and 21 or e.name=="PIN_MISSILE" and 10 or 17)*(.48+.52*f)
  local n=heavy and 12 or e.finisher and 8 or rainbow and 6 or 5
  local c=e.finisher and needles.yellow or accents[e.name]
  for i=1,n do
    local theta=i*2*pi/n+.3+f*(rainbow and 1.2 or .3)
    local d=r*(1+.22*cos(i*5))
    local col=rainbow and hues[i] or heavy and i%2==1 and cyan or c
    g.push();g.rotate(theta)
    local w=(heavy and 4 or 2.8)*(1-t)
    local h=rainbow and 5 or d*.3
    gem(ink,a,d,0,h+1,w+1);gem(col,a,d,0,h,w)
    if e.name=="SILVER_WIND" or rainbow then glint(d,0,col,a,4) end
    g.pop()
  end
  glint(0,0,c,a,r*(1-t))
end
local function launch(e,t)
  local a=1-t
  g.rotate(e.angle)
  for side=-1,1,2 do
    g.push();g.scale(1,side)
    local d=3+ease(t)*6
    poly(ink,a,-3,0,4,d,1,0)
    poly(e.color,a,-2,0,4,d-1,.5,0)
    g.pop()
  end
  glint(1,0,e.color,a,7)
end
local function fallout(e,t)
  local a=1-t
  g.rotate(e.angle)
  if e.name=="STRING_SHOT" then
    thread(e.distance*(1-t),t*.35,a)
  end
  for i=-1,1 do
    local x,y=-ease(t)*(i==0 and 4 or 10),i*ease(t)*6+t*t*8
    gem(i==0 and white or accents[e.name],a,x,y,3*(1-t),1)
  end
end

local function windup(name,t,forward,dx)
  g.translate(forward,0)
  if name=="SIGNAL_BEAM" then
    g.scale(.35+.65*t);lens(t*pi,unit(5*t))
  elseif name=="SPIDER_WEB" then web(3+6*t,t*2,unit(4*t),false)
  elseif name=="STRING_SHOT" then knot(5*t,.35+.65*t)
  elseif name=="TWINEEDLE" then
    for i=-1,1,2 do
      g.push();g.translate(0,i*(8-4*t));g.rotate(-i*.4*(1-t))
      g.scale(.5+.36*t);needles.draw(name,i==1,dx);g.pop()
    end
  elseif name=="PIN_MISSILE" then
    for i=-2,2 do
      g.push();g.rotate(i*(.84-.47*t));g.translate(3+5*t,0)
      g.scale(.5+.32*t);needles.draw(name,i==0,dx);g.pop()
    end
  end
end

local function actorCast(add,a,c,name)
  local x,y=a.x+a.emitterX,a.y+a.emitterY
  local t=unit(c.age/max(.001,c.release))
  local tune=S.config(moves[c.key])
  local r=c.contactReach or tune.range
  if name=="LEECH_LIFE" then
    local d=r*(.72+.28*ease(t))
    layer(add,x+d*c.dx,y+d*c.dy,false,function() fangs(t,true) end)
    return
  end
  if name=="SILVER_WIND" then
    layer(add,x,y,true,function() moth(1+t*1.65,t*9,unit(4*t)) end)
    return
  end
  layer(add,x,y,false,function()
    g.rotate(math.atan2(c.dy,c.dx))
    if name=="MEGAHORN" then
      local elapsed=c.age-c.release
      local alpha=c.oStopped and unit(1-(c.age-c.oStopAt)*9) or unit(3.2-9*elapsed)
      horn(r,t,c.oDistance,alpha)
    elseif name=="FURY_CUTTER" then sickle(r,t,tiers[c.mistyNativePower] or 1,true)
    else windup(name,t,a.emitterForward,c.dx) end
  end)
end
local function swing(e,t)
  g.rotate(e.angle)
  if e.name=="FURY_CUTTER" then sickle(e.r,t,e.tier,false)
  elseif e.name=="SPIDER_WEB" then
    local f=ease(t*3)
    local d=e.r*(.28+.72*f)
    local a=unit(1.8-1.8*t)
    line(indigo,3,a*.8,d*t,0,d,0)
    line(silk,1,a,d*t,0,d,0)
    g.translate(d,0)
    if not e.contact then web(5+9*f,2*t,a,t>.42) end
  end
end
function T.collect(s,add,visible)
  local w=s.world
  for _,a in ipairs(w.actors) do
    local c=a.attack
    local name=c and move(c.key)
    if accents[name] and a.hp>0 and visible(a) and c.age>=0 and
        (not c.released and c.release>0 or name=="MEGAHORN" and c.age<c.release+.36) then
      actorCast(add,a,c,name)
    end
  end
  for _,e in ipairs(w.trickFX or {}) do
    if e.kind=="silver_return" and visible(e.target) then
      layer(add,e.x,e.y,false,function() returning(e,unit(e.age/e.duration)) end)
    end
  end
  for _,e in ipairs(s.vfx.bug) do
    local t=unit(e.age/e.life)
    local b=e.target
    if not b or visible(b) and b.battler==e.battler then
      if e.bind then
        layer(add,b.x+b.hurtX,b.y+b.hurtY,false,function() bind(e,t) end)
      else
        layer(add,e.x,e.y,false,function()
          if e.burst then burst(e,t)
          elseif e.launch then launch(e,t)
          elseif e.drain then lifeOrbs(e,t)
          elseif e.bite then fangs(t,false)
          elseif e.fallout then fallout(e,t)
          elseif e.name=="SILVER_WIND" then gust(e.r,t)
          elseif e.r>2 then swing(e,t) end
        end)
      end
    end
  end
end

function T.attach(s)
  local w=s.world
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    if release then release(a,c,r) end
    local name=move(c.key)
    if name=="SILVER_WIND" then
      save(s,{name=name,x=a.x+a.emitterX,y=a.y+a.emitterY,r=S.config(r).range,life=.56})
    elseif name=="FURY_CUTTER" or name=="LEECH_LIFE" or name=="SPIDER_WEB" then
      local x,y=a.x+a.emitterX,a.y+a.emitterY
      local tune=S.config(r)
      local reach=c.contactReach or tune.range
      local wall=S.wallTime(w,x,y,c.dx*reach,c.dy*reach,tune.radius,-a.emitterY)
      if name=="LEECH_LIFE" then
        local d=reach*(wall or 1)
        save(s,{name=name,cast=c,bite=true,x=x+d*c.dx,y=y+d*c.dy,life=.24})
        return
      end
      save(s,{name=name,cast=c,x=x,y=y,angle=math.atan2(c.dy,c.dx),r=reach*(wall or 1),
        tier=tiers[c.mistyNativePower] or 1,life=name=="SPIDER_WEB" and .38 or .29})
    end
  end
  w.onDrainHealed=function(a,b,c)
    if s.vfx.enabled and move(c.key)=="LEECH_LIFE" then
      save(s,{x=b.x+b.hurtX,y=b.y+b.hurtY,target=a,battler=a.battler,drain=true,life=.46})
    end
  end
  local status=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
    if status then status(a,b,r,c,applied) end
    local name=move(c.key)
    if name=="SPIDER_WEB" then
      -- The line should end on the first admitted contact, including
      -- resistance. A miss keeps travelling out to the clipped endpoint.
      for _,e in ipairs(s.vfx.bug) do
        if e.cast==c and not e.contact then
          local x,y=b.x+b.hurtX-e.x,b.y+b.hurtY-e.y
          e.r,e.angle,e.contact=math.sqrt(x*x+y*y),math.atan2(y,x),true
        end
      end
    end
    if applied and (name=="STRING_SHOT" or name=="SPIDER_WEB") then
      save(s,{bind=true,name=name,target=b,battler=b.battler,r=max(8,b.hurtRadius+2),life=.53})
    end
  end
  local spawn=w.onProjectileSpawned
  w.onProjectileSpawned=function(a,c,r,p)
    if spawn then spawn(a,c,r,p) end
    local name=move(c.key)
    if name=="PIN_MISSILE" or name=="TWINEEDLE" then
      local x,y=emitters.projectilePosition(w,p,S.config(r),S)
      local last=p.shot==S.config(r).hit_count
      save(s,{launch=true,x=x,y=y,angle=math.atan2(p.dy,p.dx),
        color=last and needles.yellow or accents[name],
        life=name=="PIN_MISSILE" and not last and .065 or .14})
    end
  end
  local ended=w.onProjectileEnded
  w.onProjectileEnded=function(a,p,r,reason,b,connected,obstacle)
    if ended then ended(a,p,r,reason,b,connected,obstacle) end
    local name=move(p.key)
    if not connected and reason~="clash" and
        (name=="STRING_SHOT" or name=="PIN_MISSILE" or name=="TWINEEDLE") then
      local x,y=emitters.projectilePosition(w,p,S.config(r),S)
      save(s,{name=name,fallout=true,x=x,y=y,distance=p.distance,angle=math.atan2(p.dy,p.dx),life=.22})
    end
  end
end
function T.hit(s,b,c,r,damage,hitIndex)
  local name=move(c.key)
  if not accents[name] then return false end
  local x,y=b.x+b.hurtX,b.y+b.hurtY
  if name=="LEECH_LIFE" then
    for _,e in ipairs(s.vfx.bug) do
      if e.bite and e.cast==c then
        e.x,e.y=x,y
        return true
      end
    end
    save(s,{bite=true,x=x,y=y,life=.24})
    return true
  end
  local last=(name=="PIN_MISSILE" or name=="TWINEEDLE") and hitIndex==S.config(r).hit_count
  save(s,{name=name,x=x,y=y,burst=true,finisher=last,life=name=="PIN_MISSILE" and not last and .14 or .32})
  return true
end
return T
