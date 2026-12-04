local Font = require("src.ui.game3.frlg_font")
local style = {small = true, colors = Font.COLOR.WHITE}
local M = {}

function M.draw(width, height, elapsed)
  local function centered(text, y)
    local x = math.floor((width - Font.measure(text, style)) / 2)
    Font.draw(text, x, y, style)
  end

  local g = love.graphics
  g.push("all")
  local middle = math.floor(height / 2)
  centered("Based on the Pokemon Gen 1 Recompilation", middle - 25)
  centered("Project by BOIS CLUB GAMES, LLC", middle - 12)
  centered("(https://github.com/bryanthaboi/gen1recomp)", middle + 7)
  centered("Click or press Start to continue", height - 22)
  g.setColor(0, 0, 0, math.max(0, 1 - elapsed / 0.3))
  g.rectangle("fill", 0, 0, width, height)
  g.pop()
end

return M
