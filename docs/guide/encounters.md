# Wild encounter atlas

[Player guide](README.md)

If you chose Charmander, you can still catch both other starters. Look for Squirtle on Route 6 and Bulbasaur on Route 25. Their percentages below apply **after a grass encounter is rolled on that route**. Walking 25 steps does not guarantee a 4% encounter.

## Added habitat slots

| Pokémon | Where | Method | Level | Base share |
|---|---|---|---|---|
| Bellsprout | Route 24 | Grass | 10–12 | 4% |
| Bulbasaur | Route 25 | Grass | 10–12 | 4% |
| Charmander | Route 4 | Grass | 8–10 | 4% |
| Eevee | Route 7 | Grass | 18–20 | 4% |
| Farfetch’d | Route 12 | Grass | 23–26 | 4% |
| Hitmonchan | Victory Road 1F | Floor | 40–44 | 2% |
| Hitmonlee | Victory Road 2F | Floor | 40–44 | 2% |
| Jynx | Seafoam Islands B3F | Floor | 30–34 | 3% |
| Lickitung | Three Island Berry Forest | Grass | 32–36 | 4% |
| Magmar | Mt. Ember Exterior | Grass | 34–38 | 4% |
| Mr. Mime | Route 5 | Grass | 12–15 | 3% |
| Ninetales | Pokémon Mansion 3F | Floor | 32–36 | 2% |
| Pinsir | Safari Zone East | Grass | 23–28 | 4% |
| Sandshrew | Route 11 | Grass | 12–15 | 4% |
| Sandslash | Route 23 | Grass | 38–42 | 2% |
| Slowbro | Seafoam Islands B4F | Surf | 37–40 | 2% |
| Slowpoke | Fuchsia City | Good Rod | 15–20 | 4% |
| Squirtle | Route 6 | Grass | 12–14 | 4% |
| Starmie | Cinnabar Island | Super Rod | 30–35 | 2% |
| Staryu | Vermilion City | Good Rod | 15–20 | 4% |
| Victreebel | Safari Zone East | Grass | 28–32 | 2% |
| Vulpix | Route 8 | Grass | 16–18 | 4% |
| Weepinbell | Route 13 | Grass | 24–27 | 2% |

The two Safari Zone East grass entries feed the park’s land wildlife pool. Look for a visible resident there. [Safari encounters](safari.md)

## Johto species in the Sevii Islands

Each guest shares specific slots with a native species. The two split those slots evenly and inherit their level range. A 50/50 split within a slot can still produce a rare encounter across the entire area.

| Pokémon | Where and how | Shares slots with |
|---|---|---|
| Marill | Surf at Four Island, the Icefall Cave entrance or Ruin Valley. Also search Ruin Valley grass. | Wooper |
| Sneasel | Walk on Icefall Cave 1F or B1F. | Delibird |
| Misdreavus | Walk in Lost Cave rooms 1–14. More slots are shared in the four treasure rooms (11–14). | Murkrow |
| Remoraid | Super Rod at Resort Gorgeous, Water Labyrinth, Five Isle Meadow, Memorial Pillar, Outcast Island, Green Path, Water Path, Trainer Tower or Tanoby Ruins. | Qwilfish |
| Mantine | Surf by Trainer Tower or Tanoby Ruins. | Tentacool |

## Encounters you trigger

| Pokémon | Where | How to start or retry |
|---|---|---|
| Porygon, Lv. 32 | Power Plant, blinking terminal on the west wall | Bring a healthy battler and one Thunderstone. Confirm to spend it. Another stone powers another attempt. |
| Mew, Lv. 50 | Western room of Pokémon Mansion B1F | Register 100 distinct species as **caught**, then enter the basement and interact with Mew. After fleeing or a knockout, leave and re-enter. Catching Mew retires the encounter. |
| Snorlax, Lv. 30 | Roadblocks on Routes 12 and 16 | Play the Poké Flute. Red steps back to give the sleeping Pokémon room. |
| Raikou, Entei and Suicune, Lv. 50 | Roaming in Kanto after Celio receives the Sapphire | One roams at a time. Bulbasaur starts with Entei, Charmander with Suicune, Squirtle with Raikou. Catch one to start the next uncaught beast in Raikou → Entei → Suicune order. An escape preserves its HP and major status. A knockout reopens the hunt with restored HP. |
| Lugia and Ho-Oh, Lv. 70 | Navel Rock base and summit | Obtain the MysticTicket and board the Vermilion ferry. |
| Deoxys, Lv. 30 | Birth Island | Obtain the AuroraTicket, then solve the moving triangle puzzle. |

See [quest gates and tickets](quests.md) for the ferry and both fossils. For catches made with bait or rocks, see the [Safari Zone](safari.md).

## Why the odds change

Ordinary random checks that FireRed accepts have a further 50% admission roll. Within a map, each eligible species that you miss gains a relative weight multiplier of 1.08 per miss. Seeing the species clears its streak. Switching rods changes which species can accrue misses. A species in more than one habitat on that map shares its history. These are relative weights, so doubling a weight would not automatically double the final percentage.

An ordinary group can contain two or three wild Pokémon. At or below the top level of the pool the base chances are 12% for two and 3% for three. Each level above that maximum adds 1.2 and 0.4 percentage points, capped at 30% and 10%. Repel or insufficient clear space can reduce the group. Scripted and roaming opponents fight alone. Cycle targets before throwing a ball. After a catch or knockout the surviving opponents can keep fighting.

**In-game lookup.** The scientist in Cerulean Pokémon Center sells habitat reports for ¥500. A report adds a *seen* entry for a species from a visited map. The Pokédex Area page lists habitats and supports left/right browsing.

[Added slots and Sevii pairings](../../runtime/mod/encounters.lua) · [Miss weighting](../../runtime/mod/wild_frequency.lua) · [Group size](../../runtime/mod/wild_groups.lua) · [Roamers](../../runtime/mod/roaming_beasts.lua)
