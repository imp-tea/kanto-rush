local Space = require("src.core.game3.scripting.space")
local Text = require("src.core.game3.scripting.text_ir")

-- Replace individual messages in place so the original gifts, flags, movement
-- and rematch branches continue to run.
local lines = {
  -- Pallet, Viridian and Pewter
  ["0818d53b"] = "It's a posted notice… Once you have a Pokémon, press RB to see your party. Press LB to set your lead Pokémon's moves!",
  ["0817e24d"] = "TRAINER TIPS\\pMoves and dodges use stamina. Leave a little in reserve so you can get out of trouble!",
  ["0818ffa9"] = "A sleeping Pokémon can't move or attack. It wakes with time. A hit can wake it early, too. An AWAKENING works right away.",
  ["08190025"] = "A burn eats away at HP and weakens physical attacks. Use a BURN HEAL to put it out.",
  ["0819009f"] = "Poison steadily drains HP while it lasts. An ANTIDOTE cures it right away.",
  ["0819010f"] = "A frozen Pokémon is stuck in place until it thaws. A hit can crack the ice, and an ICE HEAL works right away.",
  ["08190199"] = "A numbed Pokémon moves slowly and has trouble recovering stamina. A PARLYZ HEAL can help.",
  ["08198825"] = "I like poison and sleep techniques! A few seconds are all I need to turn a battle around.",
  ["0817e6f6"] = "TRAINER TIPS\\pWith PARTY EXP SHARE on, the party splits EXP evenly. A LUCKY EGG gives its holder a little extra! You can change sharing in OPTIONS.",
  ["081915db"] = "Our Pokémon came here in a trade. It settled right in! Now I just need to learn which moves it likes to use.",
  ["08190ff8"] = "A TM teaches one Pokémon a move. The TM is used up, but the Pokémon can equip that move again anytime.\\pTM39 contains ROCK TOMB. Drop a boulder between you and your foe. It'll stop shots until someone breaks it!",
  -- Badge rewards and the Cerulean badge expert
  ["0817f1fc"] = "No, SLOWBRO! Hang on… Did I put WITHDRAW on the other button again?",
  ["081922f7"] = "With the CASCADEBADGE, you can use CUT to open paths through small trees. Here, you can have my favorite TM, too!",
  ["08197327"] = "With the RAINBOWBADGE, a Pokémon that knows STRENGTH can move heavy boulders outside battle. Please take this with you, too.",
  ["0819b6fa"] = "With the MARSHBADGE, your Pokémon can use ROCK SMASH outside battle. I foresaw this victory of yours… Please take this TM.",
  ["0818f586"] = "The EARTHBADGE is evidence of your mastery as a Pokémon TRAINER. With all eight BADGES, you can challenge the Pokémon LEAGUE. Take this TM for the journey.",
  ["081919be"] = "The BOULDERBADGE raises your Pokémon's ATTACK by 10% in battle. It also lets you use FLASH outside battle.",
  ["08191a31"] = "With the CASCADEBADGE, a Pokémon that knows CUT can clear small trees from your path.",
  ["08191af9"] = "With the THUNDERBADGE, your Pokémon move 10% faster in battle. You can also use FLY outside battle.",
  ["08191b69"] = "With the RAINBOWBADGE, a Pokémon that knows STRENGTH can move heavy boulders.",
  ["08191c36"] = "The SOULBADGE raises your Pokémon's DEFENSE by 10% in battle. It also lets you use SURF outside battle.",
  ["08191ca9"] = "With the MARSHBADGE, a Pokémon that knows ROCK SMASH can break cracked rocks.",
  ["08191d78"] = "The VOLCANOBADGE raises SP. ATK and SP. DEF by 10% in battle. It also lets you use WATERFALL outside battle.",
  ["08191df8"] = "The EARTHBADGE is the last of the eight BADGES you need to challenge the Pokémon LEAGUE!",
  ["0819214c"] = "Trading Pokémon with friends is a great way to meet new partners. With PARTY EXP SHARE on, they get the same base share as the rest of your team.",
  -- Celadon, Saffron, Lavender and the routes
  ["0819f8e0"] = "HM02 is FLY.\\nIt's a wonderfully convenient move.\\pOnce you've visited a town, you can FLY back to it.\\pWant to FLY over a route? Battle the TRAINERS there first!\\pPlease, put it to good use.",
  ["081800e1"] = "TRAINER TIPS\\pX ACCURACY lets a well-aimed hit ignore evasion. DIRE HIT helps you land critical hits. Both last ten seconds!",
  ["08180224"] = "TRAINER TIPS\\pGUARD SPEC. blocks stat drops for ten seconds. You can even switch Pokémon while the guard is up!",
  ["0819bf07"] = "I tried a PP UP on my favorite move. It raised the move's PP, but I still needed just as much stamina to use it in battle.",
  ["081757ec"] = "THUNDER WAVE spreads out in front of your Pokémon. It stuns a foe it catches, then slows it down.",
  ["08195e68"] = "TM20 contains SAFEGUARD. Your Pokémon can use it to shield itself from new status problems for a short while.",
  ["0819c18f"] = "You already know, don't you? TM29 is PSYCHIC. Pull your foe closer and weaken its SP. DEF. I had a feeling you'd like it.",
  ["0819b96d"] = "PSYCHIC Pokémon have a weakness for GHOST, BUG and DARK attacks. Keep that between us!",
  ["08193df1"] = "Trainer partners sometimes send out two Pokémon together! You command one at a time. Press B on a controller or E on a keyboard to switch targets.",
  ["0818b5c8"] = "AVA: Let's see how you handle both of us out on the water!",
  ["081c3f7b"] = "AVA: Back for another marine battle? We'll take you on together!",
  ["08185e9c"] = "Know a handy HM move? You can take it off your battle buttons and still use it on the map.",
  ["0819f71f"] = "With PARTY EXP SHARE off, give EXP. SHARE to a Pokémon to let it earn experience from the bench. With party sharing on, it already gets a share.",
  ["081a3e87"] = "KADABRA, MACHOKE, GRAVELER and HAUNTER can evolve in a trade, or by leveling up from Lv. 40 onward. Other Pokémon can evolve from Lv. 40 by leveling up with the right item. Try a KING’S ROCK on SLOWPOKE!",
  ["0819f217"] = "Been fishing, {PLAYER}? Try the SUPER ROD in different waters. In the SAFARI ZONE, watch for Pokémon swimming by instead. And keep an eye out for a gigantic MAGIKARP!",
  -- Safari Zone
  ["08177846"] = "TRAINER TIPS\\pStanding still won't stop the Safari clock. Open the menu to check your time and SAFARI BALLS!",
  ["081778dd"] = "TRAINER TIPS\\pLook for Pokémon wandering in the grass and water. Sneak up from behind for a better catch!",
  ["08177d39"] = "Toss bait beside a Pokémon and it may stop to eat. Be careful where you aim! A direct hit scares it off.",
}

local function retire(bundle, script, message, verb)
  bundle.text[message] = Text.fromAscii("I used to have an important job, making Pokémon "..verb.." moves... Thanks to AI, I got laid off!")
  bundle.scripts[script] = {
    {op="lock"}, {op="faceplayer"}, {op="loadword",dest=0,value=message},
    {op="callstd",std=4}, {op="release"}, {op="end"},
  }
end

return function(mod)
  mod.events:on("game.ready", function()
    local bundle = Space.ensureBundle(nil)
    for address, line in pairs(lines) do bundle.text["g3:"..address] = Text.fromAscii(line) end
    -- Native move replacement edits the four moves that carry PP.
    -- The learning menu displays two pages before its yes/no question.
    bundle.text.gText_RestoreWhichMove = Text.fromAscii("Restore PP to which move?")
    local fullSlots = "All four PP move slots are full."
    local replace = Text.fromAscii("{STR_VAR_1} wants to learn\\n{STR_VAR_2}.\\p"..fullSlots..
      "\\nField moves use KNOWN MOVES.\\pReplace a PP move with\\n{STR_VAR_2}?")
    bundle.text.gText_PkmnNeedsToReplaceMove = replace
    bundle.text.gText_MonIsTryingToLearnMove = replace
    bundle.text.STRINGID_TRYTOLEARNMOVE2 = Text.fromAscii(fullSlots)
    bundle.text.STRINGID_TRYTOLEARNMOVE3 = Text.fromAscii("Replace a PP move with\\n{B_BUFF2}?")
    retire(bundle, "g3:0816d895", "g3:081993b9", "forget")
    retire(bundle, "g3:08171619", "g3:081a2b88", "remember")
  end)
end
