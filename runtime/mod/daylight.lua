local Moves = require("src.core.game3.field_moves")
local Window = require("src.ui.game3.window")
local g = love.graphics
local vignette
local source = [[
  extern vec2 viewScale;
  extern number strength;
  vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
    vec2 p = (2.0 * screen / love_ScreenSize.xy - 1.0) * viewScale;
    float corners = smoothstep(0.65, 2.0, dot(p, p));
    return vec4(color.rgb * (1.0 - strength * corners), 1.0);
  }
]]

return function(game, clock)
  -- Grade the world before dialogue, menus and the battle HUD. Preserve
  -- transparency on the separate upright sprite plane used by Tilt.
  function game.fieldLighting(session, map, w, h, actorsOnly)
    if not session or session.combatLab or not Moves.isOutdoors(map.mapType) then return end
    local night, warm = clock.light(session)
    if night == 0 then return end
    g.push("all")
    g.origin()
    g.setColorMask(true,true,true,false)
    local viewW,viewH = w,h
    if actorsOnly then w,h = g.getCanvas():getDimensions() end
    -- Fold the vignette into the existing multiply pass. Account for Tilt's
    -- padded sprite canvas so the shading aligns with the ground beneath it.
    vignette = vignette or g.newShader(source)
    vignette:send("viewScale",{w/viewW,h/viewH})
    vignette:send("strength",.18*night)
    g.setShader(vignette)
    g.setBlendMode("multiply","premultiplied")
    g.setColor(1-.60*night+.16*warm, 1-.49*night, 1-.22*night-.25*warm)
    g.rectangle("fill",0,0,w,h)
    if not actorsOnly then
      g.setShader()
      g.setBlendMode("add","premultiplied")
      g.setColor(.025*night+.11*warm, .035*night+.035*warm, .12*night)
      g.rectangle("fill",0,0,w,h)
    end
    g.pop()
  end

  -- Match the native Start panel and font, with a pixel sun or crescent.
  function game.drawStartClock(session)
    local day = clock.isDay(session)
    Window.stdFrame(Window.template(1,1,8,2))
    g.push("all")
    g.translate(15,15)
    if day then
      g.setColor(.85,.40,.06)
      for i=-1,1 do
        g.rectangle("fill",i*4,-5+math.abs(i),1,2)
        g.rectangle("fill",i*4,4-math.abs(i),1,2)
      end
      g.rectangle("fill",-5,0,11,1)
      g.rectangle("fill",-2,-2,5,5)
      g.setColor(1,.78,.13)
      g.rectangle("fill",-2,-1,5,3)
      g.rectangle("fill",-1,-2,3,5)
    else
      g.setColor(.22,.31,.63)
      for y=-5,5 do
        local edge = math.floor(math.sqrt(28-y*y))
        local cut = 3-math.floor(math.sqrt(math.max(0,23-(y+2)^2)))
        local right = y>=3 and edge or math.min(cut,edge)
        g.rectangle("fill",-edge,y,right+edge+1,1)
      end
      g.setColor(.95,.64,.12)
      g.rectangle("fill",4,-5,1,3)
      g.rectangle("fill",3,-4,3,1)
    end
    g.pop()
    Window.printPx(clock.label(session),25,8)
  end
end
