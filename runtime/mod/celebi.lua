-- The western Berry Forest sign doubles as the meeting place after Celio's quest.
local Space = require("src.core.game3.scripting.space")
local Text = require("src.core.game3.scripting.text_ir")
local Runtime = require("src.core.game3.runtime")
local Flags = require("src.core.game3.scripting.flags")
local flags = require("src.core.game3.constants.firered.flags").byName
local Dex = require("src.core.game3.dex")
local command = "kanto_field:forest_celebi"

return function(mod)
  mod.events:on("game.ready", function()
    local bundle = Space.ensureBundle(nil)
    -- Existing trainers may already own the AuroraTicket.
    bundle.scripts["g3:08165271"] = {{op="end"}} -- Birth Island triangle
    local sign = assert(bundle.scripts["g3:08163d31"])
    if sign[1].op ~= command then table.insert(sign, 1, {op=command}) end
    bundle.text[command] = Text.fromAscii("A tiny green POKéMON is watching from the trees. Approach it?")
    bundle.scripts[command] = {
      {op="lockall"}, {op="loadword",dest=0,value=command}, {op="callstd",std=5},
      {op="compare_var_to_value",var=0x800D,value=0}, {op="goto_if",cond=1,target=command.."-done"},
      {op="closemessage"}, {op="setwildbattle",species=251,level=50,item=0}, {op="dowildbattle"},
      {op="releaseall"}, {op="end"},
    }
    bundle.scripts[command.."-done"] = {{op="releaseall"},{op="end"}}
  end)
  mod.commands:register(command,function(ctx)
    local session = Runtime.getSession()
    if Flags.getFlag(ctx.runner.store,ctx.runner.ctx,flags.FLAG_RESCUED_LOSTELLE)
      and Flags.getFlag(ctx.runner.store,ctx.runner.ctx,flags.FLAG_SYS_CAN_LINK_WITH_RS)
      and not Dex.isCaught(session.dex,251) then return command end
  end)
end
