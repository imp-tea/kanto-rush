local Space = require("src.core.game3.scripting.space")
local Text = require("src.core.game3.scripting.text_ir")
local flags = require("src.core.game3.constants.firered.flags").byName
local ticket = require("src.core.game3.constants.firered.items").byName.ITEM_MYSTIC_TICKET
local fanfare = require("src.core.game3.constants.firered.songs").byName.MUS_OBTAIN_KEY_ITEM
local reward = "kanto:mystic-ticket"
local result = 0x800D

return function(mod)
  mod.events:on("game.ready", function()
    local bundle = Space.ensureBundle(nil)
    if bundle.scripts[reward] then return end
    -- Both talking to the sailor and stepping onto the pier reach this Rainbow Pass menu.
    -- Insert after the Quest Log playback guard, before the native ticket check.
    local boarding = assert(bundle.scripts["g3:081669bb"])
    local insertAt
    for index, row in ipairs(boarding) do
      if row.op == "call" and row.target == "g3:08166958" then insertAt = index; break end
    end
    table.insert(boarding, assert(insertAt, "Missing Vermilion ferry ticket check"), {op="call", target=reward})

    bundle.text[reward] = Text.fromAscii("Ahoy, CHAMPION! Word from ONE ISLAND is you helped CELIO.\\pThe captain set aside this MYSTICTICKET for you. It'll take you to NAVEL ROCK!\\pA scientist at PEWTER MUSEUM is looking for someone to investigate another island, too.")
    bundle.text[reward.."-full"] = Text.fromAscii("The captain has a MYSTICTICKET for you, CHAMPION! Make room in your BAG and come back.")
    bundle.scripts[reward] = {
      {op="checkflag", flag=flags.FLAG_SYS_GAME_CLEAR},
      {op="goto_if", cond=0, target=reward.."-done"},
      {op="checkitem", item=ticket, quantity=1},
      {op="compare_var_to_value", var=result, value=1},
      {op="goto_if", cond=1, target=reward.."-enable"},
      {op="checkflag", flag=flags.FLAG_RECEIVED_MYSTIC_TICKET},
      {op="goto_if", cond=1, target=reward.."-done"},
      {op="additem", item=ticket, quantity=1},
      {op="compare_var_to_value", var=result, value=0},
      {op="goto_if", cond=1, target=reward.."-full"},
      {op="playfanfare", fanfare},
      {op="loadword", dest=0, value=reward}, {op="callstd", std=4}, {op="waitfanfare"},
      {op="goto", target=reward.."-enable"},
    }
    bundle.scripts[reward.."-enable"] = {
      {op="setflag", flag=flags.FLAG_RECEIVED_MYSTIC_TICKET},
      {op="setflag", flag=flags.FLAG_ENABLE_SHIP_NAVEL_ROCK},
      {op="return"},
    }
    bundle.scripts[reward.."-full"] = {
      {op="loadword", dest=0, value=reward.."-full"}, {op="callstd", std=4}, {op="return"},
    }
    bundle.scripts[reward.."-done"] = {{op="return"}}
  end)
end
