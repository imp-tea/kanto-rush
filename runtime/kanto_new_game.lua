local Window = require("src.ui.game3.window")
local Audio = require("src.core.game3.audio")
local SE = require("src.core.game3.se_ids")
local Menu = {}
local modes = {"off", "three", "all"}
local labels = {"No", "Yes (3-stage)", "Yes (all)"}

function Menu.new()
  return {cursor = 1, skipIntro = false, mode = 1}
end

function Menu.update(menu, input)
  local function pressed(key) return input:wasPressed(key) end
  if pressed("b") then return "back" end
  if pressed("up") then menu.cursor = math.max(1, menu.cursor - 1)
  elseif pressed("down") then menu.cursor = math.min(3, menu.cursor + 1)
  elseif pressed("left") or pressed("right") or pressed("a") then
    Audio.playSe(SE.SE_SELECT)
    if menu.cursor == 1 then menu.skipIntro = not menu.skipIntro
    elseif menu.cursor == 2 then
      menu.mode = (menu.mode - 1 + (pressed("left") and -1 or 1)) % #modes + 1
    elseif pressed("a") then return modes[menu.mode] end
  end
end

function Menu.draw(menu)
  love.graphics.clear(139 / 255, 148 / 255, 1, 1)
  Window.userFrame(Window.template(2, 1, 26, 18), 0)
  Window.printPx("New Game", 20, 10)
  Window.printPx("Skip Intro", 34, 39)
  Window.printPx(menu.skipIntro and "Yes" or "No", 44, 55)
  Window.printPx("Randomize Starter Pokémon", 34, 80)
  Window.printPx(labels[menu.mode], 44, 96)
  Window.printPx("Start Game", 34, 128)
  Window.cursorPx(20, ({39, 80, 128})[menu.cursor])
end

return Menu
