local M = {}
function M.draw(width, height)
  local g = love.graphics
  g.push("all")
  local font = g.getFont()
  local line = "Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC"
  local url = "https://github.com/bryanthaboi/gen1recomp"
  local scale = math.min(1, (width - 4) / font:getWidth(line))
  local h = font:getHeight() * scale
  g.setColor(0, 0, 0, .84)
  g.rectangle("fill", 0, height - 2*h - 2, width, 2*h + 2)
  g.setColor(1, 1, 1, 1)
  for i, text in ipairs({line, url}) do
    g.print(text, (width - font:getWidth(text)*scale)/2, height - (3-i)*h - 1, 0, scale, scale)
  end
  g.pop()
end
return M
