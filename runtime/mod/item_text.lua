local Items = require("src.core.game3.items_data")
local Pokemon = require("src.core.game3.pokemon")
local Font = require("src.ui.game3.frlg_font")
local ids = require("src.core.game3.constants.firered.items").byName

local descriptions = {
  TM_CASE = "Holds TMs and HMs. Teach a move, then equip it in Summary under Known Moves.",
  ETHER = "Restores 25 stamina in battle. In the Bag, restores 10 PP to one move.",
  MAX_ETHER = "Restores 100 stamina in battle. In the Bag, refills one move's PP.",
  ELIXIR = "Restores 50 stamina in battle. In the Bag, restores 10 PP to each move.",
  MAX_ELIXIR = "Restores 100 stamina in battle. In the Bag, refills every move's PP.",
  PP_UP = "Raises one move's maximum PP. Its stamina cost stays the same.",
  PP_MAX = "Maxes out one move's PP. Its stamina cost stays the same.",
  GUARD_SPEC = "Guards against stat drops for 10s, even through a switch.",
  DIRE_HIT = "Raises the user's chance to land critical hits for 10s.",
  X_ATTACK = "Raises the active Pokémon's Attack for 10s.",
  X_DEFEND = "Raises the active Pokémon's Defense for 10s.",
  X_SPECIAL = "Raises the active Pokémon's Sp. Atk for 10s.",
  X_SPEED = "Makes the active Pokémon move 50% faster for 10s.",
  X_ACCURACY = "Ignores accuracy loss and evasion for 10s. You still have to aim.",
  DIVE_BALL = "Works especially well when the Pokémon you aim at is in water.",
  TIMER_BALL = "Gets stronger for every five seconds of fighting, up to its limit.",
  EXP_SHARE = "With party sharing off, the holder can earn EXP from the bench.",
}
-- Keep the equip and Bag descriptions in sync with field battle triggers.
local held = {
  QUICK_CLAW="The first four times the holder uses a move in battle, it starts 50% faster.",
  CHOICE_BAND="Deals 50% more damage. Only the first move used is available until switching.",
  KINGS_ROCK="Eligible hits may stagger. Hold at Lv. 40+ to evolve by level-up.",
  FOCUS_BAND="Lethal hits may leave 1 HP and grant 2s protection. Once per battle.",
  LEFTOVERS="Heals 1/32 max HP per 4s injured on field, up to five times per fight.",
  SHELL_BELL="Heals the holder for 1/8 of the damage its attacks deal.",
  WHITE_HERB="Clears stat drops once and prevents new drops for 10 seconds.",
  MENTAL_HERB="Cures confusion and Attract once, then blocks both for 10 seconds.",
  LEPPA_BERRY="Held below 20 stamina, gain 50.\nBattle +25 stamina. Bag +10 PP.",
  LUCKY_EGG="The holder earns 50% more battle EXP, even with party sharing on.",
  SMOKE_BALL="Hold Back for 0.25s to flee a wild battle, even through Mean Look.",
  LIGHT_BALL="Pikachu gains 50% Sp. Atk while holding this orb.",
  THICK_CLUB="Cubone and Marowak gain 50% Attack while holding this bone.",
  DEEP_SEA_TOOTH="Clamperl gains 50% Sp. Atk. Level up at Lv. 40+ to evolve.",
  DEEP_SEA_SCALE="Clamperl gains 50% Sp. Def. Level up at Lv. 40+ to evolve.",
  METAL_COAT="Powers up Steel moves. Evolves Onix or Scyther on level-up at Lv. 40+.",
  DRAGON_SCALE="Evolves Seadra on level-up at Lv. 40+ while held.",
  UP_GRADE="Evolves Porygon on level-up at Lv. 40+ while held.",
  MACHO_BRACE="Doubles EV gains. The holder walks 20% slower in battle.",
  CLEANSE_TAG="Lead holder reduces random encounters outside the Safari Zone.",
  ORAN_BERRY="Heals 10 HP. A holder eats it at half HP or less.",
  SITRUS_BERRY="Heals 30 HP. A holder eats it at half HP or less.",
  BERRY_JUICE="Heals 20 HP. A holder drinks it at half HP or less.",
  CHERI_BERRY="Cures numbness when held or used.",
  CHESTO_BERRY="Wakes the holder from sleep. Can also be used from the Bag.",
  PECHA_BERRY="Cures poison when held or used.",
  RAWST_BERRY="Heals a burn when held or used.",
  ASPEAR_BERRY="Thaws a frozen Pokémon when held or used.",
  PERSIM_BERRY="Cures confusion when held or used.",
  LUM_BERRY="Cures major ailments and confusion when held or used.",
  LIECHI_BERRY="At 1/4 HP or less, raises Attack for 8 seconds.",
  GANLON_BERRY="At 1/4 HP or less, raises Defense for 8 seconds.",
  SALAC_BERRY="At 1/4 HP or less, move 25% faster for 8 seconds.",
  PETAYA_BERRY="At 1/4 HP or less, raises Sp. Atk for 8 seconds.",
  APICOT_BERRY="At 1/4 HP or less, raises Sp. Def for 8 seconds.",
  LANSAT_BERRY="At 1/4 HP or less, boosts critical hits for 8 seconds.",
  STARF_BERRY="At 1/4 HP or less, sharply raises a random stat for 8 seconds.",
  FIGY_BERRY="Heals 1/8 HP at half health.\nConfuses if spicy is disliked.",
  WIKI_BERRY="Heals 1/8 HP at half health.\nConfuses if dry is disliked.",
  MAGO_BERRY="Heals 1/8 HP at half health.\nConfuses if sweet is disliked.",
  AGUAV_BERRY="Heals 1/8 HP at half health.\nConfuses if bitter is disliked.",
  IAPAPA_BERRY="Heals 1/8 HP at half health.\nConfuses if sour is disliked.",
}
for name,text in pairs(held) do descriptions[name]=text end
local fieldUse = {
  CUT = "Also cuts trees.", FLY = "Also flies to visited towns.", DIG = "Also exits caves.",
  SURF = "Also crosses water.", STRENGTH = "Also moves boulders.", FLASH = "Also lights caves.",
  ROCK_SMASH = "Also breaks cracked rocks.", WATERFALL = "Also climbs waterfalls.",
}

return function(mod, lib, loadout, examples, summaries)
  local cached = {}
  for name,text in pairs(descriptions) do cached[assert(ids["ITEM_"..name],name)] = Font.wrap(text,188) end
  mod.hooks:wrap("ui.item_description",function(nextHook,id)
    local num = Items.toNumericId(id) or ids[id]
    if cached[num] then return cached[num] end
    if num and Items.isTm(num) then
      local key = examples[Pokemon.moveFromTmItem(num)]
      if key then
        local action = key:match(":MOVE_(.+)$")
        local text = summaries[action] or lib.moves[key].field_description
        if text then
          if fieldUse[action] then text = text.." "..fieldUse[action] end
          cached[num] = Font.wrap(text,188)
          return cached[num]
        end
      end
    end
    return nextHook(id)
  end)
  mod.hooks:wrap("ui.tm_field_stats",function(nextHook,moveId)
    local key = examples[moveId]
    if moveId and not key then return nextHook(moveId) end
    if not key then return {} end
    local t = lib.moves[key].adaptation
    local cost = tostring(loadout.cost(key))
    if t.channel and t.pulse_cost then cost = tostring(t.pulse_cost).."/pulse"
    elseif t.revision=="solar" or t.revision=="hydro" then cost = "20/s" end
    local reach = t.kind~="self" and (t.range or 0)>0 and (t.range.."px") or "---"
    return {{"STA",cost},{"CD",t.cooldown.."s"},{"REACH",reach}}
  end)
end
