-- Flight coordinates are continuous tile centers, relative to the takeoff map.
-- Ground scripts and the save keep their real position until touchdown.
local Map = require("src.core.game3.map")
local Field = require("src.core.game3.field")
local View = require("src.core.game3.field_view")
local Collision = require("src.core.game3.collision")
local Player = require("src.core.game3.player")
local Stack = require("src.ui.game3.stack")
local g = love.graphics
local speed = 19
local barrelStrength = .075 -- extra sampling distance at a viewport corner
local layerId = "kanto_field_flight"

local function flightArea(game)
  local region = game.fieldBackdrop
  local start = region.origins[Map.current]
  local def = Map.currentDef()
  local l = def.midLayout
  local left, top, right, bottom = 0, 0, l.trueWidth or l.width, l.trueHeight or l.height
  local maps
  if start then
    left, top = -start.x, -start.y
    right, bottom = region.width + left, region.height + top
    maps = region:neighbors(Map.current, region.width, region.height)
  else
    -- The Sevii groups have their own connected layouts and no mainland backdrop.
    maps = Map.computeWorld(game.data.maps, Map.current, math.huge, nil, nil,
      function(id, map) Map.ensureMidLayout(game, id, map) end)
  end
  if Map.current ~= "FR_SAFFRON_CITY_CONNECTION" then
    table.insert(maps, 1, {id=Map.current, def=def, ox=0, oy=0})
  end
  for _, p in ipairs(maps) do
    l = p.def.midLayout
    p.w, p.h = l.trueWidth or l.width, l.trueHeight or l.height
    left, top = math.min(left, p.ox), math.min(top, p.oy)
    right, bottom = math.max(right, p.ox+p.w), math.max(bottom, p.oy+p.h)
  end
  return {maps=maps, left=left, top=top, right=right, bottom=bottom,
    reach=math.max(right-left, bottom-top)}
end

local function landingAt(game, flight)
  local cx, cy = math.floor(flight.x), math.floor(flight.y)
  local origin = flight.area.maps[1]
  local atOrigin = origin.id==Map.current and cx==Player.cellX and cy==Player.cellY
  local p = flight.access.landingMap(flight.area,cx,cy)
  -- At the takeoff tile keep the original map even at a shared map edge.
  if atOrigin then p=origin end
  if not p or not flight.access.allowed(flight.area,cx,cy) then return end
  local x,y=cx-p.ox,cy-p.oy
  if Collision.canLandOn(game,p.id,p.def,x,y) then
    return {map=p.id,x=x,y=y,cx=cx+.5,cy=cy+.5}
  end
end

local function hideTravelers(actors)
  for i=#actors,1,-1 do
    if actors[i].kind=="player" or actors[i].kind=="follower" then table.remove(actors,i) end
  end
end

local function steering(input)
  local stick = input.stickAxis
  local bindings = input.effectiveStickBindings
  if stick and bindings and bindings.leftstick_right=="right" and bindings.leftstick_left=="left"
      and bindings.leftstick_up=="up" and bindings.leftstick_down=="down" then
    local magnitude = math.sqrt(stick.x*stick.x+stick.y*stick.y)
    if magnitude>.22 then
      local throttle = math.min(1,(magnitude-.22)/.78)
      return stick.x/magnitude*throttle,stick.y/magnitude*throttle
    end
  end
  local dx = (input:isDown("right") and 1 or 0)-(input:isDown("left") and 1 or 0)
  local dy = (input:isDown("down") and 1 or 0)-(input:isDown("up") and 1 or 0)
  if dx~=0 and dy~=0 then return dx/math.sqrt(2),dy/math.sqrt(2) end
  return dx,dy
end

-- Test each crossed tile even on a slow frame. Resolve axes independently
-- so diagonal steering slides along a locked boundary.
local function cruise(f,dx,dy)
  local x = math.max(f.area.left+.5,math.min(f.area.right-.5,f.x+dx))
  local y = math.max(f.area.top+.5,math.min(f.area.bottom-.5,f.y+dy))
  local steps = math.ceil(math.max(math.abs(x-f.x),math.abs(y-f.y))*2)
  if steps==0 then f.atBoundary=false; return end
  dx,dy = (x-f.x)/steps,(y-f.y)/steps
  local blocked = false
  local function canMove(tx,ty)
    local cx,cy = math.floor(tx),math.floor(ty)
    return (cx==math.floor(f.x) and cy==math.floor(f.y)) or f.access.allowed(f.area,cx,cy)
  end
  for _=1,steps do
    if canMove(f.x+dx,f.y) then f.x=f.x+dx else blocked=true end
    if canMove(f.x,f.y+dy) then f.y=f.y+dy else blocked=true end
  end
  if blocked and not f.atBoundary then
    f.notice,f.deniedAt="Can't fly there yet!",f.age
  end
  f.atBoundary=blocked
end

local shader
local function drawFlight(game, f, width, height)
  -- Sample extra terrain around the viewport so curved edges never smear.
  local padX, padY = math.ceil(width*barrelStrength/2)+1, math.ceil(height*barrelStrength/2)+1
  local w, h = width+2*padX, height+2*padY
  if not f.ground or f.ground:getWidth()~=w or f.ground:getHeight()~=h then
    if f.ground then f.ground:release() end
    f.ground = g.newCanvas(w,h,{dpiscale=1})
    f.ground:setFilter("linear","linear")
  end
  local a = f.height*f.height*(3-2*f.height)
  local cameraX, cameraY = f.x*16-w/2, f.y*16-h/2
  g.push("all")
  g.setCanvas(f.ground)
  g.origin()
  g.clear(0,0,0,1)
  View.draw(game,w,h,{cameraX=math.floor(cameraX),cameraY=math.floor(cameraY),worldReach=f.area.reach,collectActors=hideTravelers})
  g.pop()

  if not shader then
    shader = g.newShader([[
      extern number altitude;
      extern number strength;
      extern vec2 radialUnits;
      extern vec2 sourceSize;
      extern vec2 cameraFraction;
      vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec2 offset = uv - vec2(0.5);
        vec2 radial = offset * radialUnits;
        vec2 pos = (uv + offset * dot(radial, radial) * strength * altitude) * sourceSize + cameraFraction;
        // Blend adjacent texels only where a display pixel straddles their edge.
        vec2 span = clamp(fwidth(pos), vec2(0.0001), vec2(1.0));
        vec2 part = fract(pos);
        vec2 shift = min(part / span - 0.5, 0.0) + max((part - 1.0) / span + 0.5, 0.0);
        vec4 ground = Texel(tex, (floor(pos) + 0.5 + shift) / sourceSize);
        number grey = dot(ground.rgb, vec3(0.299, 0.587, 0.114));
        vec3 mist = mix(ground.rgb, vec3(grey), 0.13 * altitude);
        return vec4(mix(mist, vec3(1.0), 0.055 * altitude * sign(grey)), ground.a) * color;
      }
    ]])
  end
  g.push("all")
  g.setColor(1,1,1,1)
  g.setShader(shader)
  shader:send("altitude",a)
  shader:send("strength",barrelStrength)
  local radius = math.sqrt(width*width+height*height)/2
  shader:send("radialUnits",{w/radius,h/radius})
  shader:send("sourceSize",{w,h})
  shader:send("cameraFraction",{cameraX-math.floor(cameraX),cameraY-math.floor(cameraY)})
  local x,y = math.floor(width/2), math.floor(height/2)
  g.draw(f.ground,-padX,-padY)
  g.setShader()
  g.setColor(.11,.16,.20,.31)
  g.ellipse("fill",x,y,5+a*2,2+a)
  g.pop()
end

local function loadFlyer(assets)
  local image = assets:image("assets/pidgey-shadow-flight.png")
  image:setFilter("nearest","nearest")
  local frames = {}
  for col, heading in ipairs({"down","downright","right","upright","up","upleft","left","downleft"}) do
    local x = (col-1)*32
    frames[heading] = {
      g.newQuad(x,0,32,32,image:getDimensions()),
      g.newQuad(x,32,32,32,image:getDimensions()),
    }
  end
  return {image=image, frames=frames}
end

local function drawFlyer(f, sprite, width, height, drawPopup)
  local a = f.height*f.height*(3-2*f.height)
  local x,y = math.floor(width/2), math.floor(height/2)
  local lift = math.floor(18*a + 1.5*a*math.sin(f.age*7))
  g.setColor(1,1,1,1)
  local wing = f.age % .27 < .13 and 1 or 2
  local top = y-23-lift
  g.draw(sprite.image,sprite.frames[f.heading][wing],x-16,top)
  if f.deniedAt then
    local age = f.age-f.deniedAt
    if age<1 then drawPopup(f.notice,x,top-10-18*age,age) end
  end
end

return function(game, assets, minimap, drawPopup, access)
  local flyer
  local function canTakeOff(area)
    access.takeoff(Map.current,Player.cellX,Player.cellY)
    return access.allowed(area or flightArea(game),Player.cellX,Player.cellY)
  end
  return function(mon)
    if Stack.has(layerId) then return end
    if require("src.core.game3.safari").isActive(game.session) then
      require("src.ui.game3.message").show("You can fly after your Safari Game.")
      return
    end
    local area=flightArea(game)
    if not canTakeOff(area) then
      require("src.ui.game3.message").show(require("src.core.game3.field_moves").TEXT.CANT_USE_HERE)
      return
    end
    flyer = flyer or loadFlyer(assets)
    local f = {area=area, access=access, x=Player.cellX+.5, y=Player.cellY+.5,
      facing=Player.facing, heading=Player.facing, age=0, height=0, phase="takeoff"}
    f.chart = minimap.build(f.area,game.fieldBackdrop,Map.current,access.allowed)
    f.drawMinimap = function(viewport) minimap.draw(f.chart,f.x,f.y,viewport) end
    local function drawGround(_,w,h) drawFlight(game,f,w,h) end
    local function drawAbove(w,h) drawFlyer(f,flyer,w,h,drawPopup) end
    f.fieldViewOptions = function() return {windowResolution=true,drawWorld=drawGround,drawAboveWorld=drawAbove} end
    f.attemptLanding = function()
      if f.phase~="cruise" then return end
      local dest = landingAt(game,f)
      if dest then
        f.dest, f.phase, f.deniedAt = dest, "landing", nil
        f.fromX, f.fromY = f.x, f.y
      else
        f.notice,f.deniedAt = "Can't land here!",f.age
      end
    end
    f.handleInput = function(input)
      if input:wasPressed("a") then f.attemptLanding() end
    end
    f.update = function(dt)
      f.age = f.age+dt
      if f.phase=="takeoff" then
        f.height = math.min(1,f.height+dt/.55)
        if f.height==1 then f.phase="cruise" end
      elseif f.phase=="landing" then
        f.height = math.max(0,f.height-dt/.40)
        f.x = f.dest.cx+(f.fromX-f.dest.cx)*f.height
        f.y = f.dest.cy+(f.fromY-f.dest.cy)*f.height
        if f.height==0 then
          local dest = landingAt(game,f)
          if not dest then
            f.phase, f.notice, f.deniedAt = "takeoff", "Can't land here!", f.age
            return
          end
          Stack.pop(layerId)
          f.chart.image:release()
          if f.ground then f.ground:release(); f.ground=nil end
          Field.landFlight(mon,dest,f.facing)
        end
      else
        local dx,dy = steering(game.input)
        cruise(f,dx*speed*dt,dy*speed*dt)
        if dx~=0 or dy~=0 then
          local horizontal = dx>0 and "right" or "left"
          local vertical = dy>0 and "down" or "up"
          f.facing = math.abs(dx)>math.abs(dy) and horizontal or vertical
          f.heading = f.facing
          if math.min(math.abs(dx),math.abs(dy))>.4143*math.max(math.abs(dx),math.abs(dy)) then
            f.heading = vertical..horizontal
          end
        end
      end
    end
    require("src.core.game3.audio").playSe("SE_M_FLY")
    Stack.push(layerId,f,{isMenu=true})
    return true
  end, canTakeOff
end
