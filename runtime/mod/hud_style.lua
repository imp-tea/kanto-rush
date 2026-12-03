-- Native-pixel FireRed-inspired chrome shared by all combat widgets.
local g=love.graphics
local S={ink={.18,.27,.23,1},edge={.34,.43,.34,1},rim={.72,.76,.57,1},
 cream={1,1,.87,1},portrait={.88,.93,.78,1},gold={.94,.73,.28,1}}
local masks={}
function S.rows(w,h,radii)
 local key=w..':'..h..':'..table.concat(radii,',')
 if masks[key]then return masks[key]end
 local rows={}
 local function inset(y,r)
  r=math.min(r,math.floor(math.min(w,h)/2))
  if y>=r then return 0 end
  return math.max(0,math.floor(r-math.sqrt(r*r-(r-y-.5)^2)+.5))
 end
 for y=0,h-1 do
  rows[#rows+1]={y,math.max(inset(y,radii[1]),inset(h-1-y,radii[4])),
    math.max(inset(y,radii[2]),inset(h-1-y,radii[3]))}
 end
 masks[key]=rows;return rows
end
function S.shape(x,y,w,h,radii)
 for _,r in ipairs(S.rows(w,h,radii or {6,2,6,2}))do
  g.rectangle('fill',x+r[2],y+r[1],w-r[2]-r[3],1)
 end
end
function S.panel(x,y,w,h,compact)
 local r=compact and {4,2,4,2}or{7,3,7,3}
 g.setColor(.12,.20,.18,.28);S.shape(x+1,y+2,w,h,r)
 g.setColor(S.ink);S.shape(x,y,w,h,r)
 g.setColor(S.edge);S.shape(x+1,y+1,w-2,h-2,{r[1]-1,2,r[3]-1,2})
 g.setColor(S.rim);S.shape(x+2,y+2,w-4,h-4,{r[1]-2,1,r[3]-2,1})
 g.setColor(S.cream);S.shape(x+3,y+3,w-6,h-6,{r[1]-3,0,r[3]-3,0})
end
function S.clip(rect)
 g.stencil(function()S.shape(rect.x,rect.y,rect.w,rect.h,{4,2,4,2})end,'replace',1)
 g.setStencilTest('greater',0)
end
-- Hollow gem when available, solid gem while active, gold spark on activation.
local badges={
 ready={'...+...','..+.+..','.+...+.','+.....+','.+...+.','..+.+..','...+...'},
 active={'...+...','..+o+..','.+oOo+.','+oOOoo+','.+ooo+.','..+o+..','...+...'},
 triggered={'...+...','..+o+..','++oOo++','+oOOOo+','++oOo++','..+o+..','...+...'},
}
function S.passiveBadge(kind,x,y)
 for row,bits in ipairs(badges[kind]) do
  for col=1,#bits do
   local bit=bits:sub(col,col)
   if bit~='.' then
    if bit=='+' then g.setColor(S.ink)
    elseif bit=='O' then g.setColor(kind=='triggered' and 1 or .57, .94, kind=='triggered' and .65 or .77, 1)
    elseif kind=='triggered' then g.setColor(S.gold)
    else g.setColor(.17,.55,.39,1) end
    g.rectangle('fill',x+col-1,y+row-1,1,1)
   end
  end
 end
end
local glyphs={H={'101','101','111','101','101'},P={'110','101','110','100','100'},S={'111','100','111','001','111'}}
function S.label(value,x,y)
 g.setColor(S.gold)
 for i=1,#value do for row,bits in ipairs(glyphs[value:sub(i,i)]or{})do
  for col=1,#bits do if bits:sub(col,col)=='1'then g.rectangle('fill',x+(i-1)*4+col-1,y+row-1,1,1)end end
 end end
end
return S
