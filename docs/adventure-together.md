# Adventure Together

A design and implementation plan for two friends playing Kanto Rush. See the [player guide](guide/controls.md#private-union-room) for what is playable today. Numbers below are starting points for playtests.

## Current prototype

Adventure Together invites the guest into the host’s current story. The host can toggle friendly fire before sending the invitation. Each trainer keeps their own party, equipped moves, Bag, storage, Pokédex and rewards. The original short chapter remains available to automated tests.

### Full story

[The host leaves the plaza](../runtime/mod/union_journey.lua) at the Pokémon Center where they joined. The game’s field engine runs the host’s movement, NPCs, trainer sight, switches, HM checks, cutscenes, warps, League and postgame scripts. The guest stays in a separate field view with a local camera. Their map art comes from their own installation. Temporary positions, tile overrides, NPCs, dialogue and lighting follow the host. [Personal interactions](../runtime/mod/union_visit.lua) let each player talk to ordinary NPCs, shop, heal and use their Bag and PC. The guest opens Pokémon and Bag with Start or Esc. The usual party and Known Moves shortcuts work during a visit. Personal changes save on close. The host controls field effects and travel. Guest dialogue and healing use the native message window, choices and healing animation. A shared story page waits for the guest to finish a personal interaction before the host can advance it or choose an answer. Players can straddle a connected map edge within the usual distance limit. A ledge hop sends one two-tile step. Both screens use the 32-frame arc and sort trainers alongside NPCs, with partner names above the foreground. The guest hears their local map theme and both hear the encounter theme. Safari gameplay, movies and unidentified Tower ghosts remain local. Either player can end the visit. The host stays in the field and the guest returns to the plaza.

[Full story encounters](../runtime/mod/union_formation.lua) take the host’s actual roster, including randomized teams and rival starters, or a wild pair from the host’s current pool. Only the host can catch a unique opponent. The camera follows the partner running to the initiating trainer. Wild encounters keep both trainers there. Trainer battles move them into formation. The host sends the map coordinates, passability and terrain of each battlefield tile. Both screens draw the original map and use the same connected area for starting positions. Both games pause for knockout shots, recalls and send-outs. Opening throws, switches and replacements use the [solo beam animation](../runtime/mod/transfer.lua) from each trainer’s position. Both screens keep the final scene for rewards before panning home. Either trainer can pause both players manually or by browsing teammates or items. Only the player who paused controls that selection. Either trainer can still run or concede. The host’s field bridge settles the underlying encounter and resumes its script after personal rewards. It awards the normal prize once and owns trainer flags, story outcomes and blackouts. The guest never calls that bridge. The battle adjustments below also apply to the Champion as a League opponent and Giovanni as a Gym Leader.

[Two-game checks](../tests/union_journey.lua) use separate profiles and chapter jumps to cover the field handoff, Vermilion Gym, Route 6, the Power Plant, Rocket Warehouse, One Island, Lorelei, the Champion and Hall of Fame. Both players restart to verify the host’s story progress and each player’s rewards. [Roster checks](../tests/trainer_teams.lua) round-trip the 742 trainer teams with and without a shuffle, Trainer Tower entries and all 424 layouts outside Union Room maps. These checks do not play every quest branch.

### Misty walk (test fixture)

From Viridian Pokémon Center, walk south to Route 1 or north through Route 2, both forest gates, Viridian Forest and Pewter City to Pewter Gym. The host needs the Pokédex to head north. After Brock, continue through Routes 3 and 4 and Mt. Moon to Cerulean Gym. The [Nugget Bridge and Bill detour](guide/controls.md#pewter-to-cerulean) covers Routes 24 and 25, the Sea Cottage and the robbed house. The host leads transitions. The Running Shoes unlock running for both players during the walk. The guest can regroup from Start and automatically rejoins beyond 28 tiles on either axis. End walk returns both players to the same Union Room. A dropped connection also returns each player to their own plaza.

The [short walk](../runtime/mod/union_walk.lua) and [view](../runtime/mod/union_walk_view.lua) keep the real trainers at their plaza tiles and use temporary coordinates. The chapter covers 48 trainer encounters, including the host’s Cerulean rival variant. [Host-led events](../runtime/mod/union_story.lua) handle the Running Shoes, fossil choice, Bill’s rescue and the S.S. Ticket. The host approves shared dialogue. The live story VM stays at the clerk.

Either trainer can start a [wild double battle](../runtime/mod/union_wild.lua) in grass or Mt. Moon. The [host’s rolls](../runtime/mod/union_habitats.lua) use the map, time of day, encounter history and wild shuffle. Standard Route 1 keeps the original Level 3 Pidgey and Level 4 Rattata pair. Both clients run the wild AI from the same seed. Level Sync scales the guest’s EV contribution by the ratio of the temporary level to the real level. Each player has the [two-panel HUD](#interface). A faint automatically brings in the selected reserve. If a trainer’s entire party faints, they watch their partner finish. A shared victory revives only that trainer’s opening Pokémon at 1 HP and clears its status after EXP is awarded. Either player can run for both.

Win, lose or escape, both return to their walking positions with 12 safe steps each. [Personal rewards](../runtime/mod/union_rewards.lua) persist after agreement. Each cleared opponent grants both trainers 65% EXP and normal EVs. A win also pays ¥10 per wild level, personal Pay Day coins and a 25% Potion roll per trainer. The thrower owns the catch and pays for the ball. Both wild and trainer battles use [personal battle items](../runtime/mod/union_items.lua) with solo effects and separate cooldowns. Each player pays for their own consumables at settlement. The [health journal](../runtime/mod/union_health.lua) carries damage, healing, fainting, Revives and major conditions back to the party. Temporary levels and equipment changes stay in the fight. See [catching and sharing rewards](guide/controls.md#catching-and-sharing-rewards) and the [two-game driver](development.md#test-private-union-rooms).

[Trainer battles](../runtime/mod/union_trainers.lua) use the host’s defeated trainers and shuffled teams. Both players can trigger sight or talk to an opponent. The host starts the battle. Two opponents deploy where possible, with replacements from the roster. The [difficulty table](#shared-fights) applies through Misty. Both earn 80% trainer EXP or 100% for the Gym Leaders. The guest earns 75% of the normal prize. Only the host’s journal writes trainer flags, badges, TMs, story items and event progress. Each story choice saves before both walkers resume. Choose Full story for other NPCs, shops, unique encounters and travel beyond Cerulean.

## What a successful session looks like

Meet in the Viridian Union Room. The room host invites the guest and shows the adventure settings. The guest accepts after both have saved at the clerk. Walk downstairs together, head south onto Route 1, fight two wild Pokémon in real time, catch one each, earn EXP and leave with both teams intact. Either player can end the visit from the co-op menu. The guest returns to their original world.

The host owns the world. Both players own their Pokémon. A stronger guest scales down. Both players make their own combat decisions. Either save must survive the other computer disappearing.

## Milestones

1. **Walk together.** Invitation, explicit consent, roles, continued connection, two animated trainers, independent cameras and movement, host-led transitions, regroup and safe exit. First target is Viridian City. Keep both saves isolated. No story progress, battles or rewards. Test decline, conflicting requests, stale movement, a disconnect and a second walk.
2. **Fight together.** Two allied players against two wild AI opponents on Route 1. Add independent targeting, switching, fainting, victory, defeat, Level Sync and the existing two-panel battle HUD. Measure responsiveness and convergence over direct and relay connections.
3. **Grow together.** Personal EXP, EVs, money, items, catches, moves and evolution. Test interruption before, during and after each permanent write and replay each result twice. Complete the Route 1 scenario above.
4. **Challenge trainers.** Shared detection, doubles, replacements, difficulty, dialogue, payouts and host-only flags. Play from Viridian through Brock, then verify both saves independently. First campaign release candidate.
5. **Explore Kanto.** Full story follows the host’s campaign through Kanto and the Sevii Islands. Keep testing mismatched badge counts, world options, rare scripts and disconnects.
6. **Co-op features.** Optional friendly fire is available in both adventures. The remaining ideas are deferred, including partner revives, support abilities, move combinations, custom trainer teams, multi-phase bosses, challenges and end-of-session records (time, victories, catches, rescues, EXP).

## World and ownership

| State | Host | Guest |
|---|---|---|
| Location, clock, NPCs, map changes, randomizers, defeated trainers, quests, decisions, badges, Hall of Fame | Authoritative and persistent | Temporary visit, original state preserved |
| Story gifts, key items, story TMs, hidden and overworld pickups, unique captures | Keeps | No copy |
| Party, equipment, PC, personal inventory, purchases and consumables | Own | Own |
| EXP, EVs, levels, moves, evolution, ordinary catches, Pokédex records, money | Keeps | Keeps |
| Random drops | Personal roll | Personal roll |

Both trainers move independently and can pass through each other. Show movement, facing, running, bikes, surfing and an offscreen direction indicator. Warn as the pair separates, then regroup the guest near the host around 25–30 tiles. Allow manual regroup. Host leads exits, buildings, Fly and ferries. Host unlocks govern field moves and gates, even if the guest has more badges. Never grant those permissions permanently.

Either player can start a fight. Personal conversations, shops, healing, storage and party menus should allow the other player to move. Host controls shared dialogue, story choices, cutscenes, switches and puzzles. Use the host's Repel, time, shuffles and roamers. Keep Game Corner play personal, defer Safari Zone, and return to the Union Room for PvP and trades. Decide how to recognize guest milestones separately.

## Level Sync

At battle start, take the host's three highest-level healthy non-Egg Pokémon (or all eligible if fewer). Round their mean up and add two, capped at 100. Freeze that ceiling for the fight. Scale guest levels down only. With 24, 22, 20, 18 and 17 the ceiling is 24. A guest at 72 fights at 24 and earns EXP toward 73. A guest at 16 stays at 16.

Use combat copies and native stat recalculation as in [PvP](../runtime/mod/union_team.lua). Preserve HP proportion, recalculate stamina and tune EV contribution. Keep species, evolution, nature, IVs, passives, equipment, shininess and moves. Test late-game moves and fully evolved visitors before deciding on stricter limits. On return, preserve unchanged HP exactly. Round changed HP to the nearest point at the real maximum, with a minimum of one for survivors. Fainted Pokémon stay at zero for EXP and level gains. Apply the shared victory revival afterward so the guest returns with exactly 1 HP.

## Shared fights

One active Pokémon per player, independent aiming, attacks, movement, dodging, items, switching and target selection. Friendly fire starts off on each invitation. The host can toggle it with X and the guest sees the rule before accepting. It lets partner attacks connect without changing enemy protection or targeting. Test shared terrain hazards. Encourage AI to split attention, respond to threats, punish clustering and sometimes focus fire without relentlessly targeting the weaker player.

Ordinary grass and Surf encounters default to two wild opponents. Try pairs for fishing where appropriate and rare groups of three. Respect space and special encounter rules. Trainers send two when available and refill empty positions from their roster. Keep unique opponents unique. Consider custom teams for selected trainers.

| Opponent | Added levels | HP factor |
|---|---:|---:|
| Wild pair | 0 | 1.00 |
| Trainer pair | 1 | 1.05 |
| Single trainer opponent | 2 | 1.50 |
| Rival | 2 | 1.15 |
| Gym Leader | 2 | 1.25 |
| Elite Four | 3 | 1.25 |
| Solo legendary | 2 | 1.75 |

Test one applicable modifier per encounter. Favor longer fights over damage spikes. Start with full parties and try three per player for bosses if twelve reserves and actives overwhelm the challenge. Let a player replace a fainted Pokémon with brief protection while the partner keeps fighting. Spectate when out of reserves. Explore spending a Revive on a partner. If both parties fall, heal both at the host's checkpoint and initially apply the money penalty only to the host.

## Rewards and captures

Credit both players regardless of finishing hit. Within each party apply participation and Party EXP Share separately. Try 65% of normal EXP per wild opponent, 80% per trainer opponent and 100% for bosses. Two comparable wild opponents thus pay about 130% of a single encounter per player. Apply EVs independently. Try 100% of trainer money for the host and 75% for the guest. Resolve level-up and evolution prompts at safe boundaries.

Reserve a target during a throw, consume the thrower's ball and award a success only to that trainer. Release on failure. Surviving opponents keep fighting. Only the host may catch unique story Pokémon. Test simultaneous throws, full boxes, shiny alerts, brief shiny protection and a claim signal.

## Interface

Preview host, badge count, level cap and rules before consent. Start with few options. Other candidates include difficulty, Level Sync, doubles, guest catches and party limit.

Keep the battle HUD as it is in solo play. Each screen shows exactly two Pokémon panels, **your active Pokémon at bottom right** and **your current target at top left**. Cycling targets updates only your own screen. Test partners targeting different enemies, focusing the same enemy and switching targets after a catch or knockout. Do not add a partner panel or show the whole opposing team.

Consider quick messages for directions, waiting, battling, claiming a catch, focusing fire, healing and praise.

## Networking and recovery

Reuse the [private desk](../runtime/mod/union_private.lua), [relay](../installer/union.py), [motion](../runtime/mod/union_motion.lua) and [two-game driver](development.md#test-private-union-rooms). Use local assets and send only necessary state. Keep host control of shared transitions, encounter rolls, NPCs, scripts, AI, battle outcomes and rewards. Predict local movement and validate shared positions. Discard stale poses across transitions and visits. Compare direct and relay performance before committing to [PvP rollback](../runtime/mod/union_rollback.lua) for four actors, terrain, projectiles, switches and RNG.

Keep guest world state separate from the story save. Allow only explicit personal changes back. Journal permanent changes with session, battle and transaction IDs. Retry disk writes without reapplying catches, costs or rewards. Retain confirmed results across crashes and never grant unconfirmed rewards. Test cold Continue, replay, pending writes and menu interruptions.

On guest loss, let the host resume solo. On host loss, return the guest home. For a battle, try a short reconnection window, then AI takeover or safe withdrawal. No host migration. During the walking prototype both trainers return to their own plaza on exit or disconnect.
