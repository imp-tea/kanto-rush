-- Shared FireRed title-menu geometry, in the 240 x 160 game canvas.
local Window = require("src.ui.game3.window")
local Font = require("src.ui.game3.frlg_font")
local Layout = {}
local right = 222

function Layout.rightText(text, y, options)
  Window.printPx(text, right - Font.measure(text, options), y, options)
end

function Layout.header(title, count)
  love.graphics.clear(139 / 255, 148 / 255, 1, 1)
  love.graphics.setColor(54 / 255, 68 / 255, 120 / 255, 1)
  love.graphics.rectangle("fill", 0, 0, 240, 21)
  love.graphics.setColor(1, 1, 1, 1)
  local options = {colors = Font.COLOR.WHITE}
  Window.printPx(title, 16, 3, options)
  if count then Layout.rightText(count, 3, options) end
end

function Layout.box(y, height, selected)
  Window.stdFrame(Window.template(2, y / 8, 26, height))
  if selected then Window.cursorPx(17, y + (height == 1 and -3 or 1), {colors = Font.COLOR.BLUE}) end
end

return Layout
