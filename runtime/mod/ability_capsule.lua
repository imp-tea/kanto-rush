local Pokemon = require("src.core.game3.pokemon")
local Bag = require("src.core.game3.bag")
local Rng = require("src.core.game3.rng")
local Marts = require("src.core.game3.marts")
local ids = require("src.core.game3.constants.firered.items").byName
local capsule = 500
local floorId = "FR_CELADON_CITY_DEPARTMENT_STORE_5F"

return function(mod,passives)
  mod.content.item_effects:register("KANTO_REROLL_PASSIVE", {
    needsTarget=true, field=true, battle=false,
    use=function(ctx)
      local mon=ctx.target
      if not mon or Pokemon.isEgg(mon) or not Bag.has(ctx.session.bag,capsule,1) then
        return "failed", {"It won't have any effect."}
      end
      local current=passives.resolve(mon)
      if not current then return "failed", {"It won't have any effect."} end
      local others={}
      for _,ability in ipairs(passives.pool(Pokemon.speciesOf(mon))) do
        if ability.id~=current.id then others[#others+1]=ability end
      end
      if #others==0 then return "failed", {"It won't have any effect."} end
      local limit=65536-65536 % #others
      local draw
      repeat draw=Rng.Random() until draw<limit
      local new=others[draw % #others + 1]
      mon.kantoPassiveId=new.id
      return "consumed", {Pokemon.displayMonName(mon).."'s ability changed from "..current.name.." to "..new.name.."!"}
    end,
  })
  mod.content.items:register("ABILITY_CAPSULE", {
    id="ABILITY_CAPSULE", index=capsule, name="ABILITY CAPSULE", price=2000, pocket="ITEMS",
    iconItem=ids.ITEM_X_SPECIAL, effect="KANTO_REROLL_PASSIVE",
    description="Gives a Pokémon a different\npassive from its type pools.",
  })

  -- Resolve the floor's actual vitamin clerk and stock from the extracted scripts.
  local function stock()
    local bundle=require("src.core.game3.scripting.space").ensureBundle(nil)
    for _,npc in ipairs(bundle.events[floorId].objects) do
      for _,op in ipairs(bundle.scripts[npc.scriptKey] or {}) do
        if op.op=="pokemart" then
          local items=Marts.itemsFor(op.items or op.ptr)
          local vitamins, stocked=false,false
          for _,id in ipairs(items or {}) do
            if id==ids.ITEM_PROTEIN then vitamins=true end
            if id==capsule then stocked=true end
          end
          if vitamins and not stocked then items[#items+1]=capsule end
        end
      end
    end
  end
  mod.events:on("game.ready",stock)
  mod.events:on("map.entered",function(ev) if ev.mapId==floorId then stock() end end)
end
