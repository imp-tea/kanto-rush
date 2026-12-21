-- Dark effects follow cast time and the same contact decisions as combat.
-- The only state created here lives in the feedback layer.
local kernel,moves=...
local S,g=kernel.sim,love.graphics
local pi,sin,cos,min,max,abs,sqrt=math.pi,math.sin,math.cos,math.min,math.max,math.abs,math.sqrt
local T={}
local duration={BEAT_UP=.64,BITE=.28,CRUNCH=.4,FAINT_ATTACK=.36,FAKE_TEARS=.62,
  FLATTER=.63,KNOCK_OFF=.32,MEMENTO=.73,PURSUIT=.37,SNATCH=.5,TAUNT=.62,THIEF=.33,TORMENT=.53}
local aimed={FAKE_TEARS=true,FLATTER=true,TAUNT=true,TORMENT=true}
local function move(key)
  local r=moves[key]
  if r and r.move_type=='DARK' then return (r.borrowedFrom or key):match(':MOVE_(.+)$') end
end
function T.replaces(key) return duration[move(key)] end
-- Keep the body at the root of the constructed reach. The other physical
-- strikes still use the normal contact fit, including the sidestep.
function T.skipFit(key)
  local k=move(key)
  return aimed[k] or k=='BITE' or k=='CRUNCH' or k=='BEAT_UP'
end
function T.shot() return false end
local function layer(add,x,y,back,draw)
  local entry=add(x,y,function(px,py)
    g.translate(px,py)
    g.setLineStyle('rough')
    g.setLineJoin('bevel')
    draw()
  end)
  entry.kind='combat_vfx'
  entry.fixedPriority,entry.priority,entry.subpriority=true,2,back and 512 or 1
end
local function unit(t) return min(1,max(0,t)) end
local function ease(t) return 1-(1-unit(t))^3 end
local function tail(t) return unit(3*(1-t)) end
local function dist(x,y) return sqrt(x*x+y*y) end
local ink={.05,.025,.1}
local plum={.24,.075,.27}
local wine={.55,.075,.25}
local red={1,.15,.26}
local rose={1,.4,.62}
local amber={1,.48,.095}
local gold={1,.86,.29}
local snow={1,1,.94}
local purple={.54,.25,.98}
local violet={.8,.57,1}
local blue={.16,.4,.94}
local mint={.26,1,.84}
local aqua={.42,.9,1}
local beat={aqua,rose,gold}
local function color(c,a) g.setColor(c[1],c[2],c[3],a or 1) end
local function poly(c,a,...) color(c,a);g.polygon('fill',...) end
local function line(c,w,a,...) color(c,a);g.setLineWidth(w);g.line(...) end
local function disc(c,a,x,y,r) color(c,a);g.circle('fill',x,y,r) end
local function diamond(c,a,x,y,w,h) poly(c,a,x-w,y,x,y-h,x+w,y,x,y+h) end
local function shine(x,y,r,c,a)
  diamond(ink,a,x,y,r+1,2);diamond(ink,a,x,y,2,r+1)
  diamond(c,a,x,y,r,1.35);diamond(c,a,x,y,1.35,r)
  diamond(snow,a,x,y,1.8,1.8)
end
local function arc(x,y,r,b,span,c,w,a)
  color(c,a);g.setLineWidth(w);g.arc('line','open',x,y,r,b,b+span)
end
-- Curved slashes taper at both tips, built from a short strip of quads.
local function sickle(r,b,span,width,c,light,a)
  if width<.1 or span<.01 then return end
  local x,y,u,v
  for i=0,14 do
    local q=i/14
    local dx,dy=cos(b+q*span),sin(b+q*span)
    local h=width*sin(q*pi)^.68
    local X,Y,U,V=r*dx,r*dy,(r-h)*dx,(r-h)*dy
    if i>0 then
      poly(ink,a,x,y,X,Y,U,V,u,v)
      poly(c,a,x*.86+u*.14,y*.86+v*.14,X*.86+U*.14,Y*.86+V*.14,
        X*.36+U*.64,Y*.36+V*.64,x*.36+u*.64,y*.36+v*.64)
      if i>3 and i<12 then line(light,1,a,x,y,X,Y) end
    end
    x,y,u,v=X,Y,U,V
  end
end
local function scatter(n,t,r,c,a,b)
  for i=1,n do
    local angle=(b or .35)+i*2*pi/n+i%2*.18
    local dx,dy=cos(angle),sin(angle)
    local d=(.33+.67*ease(t))*r*(.63+.36*(i%3)/2)
    local x,y=d*dx,d*dy
    local h=(1-t)*(2+i%3)
    poly(ink,a,x-dy*2,y+dx*2,x+dx*h*1.6,y+dy*h*1.6,x+dy*2,y-dx*2,x-dx*h,y-dy*h)
    diamond(i%3==0 and snow or c,a,x,y,1.5,2)
  end
end
local function flash(t,r,c,b)
  local f=1-unit(t*2.8)
  if f==0 then return end
  for i=1,7 do
    local angle=b+i*pi*2/7
    local dx,dy=cos(angle),sin(angle)
    local L=r*(i%2==0 and 1 or .7)*(1.3-.3*f)
    for k=1,3 do
      local length=L*(1.3-k*.23)
      local h=(5.2-k*1.4)*f
      poly(k==1 and ink or k==2 and c or snow,f,dy*h,-dx*h,dx*length,dy*length,-dy*h,dx*h)
    end
  end
  diamond(snow,f,0,0,3*f,3*f)
end

-- Row runs keep the dark silhouette around each tiny hand-drawn emblem.
local colors={X=ink,p=plum,j=wine,r=red,h=rose,o=amber,y=gold,w=snow,v=purple,
  l=violet,b=blue,a=aqua,m=mint}
local function stamp(rows)
  local runs={}
  for i,row in ipairs(rows) do
    local x=1
    while x<=#row do
      local c=row:sub(x,x)
      local high=x
      while row:sub(high+1,high+1)==c do high=high+1 end
      if c~='.' then
        runs[#runs+1]={colors[c],x-1-math.floor(#row/2),i-1-math.floor(#rows/2),high-x+1}
      end
      x=high+1
    end
  end
  return function(x,y,z,a,angle,tint)
    g.push();g.translate(x,y)
    if angle then g.rotate(angle) end
    g.scale(z,z)
    for _,run in ipairs(runs) do
      color(run[1] or tint,a)
      g.rectangle('fill',run[2],run[3],run[4],1)
    end
    g.pop()
  end
end
local imp=stamp{
  'X...........X',
  'XX...XXX...XX',
  'XtXXXtttXXXtX',
  'XptppppppptpX',
  'XpXXXXXXXXXpX',
  'XwtXXXXXXXtwX',
  'XptttXXXtttpX',
  'XppXtXXXtXppX',
  '.XpXXXXXXXpX.',
  '.XXtwXXXwtXX.',
  '..XXtttttXX..',
  '....XXXXX....',
}
local crown=stamp{
  '.......X.......',
  '......XyX......',
  'XX...XywyX...XX',
  'XwX...XyX...XwX',
  'XyyX.XyyyX.XyyX',
  '.XyyXywwyyXyyX.',
  '.XoyyyXrXyyyoX.',
  '.XoooyyXyyoooX.',
  '..XwwyyyyyyyX..',
  '..XoohoyohoyX..',
  '...XXXXXXXXX...',
}
local tear=stamp{
  '....X....',
  '...XaX...',
  '...XwX...',
  '..XwaaX..',
  '.XawaaaX.',
  'XawwaabbX',
  'XawaaabbX',
  'XaabbabbX',
  '.XbbbaaX.',
  '..XXXXX..',
}
local heart=stamp{
  '.XXX.XXX.',
  'XhwwXhhhX',
  'XhwhhhhrX',
  'XhhhhrrrX',
  '.XhrrrrX.',
  '..XrrrX..',
  '...XrX...',
  '....X....',
}
local mitten=stamp{
  '.......XXX.....',
  '....XXXwwwX....',
  '...XwwXwyyXXXX.',
  '...XwyXwyyXwwX.',
  '...XwyXwyyXyyXX',
  '.XXXwyXwyyXyyXyX',
  'XwwXyyXyyyXyyXyX',
  'XwyXyyyyyyyyyXoX',
  '.XwyoyyyyyyyyoX',
  '.XwyyyyyyyooyoX',
  '..XwyooooooojX.',
  '...XyooooooojX.',
  '....XojjjjjjX..',
  '....XXXXXXXXX..',
  '....XppppvvvX..',
  '....XXXXXXXXX..',
}
local pouch=stamp{
  '..XXX.XXX..',
  '..XywXyyX..',
  '...XoyoX...',
  '..XXXXXXX..',
  '..XyyyyyX..',
  '.XoywwyyoX.',
  'XoywyyyyyoX',
  'XywyXXXyyoX',
  'XyyyXoXyooX',
  'XoyyXXXoojX',
  '.XoooooojX.',
  '..XXXXXXX..',
}
local lock=stamp{
  '...XXXXX...',
  '..XwwllvX..',
  '.XwlXXXlvX.',
  '.XwlX.XvvX.',
  '.XlvX.XvpX.',
  'XXXXXXXXXXX',
  'XlyyyyyyyoX',
  'XyywXXXyyoX',
  'XoyoXXXoyoX',
  'XooyoXyoooX',
  'XoooXXXoojX',
  'XjjjjjjjjjX',
  '.XXXXXXXXX.',
}
local grin=stamp{
  '....XXXXXXXXX....',
  '..XXwwwwwwwwwXX..',
  '.XwwXXXXXXXXXwwX.',
  'XwwXXXXXXXXXXXwwX',
  'XwXXXwwXXXXXXXXwX',
  'XwXXwXXwXXXhhXXwX',
  'XwXXXXXXXXXhhXXwX',
  'XwXwXXXXXXXXXXwwX',
  'XwXXwwXXXXXwwwXwX',
  'XwwXXwwwwwXXXwwX.',
  '.XwwXXXjjjXXwwX..',
  '..XwwwwrrrrXwX...',
  '..XwXXXrhrhX.X...',
  '.XwX..XrhrrX.....',
  '.XX....XrrX......',
  '........XX.......',
}
local mask=stamp{
  'XXX...........XXX',
  '.XvXXXX...XXXXvX.',
  'XvvlvvvXXXvvvlvvX',
  'XvlXXXXXXXXXXXlvX',
  'XvXwwwXXXXXwwwXvX',
  'XvXXmmwXXXwmmXXvX',
  '.XpXXmmXXXmmXXpX.',
  '.XppXXXXXXXXXppX.',
  '..XXppppXppppXX..',
  '....XXXX.XXXX....',
}

-- Bite flashes ivory needle teeth. Crunch has two interlocking banks
-- of plated tusks and a second pair of horns behind the hinge.
local function jaws(big,opening,scale,a)
  g.push();g.scale(scale)
  local count,step=big and 6 or 4,big and 5 or 4.5
  local w,h=count*step*.5,big and 9 or 6
  local accent=big and violet or red
  for side=-1,1,2 do
    g.push()
    g.scale(1,-side)
    g.translate(side*1.2,-h*(.43+opening))
    if big then
      for s=-1,1,2 do
        g.push();g.scale(s,1)
        poly(ink,a,9,-1,14,-8,23,-12,18,-3,15,1)
        poly(purple,a,13,-4,21,-10,16,-2)
        poly(violet,a,14,-5,21,-10,17,-5)
        g.pop()
      end
    end
    poly(ink,a,-w-2,0,-w+3,-5,0,-7,w-3,-5,w+2,0,w,3,-w,3)
    poly(big and plum or wine,a,-w,-1,-w+4,-4,0,-5,w-4,-4,w,-1)
    line(accent,1.5,a,-w+1,-3,0,-6,w-1,-3)
    for j=1,count do
      local x=(j-.5-count/2)*step
      local depth=h*((j==1 or j==count) and 1.2 or .81)
      local skew=x*.11
      poly(ink,a,x-3.5,-2,x+3.5,-2,x-skew,depth)
      poly(big and violet or gold,a,x-2.2,-1,x+2.2,-1,x-skew,depth-2.2)
      poly(snow,a,x-2.2,-1,x+.6,-1,x-skew,depth-2.2)
    end
    if big then diamond(rose,a,0,-4,3,2);diamond(snow,a,0,-4,1,1) end
    g.pop()
  end
  g.pop()
end

-- Three attackers gather over distinct lanes. The cast pulse identifies
-- the next one even when a previous strike never reached a target.
local function pack(x,y,e)
  local active=e.owner.attack==e.cast
  local last=(e.cast.pulse or 0)+1
  for i=1,3 do
    local u=e.age/e.interval-i+1
    if u<1.18 and (active or i<=last) then
      local fromX=i==2 and -10 or i==1 and -7 or 11
      local fromY=i==1 and -22 or i==2 and 16 or -27
      local ox,oy=x+e.dx*fromX,y+e.dy*fromX+fromY
      local w=unit((u+.9)/.85)
      local x0,y0=ox*(1-w)+x*w,oy*(1-w)+y*w
      local a=unit(1.2-u)
      if u<0 then
        local bob=sin(u*5)
        local s=.8+.4*w+(i==3 and .2 or 0)
        imp(x0,y0+bob*2,s,a,bob*.14,beat[i])
      else
        local f=ease(u)
        line(ink,4,a,ox,oy,x,y);line(beat[i],2,a,ox,oy,x,y)
        imp(x+(x-ox)*f*.6,y+(y-oy)*f*.55,(1.2-.5*f)*(i==3 and 1.35 or 1),a,u*.68,beat[i])
      end
    end
  end
end
local function hooked(span,t)
  local a=tail(t)
  g.push()
  g.translate(span-10,0)
  g.rotate(t*1.7-.95)
  for i=-1,1 do
    local w=14-i*4
    sickle(w,-.84,1.45,4,amber,gold,a)
    poly(ink,a,w*.72,w*.4,w*.75,w*.66,w*.25,w*.55)
    poly(gold,a,w*.7,w*.48,w*.7,w*.6,w*.39,w*.55)
  end
  g.pop()
end
local function comet(len,t)
  local a=tail(t)
  -- A pair of curled streamers and a sharp, advancing arrowhead.
  for side=-1,1,2 do
    local b=side*9
    poly(ink,a,-len-8,b*.8,4,b*1.45,19,0,0,b*.65)
    poly(wine,a,-len-5,b*.85,4,b*1.27,17,0,1,b*.83)
    line(red,1.6,a,-len+2,b,4,b*1.3,17,0)
    line(gold,1,a,3,b*1.2,16,0)
    for i=1,4 do
      local f=(t*2+i*.22)%1
      local x=6-(len+18)*f
      local y=b*(.8+f*.8)
      line(i%2==0 and rose or red,1,a,x,y,x-6,y)
    end
  end
end
local function feint(x,y,t)
  local a=tail(t)
  -- Echo the actual displacement, including a sidestep clipped by a wall.
  for side=-1,1,2 do
    local dx,dy=x*(1-t),y*(1-t)
    local b=side*8
    line(ink,4,a,dx+b,dy,b,0,b*.5,-6)
    line(aqua,1.4,a,dx+b,dy,b,0,b*.5,-6)
    for i=1,5 do
      local w=i/6
      diamond(i%2==0 and ink or mint,a,dx*w+b+sin(i+t*4)*5,dy*w-i*4*t,2,3)
    end
  end
end

-- Stagecraft. Scold, praise and false sorrow travel down the actual
-- contact lane, so the same gestures can fall short on an empty swing.
local function crying(x,y,z,a)
  g.push();g.translate(x,y);g.scale(z)
  for side=-1,1,2 do
    local u=side*6
    disc(ink,a,u,0,5.5);disc(blue,a,u,0,4.4);disc(ink,a,u,-1,3.7)
    disc(snow,a,u-1.5,-1.6,1.8);disc(aqua,a,u+1.5,.8,.9)
    line(aqua,2,a,u-3,3,u+3,3)
    line(ink,2,a,side*2,-8,side*9,-5)
  end
  line(ink,2,a,-3,7,0,5,3,7)
  g.pop()
end
local function sorrow(x,y,t)
  local face=unit(1.3-3*t)
  if face>0 then crying(0,-17,1+.2*sin(t*19),face) end
  for i=1,9 do
    local f=(t-.06*(i-1))*2.05
    if f>=0 and f<1 then
      local side=i%2==0 and 1 or -1
      local u=x*f+side*6
      local v=y*f-13*(1-f)-(8+4*(i%3))*sin(f*pi)
      tear(u,v,i%3==1 and 1.25 or .74,unit((1-f)*6),-.5*side*(1-f))
      if f>.68 then
        local p=(f-.68)/.32
        line(aqua,2,1-p,x+side*5,y,x+side*(7+p*7),y-7*p)
        diamond(snow,1-p,x+side*(6+p*10),y-8*p,1,2)
      end
    end
  end
end
local function praise(x,y,t,caught)
  local f=ease(t*2.7)
  local u,v=x*f,(y-17)*f-14*(1-f)-9*sin(pi*f)
  local a=tail(t)
  local spin=sin(15*t)
  if not caught and f>.99 then
    local p=unit((t-.34)*2)
    v=v+26*p*p;u=u+6*p;spin=spin+8*p
  end
  crown(u,v,1.3,a,.23*spin)
  for i=1,7 do
    local r=i*2*pi/7+t*4
    local ox,oy=cos(r)*(12+6*t),sin(r)*(8+4*t)
    if i%2==0 then heart(u+ox,v+oy,.76,a,r*.16)
    else shine(u+ox,v+oy,3,gold,a) end
  end
end
local function provoke(x,y,t)
  local f=ease(t*2.8)
  local u=x*f*.65
  local v=y*f-17-6*sin(pi*f)
  local a=unit(2.5-3*t)
  if a==0 then return end
  grin(u,v,1.38+.2*sin(20*t),a,.2*sin(20*t))
  for i=-1,1 do
    local dx,dy=x-u,y-11-v
    local angle=math.atan2(dy,dx)+i*.53
    local r=14+sin(t*29+i)*2
    poly(ink,a,u+cos(angle-.25)*r,v+sin(angle-.25)*r,u+cos(angle+.25)*r,v+sin(angle+.25)*r,
      u+cos(angle)*(r+8),v+sin(angle)*(r+8))
    line(red,2,a,u+cos(angle)*r,v+sin(angle)*r,u+cos(angle)*(r+5),v+sin(angle)*(r+5))
  end
end
local function anger(t)
  g.push();g.scale(.8+.32*abs(sin(12*t)));g.rotate(.26*sin(t*14))
  for i=1,4 do
    g.rotate(pi/2)
    line(ink,5,tail(t),-2,-7,-2,-4,-4,-2,-7,-2)
    line(red,3,tail(t),-2,-7,-2,-4,-4,-2,-7,-2)
    line(snow,1,tail(t),-2,-5,-3,-3,-5,-2)
  end
  g.pop()
end
local function link(x,y,angle,z,a)
  g.push();g.translate(x,y);g.rotate(angle);g.scale(z)
  color(ink,a);g.setLineWidth(4);g.ellipse('line',0,0,4,2.5,10)
  color(violet,a);g.setLineWidth(2);g.ellipse('line',0,0,4,2.5,10)
  line(snow,1,a,-2,-2,1,-2)
  g.pop()
end
local function chains(x,y,t,caught)
  local len=dist(x,y)
  if len<1 then return end
  g.push();g.rotate(math.atan2(y,x))
  local f=ease(4*t)
  local lo=unit((t-.25)*2.8)
  local a=tail(t)
  local count=max(1,math.ceil(len/6))
  for side=-1,1,2 do
    for i=1,count do
      local w=i/count
      local u=w*f
      if u>=lo and (not caught or u*len<len-8) then
        local b=side*(sin(w*pi)*8+3)*cos(7*t+w*4)
        link(u*len,b,.43*sin(i*2+t*9),.72,a)
      end
    end
  end
  if not caught then lock(len*f,(1-f)*-9,1.11,a,t*4) end
  g.pop()
end
local function seal(t)
  local k=ease(4*t)
  if t<.65 then
    for i=1,8 do
      local r=i*pi/4+2*t
      link(cos(r)*(18-k*5),sin(r)*(16-k*6),r+pi/2,.74,unit(3-5*t))
    end
  end
  lock(0,-14-8*(1-k),.7+.57*k,tail(t),sin(20*t)*.17)
  if k>.9 then
    for i=-1,1,2 do shine(i*11,-14,4,gold,tail(t)) end
  end
end

-- A heart splits above Memento's caster. Broken rays spread out to
-- the real area boundary while two weakening marks land on each foe.
local function eclipse(t,r)
  local k=ease(t*1.9)
  local a=tail(t)
  disc(ink,.36*a,0,0,r*k)
  for i=1,12 do
    local b=i*pi/6-t*.83
    sickle(max(1,r*k),b,.49,(6-i%2*2)*a,wine,rose,a)
    local d=r*k*(.55+.1*sin(4*i+t*7))
    local u,v=cos(b),sin(b)
    local x,y=d*u,d*v
    poly(ink,.8*a,x-v*3,y+u*3,x+u*13,y+v*13,x+v*3,y-u*3,x-u*4,y-v*4)
    line(i%2==0 and rose or red,1,a,x,y,x+u*10,y+v*10)
    if i%2==0 then diamond(red,a,x,y,1.5,2.5) end
  end
  if k>.6 then
    for i=1,6 do
      local b=i*pi/3-.83*t
      shine(cos(b)*r*k,sin(b)*r*k,4,red,unit((k-.6)*3)*a)
    end
  end
end
local function sacrifice(t)
  local f=ease(2*t)
  local a=tail(t)
  g.translate(0,-18-6*f+9*t*t)
  for side=-1,1,2 do
    g.push();g.scale(side,1);g.translate(1+5*f,0);g.rotate(.5*f)
    for i=1,4 do
      local x=29-i*4+4*f
      local y=-13+5*i+sin(7*t)*4
      poly(ink,a,3,-4,x,y-3,x-5,y+4,4,5)
      poly(wine,a,6,-1,x-2,y,x-6,y+2)
      line(rose,1,a,9,-2,x-2,y-2)
    end
    poly(ink,a,-1,-5,4,-10,10,-8,11,0,0,9)
    poly(red,a,0,-4,4,-8,8,-7,9,0,1,7)
    poly(rose,a,2,-4,5,-7,8,-5,6,-2)
    line(snow,1.5,a,4,-5,6,-6)
    line(ink,2,a,1,-6,-1,-2,2,1,0,5)
    g.pop()
  end
  if t<.28 then shine(0,0,9,gold,1-t/.28) end
end
local function down(x,y,t,c,n)
  local a=tail(t)
  local k=ease(t*2)
  for i=1,n do
    local h=y+8*k+(i-1)*6
    line(ink,5,a,x-5,h,x,h+4,x+5,h)
    line(c,2.5,a,x-5,h,x,h+4,x+5,h)
  end
end
local function block(x,y,t,c)
  local a=tail(t)
  g.push();g.translate(x,y-4*ease(t))
  for i=-1,1,2 do
    g.push();g.scale(i,1);g.translate(1+3*t,-t*3);g.rotate(.4*t)
    poly(ink,a,-1,-6,8,-4,7,3,0,9)
    poly(c,a,0,-4,6,-3,5,2,1,6)
    poly(snow,a,1,-3,5,-2,3,1)
    g.pop()
  end
  g.pop()
end

-- Snatch opens a ring once. The smaller floating domino belongs to
-- the status itself and disappears as soon as the intercept is spent.
local function watch(t)
  local k=ease(t*1.7)
  local a=tail(t)
  for i=1,8 do
    local b=i*pi/4+.7*t
    local r=8+56*k
    arc(0,0,r,b,.51,ink,3,a*.75)
    arc(0,0,r,b,.51,mint,1,a)
    local u,v=cos(b),sin(b)
    diamond(ink,a,u*r,v*r,3,5)
    diamond(mint,a,u*r,v*r,2,3)
  end
end
local function transfer(t,x,y)
  local a=tail(t)
  local scale=unit(t*6)*a
  local len=dist(x,y)
  if len<1 then return end
  g.push();g.rotate(math.atan2(y,x))
  local w=unit(1.7*t)
  local path={0,0}
  for i=1,14 do
    local u=i/14
    path[#path+1]=u*len
    path[#path+1]=-sin(pi*u)*(8+5*sin(8*u+7*t))
  end
  if t<.7 then
    local alpha=unit((.7-t)*3)
    line(ink,6,alpha,path);line(purple,3,alpha,path);line(mint,1,alpha,path)
  end
  for i=0,5 do
    local q=unit(w-i*.06)
    local u,v=q*len,-sin(pi*q)*(8+5*sin(8*q+7*t))
    if i==0 then
      diamond(ink,a,u,v,8*scale,11*scale)
      diamond(mint,a,u,v,6*scale,9*scale)
      diamond(snow,a,u,v,3*scale,6*scale)
    else diamond(i%2==0 and snow or mint,a,u,v,2,3) end
  end
  if w>=1 then
    g.translate(len,0)
    scatter(9,unit(2.5*t-1.5),21,mint,a)
  end
  g.pop()
end
local function goldTrail(e,t)
  local x,y=e.owner.x+e.owner.hurtX-e.x,e.owner.y+e.owner.hurtY-e.y
  local a=tail(t)
  local bonus=e.amount>8
  for i=1,bonus and 5 or 3 do
    local q=unit(t*1.4-i*.068)
    local u,v=x*q,y*q-sin(q*pi)*(5+i*3)
    local c=i%2==1 and gold or (bonus and rose or amber)
    diamond(ink,a,u,v,4,5)
    diamond(c,a,u,v,3,4)
    diamond(snow,a,u-.5,v-1,1.1,2)
  end
  if t>.5 then shine(x,y,8,bonus and rose or gold,a) end
end

local function windup(c,k,t,r)
  local dx,dy=c.dx,c.dy
  local f=ease(t)
  local a=unit(5*t)
  if k=='BITE' or k=='CRUNCH' then
    g.translate(dx*r*(.42+.5*f),dy*r*(.42+.5*f))
    g.rotate(k=='BITE' and .2 or -.16)
    jaws(k=='CRUNCH',1.65-.69*t*t,.6+.4*f,a)
  elseif k=='BEAT_UP' then
    for i=1,3 do
      local x=r*dx*(.4+.5*t)+(i==2 and -10 or 10)
      local y=r*dy*(.4+.5*t)+(i==2 and 16 or i==1 and -22 or -27)
      if i==1 then x=x-12;y=y+7 end
      imp(x*f,y*f,.55+.3*f,unit(5*t-i+1),.3*sin(4*t+i),beat[i])
    end
  elseif k=='MEMENTO' then
    for i=1,6 do
      local b=i*pi/3+f*2
      local d=(1-t)*r*.61+4
      diamond(ink,a,cos(b)*d,sin(b)*d-15,3,5)
      diamond(red,a,cos(b)*d,sin(b)*d-15,1,3)
    end
    heart(0,-18,1+1.35*f,a,.13*sin(t*18))
  elseif k=='SNATCH' then
    mask(0,-12-6*f,.8+.51*f,a,-.27+.27*t)
    for i=-1,1,2 do shine(i*(22-11*t),-15+6*sin(t*pi),4,mint,a) end
  elseif k=='FAKE_TEARS' then
    crying(0,-17*f,.6+.6*f,a)
    for i=-1,1,2 do tear(i*9,-14+6*t,.72,a,.25*i) end
  elseif k=='FLATTER' then
    crown(0,-14*f,.5+.8*f,a,.22*sin(t*5))
    for i=-1,1,2 do heart(i*(8+4*t),-17*t,.78,a,.2*i) end
  elseif k=='TAUNT' then
    grin(dx*5,-15*f,1.3*f+.1,a,.17*sin(7*t))
  elseif k=='TORMENT' then
    for i=1,7 do
      local b=i*2*pi/7+t*3
      link(14*cos(b),9*sin(b)-6,.46*sin(b*4),.75,a)
    end
    lock(0,-15*f,.63+.6*f,a,-.2*sin(pi*t))
  elseif k=='KNOCK_OFF' then
    mitten(9*dx,-17*f,1+.35*t,a,-.6*dx)
  elseif k=='FAINT_ATTACK' then
    g.scale(1,.54)
    for i=1,3 do sickle(24-8*f,i*2*pi/3-3*t,1.75,7,purple,aqua,a) end
  elseif k=='THIEF' then
    mask(0,-13*f,1.15,a,-dx*.3)
    shine(-7*dx,-15*f,5,gold,a)
  elseif k=='PURSUIT' then
    g.rotate(math.atan2(dy,dx))
    for i=1,3 do
      local x=-24+i*6+9*t
      line(ink,4,a,x,-8,x+6,0,x,8)
      line(i==3 and gold or red,2,a,x,-8,x+6,0,x,8)
    end
  end
end

local function action(e,t)
  local k=e.name
  local a=tail(t)
  local x,y=e.tx or e.dx*e.r,e.ty or e.dy*e.r
  local r=dist(x,y)
  if e.r<1 and not e.tx then return end
  if k=='BITE' or k=='CRUNCH' then
    local big=k=='CRUNCH'
    g.translate(x,y)
    g.rotate(big and -.16 or .2)
    local open=(e.tx and 1 or .73)*(1-ease(t*3.7))+.9*ease((t-.48)*1.9)
    jaws(big,open,1+.12*sin(t*pi*2),a)
    if not e.tx then
      for i=-1,1,2 do shine(i*(big and 17 or 10),0,5,big and violet or red,unit(1-t*2)) end
    end
  elseif k=='BEAT_UP' then
    pack(x,y,e)
  elseif k=='MEMENTO' then
    sacrifice(t)
  elseif k=='FAKE_TEARS' then
    sorrow(x,y,t)
  elseif k=='FLATTER' then
    praise(x,y,t,e.tx)
  elseif k=='TAUNT' then
    provoke(x,y,t)
  elseif k=='TORMENT' then
    chains(x,y,t,e.tx)
  elseif k=='KNOCK_OFF' then
    local f=ease(t)
    g.push();g.rotate(math.atan2(y,x))
    sickle(max(4,r+4),-1.36+f*.91,1.58,8,amber,gold,a)
    g.pop()
    mitten(x*(1-.15*t),y+14*f,1.1+.32*(1-t),a,(f*.97-.14)*e.dx)
  elseif k=='FAINT_ATTACK' then
    feint(e.ox,e.oy,t)
    g.translate(x,y)
    g.rotate(e.angle-.72)
    local h=(r+12)*(.74+.26*ease(t))
    diamond(ink,a,0,0,h,6*a)
    diamond(purple,a,0,0,h*.94,4*a)
    diamond(aqua,a,0,0,h*.88,2*a)
    line(snow,1,a,-h*.78,0,h*.78,0)
  elseif k=='THIEF' then
    g.rotate(math.atan2(y,x))
    hooked(r,t)
  end
end
local function impact(e,t)
  local k=e.name
  local a=tail(t)
  if k=='KNOCK_OFF' then
    flash(t,23,gold,e.angle)
    scatter(8,t,25,amber,a)
  elseif k=='BEAT_UP' then
    local r=e.index==3 and 26 or 18
    flash(t,r,beat[e.index],e.index*2)
    scatter(e.index==3 and 11 or 6,t,r,beat[e.index],a,e.index)
  elseif k=='THIEF' then
    flash(t,18,amber,e.angle)
    scatter(6,t,16,gold,a)
  elseif k=='BITE' or k=='CRUNCH' then
    local big=k=='CRUNCH'
    local c=big and violet or red
    -- Keep the center open in the frozen frame. The teeth meet just
    -- after hit stop and the sparks shear away from both corners.
    for side=-1,1,2 do
      local x=(big and 19 or 12)*side
      shine(x,0,6,c,unit(1-3*t))
      for i=-1,1 do
        local d=x*(1+ease(t)*.64)
        diamond(ink,a,d,8*i,3,2)
        diamond(i==0 and snow or c,a,d,8*i,2,1)
      end
    end
    if t>.18 then flash(t-.18,big and 17 or 11,c,0) end
  elseif k=='FAINT_ATTACK' then
    g.rotate(e.angle)
    for i=-1,1,2 do
      local x=i*(10+17*ease(t))
      shine(x,-x*.82,6,aqua,a)
    end
    flash(t,19,aqua,.22)
  elseif k=='PURSUIT' then
    flash(t,21,red,e.angle)
    for i=1,3 do
      local b=i*2*pi/3-2*t
      sickle(12+10*t,b,1.65,5,red,gold,a)
    end
  end
end
local function effect(e,t)
  local a=tail(t)
  if e.name=='KNOCK_OFF' then
    local f=ease(t*1.75)
    local x,y=11*f*e.dx,-18*f-11*sin(pi*f)
    pouch(x,y,1.2,a,f*2*pi)
    if t>.31 then
      line(ink,5,a,x-8,y+8,x+8,y-8)
      line(red,3,a,x-8,y+8,x+8,y-8)
    end
  elseif e.name=='FAKE_TEARS' then
    block(0,-22,t,aqua)
    down(0,-27,t,aqua,2)
  elseif e.name=='MEMENTO' then
    for side=-1,1,2 do
      down(8*side,-29,t,side==1 and violet or red,2)
    end
    scatter(8,t,19,red,a)
  elseif e.name=='TAUNT' then
    g.translate(4,-17)
    anger(t)
  elseif e.name=='TORMENT' then seal(t)
  elseif e.name=='CRUNCH' then
    block(0,-16,t,violet)
    down(0,-16,t,red,1)
  end
end

function T.collect(s,add,visible)
  local w=s.world
  for _,actor in ipairs(w.actors) do
    if actor.hp>0 and visible(actor) then
      local c=actor.attack
      local k=c and move(c.key)
      if duration[k] and not c.released and c.age>=0 and c.release>0 then
        local r=c.contactReach or S.config(moves[c.key]).range
        local t=unit(c.age/c.release)
        layer(add,actor.x+actor.emitterX,actor.y+actor.emitterY,k=='FAINT_ATTACK' or k=='PURSUIT',function()
          windup(c,k,t,r)
        end)
      end
      local ready=actor.statuses.snatch
      if ready then
        -- Snatch has a countdown, not a periodic status tick.
        local r=moves[ready.moveKey]
        local age=max(0,(r and S.config(r).status_duration or 4)-ready.remaining)
        local a=unit(ready.remaining*4)
        layer(add,actor.x+actor.hurtX,actor.y+actor.hurtY,false,function()
          local size=1+.37*(1-ease(age*2))
          local y=-21+sin(age*6)*2
          mask(0,y,size,a,.07*sin(age*9))
          if age%1<.24 then shine(7,y-2,4,mint,a) end
        end)
      end
    end
  end
  -- Each glint is a receipt for stamina actually transferred by Thief.
  for _,receipt in ipairs(w.oContactFX or {}) do
    if visible(receipt.owner) and receipt.owner.hp>0 and w.actors[receipt.owner.id]==receipt.owner then
      layer(add,receipt.x,receipt.y,false,function() goldTrail(receipt,unit(receipt.age/receipt.duration)) end)
    end
  end
  for _,e in ipairs(s.vfx.dark) do
    local t=unit(e.age/e.life)
    local k=e.name
    if e.impact then
      layer(add,e.x,e.y,false,function() impact(e,t) end)
    elseif e.target then
      local b=e.target
      if visible(b) and b.battler==e.battler and b.hp>0 then
        local x,y=b.x+b.hurtX,b.y+b.hurtY
        if e.intercept then
          layer(add,e.x,e.y,false,function() transfer(t,x-e.x,y-e.y) end)
        elseif e.age>=e.delay then
          layer(add,x,y,false,function() effect(e,unit((e.age-e.delay)/(e.life-e.delay))) end)
        end
      end
    elseif e.owner.battler==e.battler and visible(e.owner) then
      if k=='MEMENTO' then
        layer(add,e.x,e.y,true,function() eclipse(t,e.r) end)
      end
      if k=='SNATCH' then
        layer(add,e.x,e.y,true,function() watch(t) end)
      elseif k=='PURSUIT' then
        local x,y=e.owner.x+e.owner.emitterX,e.owner.y+e.owner.emitterY
        layer(add,x,y,true,function()
          g.rotate(e.angle)
          comet(dist(x-e.x,y-e.y),t)
        end)
      else
        layer(add,e.x,e.y,false,function() action(e,t) end)
      end
    end
  end
end

local function save(s,e)
  local list=s.vfx.dark
  e.age=0
  list[#list+1]=e
end
local function contact(s,c,b)
  for _,e in ipairs(s.vfx.dark) do
    if e.cast==c then
      e.tx,e.ty=b.x+b.hurtX-e.x,b.y+b.hurtY-e.y
      return
    end
  end
end
local function status(s,name,b,c,delay)
  save(s,{name=name,target=b,battler=b.battler,dx=c.dx,delay=delay,life=.55+delay})
end
function T.hit(s,b,c,r,damage,hitIndex)
  local k=move(c.key)
  if not duration[k] then return false end
  contact(s,c,b)
  local last=k=='BEAT_UP' and hitIndex==3
  save(s,{name=k,x=b.x+b.hurtX,y=b.y+b.hurtY,index=hitIndex or 1,impact=true,
    angle=math.atan2(c.dy,c.dx),life=k=='BEAT_UP' and not last and .19 or .34})
  if last or k=='CRUNCH' then s.vfx:addTrauma(.14,c.dx,c.dy,.8) end
  return true
end

function T.attach(s)
  local w=s.world
  local release=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
    local ox,oy=a.x,a.y
    if release then release(a,c,r) end
    -- The simulation has already chosen a recipient before this callback.
    local b=c.supportRecipient
    if b and b~=a then
      save(s,{name='SNATCH',x=a.x+a.hurtX,y=a.y+a.hurtY,target=b,battler=b.battler,intercept=true,life=.53})
    end
    local k=move(c.key)
    if not duration[k] then return end
    local tune=S.config(r)
    local x,y=a.x+a.emitterX,a.y+a.emitterY
    local reach=c.contactReach or tune.range
    if tune.kind=='melee' then
      local stop=S.wallTime(w,x,y,c.dx*reach,c.dy*reach,tune.radius,-a.emitterY)
      reach=reach*(stop or 1)
    elseif k=='SNATCH' then x,y=a.x,a.y end
    save(s,{name=k,owner=a,battler=a.battler,cast=c,x=x,y=y,r=reach,ox=ox-a.x,oy=oy-a.y,
      dx=c.dx,dy=c.dy,angle=math.atan2(c.dy,c.dx),interval=tune.hit_interval,life=duration[k]})
  end
  local after=w.afterHit
  w.afterHit=function(a,b,r,c,n,...)
    local before=b.statuses.item_suppressed
    if after then after(a,b,r,c,n,...) end
    local k=move(c.key)
    if k=='KNOCK_OFF' and b.statuses.item_suppressed and b.statuses.item_suppressed~=before then
      status(s,k,b,c,.05)
    elseif k=='MEMENTO' then status(s,k,b,c,.12) end
  end
  local applied=w.afterStatus
  w.afterStatus=function(a,b,r,c,ok)
    if applied then applied(a,b,r,c,ok) end
    local k=move(c.key)
    if ok and aimed[k] then
      contact(s,c,b)
      if k~='FLATTER' then status(s,k,b,c,k=='TAUNT' and .18 or .13) end
    elseif ok and k=='CRUNCH' then status(s,k,b,c,.17) end
  end
end
return T
