# How opponents fight

[Player guide](README.md) · [Boss rosters](bosses.md) · [Moves](moves.md) · [Battlefield and terrain](terrain.md)

A Pidgey with room to circle often plays differently from a Rattata under your feet. Three things explain much of the difference. **Its loadout** determines what it could do, **its personality** influences what it prefers, and **its encounter tier** determines how quickly and reliably it can act on what it sees.

## What the opponent knows

The fighter knows its own moves, stamina, cooldowns, status and position. Its view of another fighter arrives in delayed snapshots. Those can include visible body position and velocity, public conditions, a committed windup, projectiles, beams or changes to the ground. Prediction uses that public history. Your next button press, unrevealed slots and hidden cooldowns are outside that history.

A threat gets **one read per cast**. If the foe reads Ember poorly, each new pellet from that volley inherits the poor read. Dodging the first shot is no guarantee of avoiding the others. A good read can still lead to a hit if the fighter is out of stamina, recovering, or boxed in. The percentages below measure how often the foe makes a strong **read**. Whether it gets out of the way depends on its next action.

| Story encounter | Typical time between planning passes | Commitment after travel | Look-ahead horizon | Recent-action memory | Strong read |
|---|---:|---:|---:|---:|---:|
| Wild | 0.20 s | 0.40 s | 1.6 s | 6 s | 45% |
| Ordinary trainer or Trainer Tower | 0.18 s | 0.45 s | 2.1 s | 9 s | 60% |
| Gym leader, rival, Giovanni, Elite Four, Champion or authored boss | 0.16 s | 0.50 s | 2.6 s | 12 s | 72% |

Perception delay and planning interval are separate. Each brain starts with a reaction delay drawn from 0.12–0.20 s. Encounter tuning and the tactical tier scale it, then every opponent waits an additional 0.025 seconds before acting on the snapshot. A fresh plan can be interrupted by an actual change such as a stun, a target switch or a failed action. The commitment column is added to planned travel time, up to a 2.8-second total. It gives the fighter time to follow through. [Tier settings and planner](../../runtime/mod/tactical_ai.lua) · [Snapshots and input](../../runtime/mod/wild_ai.lua) · [Encounter assignments](../../runtime/mod/leaders.lua)

## How a fighter chooses an action

```mermaid
flowchart TD
    A[Receive a delayed observation] --> B[Find reachable positions and legal actions]
    B --> C[Estimate benefit, travel time and exposure]
    C --> D[Choose among close-scoring plans]
    D --> E[Walk, aim, use a move, dodge or recover]
    E --> F[Observe the outcome and reconsider]
    F --> A
```

1. **Find useful ground.** The opponent considers its current position and possible places to stand. Travel time, walls, firing distance, cover, hazards and room to escape all matter. It limits how many sites it evaluates. A good firing lane can beat simply moving closer.
2. **Discard unusable moves.** It checks affordability, cooldown, blocking conditions, type effectiveness and whether it can reach the target. A heal, guard or status move needs a reason to spend the action. If stamina falls below its cheapest attack, recovering somewhere safe can win.
3. **Compare consequences.** It weighs damage and matchup, useful conditions, possible follow-ups, time exposed during startup, and the cost of reaching the spot. A guard can win if it prevents incoming damage. A setup move can win if another move can exploit its effect. The AI leaves a window for that follow-up before spending again on setup.
4. **Choose and commit.** Several nearly equal plans can enter the final choice. Once selected, the fighter moves, aims, holds, releases or dodges through normal combat inputs. A wall, interrupt or change of opponent can invalidate the plan. A new form, typing, moveset or changed stats prompts a fresh evaluation.

Classic and Tactical opponents can use directional influence when a hit pushes them. They hold sideways to escape repeated hits and can switch sides if a wall blocks their slide. Passive Combat Lab targets take the shove straight on.

**Example.** Against an opponent that runs sideways at steady speed, a ranged fighter can lead a shot. Changing direction breaks the evidence for that prediction. A wall can make a shot unattractive even when the matchup is favorable. Against a repeated melee approach the AI can anticipate an opening and dodge early, leaving it exposed if the expected attack never comes. [Prediction](../../runtime/mod/ai_prediction.lua) · [Spatial evaluation](../../runtime/mod/ai_model.lua) · [Reactions](../../runtime/mod/ai_reactive.lua)

## Personalities and matchups

| Style | Preferences | What you can observe |
|---|---|---|
| Pursuer | Close distance, keep a smaller stamina reserve, reward melee openings. | Rattata’s family favors pursuit. Retreating in a straight line gives it a lane. |
| Skirmisher | Maintain space, use ranged attacks and preserve an exit. | A bird with ranged options can circle. Abra’s family favors an even longer working distance and setup. |
| Terrain fighter | Value useful ground, cover, zones and effects that benefit from holding position. | A [Water Skin](passives.md#passive-water-skin) user can benefit from wet ground. A stone-family fighter with defensive moves can hold a contested area. |

Move availability comes first. A bird with only close attacks still needs to approach. An unlisted species gets a style from its loadout, including ranged versus melee options, utility moves, field effects and terrain passives. Family preferences then adjust risk, distance, reserve and interest in setup. A temporary cooldown does not change the underlying style. [Species and style rules](../../runtime/mod/ai_behavior.lua) · [Passive tactics](../../runtime/mod/ai_passives.lua)

## When prediction succeeds or fails

A fighter needs a visible, recent sample of steady movement to lead a normal attack. It needs at least 0.1 seconds of stability and an observation no older than 0.4 seconds. For a projectile, the estimate includes startup and travel time to the target. The projected point stays within 60 pixels of the observed position. A prediction into a wall or beyond the battlefield is discarded. Charged attacks, channels and special targeting moves have their own rules. [Predictive aiming](../../runtime/mod/ai_prediction.lua)

For example, walk sideways through an open lane, then repeat the approach and stop beside a wall. In the first case a ranged opponent can aim ahead. In the second its last useful sample may point at a blocked space. Even a Gym opponent can fire behind you after a sudden turn. A strong read of the projectile and the ability to reach a safe dodge endpoint are separate decisions.

## Why a trainer saved its potion or stayed in

A trainer weighs how much missing HP a medicine can actually restore. In a quiet stretch above quarter health, it can wait if Wish will land within 1.2 seconds or its own healing move is already going to cover the loss. A cure gets little value if the condition will wear off before it matters. A trainer with a matching self-cure, or a fighter using Facade to benefit from a condition, can have another reason to keep the item. It can prefer a smaller sufficient potion and save a stronger one for later. [Medicine scoring](../../runtime/mod/ai_items.lua)

A boss considering a voluntary matchup switch normally looks for a healthy reserve with at least 25% HP and a meaningful improvement in the matchup. A low HP bar alone is a poor predictor of a switch. An urgent exception is Perish Song with under 1.5 seconds left, provided a legal replacement is available. The ace restriction still applies. To test one of these decisions, record both available teams and the active fighter’s HP when the decision was made. [Matchup and countdown checks](../../runtime/mod/ai_team.lua) · [Eligible reserves](../../runtime/mod/ai_team_runtime.lua)

## Groups, trainers and bosses

- **Groups.** Each combatant has its own brain and can react to visible attacks from nearby fighters. It accounts for firing lanes, collateral and overlapping hazards. A wild Pokémon can hit another wild Pokémon. Local coordination is limited to what has become visible in the fight. In [Combat Lab](combat-lab.md) team battles, each fighter favors nearby opponents with a clear line of sight. It tends to stick with its current opponent until a better opening appears or that opponent faints. [Group observations](../../runtime/mod/ai_groups.lua)
- **Rocket reinforcements.** An eligible grunt with reserves can call after the first three seconds. A defeated teammate qualifies, or the active opponents’ combined HP fraction must be at most 50% with the player at least ten percentage points healthier. There must be room to send the next member. Calls are at least eight seconds apart, with at most three opponents active. All come from the original party. [Reinforcement rules](../../runtime/mod/rocket_reinforcements.lua)
- **Medicine.** A trainer draws from its encounter inventory. Paired trainers sharing a record also share that stock. Missing HP, a relevant ailment, the value of the trainer’s own healing moves, time pressure and the cost of using the item all influence the choice. Dealing damage below a threshold does not guarantee a potion. [Item decisions](../../runtime/mod/ai_items.lua) · [Inventory](../../runtime/mod/ai_trial.lua)
- **Switching.** Fainting can bring in a replacement at every tier. The boss tier also considers voluntary changes in single-opponent team battles, especially when the incoming matchup improves. A boss with other healthy members holds its signature ace back. The group and paired-trainer fights use their own deployment rules. [Switch scoring](../../runtime/mod/ai_team.lua) · [Party restrictions](../../runtime/mod/ai_team_runtime.lua)
- **Special opponents.** Safari wildlife uses senses and flight. The unrevealed Pokémon Tower ghost uses its story rules. Normal eligible encounters start in Tactical mode automatically. If an individual’s moves or passive lack a tactical policy, that individual can fall back to Classic. [Safari](safari.md) · [Encounter policy](../../runtime/mod/ai_trial.lua)

**Try it.** In an ordinary trainer fight, toggle F5, keep an obstacle between the two Pokémon, then step into a clear lane at the same distance. Record the selected plan, stamina and cooldowns in both positions. If you want the trainer to take more shots, those observations tell a developer whether to look at aim, willingness to approach, or the value assigned to firing.
