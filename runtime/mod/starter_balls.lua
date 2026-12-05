local Space = require("src.core.game3.scripting.space")
local Text = require("src.core.game3.scripting.text_ir")
local Pokemon = require("src.core.game3.pokemon")

-- Each native ball script sets the player's and rival's species before
-- showing the portrait, granting the Pokémon and announcing Blue's pick.
local balls = {
  {script="g3:08169bab", prompt="g3:0818e272", species=1, rival=3},
  {script="g3:08169d78", prompt="g3:0818e207", species=7, rival=1},
  {script="g3:08169dae", prompt="g3:0818e194", species=4, rival=2},
}

local Flags = require("src.core.game3.scripting.flags")
local Runtime = require("src.core.game3.runtime")
local trainCommand = "kanto_field:train_starter"

return function(mod, loadout)
  local originalText = {}
  local function configure(event)
    local bundle = Space.ensureBundle(nil)
    local choices = event.save.modData and event.save.modData.kantoStarters
    for i, ball in ipairs(balls) do
      originalText[i] = originalText[i] or bundle.text[ball.prompt]
      local species = choices and choices[i] or ball.species
      local rival = choices and choices[ball.rival] or balls[ball.rival].species
      for _, op in ipairs(bundle.scripts[ball.script]) do
        if op.op == "setvar" and (op.var == 0x4002 or op.var == 0x4003) then
          op.value = op.var == 0x4002 and species or rival
          op[2] = op.value
        end
      end
      bundle.text[ball.prompt] = choices and
        Text.fromAscii("OAK: Will you choose\\n" .. Pokemon.name(species) .. "?") or originalText[i]
    end
  end
  -- The three balls share the same gift script. Train the actual recipient
  -- immediately after givemon, before the nickname prompt or first battle.
  mod.events:on("game.ready", function()
    local gift = assert(Space.ensureBundle(nil).scripts["g3:08169c74"])
    for i, op in ipairs(gift) do
      if op.op == "givemon" then
        if gift[i+1].op ~= trainCommand then table.insert(gift,i+1,{op=trainCommand}) end
        return
      end
    end
    error("Missing starter gift in Oak's lab")
  end)
  mod.commands:register(trainCommand,function()
    local session = Runtime.getSession()
    if session.modData.kantoStarters then
      loadout.trainStarter(session,assert(session.party[1]))
      session.modData.kantoStarterTrained = true
    end
  end)
  mod.events:on("save.loaded",function(event)
    local session = event.save
    local data = session.modData
    if not data or not data.kantoStarters or data.kantoStarterTrained then return end
    local vars = require("src.core.game3.constants.firered.vars").byName
    if Flags.getVar(session,nil,vars.VAR_MAP_SCENE_PALLET_TOWN_PROFESSOR_OAKS_LAB) < 3 then return end
    local species = data.kantoStarters[Flags.getVar(session,nil,vars.VAR_STARTER_MON)+1]
    local pallet = require("src.core.game3.constants.firered.region_map_sections").byName.MAPSEC_PALLET_TOWN
    require("src.core.game3.save_schema_firered").eachHeldMon(session,function(mon)
      if not data.kantoStarterTrained and mon.species==species and mon.level==5 and mon.metLevel==5
          and mon.metLocation==pallet and mon.otId==session.trainerId and not Pokemon.isEgg(mon) then
        loadout.trainStarter(session,mon)
        data.kantoStarterTrained = true
      end
    end)
  end)
  mod.events:on("save.created", configure)
  mod.events:on("save.loaded", configure)
end
