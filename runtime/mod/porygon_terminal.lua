-- A repeatable sign interaction using FireRed's Bag, yes/no and wild battle scripts.
local Text = require("src.core.game3.scripting.text_ir")
local stone = require("src.core.game3.constants.firered.items").byName.ITEM_THUNDER_STONE
local terminal = "kanto:porygon-terminal"
local result = 0x800D

return function(map, bundle)
  local events = bundle.events.FR_POWER_PLANT.bgEvents
  map.bgEvents = events
  for _, event in ipairs(events) do
    if event.scriptKey == terminal then return end
  end
  -- The blinking panel on the west wall. Its control tile faces south.
  events[#events+1] = {x=1, y=21, elevation=3, kind=1, scriptKey=terminal}
  bundle.text[terminal.."-empty"] = Text.fromAscii("The terminal flickers. A polygon flashes on the screen.\\pThe backup power slot is empty. It takes a THUNDERSTONE.")
  bundle.text[terminal.."-ask"] = Text.fromAscii("A PORYGON flickers on the screen!\\pUse up one THUNDERSTONE to power the terminal?")
  bundle.text[terminal.."-unready"] = Text.fromAscii("Bring a POKéMON that can battle before switching the power on.")
  bundle.scripts[terminal] = {
    {op="lockall"},
    {op="checkitem", item=stone, quantity=1},
    {op="compare_var_to_value", var=result, value=0},
    {op="goto_if", cond=1, target=terminal.."-empty"},
    -- Count healthy non-eggs in all six slots (exclude an out-of-party index).
    {op="setvar", var=0x8004, value=6},
    {op="specialvar", result, 0x85},
    {op="compare_var_to_value", var=result, value=0},
    {op="goto_if", cond=1, target=terminal.."-unready"},
    {op="loadword", dest=0, value=terminal.."-ask"}, {op="callstd", std=5},
    {op="compare_var_to_value", var=result, value=0},
    {op="goto_if", cond=1, target=terminal.."-done"},
    {op="removeitem", item=stone, quantity=1},
    {op="compare_var_to_value", var=result, value=0},
    {op="goto_if", cond=1, target=terminal.."-empty"},
    {op="closemessage"},
    {op="setwildbattle", species=137, level=32, item=0}, {op="dowildbattle"},
    {op="goto", target=terminal.."-done"},
  }
  bundle.scripts[terminal.."-done"] = {{op="releaseall"}, {op="end"}}
  for _, ending in ipairs({"-empty", "-unready"}) do
    bundle.scripts[terminal..ending] = {
      {op="loadword", dest=0, value=terminal..ending}, {op="callstd", std=4},
      {op="goto", target=terminal.."-done"},
    }
  end
end
