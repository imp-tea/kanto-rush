local Window = require("src.ui.game3.window")
local Layout = require("kanto_menu_layout")
local Font = require("src.ui.game3.frlg_font")
local Audio = require("src.core.game3.audio")
local SE = require("src.core.game3.se_ids")
local Menu = {}
local modes = {"off", "three", "all"}
local labels = {"No", "Yes (3-stage)", "Yes (all)"}

function Menu.new()
  return {cursor = 1, skipIntro = false, mode = 1, shuffleWild = false, randomTrainers = false}
end

function Menu.update(menu, input)
  local function pressed(key) return input:wasPressed(key) end
  if pressed("b") then return "back" end
  if pressed("up") then menu.cursor = math.max(1, menu.cursor - 1)
  elseif pressed("down") then menu.cursor = math.min(5, menu.cursor + 1)
  elseif pressed("left") or pressed("right") or pressed("a") then
    Audio.playSe(SE.SE_SELECT)
    if menu.cursor == 1 then menu.skipIntro = not menu.skipIntro
    elseif menu.cursor == 2 then
      menu.mode = (menu.mode - 1 + (pressed("left") and -1 or 1)) % #modes + 1
    elseif menu.cursor == 3 then menu.shuffleWild = not menu.shuffleWild
    elseif menu.cursor == 4 then menu.randomTrainers = not menu.randomTrainers
    elseif pressed("a") then return modes[menu.mode] end
  end
end

function Menu.draw(menu)
  Layout.header("New Game")
  local function row(index, y, prompt, value)
    Layout.box(y, 1, menu.cursor == index)
    Window.printPx(prompt, 29, y - 3)
    if value then
      Layout.rightText("<" .. value .. ">", y - 2, {small = true, colors = Font.COLOR.BLUE})
    end
  end
  row(1, 31, "Skip Intro?", menu.skipIntro and "Yes" or "No")
  row(2, 57, "Randomize Starters?", labels[menu.mode])
  row(3, 83, "Shuffle wild encounters?", menu.shuffleWild and "Yes" or "No")
  row(4, 109, "Randomize trainer teams?", menu.randomTrainers and "Yes" or "No")
  row(5, 141, "Start Game")
end

return Menu
