local Pokemon = require("src.core.game3.pokemon")
local Starters = {}

-- Store FireRed species IDs. National Dex order excludes alternate forms and
-- the unused internal IDs between Johto and Hoenn.
function Starters.pool(mode)
  local evolved = {}
  for dex = 1, 386 do
    for _, evolution in ipairs(Pokemon.evolutions(Pokemon.speciesFromNational(dex))) do
      evolved[evolution.target] = true
    end
  end
  local pool = {}
  for dex = 1, 386 do
    local species = Pokemon.speciesFromNational(dex)
    if not evolved[species] then
      local eligible = mode == "all"
      for _, evolution in ipairs(Pokemon.evolutions(species)) do
        if #Pokemon.evolutions(evolution.target) > 0 then eligible = true end
      end
      if eligible then pool[#pool + 1] = species end
    end
  end
  return pool
end

function Starters.roll(mode)
  if mode ~= "three" and mode ~= "all" then return nil end
  local pool = Starters.pool(mode)
  local balls = {}
  for i = 1, 3 do balls[i] = table.remove(pool, love.math.random(#pool)) end
  return balls
end

-- Blue keeps his ball and advances along its first ROM evolution branch
-- whenever his original starter advances a stage in the trainer roster.
function Starters.rival(balls, original)
  local ball = original <= 3 and 1 or original <= 6 and 3 or 2
  local species = balls[ball]
  for _ = 1, (original - 1) % 3 do
    local evolution = Pokemon.evolutions(species)[1]
    if not evolution then break end
    species = evolution.target
  end
  return species
end

return Starters
