-- Oak reviews both trainers' records after the League. The original scene still
-- awards the story flag used by Celio and the other postgame events.
local Space = require("src.core.game3.scripting.space")
local Text = require("src.core.game3.scripting.text_ir")
local Flags = require("src.core.game3.scripting.flags")
local storyFlag = require("src.core.game3.constants.firered.flags").byName.FLAG_SYS_NATIONAL_DEX
local reviewed = "kanto_field:oak_reviewed_pokedex"

return function(mod)
  mod.commands:register(reviewed, function(ctx, resultVar)
    local runner = ctx.runner
    local complete = Flags.getFlag(runner.store, runner.ctx, storyFlag)
    Flags.setVar(runner.store, runner.ctx, resultVar, complete and 1 or 0)
  end)

  mod.events:on("game.ready", function()
    local bundle = Space.ensureBundle(nil)
    local function say(key, words)
      assert(bundle.text[key], "Missing Pokédex dialogue "..key)
      bundle.text[key] = Text.fromAscii(words)
    end
    say("g3:0818e536", "On the desk is my invention, the POKéDEX! It records the POKéMON you've seen or caught.\\pIt has room for all 251 species from KANTO and JOHTO!")
    say("g3:0817d925", "You've caught {STR_VAR_2} kinds already. Keep at it!\\pCome see me when you've caught 60. I'd like your help with some fieldwork.")
    say("g3:0818ee60", "I've had word from the SEVII ISLANDS. Some POKéMON make their homes on just one island.\\pI'd love to study them myself! {PLAYER}, would you go in my place?")
    say("g3:0818f062", "PROF. OAK opened both POKéDEXES.")
    say("g3:0818f085", "OAK: Look at these records! Even when you travel the same routes, the two of you notice different things.")
    say("g3:0818f0e8", "PROF. OAK returned both POKéDEXES.")
    say("g3:0818f103", "OAK: {PLAYER}! {RIVAL}! Take your POKéDEXES to the islands.\\pCELIO on ONE ISLAND knows the area well. Do stop in and see him!")
    say("g3:081a1723", "I'm working on the Network Machine. When it's ready, TRAINERS will be able to trade over long distances, even from these islands.")
    say("gText_MysteryGiftNationalDex", "The POKéDEX records POKéMON from KANTO and JOHTO.")
    -- The first figure in Oak's standard rating counts only Kanto. The
    -- national total and the 251-species completion check follow it.
    local counts = "Your KANTO records show {STR_VAR_1} POKéMON seen and {STR_VAR_2} owned.\\pPROF. OAK's rating:"
    say("g3:081a6ca3", counts)
    say("PokedexRating_Text_SeenXOwnedY", counts)
    say("PokedexRating_Text_Complete", "Splendid! Your survey of KANTO is complete!")

    -- Oak's single-starter and 60-catch checks and his five aides' rewards
    -- ask about the whole Pokédex. His separately labelled rating still uses both counts.
    for _, key in ipairs({"g3:081654d8", "g3:081698d6", "g3:0816f67f", "g3:0816fc65",
                          "g3:0816fdd8", "g3:081700b9", "g3:081702e3"}) do
      local script = assert(bundle.scripts[key])
      for i, row in ipairs(script) do
        local call = script[i+1]
        if row.op == "setvar" and row.var == 0x8004 and call and call.op == "specialvar" and call[2] == 212 then
          row[2], row.value = 1, 1 -- GetPokedexCount: National
        end
      end
    end

    -- These six FireRed script calls use the National Dex as a story gate:
    -- the Three Isle Path prospector, Lorelei's absence, Celio and the return
    -- to Pallet Town after the League. The Dex itself is usable from the start.
    for _, key in ipairs({"g3:08164d2c", "g3:08164d60", "g3:0816ea65",
                          "g3:0816ea8a", "g3:08170ec5", "g3:081a651a"}) do
      for _, row in ipairs(assert(bundle.scripts[key])) do
        if row.op == "specialvar" and row[2] == 0x193 then
          row.op = reviewed
        end
      end
    end
  end)
end
