-- Extend the imported FireRed fossil scripts at their existing dialogue branches.
local Space=require("src.core.game3.scripting.space")
local Flags=require("src.core.game3.scripting.flags")
local Runtime=require("src.core.game3.runtime")
local Bag=require("src.core.game3.bag")
local Text=require("src.core.game3.scripting.text_ir")
local items=require("src.core.game3.constants.firered.items").byName
local flags=Flags.IDS
local dome={item=items.ITEM_DOME_FOSSIL,choice=flags.FLAG_GOT_DOME_FOSSIL,revived=flags.FLAG_REVIVED_DOME,
  name="DOME FOSSIL",labIndex=2}
local helix={item=items.ITEM_HELIX_FOSSIL,choice=flags.FLAG_GOT_HELIX_FOSSIL,revived=flags.FLAG_REVIVED_HELIX,
  name="HELIX FOSSIL",labIndex=1}
local whichFossil=require("src.core.game3.constants.firered.vars").byName.VAR_MAP_SCENE_CINNABAR_ISLAND_POKEMON_LAB_EXPERIMENT_ROOM_WHICH_FOSSIL
local op="kanto_field:second_fossil"

local function conversation(bundle,key,text)
  bundle.text[key]=Text.fromAscii(text)
  bundle.scripts[key]={{op="loadword",dest=0,value=key},{op="callstd",std=4},{op="release"},{op="end"}}
end

local function install(bundle,key,action,item)
  local script=assert(bundle.scripts[key])
  if script[1].op~=op then table.insert(script,1,{op=op,action,item}) end
end

return function(mod)
  mod.events:on("game.ready",function()
    local b=Space.ensureBundle(nil)
    install(b,"g3:08160707","offer") -- Super Nerd after Mt. Moon's first choice
    install(b,"g3:0816e895","hint") -- successful lab handoff, after nickname/PC notice
    install(b,"g3:0816e4ec","available",helix.item)
    install(b,"g3:0816e504","available",dome.item)
    install(b,"g3:0816e8a1","finished") -- lab checks for completion if Old Amber was revived
    b.scripts["kanto:fossil-available"]={{op="setvar",var=0x800D,value=1},{op="return"}}
    for _,f in ipairs({helix,dome}) do
      conversation(b,"kanto:fossil-gift-"..f.item,"The lab brought yours back to life? I found another "..f.name.."! Here, take it!")
    end
    conversation(b,"kanto:fossil-full","I dug up another fossil! Make some room in your BAG and come back for it.")
    conversation(b,"kanto:fossil-claimed","Two kinds of fossils in one dig site! I wonder what else is down here?")
    conversation(b,"kanto:fossil-hint","That fellow in MT. MOON wrote to me. He found another fossil! Go see him about it!")
  end)
  mod.commands:register(op,function(ctx,action,item)
    local vm,session=ctx.runner,Runtime.getSession()
    local function hasFlag(flag)return Flags.getFlag(vm.store,vm.ctx,flag) end
    local first,other
    if hasFlag(helix.choice) then first,other=helix,dome
    elseif hasFlag(dome.choice) then first,other=dome,helix end
    if not first or not hasFlag(first.revived) then return end
    local claimed=session.modData and session.modData.kantoSecondFossil
    if action=="offer" then
      if claimed then return "kanto:fossil-claimed" end
      if not Bag.add(session.bag,other.item,1) then return "kanto:fossil-full" end
      session.modData=session.modData or {}
      session.modData.kantoSecondFossil=other.item
      return "kanto:fossil-gift-"..other.item
    elseif action=="hint" then
      if not claimed and Flags.getVar(vm.store,vm.ctx,whichFossil)==first.labIndex then return "kanto:fossil-hint" end
    elseif claimed==other.item and not hasFlag(other.revived) then
      -- The native completion check would stop the doctor after Old Amber and the original fossil.
      if action=="finished" then return "g3:0816e534" end
      if action=="available" and item==other.item and Bag.has(session.bag,other.item,1) then
        return "kanto:fossil-available"
      end
    end
  end)
end
