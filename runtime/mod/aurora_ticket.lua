local Space = require("src.core.game3.scripting.space")
local Text = require("src.core.game3.scripting.text_ir")
local Flags = require("src.core.game3.scripting.flags")
local Runtime = require("src.core.game3.runtime")
local Bag = require("src.core.game3.bag")
local flags = require("src.core.game3.constants.firered.flags").byName
local scene = require("src.core.game3.constants.firered.vars").byName.VAR_MAP_SCENE_ONE_ISLAND_POKEMON_CENTER_1F
local ticket = require("src.core.game3.constants.firered.items").byName.ITEM_AURORA_TICKET
local fanfare = require("src.core.game3.constants.firered.songs").byName.MUS_OBTAIN_KEY_ITEM
local reward = "kanto:aurora-ticket"

return function(mod)
  mod.events:on("game.ready", function()
    local bundle = Space.ensureBundle(nil)
    local scientist = assert(bundle.scripts["g3:0816a565"]) -- Pewter Museum, space exhibit
    if scientist[1].op == reward then return end
    table.insert(scientist, 1, {op=reward})
    local pages = {
      pass = "A sailor spotted a strange stone on BIRTH ISLAND. Bring me a RAINBOW PASS and I'll arrange passage from VERMILION.",
      full = "I have a ticket for our expedition, but your BAG is full. Come back when you have room!",
      gift = "CHAMPION! Our lookout saw a meteorite fall on BIRTH ISLAND. Will you investigate?\\pTake this AURORATICKET to the ferry in VERMILION CITY. I'd love to know what landed there!",
      directions = "Show your AURORATICKET at the VERMILION ferry. If the stone moves, watch where it goes!",
    }
    for name, text in pairs(pages) do
      local key = reward .. "-" .. name
      bundle.text[key] = Text.fromAscii(text)
      local script = {{op="lock"}, {op="faceplayer"}}
      if name == "gift" then script[#script+1] = {op="playfanfare", fanfare} end
      script[#script+1] = {op="loadword", dest=0, value=key}
      script[#script+1] = {op="callstd", std=4}
      if name == "gift" then script[#script+1] = {op="waitfanfare"} end
      script[#script+1] = {op="release"}
      script[#script+1] = {op="end"}
      bundle.scripts[key] = script
    end
  end)

  mod.commands:register(reward, function(ctx)
    local vm = ctx.runner
    local store = vm.store
    if not Flags.getFlag(store, vm.ctx, flags.FLAG_SYS_GAME_CLEAR) then return end
    if Flags.getVar(store, vm.ctx, scene) < 5 then return reward.."-pass" end
    local bag = Runtime.getSession().bag
    local owned = Bag.has(bag, ticket, 1)
    if not owned and Flags.getFlag(store, vm.ctx, flags.FLAG_RECEIVED_AURORA_TICKET) then
      return reward.."-directions"
    end
    if not owned and not Bag.add(bag, ticket, 1) then return reward.."-full" end
    Flags.setFlag(store, vm.ctx, flags.FLAG_RECEIVED_AURORA_TICKET, true)
    Flags.setFlag(store, vm.ctx, flags.FLAG_ENABLE_SHIP_BIRTH_ISLAND, true)
    return owned and reward.."-directions" or reward.."-gift"
  end)
end
