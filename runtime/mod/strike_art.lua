-- Shared native-pixel drawing tools. Call inside a translated VFX layer.
local g=love.graphics
local pi,sin,cos,min,max=math.pi,math.sin,math.cos,math.min,math.max
local white={1,1,1}
local function unit(t) return min(1,max(0,t)) end
local function out(t) return 1-(1-unit(t))^3 end
local function angle(c) return math.atan2(c.dy,c.dx) end
local function tint(c,a) g.setColor(c[1],c[2],c[3],a) end
local function oval(c,a,x,y,r,h)
  if r>0 and h>0 then tint(c,a);g.ellipse("fill",x,y,r,h,20) end
end
local function glint(x,y,d,a)
  if d<.5 then return end
  local w=d*.19
  tint(white,a)
  g.polygon("fill",x-d,y,x,y-w,x+d,y,x,y+w)
  g.polygon("fill",x,y-d,x-w,y,x,y+d,x+w,y)
end

-- A curved double taper with a separate cutting edge. The gradient runs
-- across the stroke and follows the normal as the blade turns.
local path={}
local function stroke(shade,face,edge,a,width,x,y,cx,cy,ex,ey)
  if a<=0 or width<.2 then return end
  local ax,ay,bx,by,dx,dy=x,y,x,y,x,y
  for i=1,12 do
    local t=i/12
    local u=1-t
    local px,py=u*u*x+2*t*u*cx+t*t*ex,u*u*y+2*t*u*cy+t*t*ey
    local vx,vy=u*(cx-x)+t*(ex-cx),u*(cy-y)+t*(ey-cy)
    local w=width*4*t*u/max(.01,(vx*vx+vy*vy)^.5)
    local nx,ny=-vy*w,vx*w
    local x1,y1,x2,y2=px-nx*.6,py-ny*.6,px+nx*.6,py+ny*.6
    tint(shade,a)
    g.polygon("fill",ax,ay,bx,by,x2,y2,x1,y1)
    local x3,y3=px-nx*.32,py-ny*.32
    tint(face,a)
    g.polygon("fill",dx,dy,bx,by,x2,y2,x3,y3)
    ax,ay,bx,by,dx,dy=x1,y1,x2,y2,x3,y3
  end
  if edge then
    tint(edge,a)
    g.setLineWidth(1)
    for i=1,11 do
      local t=i/12
      local u=1-t
      path[2*i-1],path[2*i]=u*u*x+2*t*u*cx+t*t*ex,u*u*y+2*t*u*cy+t*t*ey
    end
    g.line(path)
  end
end

-- A tapered arc with an inlaid highlight. The angle is continuous even
-- when the body sprite advances to the next of its eight directions.
local function arc(dark,light,a,r,h,head,span,width)
  if a<=0 or width<.2 or math.abs(span)<.01 then return end
  local count=max(6,math.ceil(math.abs(span)*6))
  local function band(c,w)
    tint(c,a)
    local x,y=r*cos(head-span),h*sin(head-span)
    local u,v=x,y
    for i=1,count do
      local t=i/count
      local d=w*sin(pi*t)*(.55+.8*t)
      local th=head-span*(1-t)
      local dx,dy=cos(th),sin(th)
      local ax,ay=(r+d)*dx,(h+d)*dy
      local bx,by=(r-d)*dx,(h-d)*dy
      g.polygon("fill",x,y,ax,ay,bx,by,u,v)
      x,y,u,v=ax,ay,bx,by
    end
  end
  band(dark,width*.6)
  band(light,width*.28)
end

-- A small set of asymmetric, pointed rays keeps the silhouette readable
-- around the sprite during hit stop. Use a fixed pattern on every frame.
local function rays(c,a,r,n,travel,offset)
  if a<=0 then return end
  for i=1,n do
    local th=(offset or 0)+i*2*pi/n+.14*sin(3*i)
    local length=r*(.8+.2*cos(i*5))
    local front=length*(.7+.45*travel)
    local back=length*travel
    local mid=back+(front-back)*.38
    local w=(front-back)*.17
    g.push();g.rotate(th)
    tint(c,a)
    g.polygon("fill",back,0,mid,-w,front,0,mid,w)
    tint(white,a)
    g.polygon("fill",back,0,mid,-w*.46,front*.96,0,mid,w*.46)
    g.pop()
  end
end

local function layer(add,x,y,back,paint)
  local e=add(x,y,function(px,py)
    g.translate(px,py)
    g.setLineStyle("rough")
    paint()
  end)
  e.kind="combat_vfx"
  e.fixedPriority,e.priority,e.subpriority=true,2,back and 512 or 1
end
return {layer=layer,unit=unit,out=out,angle=angle,tint=tint,oval=oval,glint=glint,stroke=stroke,arc=arc,rays=rays}
