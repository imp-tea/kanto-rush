local Space = require("src.core.game3.scripting.space")
local Types = require("src.core.game3.battle.types")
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
  ["0819c18f"] = "You already know, don't you? TM29 is PSYCHIC. It strikes all around you and lowers the foe's SP. DEF. I had a feeling you'd like it.",
  ["0819b96d"] = "PSYCHIC Pokémon have a weakness for GHOST, BUG and DARK attacks. Keep that between us!",
  ["08193df1"] = "Trainer partners sometimes send out two Pokémon together! You command one at a time. Press B on a controller or E on a keyboard to switch targets.",
  ["0818b5c8"] = "AVA: Let's see how you handle both of us out on the water!",
  ["081c3f7b"] = "AVA: Back for another marine battle? We'll take you on together!",
  ["08185e9c"] = "Know a handy HM move? You can take it off your battle buttons and still use it on the map.",
  ["0819f71f"] = "With PARTY EXP SHARE off, give EXP. SHARE to a Pokémon to let it earn experience from the bench. With party sharing on, it already gets a share.",
  ["081a3e87"] = "KADABRA, MACHOKE, GRAVELER and HAUNTER can evolve in a trade, or by leveling up from Lv. 40 onward. Other Pokémon can evolve from Lv. 40 by leveling up with the right item. Try a KING’S ROCK on SLOWPOKE!",
  ["0819f217"] = "Been fishing, {PLAYER}? Try the SUPER ROD in different waters. In the SAFARI ZONE, watch for Pokémon swimming by instead. And keep an eye out for a gigantic MAGIKARP!",
  -- Game Corner and Coin Case
  ["08196ac7"] = "Try all three aisles! Each has a different game.",
  ["08196b49"] = "I aim for the gold coin. That's 20 extra COINS!",
  ["08196b7b"] = "Watch the gaps between GYARADOS. Sometimes I hop back to safety!",
  ["08196e40"] = "I hit with the tip of my paddle to send the ball at an angle.",
  ["08196fc1"] = "I sure do fancy that PORYGON! Just a few more wins to go!",
  ["0819798a"] = "Munch... That fellow over there just lost five games in a row.",
  ["081979c1"] = "Go ahead! Laugh! I lost 5 to 0 again!\\pThat RAICHU is too quick for me.\\pHere! I won't be needing this anymore!",
  ["08197a72"] = "I almost had that last shot...",
  ["08197a9f"] = "Hehehe! I play TETRIMON on my lunch break.",
  ["0817ffc5"] = "Moan... I missed the last jump!\\pI was one crossing away from a new prize!",
  ["0819bdbb"] = "Psychic power, huh?\\pI could predict every shot at the GAME CORNER!",
  -- Safari Zone
  ["08177846"] = "TRAINER TIPS\\pStanding still won't stop the Safari clock. Open the menu to check your time and SAFARI BALLS!",
  ["081778dd"] = "TRAINER TIPS\\pLook for Pokémon wandering in the grass and water. Sneak up from behind for a better catch!",
  ["08177d39"] = "Toss bait beside a Pokémon and it may stop to eat. Be careful where you aim! A direct hit scares it off.",
}

-- Addresses from the gym guides' advice and the League introduction scripts.
-- Keeping the original IR also restores the normal dialogue on profile switch.
local specialties = {
  [414] = {
    ["0819135c"]="BROCK trains %s-type Pokémon. Put the Pokémon you want to send out first at the head of your party!",
    ["08190cd4"]="I'm BROCK, PEWTER's GYM LEADER. My %s-type Pokémon have the grit to stand their ground. Show me your best!",
  },
  [415] = {
    ["081925ac"]="MISTY takes the offensive with %s-type Pokémon. Pick a lead that can stand up to them!",
    ["081921ef"]="Hi, you're a new face! What is your approach when you train Pokémon? My policy is an all-out offensive with %s types!",
  },
  [416] = {
    ["081950b4"]="LT. SURGE drills his %s-type team like a platoon. To reach him, look for the switches in the trash cans!",
    ["08194ba4"]="Hey, kid! The first thing my %s-type squad learned was to fight as a unit. Let's see what your troops can do!",
  },
  [417] = {
    ["08196bad"]="ERIKA is a master of flower arranging. Her %s-type Pokémon get just as much care as her garden.",
    ["08197114"]="Oh, dear... I must have dozed off. Welcome. My name is ERIKA. Would you care to meet the %s-type Pokémon I train here?",
  },
  [418] = {
    ["08198a5e"]="KOGA trains %s-type Pokémon behind invisible walls. Look for the gaps to reach him!",
    ["0819832e"]="Fwahahaha! So, you found your way through my walls. Now face a ninja master and his %s-type Pokémon!",
  },
  [420] = {["0819bcf6"]="SABRINA foresaw your arrival. Did you foresee a whole team of %s-type Pokémon?"},
  [419] = {
    ["08199b81"]="BLAINE loves a good quiz. Here's a free answer for you. He trains %s-type Pokémon!",
    ["08199543"]="Hah! I am BLAINE, the red-hot LEADER of CINNABAR GYM! Here's your final test. Can you beat my %s-type team?",
  },
  [350] = {["0818fa81"]="Even I don't know the VIRIDIAN LEADER's identity. But the TRAINERS in here all favor %s types. That's one mystery solved!"},
  [410] = {
    ["08177fa4"]="Welcome to the Pokémon LEAGUE. I am LORELEI of the ELITE FOUR. How will you fare against my %s-type Pokémon?",
    ["08178089"]="Welcome back to the Pokémon LEAGUE! My %s-type team and I have been waiting for a rematch.",
  },
  [411] = {
    ["0817820f"]="I am BRUNO of the ELITE FOUR! My %s-type Pokémon and I have trained together for this day. Hoo hah!",
    ["0817830c"]="Hoo hah! We've kept up our training, {PLAYER}! Let my %s-type team see how strong you've become!",
  },
  [412] = {
    ["0817844d"]="I am AGATHA of the ELITE FOUR. OAK's taken an interest in you, has he? Let's see how you handle my %s types, child!",
    ["0817858d"]="Back for more, child? My %s-type Pokémon still have a trick or two you haven't seen!",
  },
  [413] = {
    ["08178764"]="I've heard about you, {PLAYER}! I'm LANCE. I lead the ELITE FOUR. Can you overcome the power of my %s-type Pokémon?",
    ["081788bd"]="So, you've returned, {PLAYER}! My %s-type Pokémon have grown stronger since we last met. Shall we begin?",
  },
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
  local originals = {}
  local function setSpecialties(event)
    local plan = event.save.modData and event.save.modData.kantoTrainerTeams
    local bundle = Space.ensureBundle(nil)
    for id, messages in pairs(specialties) do
      for address, template in pairs(messages) do
        local key = "g3:"..address
        originals[key] = originals[key] or assert(bundle.text[key])
        bundle.text[key] = plan and Text.fromAscii(template:format(Types.name(plan.themes[tostring(id)]))) or originals[key]
      end
    end
  end
  -- The team plan must exist before hints are selected for a new game.
  mod.events:on("save.created", setSpecialties, -1)
  mod.events:on("save.loaded", setSpecialties)
end
