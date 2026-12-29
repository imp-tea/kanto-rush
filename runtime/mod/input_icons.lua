-- Input prompts share a native-pixel silhouette and the game's small font.
-- Only the physical glyph is cached. Resolve the binding at draw time so a
-- swap, reset or change of device is immediately visible on every screen.
local B=...
local Font=require("src.ui.game3.frlg_font")
local g=love.graphics
local I={}
local small={small=true}
local ink={.10,.20,.29}
local white={.99,1,1}
local faces={a={.12,.55,.32},b={.80,.24,.22},x={.07,.42,.76},y={1,.79,.22}}
local slate={.22,.35,.48}
local light={.90,.96,1}
local rim={.55,.71,.81}
local gold={1,.84,.31}
local clear={0,0,0,0}
local shapes={
  key={1,0,0,0,0,0,0,0,0,0,1},
  face={3,2,1,0,0,0,0,0,1,2,3},
  bumper={3,1,0,0,0,0,0,0,0,1,2},
  trigger={1,0,0,0,0,0,0,0,1,2,3},
  pad={2,1,0,0,0,0,0,0,0,1,2},
}
local cache={}
-- Extra key symbols and a matched pair of arrows for page navigation.
local symbols={
  ["["]={"111","1","1","1","1","1","111"},
  ["]"]={"111","001","001","001","001","001","111"},
  ["\\"]={"1","1","01","01","01","001","001"},
  ["`"]={"1","01","001"},
  left={"","001","01","11111","01","001"},
  right={"","001","0001","11111","0001","001"},
}
function I.get(button,keyboard,compact)
  if not button then return {label="--",w=10} end
  local key=(keyboard and "k" or "p")..(compact and ":" or "/")..button
  if cache[key] then return cache[key] end
  local label=B.label(button,compact)
  local shape,color,fg="key",light,ink
  if not keyboard then
    shape,color,fg="pad",slate,white
    if faces[button] then
      shape,color="face",faces[button]
      if button=="y" then fg=ink end
    elseif button:match("^dp") then shape,label="dpad",""
    elseif button=="leftaxis" or button=="rightaxis" then
      shape,label="stick",button=="leftaxis" and "L" or "R"
    elseif button:match("shoulder$") then shape="bumper"
    elseif button:match("^trigger") then shape,color="trigger",{.13,.46,.55}
    elseif button:match("stick$") then shape="face"
    elseif button:match("^[lr][45]$") or button:match("^paddle") then color={.42,.32,.63} end
  end
  if compact and button:match("^joy") then label=button:sub(4) end
  local tw=Font.measure(label,small)
  if symbols[button] then tw=(button=="left" or button=="right") and 5 or 3 end
  local width=math.max(11,tw+(compact and 4 or 6))
  if shape=="dpad" then width=11 elseif shape=="stick" then width=15 end
  if compact then width=math.min(16,width) end
  local icon={shape=shape,button=button,label=label,w=width,tw=tw,color=color,fg=fg}
  cache[key]=icon
  return icon
end
function I.action(id,keyboard,compact,context)
  return I.get(B.physical(id,keyboard,context),keyboard,compact)
end
local function rect(x,y,w,h,color,alpha)
  g.setColor(color[1],color[2],color[3],alpha)
  g.rectangle("fill",x,y,w,h)
end
local function dpad(x,y,button,alpha)
  rect(x+3,y,5,11,ink,alpha)
  rect(x,y+3,11,5,ink,alpha)
  rect(x+4,y+1,3,9,slate,alpha)
  rect(x+1,y+4,9,3,slate,alpha)
  if button=="dpleft" or button=="dphorizontal" then rect(x+1,y+4,3,3,gold,alpha) end
  if button=="dpright" or button=="dphorizontal" then rect(x+7,y+4,3,3,gold,alpha) end
  if button=="dpup" or button=="dpvertical" then rect(x+4,y+1,3,3,gold,alpha) end
  if button=="dpdown" or button=="dpvertical" then rect(x+4,y+7,3,3,gold,alpha) end
end
-- y is the top of an eleven-pixel icon. Center within an optional cell.
function I.draw(icon,x,y,cell,alpha)
  alpha=alpha or 1
  local w=icon.w
  if cell then x=x+math.floor((cell-w)/2) end
  local shape=icon.shape
  if not shape then Font.draw("--",x,y-2,small);return end
  if shape=="dpad" then
    dpad(x,y,icon.button,alpha)
  else
    if shape=="stick" then
      rect(x,y+8,15,3,ink,alpha)
      rect(x+1,y+8,13,2,slate,alpha)
      x,w,shape=x+2,11,"face"
    end
    local rows=shapes[shape]
    for i,inset in ipairs(rows) do
      rect(x+inset,y+i-1,w-2*inset,1,ink,alpha)
      if i>1 and i<#rows then
        local dx=math.max(inset+1,rows[i-1],rows[i+1])
        local color=icon.color
        if i==10 and shape=="key" then color=rim end
        rect(x+dx,y+i-1,w-2*dx,1,color,alpha)
      end
    end
    local c=icon.fg
    local symbol=symbols[icon.button]
    if symbol then
      local left=x+math.floor((w-icon.tw)/2)
      for row,bits in ipairs(symbol) do
        for col in bits:gmatch("()1") do rect(left+col-1,y+1+row,1,1,c,alpha) end
      end
    else
      local style={small=true,colors={fg={c[1],c[2],c[3],alpha},shadow=clear,bg=clear}}
      if icon.tw>w-1 then
        -- Keep three-digit button numbers inside the small move slots.
        g.push()
        g.translate(x+1,y-2)
        g.scale((w-2)/icon.tw,1)
        Font.draw(icon.label,0,0,style)
        g.pop()
      else
        Font.draw(icon.label,x+math.floor((w-icon.tw+1)/2),y-2,style)
      end
    end
  end
  g.setColor(1,1,1,1)
end
function I.width(parts)
  local w=0
  for _,part in ipairs(parts) do
    w=w+(type(part)=="string" and Font.measure(part,small) or part.w)
  end
  return w
end
function I.line(parts,x,y,cell,colors)
  if cell then x=x+math.floor((cell-I.width(parts))/2) end
  for _,part in ipairs(parts) do
    if type(part)=="string" then
      Font.draw(part,x,y,{small=true,colors=colors or Font.COLOR.NORMAL})
      x=x+Font.measure(part,small)
    else
      I.draw(part,x,y+2)
      x=x+part.w
    end
  end
end
return I
