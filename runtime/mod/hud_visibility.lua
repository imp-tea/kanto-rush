-- Composite once, then fade complete overlapping widgets. Applying opacity
-- per primitive would leave their stacked backgrounds almost opaque.
local g=love.graphics
local Renderer=require('src.render.Renderer')
local H={};H.__index=H
local shader
local function overlap(a,b)return a.x<b.x+b.w and b.x<a.x+a.w and a.y<b.y+b.h and b.y<a.y+a.h end
function H.new(s,mod)
 return setmetatable({s=s,mod=mod,bodyBoxes={},bounds={},sheets={},sheetOrder={}},H)
end
function H:frameBounds(clip,frame)
 local r=frame.rect;local key=clip.image..':'..table.concat(r,',')
 if self.bounds[key]then return self.bounds[key]end
 local data=self.sheets[clip.image]
 if not data then
  data=love.image.newImageData(love.filesystem.newFileData(assert(self.mod:read(clip.image)),clip.image))
  self.sheets[clip.image]=data;self.sheetOrder[#self.sheetOrder+1]=clip.image
  if #self.sheetOrder>4 then
   local old=table.remove(self.sheetOrder,1);self.sheets[old]:release();self.sheets[old]=nil
  end
 end
 local x1,y1,x2,y2=r[3],r[4],0,0
 for y=0,r[4]-1 do for x=0,r[3]-1 do
  local _,_,_,alpha=data:getPixel(r[1]+x,r[2]+y)
  if alpha>.1 then x1=math.min(x1,x);y1=math.min(y1,y);x2=math.max(x2,x+1);y2=math.max(y2,y+1)end
 end end
 local b={x=x1,y=y1,w=math.max(0,x2-x1),h=math.max(0,y2-y1)};self.bounds[key]=b;return b
end
function H:body(clip,frame,x,y)
 if not frame then return end
 local b=self:frameBounds(clip,frame)
 if b.w==0 then return end
 local x1,y1=g.transformPoint(x+b.x,y+b.y);local x2,y2=g.transformPoint(x+b.x+b.w,y+b.y+b.h)
 self.bodyBoxes[#self.bodyBoxes+1]={x=math.min(x1,x2),y=math.min(y1,y2),w=math.abs(x2-x1),h=math.abs(y2-y1)}
end
function H:begin(width,height,viewport,pw,ph,scale)
 self.width,self.height=width,height;self.regions={};self.widgets={};self.screenBodies={}
 local sx,sy=Renderer.wipeSx,Renderer.wipeSy
 if sx and sy then
  local hx,hy=pw/(scale*viewport.width),ph/(scale*viewport.height)
  for _,b in ipairs(self.bodyBoxes)do self.screenBodies[#self.screenBodies+1]={
   x=(Renderer.wipeWox+b.x*sx)*hx,y=(Renderer.wipeWoy+b.y*sy)*hy,w=b.w*sx*hx,h=b.h*sy*hy}end
 end
 if not self.canvas or self.canvas:getWidth()~=width or self.canvas:getHeight()~=height then
  if self.canvas then self.canvas:release()end
  self.canvas=g.newCanvas(width,height,{dpiscale=1});self.canvas:setFilter('nearest','nearest')
 end
 g.push('all');g.setCanvas({self.canvas,stencil=true});g.origin();g.setScissor();g.setShader()
 g.setBlendMode('alpha','alphamultiply');g.clear(0,0,0,0)
end
function H:mark(x,y,w,h)
 local r={x=x,y=y,w=w,h=h};self.widgets[#self.widgets+1]=r
 for _,b in ipairs(self.screenBodies)do if overlap(r,b)then
  r.faded=true
  if #self.regions<64 then self.regions[#self.regions+1]={x,y,x+w,y+h}end
  return .5
 end end
 return 1
end
function H:finish(opacity)
 g.pop()
 if not shader then shader=g.newShader([[
  extern vec4 regions[64];
  extern int regionCount;
  extern vec2 hudSize;
  vec4 effect(vec4 color, Image image, vec2 uv, vec2 pixel) {
   vec2 p=uv*hudSize;
   float opacity=1.0;
   for(int i=0;i<64;i++) {
    if(i>=regionCount) break;
    vec4 r=regions[i];
    if(p.x>=r.x && p.y>=r.y && p.x<r.z && p.y<r.w) {opacity=0.5;break;}
   }
   return Texel(image,uv)*color*opacity;
  }
 ]])end
 shader:send('hudSize',{self.width,self.height});shader:send('regionCount',#self.regions)
 if #self.regions>0 then shader:send('regions',unpack(self.regions))end
 g.push('all');g.setShader(shader);g.setBlendMode('alpha','premultiplied');g.setColor(1,1,1,1)
 if opacity then g.setColor(opacity,opacity,opacity,opacity) end
 g.draw(self.canvas,0,0);g.pop()
end
function H:close()
 if self.canvas then self.canvas:release();self.canvas=nil end
 for _,data in pairs(self.sheets)do data:release()end
 self.sheets={};self.sheetOrder={};self.bounds={};self.bodyBoxes={}
end
return H
