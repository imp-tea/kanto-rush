-- Each layout uses the same FireRed metatiles for rendering and collision.
local Layout = require("src.core.game3.layout_native")
local maps = {
  {name="Grassy Path", source="FR_ROUTE_1"},
  {name="Docks", source="FR_ROUTE_12"},
  {name="Cave", source="FR_MT_MOON_1F"},
  {name="Building Interior", source="FR_SILPH_CO_3F"},
}
local width, height = 36, 24
local function tile(layout, x, y)
  local border = x==0 or y==0 or x==width-1 or y==height-1
  if layout==1 then
    if border then return 30+x%2,7,0 end
    if (y==6 and x>=4 and x<=14) or (y==17 and x>=22 and x<=31) then return 135,163,0 end
    -- Line the sandy crossing with the route's native grass-to-path edges.
    local lane=x-17
    if math.abs(lane)<=2 or y>=10 and y<=12 then return 220,0,3 end
    if math.abs(lane)==3 then return lane<0 and 219 or 221,0,3 end
    if y==9 or y==13 then return y==9 and 212 or 228,0,3 end
    if (x+2*y)%13==0 then return 4,0,3 end
    if x%13<9 and y%9<7 then return 13,24,3 end
    return 8,0,3
  elseif layout==2 then
    if (x>=4 and x<=7 or x>=26 and x<=29) and y>=3 and y<=20 then return 764,0,3 end
    if (y>=10 and y<=13 or y>=4 and y<=6 and x<=19) and x>=4 and x<=29 then return 757,0,3 end
    return 299,41,1
  elseif layout==3 then
    if border or (x%11==4 and y%7==3) or (x%13==9 and y%11==7) then return 642,7,0 end
    return 641,43,3
  end
  local partition = (x==10 and (y<8 or y>11)) or (x==24 and (y<13 or y>16))
    or (y==7 and x>10 and x<24 and (x<16 or x>18))
    or (y==17 and x>10 and x<24 and (x<19 or x>21))
  if border or partition then return 824,7,0 end
  return 820,0,3
end

function maps.install(game, index)
  local id = "FR_COMBAT_LAB_"..index
  if not game.data.maps[id] then
    local source = assert(game.data.maps[maps[index].source])
    local cells = {}
    for y=0,height-1 do
      for x=0,width-1 do
        local mid,coll,elev = tile(index,x,y)
        cells[#cells+1] = {mid=mid,coll=coll,elev=elev}
      end
    end
    local pair = source.pair or source.midLayout.pair
    local layout = Layout.fromDecoded({width=width,height=height,cells=cells,borderMids={cells[1].mid}},id,pair)
    game.data.maps[id] = {id=id,name=maps[index].name,width=width,height=height,pair=pair,
      mapType=source.mapType,music=source.music,midLayout=layout,connections={},warps={},objects={}}
  end
  return {map=id,x=6,y=12,facing="right"}
end
return maps
