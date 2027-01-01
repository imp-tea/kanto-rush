# Your first field battles

[Player guide](README.md) · [Control reference](controls.md) · [Move index](moves.md) · [Opponent AI](opponents.md)

## From Oak’s lab to Route 1

1. Choose **New Game**, choose your [New Game options](controls.md#new-game-options) and finish creating your trainer. Leave your house and head north from Pallet Town. Follow him back to the lab, pick a starter, then walk toward the exit. The rival challenges you.
2. When the combat tutorial finishes, move **your Pokémon** with the left stick or WASD. Red stays behind. Face the other starter, move into range and try one of the attacks on your four shoulder buttons or number keys 1–4.
3. Watch the opponent begin an attack. Step to the side of its path or dodge with A / Space. Leave **10 stamina** for a dodge. While a move is cooling down you can reposition or use another ready move.
4. After the battle, open the lead’s **Known Moves** with LB or M. Highlight a move to read it or put it on an input. Press X on an open stretch of the overworld to try your follower’s moves. Press X again to return to Red. [Controls and settings](controls.md)

If you lose money after a trainer or wild battle, the last message before you black out shows the amount. The amount depends on your badges and your highest-level party Pokémon. You can only lose as much as you have.

## How the battle camera follows you

**Start → Option → Battle Options → Battle Camera** lets you choose **Dynamic** (the default) or **Static**. Static keeps the usual map zoom throughout the fight and skips knockout close-ups.

With Dynamic, the camera adjusts the zoom as it first pans toward the wild Pokémon, then holds that zoom on the way back. With [target lock](controls.md#in-a-field-battle) on, the camera moves closer as you close the gap and pulls back as you separate. In a group, other active fighters can widen the view. Turn off target lock with **Q** or a click of the right stick to center the view on your Pokémon at your usual map zoom. Your HP bars and controls stay the same size.

In story battles, a knockout blow starts a brief slow-motion close-up as soon as it connects. This takes the place of the usual [hit stop](#hit-stop-and-stagger). When a trainer has another Pokémon, the camera pulls back to map zoom as it pans to the trainer. It stays wide for the messages and throw, then eases back to the fighters. Longer pans take a little more time. In a continuing wild group, the camera holds the close-up through the faint message and rewards, then pans to your next target. The Combat Lab plays the close-up at the end of the fight. Private Union Room battles keep running at their usual speed.

## Does Speed matter?

**Speed sets your Pokémon’s walking pace in battle and when you [control your follower with X](controls.md#on-foot).** Each species has a natural pace determined by its base Speed. The Speed on your Pokémon’s summary determines where it falls between 75% and 150% of that pace. Early Speed gains make the biggest difference. At level 25, Rapidash covers about three tiles for every two Slowpoke walks.

Opponents use the same rule. If a Pokémon levels up or evolves between opponents, its pace updates before fighting resumes. Training Speed leaves attack startup, shot speed, cooldowns, dodges and escape time unchanged. [Stamina recovery](#how-stamina-grows) depends on the species’ base Speed.

Here’s how many tiles each Pokémon walks in one second at full stick tilt on clear ground. These examples use a neutral nature, 15 Speed IVs, no EVs and no bonuses. You can try these levels in the [Combat Lab](combat-lab.md), even below the usual evolution level.

| Pokémon | Lv. 1 | Lv. 10 | Lv. 25 | Lv. 50 | Lv. 100 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Slowpoke | 1.50 | 1.99 | 2.43 | 2.74 | 3.00 |
| Wartortle | 2.04 | 2.73 | 3.29 | 3.73 | 4.08 |
| Charmander | 2.10 | 2.80 | 3.39 | 3.84 | 4.20 |
| Pikachu | 2.27 | 3.04 | 3.67 | 4.16 | 4.54 |
| Rapidash | 2.35 | 3.13 | 3.80 | 4.30 | 4.71 |
| Electrode | 2.50 | 3.34 | 4.04 | 4.58 | 5.00 |

The [walking formula](../../runtime/mod/damage.lua) compares your Pokémon’s Speed with the level 1 and level 100 Speed stats for its species using the example settings above. A Speed-boosting nature or training can help it reach the ceiling early. Terrain, [Fleet](passives.md#passive-fleet) and other movement effects apply afterward.

The [Thunder Badge](travel.md#badges-and-field-moves) adds 10% to your Pokémon’s walking pace in story battles and follower practice. In battle, [X Speed](items.md#using-the-battle-bag) gives a 50% walking boost for 10 seconds. For faster attack startup, try [Quick Claw](items.md) for the holder’s first four move uses. [Field controls](../../runtime/mod/main.lua) · [Movement and timing](../../runtime/kernel/sim.lua)

## How stamina grows

Open **Summary → Known Moves** to see **Max STA** and how much stamina your Pokémon normally recovers each second. The blue bar starts full. Each level you train adds **1 max stamina**. Catching a Pokémon early gives it more time to earn that bonus.

- **Wild Pokémon** gain 0.75 stamina for every level above level 1. Round the total once to the nearest whole point, with halves rounding up. A catch keeps those points and earns 1 per level from then on. Starters and gifts use their level when received.
- **Hatched Pokémon** get the full 1 point per level above level 1, including their first few levels. Opposing trainers and [Combat Lab](combat-lab.md) fighters also get full growth.
- **Trading** preserves the original met level. **Evolution** updates the species stats and keeps the training bonus. If the Pokémon levels up between opponents, it keeps the stamina it already spent.

For example, Pikachu starts with 91 stamina and recovers 14.4 per second on the field. Here’s how its training history affects the same Pokémon at level 100.

| Pikachu’s origin | Wild growth | Full growth | Max STA at Lv. 100 |
| --- | ---: | ---: | ---: |
| Hatched | 0 | 99 | 190 |
| Caught at Lv. 5 | 3 | 95 | 189 |
| Caught at Lv. 51 | 38 | 49 | 178 |
| Caught at Lv. 100 | 74 | 0 | 165 |

**Species stats.** Base HP sets starting stamina, from 90 to 115. Base Speed sets active recovery, from 13 to 15 per combat second. At 70 base HP and 70 base Speed, the starting values are 100 stamina and 14 per second. Every 4 base HP changes capacity by 1 and every 5 base Speed changes recovery by 0.1, rounded to the nearest step. IVs, EVs and nature have no effect on either value. Some bosses recover 5% faster. [Stamina rules](../../runtime/mod/stamina.lua) · [Spending and recovery](controls.md#in-a-field-battle)

## Move clashes

Meet a single-hit strike head-on with another single-hit strike, or intercept an airborne shot with a shot of your own. Time it so the attacks touch before either lands.

**[Wide Slash](moves.md#move-wide-slash)** can also cut one incoming enemy shot during its 150 ms swing. Face the shot as it enters the 120° arc. The nearest eligible shot goes first, regardless of power. You can still hit a foe with the same swing. Cover blocks the cut, and the rest of a volley keeps coming. Beams, streams, status moves and shots without a defined base power pass through the swing.

**Melee timing.** Once one strike is active, the other can tie in the last **50 ms of its windup** (about three frames at 60 FPS). Both strikes must already be aimed and positioned to touch. Two windups cannot clash, and the grace window never lets a move deal damage early.

**Check base power in Known Moves.** If the weaker attack has at least half the stronger attack’s power, both cancel. Scratch (40) can stop Drill Peck (80) exactly at the limit. Tackle (35) loses to Drill Peck, which continues and can still hit. Speed gives no tie-break.

- **Melee.** Each Pokémon must aim within 60° of the direction toward its opponent. On a tie, both Pokémon flash and the camera shakes during a 220 ms freeze. Each slides back up to eight pixels (half a tile) during the 0.15-second recovery and gets back **half the stamina it spent**. Cooldowns and the delay before stamina regenerates continue normally. A breakthrough requires two active strikes and gives no refund.
- **Shots.** Only the colliding shots are consumed on a tie. The rest of a volley keeps flying. Shots give no stamina refund. [Elemental reactions](terrain.md#projectiles-cover-and-switching) take priority over power.
- **Exceptions.** Beams, held streams, grabs, multi-hit melee moves, status moves and ground hazards keep their usual behavior. Attacks without a defined base power skip the ordinary power comparison.

## Hit stop and stagger

On a damaging hit, the fight pauses briefly at contact (**hit stop**). Bigger hits can hold the frame longer. When the action resumes, the target usually needs a moment to act again (**hit stun**). An armored windup can resist that stagger.

| Steel move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Metal Claw](moves.md#move-metal-claw) | 75 ms | 275 ms |
| [Steel Wing](moves.md#move-steel-wing) | 100 ms | 300 ms |
| [Iron Tail](moves.md#move-iron-tail) | 125 ms | 350 ms |
| [Meteor Mash](moves.md#move-meteor-mash) | 150 ms | 400 ms |

| Dragon move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Dragon Claw](moves.md#move-dragon-claw) | 125 ms | 350 ms |
| [Dragon Rage](moves.md#move-dragon-rage) | 150 ms | 375 ms |
| [Dragonbreath](moves.md#move-dragonbreath) | 100 ms | 300 ms |
| [Twister](moves.md#move-twister) | 90 ms | 275 ms |
| [Outrage](moves.md#move-outrage) · first two swings | 75 ms | 240 ms |
| Outrage · third swing | 150 ms | 400 ms |

Outrage swings every 280 ms of combat time. The first two staggers leave a short chance to dodge between swings. The third swing gets its full stagger even if the first two missed.

| Bug move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Fury Cutter](moves.md#move-fury-cutter) | 75 ms | 275 ms |
| [Leech Life](moves.md#move-leech-life) | 83 ms | 275 ms |
| [Megahorn](moves.md#move-megahorn) | 150 ms | 400 ms |
| [Pin Missile](moves.md#move-pin-missile) · earlier shots | 30 ms | 190 ms |
| Pin Missile · final shot | 100 ms | 300 ms |
| [Signal Beam](moves.md#move-signal-beam) | 100 ms | 300 ms |
| [Silver Wind](moves.md#move-silver-wind) | 90 ms | 280 ms |
| [Twineedle](moves.md#move-twineedle) · earlier shots | 60 ms | 230 ms |
| Twineedle · final shot | 100 ms | 300 ms |

| Ghost move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Astonish](moves.md#move-astonish) | 100 ms | 290 ms |
| [Lick](moves.md#move-lick) | 75 ms | 260 ms |
| [Night Shade](moves.md#move-night-shade) | 110 ms | 320 ms |
| [Shadow Ball](moves.md#move-shadow-ball) | 125 ms | 350 ms |
| [Shadow Punch](moves.md#move-shadow-punch) | 100 ms | 300 ms |

| Poison move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Acid](moves.md#move-acid) | 75 ms | 260 ms |
| [Poison Fang](moves.md#move-poison-fang) | 100 ms | 320 ms |
| [Poison Sting](moves.md#move-poison-sting) | 60 ms | 240 ms |
| [Sludge Bomb](moves.md#move-sludge-bomb) | 125 ms | 350 ms |
| [Sludge](moves.md#move-sludge) | 90 ms | 300 ms |
| [Smog](moves.md#move-smog) | 83 ms | 280 ms |

[Shadow Ball](moves.md#move-shadow-ball) checks for confusion before the hit shortens it. Against a confused target, an unblocked hit lowers Special Defense by one stage for six seconds. An existing two-stage drop keeps its strength and remaining time.

The last projectile in Pin Missile or Twineedle gets the stronger impact even if earlier shots missed. A missed final shot gives no extra stagger.

| Ice move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Aurora Beam](moves.md#move-aurora-beam) · per pulse | 40 ms | 45 ms |
| [Blizzard](moves.md#move-blizzard) · per pulse | 30 ms | 45 ms |
| [Ice Punch](moves.md#move-ice-punch) | 110 ms | 325 ms |
| [Icicle Spear](moves.md#move-icicle-spear) · first two shots | 50 ms | 200 ms |
| Icicle Spear · final shot | 100 ms | 290 ms |
| [Icy Wind](moves.md#move-icy-wind) | 75 ms | 265 ms |
| [Powder Snow](moves.md#move-powder-snow) | 85 ms | 275 ms |
| [Sheer Cold](moves.md#move-sheer-cold) | 160 ms | 400 ms |

| Ground move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Bone Club](moves.md#move-bone-club) | 120 ms | 330 ms |
| [Bone Rush](moves.md#move-bone-rush) · first two shots | 50 ms | 190 ms |
| Bone Rush · final shot | 105 ms | 300 ms |
| [Bonemerang](moves.md#move-bonemerang) | 85 ms | 255 ms |
| [Dig](moves.md#move-dig) | 125 ms | 350 ms |
| [Earthquake](moves.md#move-earthquake) | 150 ms | 380 ms |
| [Fissure](moves.md#move-fissure) | 165 ms | 410 ms |
| [Magnitude](moves.md#move-magnitude) | 125 ms | 330 ms |
| [Mud Shot](moves.md#move-mud-shot) | 85 ms | 270 ms |
| [Mud-Slap](moves.md#move-mud-slap) | 65 ms | 245 ms |
| [Sand Tomb](moves.md#move-sand-tomb) · initial hit | 75 ms | 250 ms |

| Rock move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Ancientpower](moves.md#move-ancientpower) | 105 ms | 310 ms |
| [Rock Blast](moves.md#move-rock-blast) · first two shots | 60 ms | 215 ms |
| Rock Blast · final shot | 115 ms | 325 ms |
| [Rock Slide](moves.md#move-rock-slide) | 125 ms | 340 ms |
| [Rock Throw](moves.md#move-rock-throw) | 95 ms | 290 ms |
| [Rock Tomb](moves.md#move-rock-tomb) | 115 ms | 325 ms |
| [Rollout](moves.md#move-rollout) | 80 ms | 265 ms |

Bone Rush, Icicle Spear and Rock Blast each fire three shots. The third gets its heavier impact even if the first two miss. Aurora Beam and Blizzard use short holds on each damaging pulse. Weather, Spikes and the later damage ticks from Sand Tomb do not add hit stop.

| Grass move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Absorb](moves.md#move-absorb) | 75 ms | 250 ms |
| [Frenzy Plant](moves.md#move-frenzy-plant) | 145 ms | 365 ms |
| [Giga Drain](moves.md#move-giga-drain) | 130 ms | 340 ms |
| [Magical Leaf](moves.md#move-magical-leaf) | 85 ms | 265 ms |
| [Petal Dance](moves.md#move-petal-dance) · first two swings | 65 ms | 220 ms |
| Petal Dance · third swing | 125 ms | 335 ms |
| [Razor Leaf](moves.md#move-razor-leaf) | 90 ms | 280 ms |
| [Solarbeam](moves.md#move-solarbeam) | 150 ms | 380 ms |
| [Vine Whip](moves.md#move-vine-whip) | 85 ms | 255 ms |

Petal Dance swings every 280 ms. Steer the last swing toward a dodging foe to catch it with the longer stagger.

| Dark move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Beat Up](moves.md#move-beat-up) · first two strikes | 55 ms | 250 ms |
| Beat Up · third strike | 115 ms | 310 ms |
| [Bite](moves.md#move-bite) | 100 ms | 285 ms |
| [Crunch](moves.md#move-crunch) | 145 ms | 365 ms |
| [Faint Attack](moves.md#move-faint-attack) | 95 ms | 280 ms |
| [Knock Off](moves.md#move-knock-off) | 105 ms | 305 ms |
| [Pursuit](moves.md#move-pursuit) | 110 ms | 315 ms |
| [Thief](moves.md#move-thief) | 85 ms | 265 ms |

Beat Up delivers its three strikes 170 ms apart. The third gets the stronger impact even if the first two miss. Bite adds 300 ms of stagger when it interrupts an unarmored windup.

Try [Taunt](moves.md#move-taunt) before Thief. While the foe is taunted, Thief can steal up to **16 stamina** on a hit, twice its usual 8. The transfer stops when the foe runs out or your bar fills.

| Flying move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Aerial Ace](moves.md#move-aerial-ace) | 90 ms | 265 ms |
| [Aeroblast](moves.md#move-aeroblast) | 150 ms | 375 ms |
| [Air Cutter](moves.md#move-air-cutter) | 85 ms | 260 ms |
| [Bounce](moves.md#move-bounce) | 125 ms | 335 ms |
| [Drill Peck](moves.md#move-drill-peck) | 115 ms | 315 ms |
| [Fly](moves.md#move-fly) | 145 ms | 370 ms |
| [Gust](moves.md#move-gust) | 85 ms | 255 ms |
| [Peck](moves.md#move-peck) | 70 ms | 235 ms |
| [Sky Attack](moves.md#move-sky-attack) | 170 ms | 425 ms |
| [Vacuum-Cut](moves.md#move-vacuum-cut) | 95 ms | 275 ms |
| [Wing Attack](moves.md#move-wing-attack) | 100 ms | 285 ms |

Gust costs 22 stamina and cools down in 3.6 seconds. Aim along the edge of a Spore cloud to [push it out of your path](terrain.md#moving-clouds-and-fire), even if you miss the foe.

| Water move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Clamp](moves.md#move-clamp) | 125 ms | 315 ms |
| [Crabhammer](moves.md#move-crabhammer) | 160 ms | 380 ms |

**Clamp** pins the target in place for 1.2 seconds. Watch the shell edges at its feet. Once the hit stun ends, the trapped foe can still attack. **Crabhammer** has an armored windup. It breaks [ice](terrain.md#reading-the-ground) ahead of you even on a miss. Landing the blow launches the foe and leaves a puddle.

| Normal move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Bind](moves.md#move-bind) | 90 ms | 260 ms |
| [Body Slam](moves.md#move-body-slam) | 135 ms | 360 ms |
| [Constrict](moves.md#move-constrict) | 75 ms | 240 ms |
| [Cut](moves.md#move-cut) | 105 ms | 290 ms |
| [Dizzy Punch](moves.md#move-dizzy-punch) | 150 ms | 365 ms |
| [Double-Edge](moves.md#move-double-edge) | 150 ms | 400 ms |
| [Egg Bomb](moves.md#move-egg-bomb) | 120 ms | 320 ms |
| [Explosion](moves.md#move-explosion) | 190 ms | 430 ms |
| [Extremespeed](moves.md#move-extremespeed) | 105 ms | 300 ms |
| [Fake Out](moves.md#move-fake-out) | 85 ms | 240 ms |
| [False Swipe](moves.md#move-false-swipe) | 85 ms | 250 ms |
| [Flail](moves.md#move-flail) | 95 ms | 280 ms |
| [Guillotine](moves.md#move-guillotine) | 180 ms | 430 ms |
| [Headbutt](moves.md#move-headbutt) | 100 ms | 270 ms |
| [Horn Attack](moves.md#move-horn-attack) | 115 ms | 320 ms |
| [Horn Drill](moves.md#move-horn-drill) | 170 ms | 420 ms |
| [Hyper Beam](moves.md#move-hyper-beam) | 190 ms | 460 ms |
| [Hyper Fang](moves.md#move-hyper-fang) | 110 ms | 300 ms |
| [Hyper Voice](moves.md#move-hyper-voice) | 160 ms | 360 ms |
| [Mega Kick](moves.md#move-mega-kick) | 100–175 ms | 300 ms |
| [Mega Punch](moves.md#move-mega-punch) | 85–160 ms | 250 ms |
| [Pay Day](moves.md#move-pay-day) | 75 ms | 240 ms |
| [Pound](moves.md#move-pound) | 95 ms | 260 ms |
| [Present](moves.md#move-present) | 105 ms | 290 ms |
| [Quick Attack](moves.md#move-quick-attack) | 70 ms | 235 ms |
| [Rapid Spin](moves.md#move-rapid-spin) | 85 ms | 255 ms |
| [Scratch](moves.md#move-scratch) | 70 ms | 230 ms |
| [Secret Power](moves.md#move-secret-power) | 105 ms | 265 ms |
| [Selfdestruct](moves.md#move-selfdestruct) | 155 ms | 360 ms |
| [Skull Bash](moves.md#move-skull-bash) | 160 ms | 390 ms |
| [Slam](moves.md#move-slam) | 140 ms | 350 ms |
| [Slash](moves.md#move-slash) | 90 ms | 265 ms |
| [Snore](moves.md#move-snore) | 110 ms | 275 ms |
| [Sonicboom](moves.md#move-sonicboom) | 95 ms | 260 ms |
| [Stomp](moves.md#move-stomp) | 145 ms | 500 ms |
| [Strength](moves.md#move-strength) | 140 ms | 340 ms |
| [Super Fang](moves.md#move-super-fang) | 125 ms | 320 ms |
| [Swift](moves.md#move-swift) | 85 ms | 265 ms |
| [Tackle](moves.md#move-tackle) | 85 ms | 250 ms |
| [Take Down](moves.md#move-take-down) | 140 ms | 400 ms |
| [Uproar](moves.md#move-uproar) | 125 ms | 310 ms |
| [Vicegrip](moves.md#move-vicegrip) | 130 ms | 295 ms |
| [Wide Slash](moves.md#move-wide-slash) | 130 ms | 320 ms |
| [Wrap](moves.md#move-wrap) | 105 ms | 275 ms |

| Three-hit move | First two hits, minimum stop / stun | Third hit, minimum stop / stun |
|---|---:|---:|
| [Comet Punch](moves.md#move-comet-punch) | 75 / 305 ms | 150 / 370 ms |
| [Doubleslap](moves.md#move-doubleslap) | 65 / 305 ms | 125 / 320 ms |
| [Fury Attack](moves.md#move-fury-attack) | 55 / 265 ms | 120 / 315 ms |
| [Fury Swipes](moves.md#move-fury-swipes) | 60 / 205 ms | 115 / 300 ms |
| [Spike Cannon](moves.md#move-spike-cannon) | 50 / 200 ms | 110 / 320 ms |
| [Thrash](moves.md#move-thrash) | 75 / 305 ms | 155 / 370 ms |
| [Tri Attack](moves.md#move-tri-attack) | 50 / 250 ms | 105 / 310 ms |

The third strike gets the longer pause even if the first two miss. **Fury Swipes** strikes every 280 ms, leaving a 75 ms window to dodge after a clean hit. **Comet Punch** pushes the foe away on the second punch. Its last hit is a traveling shockwave, so a foe can escape by moving out of its path.

[Barrage](moves.md#move-barrage) fires four seeds. The first three give 45 ms of minimum hit stop and 200 ms of hit stun each. Watch for the larger fourth seed. It knocks the foe back and gives 115 ms of minimum hit stop and 310 ms of hit stun even if the earlier seeds missed. Misses still grow allied cover.

**Bind** links you to a foe for 2.5 seconds. Both of you walk at half speed and lose the ability to dodge. The tether pulses every half second as the foe takes damage. **Wrap** roots the target for up to two seconds. The purple coils release when you dodge or move too far away. **Constrict** halves the foe’s walking speed for 3.5 seconds and leaves both fighters free to dodge.

**Secret Power** samples [the ground under you](terrain.md#reading-the-ground) when you strike. Grass slows the target by 30% for four seconds. Water pushes the foe 20 pixels before passive effects. Other ground adds 250 ms of stagger against an unarmored foe.

**Selfdestruct** hits within 48 pixels after 0.45 seconds. **Explosion** hits within 65 pixels after 0.75 seconds. The ring fills as release approaches. Get your whole body clear or put [solid cover](terrain.md#breakable-cover) between you and the attacker. Both moves break exposed cover and clear enemy Spikes. The user faints on release even if the blast misses.

Hold **Mega Punch** or **Mega Kick** for 1.25 seconds to reach full charge. Watch for the flash at the fist or foot. Damage rises from 25% to 125% of the move’s power as the minimum hit stop increases. A full charge breaks [a boulder, ice block or hedge section](terrain.md#breakable-cover) in one blow. Mega Punch also inflicts a stun lasting 0.2 to 1.5 seconds, overlapping the hit stun. Mega Kick springs back after its lunge.

**Slash** cuts exposed webs and **Slam** shatters ground ice in front of you, even on a miss. Dodge through a damaging attack and use Slash within 0.7 seconds for a stronger swing that can cut a hedge in one hit. The outer third of Slam’s reach knocks foes farther away.

**Strength** drives a foe up to 50 pixels. Hitting a wall or solid cover adds 250 ms of stagger. If the obstacle is breakable, the foe stops there and [breaks it](terrain.md#breakable-cover). **Guillotine** can cut through a hedge section in one swing.

**Present** bursts on contact. If it travels the full 145 pixels without hitting anything, it leaves a wrapped gift for three seconds. The first fighter below full stamina to touch it regains up to 18 stamina. Either team can claim it, including the thrower.

**Skull Bash** adds 200 ms of stagger if the knockback drives the foe into a wall or solid cover. **Horn Drill** breaks a boulder, ice block or hedge section in one thrust. The obstacle still shields a fighter behind it.

**Headbutt** adds 300 ms of stagger when you interrupt an unarmored windup. Start **Fake Out** within 250 ms after finishing a dodge to raise its hit stun to 500 ms against an unarmored foe.

Use **False Swipe** to whittle a target down to 1 HP. A hit leaves sleep and freeze intact, and both timers continue to count down normally.

**Hyper Beam** takes 0.65 seconds to wind up. Its aim locks for the last 0.25 seconds. The beam reaches **224 pixels in 0.2 seconds**. Its leading edge hits each foe once. You can dodge through it or cross the glowing trail safely. It stops at the first obstacle, breaking a boulder, ice block or hedge section in one shot.

You **recharge for one second** starting when the beam fires. Watch the five bars at your feet fill up. You can’t move, dodge or attack until they fill, even if you miss or get hit. Interrupting the windup prevents the shot and the recharge. The move’s own cooldown lasts 8.25 seconds.

**Rapid Spin** sheds Leech Seed, roots and Bind and clears exposed [webs and enemy Spikes](terrain.md#reading-the-ground) within the spin, even on a miss. Walls and solid cover protect hazards behind them.

**Hyper Voice** reaches 80 pixels in a 70° cone. It shatters exposed [ice blocks](terrain.md#reading-the-ground), even on a miss. Each block still shelters fighters and other blocks behind it from that shout.

**[Screech](moves.md#move-screech)** drops Defense by two stages for five seconds and breaks [Reflect](moves.md#move-reflect). Mist, Protect and Safeguard prevent the drop and keep Reflect intact. Light Screen stays up either way.

Use **Snore** while asleep to stun nearby foes. Its 350 ms stun overlaps the hit stun. **Uproar** keeps you awake for five seconds even if the pulse misses.

Tackle carries you up to **9 pixels** forward in 100 ms, even on a miss. Use it to close the gap and stay close. Quick Attack springs back to its starting point. If you open with [Tail Whip](moves.md#move-tail-whip), watch for the split shield over the foe. Their physical Defense drops for six seconds.

| Fighting move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Brick Break](moves.md#move-brick-break) | 110 ms | 300 ms |
| [Cross Chop](moves.md#move-cross-chop) | 145 ms | 355 ms |
| [Double Kick](moves.md#move-double-kick), first kick | 75 ms | 305 ms |
| Double Kick, second kick | 120 ms | 310 ms |
| [Dynamicpunch](moves.md#move-dynamicpunch) | 170 ms | 400 ms |
| [Focus Punch](moves.md#move-focus-punch) | 170 ms | 420 ms |
| [Hi Jump Kick](moves.md#move-hi-jump-kick) | 155 ms | 385 ms |
| [Jump Kick](moves.md#move-jump-kick) | 115 ms | 305 ms |
| [Karate Chop](moves.md#move-karate-chop) | 100 ms | 275 ms |
| [Low Kick](moves.md#move-low-kick) | 105 ms | 300 ms |
| [Mach Punch](moves.md#move-mach-punch) | 75 ms | 235 ms |
| [Revenge](moves.md#move-revenge) | 130 ms | 360 ms |
| [Reversal](moves.md#move-reversal) | 110 ms | 290 ms |
| [Rock Smash](moves.md#move-rock-smash) | 100 ms | 280 ms |
| [Rolling Kick](moves.md#move-rolling-kick) | 105 ms | 285 ms |
| [Seismic Toss, landing](moves.md#move-seismic-toss) | 155 ms | 315 ms |
| [Sky Uppercut](moves.md#move-sky-uppercut) | 135 ms | 355 ms |
| [Submission](moves.md#move-submission) | 125 ms | 325 ms |
| [Superpower](moves.md#move-superpower) | 160 ms | 365 ms |
| [Triple Kick](moves.md#move-triple-kick), first two kicks | 60 ms | 250 ms |
| Triple Kick, third kick | 125 ms | 325 ms |
| [Vital Throw, landing](moves.md#move-vital-throw) | 155 ms | 330 ms |

**Seismic Toss** carries the target for 310 ms. A wall, another fighter or [breakable cover](terrain.md#breakable-cover) can cut the travel short. On a damaging landing, the target takes level-based damage and the impact breaks exposed cover within 18 pixels. Other fighters take no splash damage.

**Superpower** adds 200 ms of hit stun if the knockback drives the target into a wall or solid cover. You lose one stage of Attack and Defense for four seconds after release, even on a miss.

**Vital Throw** guards for 0.75 seconds. Catch a close physical strike within 24 pixels to halve the damage and throw the attacker behind you. The throw lasts 300 ms. A wall or solid cover stops the attacker’s travel and adds 200 ms of stagger on landing. The obstacle stays in place.

**Reversal** pushes the target farther as your HP drops. The same HP thresholds that raise its power increase the push from 5 to 32 pixels before passive effects.

**Revenge** reduces damage from direct hits by 25% during its 0.55-second windup. Taking a hit during that window doubles the power of the return blow.

**Submission** costs a quarter of the damage dealt in recoil.

**Rock Smash** clears enemy [Spikes](terrain.md#reading-the-ground) and ice in front of you, even if you miss. A hit still exposes the foe’s defenses for six seconds.

**Brick Break** clears [Reflect](moves.md#move-reflect) and [Light Screen](moves.md#move-light-screen) after it deals damage. Reflect still softens the breaking blow. A miss or a blocked attack leaves both screens up. [Barrier](moves.md#move-barrier) spends one layer as usual.

**Focus Punch** can stagger a foe during an armored windup, including Low Kick’s. Start early. You can still be interrupted during your own charge.

**Double Kick** strikes 280 ms apart. **Triple Kick** strikes 180 ms apart with 10, 20 and 30 power. If the first two kicks miss, the third still has full power and the longer stagger. Hit stop pauses the time between kicks.

| Psychic move | Minimum hit stop | Base hit stun |
|---|---:|---:|
| [Confusion](moves.md#move-confusion) | 90 ms | 255 ms |
| [Dream Eater](moves.md#move-dream-eater) | 130 ms | 320 ms |
| [Future Sight](moves.md#move-future-sight) | 170 ms | 395 ms |
| [Psybeam](moves.md#move-psybeam) | 110 ms | 285 ms |
| [Psychic](moves.md#move-psychic) | 150 ms | 345 ms |
| [Psywave](moves.md#move-psywave) | 105 ms | 275 ms |

**Psywave** gets its highest damage roll if the foe is confused when the wave lands. Look for the question marks after **Psybeam** or **Confusion**. The hit still shortens confusion by one second. After [Hypnosis](moves.md#move-hypnosis) puts a foe to sleep, move in close for **Dream Eater**. It restores half the HP you take, rounded down, and wakes the foe.

**Future Sight** sets a trap with a 20-pixel radius. The closed eye is safe while the gold rim counts down for one second. When the eye opens, the field turns purple and drifts for up to five seconds. It turns back toward its user near the edge of its 128-pixel roaming range.

The eye stuns the first foe it catches for 0.2 seconds, including a foe already inside when it opens. The ring slides to where it caught them. When the gold marks close in, one blast hits all exposed foes in the **recentered ring**. After hit stop, the blast pushes them back over 0.1 seconds. A catch in the last instant of the five seconds still completes.

Allies can cross safely. Walls and solid cover block the catch and the blast. A well-timed dodge or Protect can spend the trap without taking the stun or damage. An unused eye fades away.

**Psychic** strikes around the user and clears exposed [enemy Spikes](terrain.md#reading-the-ground) within 36 pixels, even when no foe is in reach.

A miss, a blocked blow or a strike that only breaks [terrain](terrain.md) gives no hit stop. Check **Known Moves → View Details** for the timings.

## Why an attack can miss

**Range and direction.** Lock-on points attacks toward a target. A shot takes time to arrive, a rush needs a clear lane, and a short swipe connects only within reach. You can use the right stick or IJKL to aim ahead of a moving target. Cover, movement, a dodge or an evasion effect can defeat an otherwise well-timed attack.

**Melee knockback.** When a strike like Scratch lands, your Pokémon stops its automatic step toward the foe. A lunging move like Frustration carries you forward after impact and adds the remaining forward travel to its shove. An early hit pushes the foe farther than a hit at the end of the lunge. Walls can still cut the shove short.

**Directional influence (DI).** Hold the movement stick, WASD or arrows sideways to steer a shove, even while flinching. Against a Flamethrower coming from your left, hold up or down to slide out of the stream. Full sideways input turns the shove by 45°. A lighter tilt turns it less. You can change direction during the slide. Grabs, pulls and recoil follow their own paths.

**Startup, contact and recovery.** Startup runs from pressing the button until the move begins to threaten its target. During recovery the fighter is finishing the action. Cooldown determines when that particular move can be used again. If a foe interrupts startup, the move has at most one second of cooldown left. For a held stream, startup ends with the first shot. For a move that holds or charges, press and release are separate decisions. Check its individual entry before judging its timing. [Field move index](moves.md) · [Terrain and projectile interactions](terrain.md)

**Damage and status.** Physical moves use Attack against Defense. Special moves use Special Attack against Special Defense. The type matchup still matters. A status move can create an opening, patch the ground or protect the user. Watch the condition icon and the fighter’s movement to see which effect actually landed.

| Condition | What you can observe |
|---|---|
| Sleep or freeze | The target is briefly unable to act. A hit can wake a sleeping target or crack the ice. [False Swipe](moves.md#move-false-swipe) preserves both conditions. |
| Burn or poison | HP drops over time. Burn also weakens physical attacks. Toxic is a distinct poison effect. |
| Numbness | Walking slows and stamina recovery drops by half. Parlyz Heal and Cheri Berries treat numbness. |
| Confusion | Movement and aim can sway. Each damaging move that hits you cuts the timer by 1 s, once per use. A Persim Berry clears it. |
| Stagger, root or slow | Stagger interrupts an action. A root stops walking and dodging but lets you attack. A slow reduces walking speed. |

[Conditions and capture status](../../runtime/mod/conditions.lua) · [Status remedies](items.md#using-the-battle-bag)

## Your first catch and your first group

Playing with a friend in Adventure Together? See [co-op catches and shared rewards](controls.md#catching-and-sharing-rewards) for ball ownership, EXP and automatic saves.

On Route 1, walk through grass once you have Poké Balls. Weaken a wild opponent, then select a ball with D-pad up/down or Z/C and use it with X while in range of Red. Regular wild fights throw at the **selected living opponent**. A Dive Ball also checks whether that opponent is in water. The Safari Zone gives Red a separate aimed throw. [Battle items](items.md) · [Safari Zone](safari.md)

If you enabled **Shuffle wild encounters**, some hard-to-catch species are [easier to catch at low levels](encounters.md#catching-low-level-pokémon).

If two or three wild Pokémon appear, press B or E to change targets. A successful catch can leave opponents still fighting. After the catch screens, check your target again. A catch can join your party or go to an available PC slot when the party is full. To leave an escapable wild battle, hold Back / R for one second. [Wild group encounters](encounters.md) · [Capture sequence](../../runtime/mod/capture.lua)

## Switching, rewards and evolution

Browse teammates with D-pad left/right or the bracket keys and send one out with Y / Tab. During a voluntary switch you need a healthy replacement, a ready switch timer and enough proximity to Red. The bench recovers stamina more slowly. A good reason to switch is a terrain advantage, such as bringing a [Water Skin](passives.md#passive-water-skin) user onto a wet patch. [Stamina and distance](controls.md#in-a-field-battle) · [Water passives](passives.md#water)

Opening Pokémon start with their moves ready. When a replacement enters, each move starts at **half its normal cooldown, capped at one second**. For example, Bite takes 0.6 seconds to become ready and Thunder takes one second. The separate timer between voluntary switches is three seconds.

**Party EXP Share is off by default.** Pokémon that fought the defeated opponent earn EXP. A benched Pokémon can also earn EXP by holding an [Exp. Share](items.md). To split the base award among all eligible teammates, turn on [Party EXP Share](controls.md#options-and-display) in Battle Options.

In a multi-opponent battle the game can award experience, offer a new move and run an evolution before the next opponent enters or the surviving opponents resume. A final knockout resolves its closing dialogue before evolution. Reopen Known Moves afterward to check the evolved Pokémon’s options. [Experience and move learning](../../runtime/mod/experience.lua) · [Reward sequence](../../runtime/mod/reward_flow.lua) · [Solo evolutions](quests.md#evolving-without-a-trade)
