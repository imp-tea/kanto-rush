# People, quests and solo evolutions

[Player guide](README.md) · [Map atlas](maps.md) · [Wild encounters](encounters.md) · [Boss rosters](bosses.md)

**Story and postgame spoilers.** If you are looking for a particular reward, start with [both Mt. Moon fossils](#getting-both-mt-moon-fossils), [Pokédex reports and Mew](#the-surveyor-porygon-and-mew), [the two ferry tickets](#postgame-ferry-tickets), or [trade evolutions](#evolving-without-a-trade).

## People you meet along the way

| Where and who | What changes for the player |
|---|---|
| Pallet Town, Oak and the rival | New Game opens with Oak’s introduction. Choose a starter and walk toward the lab exit. The first rival battle pauses to show movement, dodging, aiming, the move wheel, party and Bag controls, and stamina. Each prompt uses the current input device. |
| Viridian City, old man | After the Parcel sequence, he demonstrates catching a Weedle in the field. The demonstration uses his own supplies and grants no catch to your party or Pokédex. Teachy TV is retired. |
| Cerulean City, rival and bridge trainers | Approach the north bridge. The rival and the trainers intercept Red across the widened lanes. Defeat the five bridge trainers and the Rocket recruiter to clear the route to Bill. The rival has a different loadout for each starter choice. |
| S.S. Anne and Rocket Hideout | Several trainer cabins provide more fighting room. The ship rival’s approach, the Game Corner poster entrance, the hideout’s widened shutters and the lift work with the revised layouts. See the atlas for the affected floors. |
| Lavender Town, Pokémon Tower | The Silph Scope reveals tower ghosts. At the stairs from 6F to 7F the revealed mother Marowak is level 30. Put her to rest in battle. This story encounter cannot be caught. Rescue Mr. Fuji for the Poké Flute, then use it at the sleeping Snorlax on Route 12 or 16. |
| Celadon Department Store, vitamin clerk | The 5F vitamin seller stocks the new Ability Capsule for ¥2,000. See the item page before spending one on a dual type. |
| Fuchsia Gym, Koga | Navigate the invisible walls to reach Koga the first time. Speaking to him lowers the maze walls for the fight. The floor stays open for return visits, including saves that already have the Soul Badge. |
| Fuchsia Safari gate and rest houses | Park staff explain the timed hunt. The Start menu shows time and balls remaining. Visit the Safari guide for sneaking, visible wildlife and bait. |
| Fuchsia Move Deleter and Two Island Move Reminder | Both have retired. Open the individual Pokémon’s Summary to rearrange its Known Moves. TMs and tutors can permanently add eligible field moves. |
| Kanto move tutors and Cape Brink | The 15 one-time FireRed tutors teach their move to the chosen individual’s permanent Known Moves. At Cape Brink on Two Island, lead with a maximum-friendship (255) Venusaur, Charizard or Blastoise for Frenzy Plant, Blast Burn or Hydro Cannon respectively. Each of the three lessons is available once per save. |
| Three Island bikers and Five Island Rocket Warehouse | Beat the bikers to open northern Three Island and Bond Bridge. The biker boss, both Warehouse Admins and scientist Gideon have authored field loadouts. The Warehouse still follows its door/password quest. |

The original badge expert, Trainer Tips signs and other townspeople now describe field mechanics such as timed status, aiming, party EXP, and HM use. For a puzzle that behaves differently depending on the direction of approach, give the map and the doorway, bridge lane or stair involved. [Changed dialogue](../../runtime/mod/field_dialogue.lua) · [Story map events](../../runtime/mod/map_story.lua) · [Move lessons](../../runtime/mod/machines.lua) · [Safari Zone](safari.md)

## Getting both Mt. Moon fossils

1. After fighting the Super Nerd on **Mt. Moon B2F**, choose either the Dome Fossil (Kabuto) or the Helix Fossil (Omanyte).
2. Take your choice to the scientist in the **Cinnabar Pokémon Lab experiment room**. Return and collect the revived Pokémon. Handing over the fossil is only the first half of this step.
3. Revisit the same Super Nerd. He gives you the opposite fossil once. If your Bag is full, make room and speak to him again.
4. Return to Cinnabar to revive the second species. Old Amber has its own revival and does not unlock this gift by itself. [Fossil quest](../../runtime/mod/second_fossil.lua)

## The surveyor, Porygon and Mew

| Where | How the encounter or service works |
|---|---|
| **Cerulean Pokémon Center**, scientist on the right | Once you own a Pokédex, pay ¥500 for one unseen species that has a wild habitat on a map you have visited. The report registers it as seen and opens its habitat information. Reports for regional species beyond Kanto require the National Dex. Legendary and mythical species are excluded. A report supplies no caught entry. |
| **Power Plant**, blinking terminal on the west wall | Bring a Pokémon that can battle and a Thunderstone. Confirm to spend the stone and encounter a level 32 Porygon. Bring another stone to repeat the encounter. |
| **Pokémon Mansion B1F**, western room | Mew appears after the Pokédex has recorded **100 distinct caught species**. Boxed and previously obtained species count. Talk to Mew for a level 50 fight. After an escape or knockout, leave the basement and return to try again. Once caught, Mew stops appearing. |

[Survey and Mew encounter](../../runtime/mod/pokedex_fieldwork.lua) · [Pokédex eligibility](../../runtime/mod/encounters.lua) · [Porygon terminal](../../runtime/mod/porygon_terminal.lua)

## Postgame ferry tickets

Enter the Hall of Fame and advance Celio’s One Island quest through delivery of the **Ruby** to receive the **Rainbow Pass**. Two people can then give you event tickets. You can claim the tickets in either order. Both destinations use the Vermilion ferry.

| Speak to | Reward | What to do there |
|---|---|---|
| The Vermilion ferry sailor, or approach the boarding strip | **MysticTicket → Navel Rock** | Follow the descent to Lugia at the base and the climb to Ho-Oh at the summit. Both are level 70. |
| The scientist at the space exhibit upstairs in the **Pewter Museum** | **AuroraTicket → Birth Island** | Solve the moving triangle by approaching it in the required number of steps. Flight pauses during the puzzle. Completing it releases level 30 Deoxys in FireRed’s Attack Forme. |

If a gift does not fit in the Bag, make room and speak to the giver again. Celio’s later **Sapphire** delivery unlocks a different reward. It starts the roaming beasts, one at a time, and all three can be caught on the same save. The encounter atlas lists the starter-dependent first beast and what happens after escape, capture or knockout. Solving Tanoby Key also opens the Unown encounters in the Tanoby ruins. [MysticTicket](../../runtime/mod/mystic_ticket.lua) · [AuroraTicket](../../runtime/mod/aurora_ticket.lua) · [Roaming beasts](encounters.md#encounters-you-trigger) · [Tanoby Key](../../runtime/mod/unown_key.lua)

## Evolving without a trade

A qualifying **level-up at level 40 or higher** replaces the trade for these species. For an item evolution, equip the item before gaining the level. A completed item evolution consumes the held item. These branches work before or after receiving the National Dex.

| Pokémon you level up | Hold | Result |
|---|---|---|
| Kadabra / Machoke / Graveler / Haunter | No evolution item required | Alakazam / Machamp / Golem / Gengar respectively |
| Poliwhirl | King’s Rock | Politoed |
| Slowpoke | King’s Rock | Slowking. Holding the rock also skips the ordinary Slowbro prompt at level 37. |
| Onix / Scyther | Metal Coat | Steelix / Scizor respectively |
| Seadra | Dragon Scale | Kingdra |
| Porygon | Up-Grade | Porygon2 |
| Clamperl | DeepSeaTooth / DeepSeaScale | Huntail / Gorebyss respectively |

[Held items](items.md#held-equipment) · [Engine changes for the story build](../../runtime/engine/)
