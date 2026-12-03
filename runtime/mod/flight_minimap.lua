local Collision = require("src.core.game3.collision")
local GameViewport = require("src.render.GameViewport")
local g = love.graphics
local Chart = {}

-- Muted backdrop with lighter routes and violet squares for settlements.
local colors = {
  outside={.15,.23,.26}, water={.29,.52,.59}, meadow={.46,.64,.47},
  woods={.31,.51,.39}, rock={.58,.58,.48}, route={.77,.81,.56},
  seaRoute={.49,.72,.74}, town={.83,.72,.48},
}

local function isSettlement(def)
  -- The imported kind defaults to "town" for some routes. The FireRed
  -- header distinguishes towns (1), cities (2) and routes (3).
  return def.mapType==1 or def.mapType==2
end

local function terrainAt(area,region,start,x,y)
  for _,p in ipairs(area.maps) do
    local cx,cy = x-p.ox,y-p.oy
    if cx>=0 and cy>=0 and cx<p.w and cy<p.h then
      if Collision.isWaterOn(p.def,cx,cy) then return colors.seaRoute end
      if isSettlement(p.def) then return colors.town end
      return colors.route
    end
  end
  local mid
  if start then mid=region:sample(x+start.x,y+start.y) end
  if not mid then return colors.outside end
  if mid>=288 and mid<=292 or mid>=296 and mid<=300 or mid==304 or mid==305 then return colors.water end
  if mid==14 or mid==15 or mid>=20 and mid<=23 or mid>=28 and mid<=31 or mid>=36 and mid<=39 then return colors.woods end
  if mid>=104 and mid<=122 then return colors.rock end
  return colors.meadow
end

-- Flight and map samples share tile coordinates relative to the takeoff map.
local function project(chart,x,y)
  local px = math.floor((x-chart.left)*chart.sx)
  local py = math.floor((y-chart.top)*chart.sy)
  return math.max(0,math.min(chart.w-1,px)),math.max(0,math.min(chart.h-1,py))
end

function Chart.build(area,region,mapId,allowed)
  local spanX,spanY = area.right-area.left,area.bottom-area.top
  local scale = 72/math.max(spanX,spanY)
  local w,h = math.max(1,math.floor(spanX*scale+.5)),math.max(1,math.floor(spanY*scale+.5))
  local chart = {w=w,h=h,left=area.left,top=area.top,sx=w/spanX,sy=h/spanY}
  local pixels = love.image.newImageData(w,h)
  local start = region.origins[mapId]
  local quotaCache={} -- progress is stable while rasterizing this flight chart
  for py=0,h-1 do for px=0,w-1 do
    -- Average four terrain samples so narrow routes and coastlines survive reduction.
    local red,green,blue = 0,0,0
    for dy=.25,.75,.5 do for dx=.25,.75,.5 do
      local x = area.left+math.floor((px+dx)/chart.sx)
      local y = area.top+math.floor((py+dy)/chart.sy)
      local c = terrainAt(area,region,start,x,y)
      if allowed(area,x,y,quotaCache) then
        red,green,blue = red+c[1],green+c[2],blue+c[3]
      else
        local shade=.38*(.30*c[1]+.59*c[2]+.11*c[3])
        red,green,blue = red+shade,green+shade,blue+shade
      end
    end end
    pixels:setPixel(px,py,red/4,green/4,blue/4,1)
  end end
  for _,p in ipairs(area.maps) do
    if isSettlement(p.def) then
      local cx,cy=p.ox+p.w/2,p.oy+p.h/2
      local open=allowed(area,math.floor(cx),math.floor(cy),quotaCache)
      local x,y = project(chart,cx,cy)
      for dy=-1,1 do for dx=-1,1 do
        local px,py = x+dx,y+dy
        if px>=0 and py>=0 and px<w and py<h then
          if open then pixels:setPixel(px,py,.38,.19,.57,1) else pixels:setPixel(px,py,.16,.16,.16,1) end
        end
      end end
      if open then pixels:setPixel(x,y,.84,.67,1,1) else pixels:setPixel(x,y,.43,.43,.43,1) end
    end
  end
  chart.image = g.newImage(pixels)
  chart.image:setFilter("nearest","nearest")
  pixels:release()
  return chart
end

function Chart.draw(chart,x,y,viewport)
  local pw,ph = GameViewport.pixelDimensions()
  local scale = math.min(pw/320,ph/200)
  if scale>=1 then scale=math.floor(scale) end
  local left,top = math.floor(pw/scale)-chart.w-7,7
  g.push("all")
  g.origin()
  g.scale(scale*viewport.width/pw,scale*viewport.height/ph)
  g.setColor(.10,.17,.18,.94)
  g.rectangle("fill",left-2,top-2,chart.w+4,chart.h+4)
  g.setColor(.83,.85,.70,1)
  g.rectangle("fill",left-1,top-1,chart.w+2,chart.h+2)
  g.setColor(1,1,1,1)
  g.draw(chart.image,left,top)
  local px,py = project(chart,x,y)
  px,py = left+px,top+py
  g.setColor(.19,.15,.19,1)
  g.rectangle("fill",px-2,py-1,5,3)
  g.rectangle("fill",px-1,py-2,3,5)
  g.setColor(1,.98,.87,1)
  g.rectangle("fill",px-1,py-1,3,3)
  g.setColor(.85,.19,.19,1)
  g.rectangle("fill",px,py,1,1)
  g.pop()
end

return Chart
