# People, quests and solo evolutions

[Player guide](README.md) · [Map atlas](maps.md) · [Wild encounters](encounters.md) · [Boss rosters](bosses.md)

**Story and postgame spoilers.** If you are looking for a particular reward, start with [both Mt. Moon fossils](#getting-both-mt-moon-fossils), [Pokédex reports and Mew](#the-surveyor-porygon-and-mew), [the postgame ferry ticket](#postgame-ferry-tickets), or [trade evolutions](#evolving-without-a-trade).

## People you meet along the way

| Where and who | What changes for the player |
|---|---|
| Pallet Town, Oak and the rival | New Game opens with Oak’s introduction. Choose a starter and walk toward the lab exit. The first rival battle pauses to show movement, dodging, aiming, the move wheel, party and Bag controls, and stamina. Each prompt uses the current input device. |
| Viridian City, old man | After the Parcel sequence, he demonstrates catching a Weedle in the field. The demonstration uses his own supplies and grants no catch to your party or Pokédex. Teachy TV is retired. |
| Cerulean City, rival and bridge trainers | Approach the north bridge. The rival and the trainers intercept Red across the widened lanes. Defeat the five bridge trainers and the Rocket recruiter to clear the route to Bill. The rival has a different loadout for each starter choice. |
| S.S. Anne and Rocket Hideout | Several trainer cabins provide more fighting room. The ship rival’s approach, the Game Corner poster entrance, the hideout’s widened shutters and the lift work with the revised layouts. See the atlas for the affected floors. |
| Lavender Town, Pokémon Tower | The Silph Scope reveals tower ghosts. At the stairs from 6F to 7F the revealed mother Marowak is [at least level 30](bosses.md#level-scaling). Put her to rest in battle. This story encounter cannot be caught. Rescue Mr. Fuji for the Poké Flute, then use it at the sleeping Snorlax on Route 12 or 16. |
| Celadon Department Store, vitamin clerk | The 5F vitamin seller stocks the new Ability Capsule for ¥2,000. See the item page before spending one on a dual type. |
| Fuchsia Gym, Koga | Navigate the invisible walls to reach Koga the first time. Speaking to him lowers the maze walls for the fight. The floor stays open for return visits, including saves that already have the Soul Badge. |
| Fuchsia Safari gate and rest houses | Park staff explain the timed hunt. The Start menu shows time and balls remaining. Visit the Safari guide for sneaking, visible wildlife and bait. |
| Fuchsia Move Deleter and Two Island Move Reminder | Both have retired. Open the individual Pokémon’s Summary to rearrange its Known Moves. TMs and tutors can permanently add eligible field moves. |
| Kanto move tutors and Cape Brink | The 15 one-time FireRed tutors teach their move to the chosen individual’s permanent Known Moves. At Cape Brink on Two Island, lead with a maximum-friendship (255) Venusaur, Charizard or Blastoise for Frenzy Plant, Blast Burn or Hydro Cannon respectively. Each of the three lessons is available once per save. |
| Three Island bikers and Five Island Rocket Warehouse | Beat the bikers to open northern Three Island and Bond Bridge. The biker boss, both Warehouse Admins and scientist Gideon have authored field loadouts. The Warehouse still follows its door/password quest. |

The original badge expert, Trainer Tips signs and other townspeople now describe field mechanics such as timed status, aiming, party EXP, and HM use. For a puzzle that behaves differently depending on the direction of approach, give the map and the doorway, bridge lane or stair involved. [Changed dialogue](../../runtime/mod/field_dialogue.lua) · [Story map events](../../runtime/mod/map_story.lua) · [Move lessons](../../runtime/mod/machines.lua) · [Safari Zone](safari.md)

## Celadon Game Corner

Get the **Coin Case** from the man in Celadon’s restaurant. Face a free machine from its stool and press **A** to see the game. Both sides of an aisle run the same game. Play is free, even with an empty case.

| Aisle | Game | How to play | Coins |
|---|---|---|---|
| Left | **Tetrimon** | Fill 12 rows before the stack reaches the top. Move left or right, press A to rotate, hold Down to fall faster or tap Up to drop onto the outline. | 25 per row, plus 10 if the row contains at least four tiles of one color. Each extra row cleared on the same drop adds 15 more. |
| Middle | **Magikarp Rapids** | Hop across the stream five times in 45 seconds. Tap a direction to hop or hold to keep going. Avoid Gyarados when you land and while you wait. You have three lives. | 40 per crossing, plus 20 for landing on the gold coin on the far bank. |
| Right | **PokéPong** | Move Pikachu’s paddle up and down. Aim with the ends and tap A just before contact to smash when the yellow bar is full. Beat Raichu to five points. | 35 per point. |

Finishing the goal adds **75 coins**. You keep the coins you earned even if you lose. Press **B** to pause, then **A** to resume or **B** to cash out early. On the results screen, A starts another round and B leaves. On a keyboard, use the arrows or WASD, **Z** for A and **X** for B. [Control defaults](controls.md#on-foot)

The Coin Case holds **9,999 coins**. Spend some in the prize room next door before playing with a full case. Save your game after playing to keep your new balance. [Game rules](../../runtime/mod/arcade.lua) · [Machines and payouts](../../runtime/mod/game_corner.lua)

## Getting both Mt. Moon fossils

In [Adventure Together](controls.md#pewter-to-cerulean) the host chooses the first fossil after Miguel. Continue the revival and second fossil quest together or in the host’s solo game. The guest keeps their own choice open if they have yet to reach Miguel.

1. After fighting the Super Nerd on **Mt. Moon B2F**, choose either the Dome Fossil (Kabuto) or the Helix Fossil (Omanyte).
2. Take your choice to the scientist in the **Cinnabar Pokémon Lab experiment room**. Return and collect the revived Pokémon. Handing over the fossil is only the first half of this step.
3. Revisit the same Super Nerd. He gives you the opposite fossil once. If your Bag is full, make room and speak to him again.
4. Return to Cinnabar to revive the second species. Old Amber has its own revival and does not unlock this gift by itself. [Fossil quest](../../runtime/mod/second_fossil.lua)

## The surveyor, Porygon and Mew

| Where | How the encounter or service works |
|---|---|
| **Cerulean Pokémon Center**, scientist on the right | Once you own a Pokédex, pay ¥500 for one unseen species that has a wild habitat on a map you have visited. For fishing, you need a rod that can hook that species there. For Surf, you need the Soul Badge and a party member that knows Surf. One usable method on any visited map is enough. Safari Zone swimmers count because you can catch them from shore. The report registers it as seen so you can open its Pokédex Area page. Kanto and Johto reports are available as soon as Oak gives you the Pokédex. In a shuffled game, the scientist sells reports for your trainer’s own encounter layout. The survey covers ordinary species and leaves legendary and mythical encounters to discover. |
| **Power Plant**, blinking terminal on the west wall | Bring a Pokémon that can battle and a Thunderstone. Confirm to spend the stone and encounter Porygon at level 32 or higher. Bring another stone to repeat the encounter. |
| **Pokémon Mansion B1F**, western room | Mew appears after the Pokédex has recorded **100 distinct caught species**. Boxed and previously obtained species count. Talk to Mew for a fight at level 50 or higher. After an escape or knockout, leave the basement and return to try again. Once caught, Mew stops appearing. |

[Survey and Mew encounter](../../runtime/mod/pokedex_fieldwork.lua) · [Pokédex eligibility](../../runtime/mod/encounters.lua) · [Porygon terminal](../../runtime/mod/porygon_terminal.lua)

## Oak’s island fieldwork

Oak’s Pokédex covers all 251 Kanto and Johto species when he hands it over in Pallet Town. After entering the Hall of Fame, visiting One Island and catching 60 distinct species across the two regions, speak to Oak in Pallet Town or his lab. He reviews both trainers’ records and sends you to see Celio on One Island. His ratings report Kanto and overall totals separately. Your Trainer Card and Oak’s aides count catches from both regions toward their totals and rewards. Catch all 251 for the National Pokédex diploma and completion star.

## Postgame ferry tickets

Enter the Hall of Fame and advance Celio’s One Island quest through delivery of the **Ruby** to receive the **Rainbow Pass**. The Vermilion ferry sailor then gives you the MysticTicket.

| Speak to | Reward | What to do there |
|---|---|---|
| The Vermilion ferry sailor, or approach the boarding strip | **MysticTicket → Navel Rock** | Follow the descent to Lugia at the base and the climb to Ho-Oh at the summit. Both are at least level 70. |

If the ticket does not fit in the Bag, make room and speak to the giver again. Celio’s later **Sapphire** delivery unlocks a different reward. After rescuing Lostelle it also opens the Celebi encounter at the western sign in Berry Forest. It starts the roaming beasts, one at a time, and all three can be caught on the same save. The encounter atlas lists the starter-dependent first beast and what happens after escape, capture or knockout. Solving Tanoby Key also opens the Unown encounters in the Tanoby ruins. [MysticTicket](../../runtime/mod/mystic_ticket.lua) · [Roaming beasts](encounters.md#encounters-you-trigger) · [Tanoby Key](../../runtime/mod/unown_key.lua)

## Evolving without a trade

A qualifying **level-up at level 40 or higher** replaces the trade for these species. For an item evolution, equip the item before gaining the level. A completed item evolution consumes the held item.

| Pokémon you level up | Hold | Result |
|---|---|---|
| Kadabra / Machoke / Graveler / Haunter | No evolution item required | Alakazam / Machamp / Golem / Gengar respectively |
| Poliwhirl | King’s Rock | Politoed |
| Slowpoke | King’s Rock | Slowking. Holding the rock also skips the ordinary Slowbro prompt at level 37. |
| Onix / Scyther | Metal Coat | Steelix / Scizor respectively |
| Seadra | Dragon Scale | Kingdra |
| Porygon | Up-Grade | Porygon2 |

[Held items](items.md#held-equipment) · [Engine changes for the story build](../../runtime/engine/)

Eevee also evolves by leveling up at 220 friendship. Check the [in-game clock](encounters.md#day-and-night) in Start. Level up from 6 AM until just before 6 PM for Espeon, or from 6 PM until just before 6 AM for Umbreon. Omanyte, Kabuto and Aerodactyl come from fossil revival. Their families produce no Day Care eggs. Marill and Wobbuffet hatch as their own species.
