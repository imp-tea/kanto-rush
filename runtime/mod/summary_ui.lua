-- All coordinates are on the native 240 x 160 menu surface.
local Font=require("src.ui.game3.frlg_font")
local Window=require("src.ui.game3.window")
local g=love.graphics
local small={small=true}
local UI={blue=Font.COLOR.BLUE, white=Font.COLOR.WHITE, red=Font.COLOR.FEMALE_NPC}

function UI.text(value,x,y,color,normal)
  Font.draw(value,x,y,{small=not normal,colors=color or Font.COLOR.NORMAL})
end

function UI.right(value,x,y,color)
  UI.text(value,x-Font.measure(value,small),y,color)
end

function UI.center(value,x,y,w,color)
  UI.text(value,x+math.floor((w-Font.measure(value,small))/2),y,color)
end

function UI.wrap(value,width)
  local rows={}
  for line in Font.wrap(value,width,small):gmatch("[^\n]+") do rows[#rows+1]=line end
  return rows
end

function UI.fill(x,y,w,h,r,gc,b)
  g.setColor(r/255,gc/255,b/255)
  g.rectangle("fill",x,y,w,h)
  g.setColor(1,1,1)
end

function UI.frame(x,y,w,h)
  Window.stdFrame(Window.template(x,y,w,h))
end

return UI
