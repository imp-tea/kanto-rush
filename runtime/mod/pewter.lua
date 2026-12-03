-- Build a wider room from FireRed's own metatiles before the first map bind.
-- Each sample carries its collision and elevation as well as its artwork.
local Layout=require("src.core.game3.layout_native")
return function(game)
  local def=game.data.maps.FR_PEWTER_CITY_GYM
  local old=def.midLayout
  if old.trueWidth~=13 or old.trueHeight~=16 then return end
  local width=23
  local function sample(x,y)
    -- Extend the east side. The street warps, signs and three NPCs keep
    -- their original coordinates, including when continuing an older save.
    if x==0 or x==width-1 then return old:cellAt(x==0 and 0 or 12,y) end
    if y<=3 then
      if x<=8 then return old:cellAt(x,y) end
      return old:cellAt(x>=width-3 and x-width+13 or 9,y)
    end
    if y>=12 then
      if x<=9 then return old:cellAt(x,y) end
      return old:cellAt(x==width-2 and 11 or 10,y)
    end
    if x==1 then return old:cellAt(1,y) end
    if x==width-2 then return old:cellAt(11,y) end
    -- Two stone starting circles sit flush with the sandstone court.
    local px,py=x-5,y-5
    if x>=14 then px,py=x-15,y-8 end
    if px>=0 and px<3 and py>=0 and py<2 then return old:cellAt(5+px,5+py) end
    if y==11 or y==4 and (x<4 or x>18) then return old:cellAt(10,14) end
    if x==11 and y>=5 and y<=10 then return old:cellAt(1,6) end
    return old:cellAt(3,4)
  end
  local cells={}
  for y=0,old.trueHeight-1 do
    for x=0,width-1 do cells[#cells+1]=sample(x,y) end
  end
  def.width=width
  def.midLayout=Layout.fromDecoded({width=width,height=old.trueHeight,cells=cells,
    borderWidth=old.borderWidth,borderHeight=old.borderHeight,borderMids=old.borderMids},old.mapId,old.pair)
end
