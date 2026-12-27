-- Coils, tethers and Secret Power use the same fitted reach as the contact
-- sweep. Only an active restraint draws around a moving target.
local K,A,Terrain=...
local g=love.graphics
local pi,cos,sin,min,max=math.pi,math.cos,math.sin,math.min,math.max
local unit,out,stroke,arc,oval,glint=A.unit,A.out,A.stroke,A.arc,A.oval,A.glint
local M={moves={WRAP=true,BIND=true,CONSTRICT=true,SECRET_POWER=true}}
local white={1,1,1}
local cream={1,.97,.77}
local ink={.18,.09,.25}
local plum={.49,.22,.64}
local lavender={.88,.68,1}
local rust={.49,.21,.11}
local brass={.99,.61,.15}
local pine={.06,.32,.27}
local green={.46,.85,.21}
local mint={.91,1,.63}
local ground={
  grass={pine,green,mint},water={{.1,.35,.75},{.18,.83,1},white},
  stone={{.43,.22,.24},{1,.58,.23},cream}
}

function M.pose(n,c)
  local t=unit(c.age/c.release)
  local load=sin(pi*t)
  local push=unit(1-math.abs(c.age-c.release)/.14)*3-2*load
  return push*c.dx,push*c.dy-(n=="SECRET_POWER" and 3 or 1)*load
end

-- A strip travels out, curls around the aim point and recoils on a miss.
local function cast(n,c,r,t)
  local f=out(t*1.56)
  local a=unit(6*t)*unit(2.6*(1-t))
  local d=r*(.25+.75*f)*(1-.53*out((t-.61)/.43))
  g.rotate(A.angle(c))
  if n=="CONSTRICT" then
    for i=-1,1 do
      local h=i*(5+9*sin(pi*t))
      local tip=i*(8-13*out(t*1.45))
      stroke(pine,green,mint,a,3.3,2,i*2,d*.63,h,d,tip)
      local head=(i==0 and -.4 or i*(2.5-3.5*f))
      arc(pine,mint,a,d,9,head,i==0 and -.57 or i*1.2,2.5)
    end
  elseif n=="BIND" then
    for side=-1,1,2 do
      local gap=side*(9*(1-f)+2)
      stroke(rust,brass,cream,a,3,2,side*4,d*.45,gap*2,d,-gap)
    end
    glint(d,0,4*a,a)
  else
    local curl=10*sin(pi*t)
    stroke(ink,plum,lavender,a,4,2,4,d*.55,curl+7,d,0)
    g.translate(d,0)
    arc(ink,lavender,a,4+5*f,5+5*f,pi*2*f+.4,pi*(.32+1.29*f),4)
  end
end

local function leaf(x,y,h,d,a)
  g.push();g.translate(x,y);g.rotate(h)
  stroke(pine,green,mint,a,3.6,-d*.5,0,0,-2,d*.5,0)
  g.pop()
end

local function secret(c,r,t,kind)
  local p=ground[kind]
  local a=unit(t*5)*unit(2*(1-t))
  local d=r*out(t*2.3)
  g.rotate(A.angle(c))
  for side=-1,1,2 do
    local lift=side*(5+3*sin(pi*t))
    stroke(p[1],p[2],p[3],a,4,0,lift,d*.52,lift*1.6,d,0)
    if kind=="grass" then leaf(d*.62,lift,t*4,9,a)
    elseif kind=="water" then
      arc(p[1],p[2],a,d,10,t*side*.6,side*1.5,4)
    else
      oval(p[1],a,d*.7,lift,2.7,2.7)
      oval(p[2],a,d*.7,lift-1,2,1.6)
    end
  end
  glint(d,0,7*a,a)
end

function M.live(s,n,b,c,add,layer,r)
  local dt=c.age-c.release
  local lead=min(.14,c.release)
  if r<2 or dt< -lead or dt>.18 then return end
  local t=unit((dt+lead)/(lead+.18))
  local kind=n=="SECRET_POWER" and (c.sTerrain or Terrain.secret(s,b)).kind
  layer(add,b.x+b.emitterX,b.y+b.emitterY,false,function()
    if kind then secret(c,r,t,kind) else cast(n,c,r,t) end
  end)
end

-- The back and front of the spiral sit on opposite sides of the sprite.
-- The gap opens again just before release. No independent lifetime timer.
local function coils(b,add,layer,root)
  local elapsed=max(0,(root.wrapDuration or 2)-root.remaining)
  local fade=unit(root.remaining*6)
  local tighten=out(elapsed/.18)*fade
  local h=3.4
  local r=max(b.hurtRadius+2,8)+3*(1-tighten)
  local y=b.y+min(-4,b.hurtY*.52)
  for i=1,2 do
    local back=i==1
    layer(add,b.x+b.hurtX,y,back,function()
      local width=3.8-.6*sin(elapsed*9)
      g.rotate(-.23)
      for turn=0,1 do
        local off=turn*5-3
        g.push();g.translate(0,off)
        local head=back and pi*2+.2 or pi+.2
        arc(ink,plum,.96*fade,r,h,head,pi+.38,width+1)
        arc(plum,lavender,.99*fade,r,h-.35,head,pi+.21,width*.72)
        g.pop()
      end
    end)
  end
end

local function tether(link,add,layer)
  local a,b=link.owner,link.target
  local x,y=a.x+a.hurtX,a.y+a.hurtY*.62
  local dx,dy=b.x+b.hurtX-x,b.y+b.hurtY*.62-y
  local d=(dx*dx+dy*dy)^.5
  local a0=unit(8*link.remaining)
  local beat=unit((link.elapsed-.29)/.21)
  local pulse=link.ticks>0 and unit(1-link.elapsed/.16) or 0
  local sag=min(10,max(0,link.length-d)*.65+2)
  if d>2 then
    layer(add,x,y,false,function()
      g.rotate(math.atan2(dy,dx))
      local start=min(d*.39,max(3,a.hurtRadius*.5))
      local stop=d-min(d*.39,b.hurtRadius*.56)
      stroke(rust,brass,cream,a0,2.4+pulse,start,0,d*.5,sag,stop,0)
      if beat>0 then glint(start+(stop-start)*beat,2*sag*beat*(1-beat),3+2*beat,a0) end
    end)
  end
  layer(add,x+dx,y+dy,false,function()
    local r=max(8,b.hurtRadius+2)-pulse*1.5
    for i=0,1 do
      g.push();g.rotate(i==0 and .26 or -.26)
      arc(rust,brass,a0,r,4,pi+.45,pi+.9,4+pulse)
      arc(brass,cream,a0,r,4,pi*.84,1.45,1.5+pulse)
      g.pop()
    end
    if pulse>0 then glint(r*.56,3,7*pulse,a0) end
  end)
end

function M.hold(s,b,add,layer,visible)
  local root=b.statuses.root
  if root and root.wrapSource and visible(root.wrapSource) then coils(b,add,layer,root) end
  local link=b.bindLink
  if link and link.target==b and visible(link.owner) then tether(link,add,layer) end
end

function M.hit(s,n,b,c,spawn)
  local e=spawn(s,"grip",n,b.x+b.hurtX,b.y+b.hurtY,n=="SECRET_POWER" and .4 or .26)
  e.r=max(8,b.hurtRadius+3)
  e.ground=c.sTerrain and c.sTerrain.kind
  e.angle=A.angle(c)
  return true
end

function M.impact(e,t)
  local f,a=out(t),unit((1-t)*1.4)
  if e.ground then
    local p=ground[e.ground]
    g.rotate(e.angle)
    A.rays(p[2],unit(1-t*2),20,7,f,.6)
    for i=-3,3 do
      local angle=i*.68
      local d=(.48+.52*f)*(17+4*cos(i*5))
      local x,y=d*cos(angle),d*sin(angle)-5*sin(t*pi)
      if e.ground=="grass" then leaf(x,y,i*2+t*6,10*a,a)
      elseif e.ground=="water" then
        stroke(p[1],p[2],white,a,3.8*a,x*.56,y*.56,x,y+2,x+3,y-3)
        oval(white,a,x+4,y-4,1.5*a,1.5*a)
      else
        g.push();g.translate(x,y+12*t*t);g.rotate(i+t*5)
        A.tint(p[1],a);g.polygon("fill",-3,1,-1,-3,3,-1,2,3,-1,3)
        A.tint(p[2],a);g.polygon("fill",-3,1,-1,-3,3,-1,1,0)
        g.pop()
      end
    end
  elseif e.name=="CONSTRICT" then
    local d=e.r*(1.55-.94*f)
    for k=0,2 do
      g.push();g.rotate(k*2*pi/3+f*1.4)
      arc(pine,mint,a,d,d,.8,1.93,4)
      leaf(d,0,.8,8,a)
      g.pop()
    end
  else
    local bind=e.name=="BIND"
    for side=0,1 do
      local d=e.r*(1.34-.67*f)
      arc(bind and rust or plum,bind and cream or lavender,a,d,d,pi*(side+f),2.6,4)
    end
  end
  glint(0,0,10*unit(1-t*3),a)
end
return M
