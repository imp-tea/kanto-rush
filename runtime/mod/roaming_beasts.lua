local Runtime = require("src.core.game3.runtime")
local Dex = require("src.core.game3.dex")
local Pokemon = require("src.core.game3.pokemon")
local Roamer = require("src.core.game3.roamer")

-- Cycle in National Dex order, entering at the beast Celio's script released.
local starterChoices = {1, 0, 2}
local function resumeHunt()
  local session = Runtime.getSession()
  local beast = session and session.roamer
  if not beast or beast.active then return end

  for index, starter in ipairs(starterChoices) do
    if beast.species == Roamer.speciesForStarter(starter) then
      if Dex.isCaught(session.dex, beast.species) then
        for offset = 1, #starterChoices - 1 do
          local nextStarter = starterChoices[(index + offset - 1) % #starterChoices + 1]
          if not Dex.isCaught(session.dex, Roamer.speciesForStarter(nextStarter)) then
            Roamer.init(session, nextStarter)
            return
          end
        end
      else
        -- Native FireRed retires the slot on a knockout or forced escape.
        -- Keep this individual's personality and IVs when reopening its hunt.
        Roamer.normalize(session)
        if beast.hp <= 0 then
          beast.hp = Pokemon.calcStats(beast.species, beast.level, beast.ivs, {}, beast.personality).maxHp
          beast.status = 0
        end
        beast.active = true
        if not beast.map then Roamer.moveToOtherSet(session) end
      end
      return
    end
  end
end

return function(mod)
  mod.events:on("battle.ended", resumeHunt)
  -- Also recover hunts already retired in a save made before this feature.
  mod.events:on("map.entered", resumeHunt)
end
