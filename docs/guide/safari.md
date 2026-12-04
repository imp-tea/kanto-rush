# The Safari Zone

[Player guide](README.md) · [Encounter locations](encounters.md) · [Controls](controls.md)

Your admission buys **eight minutes and 30 Safari Balls**. In the Center, East, North and West areas you control Red directly. Your follower waits outside. To make a first catch, look for a Pokémon walking away, toggle sneak, get close behind it, then aim a Safari Ball at its body and release. You can catch swimmers from shore. The water population also draws from rod encounter pools.

## Throwing and sneaking

| Action | Controller | Keyboard |
|---|---|---|
| Walk / toggle sneak | Left stick or D-pad / tap LT | Field movement keys / tap 3 |
| Aim bait | Hold LB | Hold 1 |
| Aim a rock | Hold RB | Hold 2 |
| Aim a Safari Ball | Hold RT | Hold 4 |
| Steer the marker, then throw | Right stick, release held button | IJKL, release held key |

Each throw reaches up to **seven tiles** and each tool has its own **two-second cooldown**. Aim balls and rocks at the visible body. Place bait on open ground or water **beside** the Pokémon. A direct bait or rock hit frightens it into fleeing. A nearby landing draws its gaze and briefly holds awareness steady. Bait in view can draw it into a four-second meal.

## Reading the eye

The eye measures awareness. After a short grace period, wildlife samples your movement every quarter second. Footsteps carry in every direction. Running is louder than walking, sneaking is quieter, and a stationary Red is silent. Wildlife sees best straight ahead, at half strength 60° to the side, and loses the visual cue behind it. Eating reduces the visual cue to 40%. You can still be heard.

| Cue | What the Pokémon is doing | What you can try |
|---|---|---|
| Eye rising | Your sound and visibility exceed its natural awareness decay. Different species have different sensitivities. | Stop behind it or crouch. Watch whether the eye begins to fall. |
| **?** at 60 | It looks toward where it noticed you for 0.75 s. It can still see and hear during that turn. | Break its sightline or lure it to face away. |
| **!** at 100 | It has spotted you and tracks Red. It can lose you if you get 20 tiles away. | Reposition before committing a ball. A direct approach is expensive here. |

## What changes the catch chance?

Distance is measured from Red at release, and the target’s facing matters. At one tile or closer, closeness can multiply the **odds** by four. Directly behind the target supplies another factor of four. Being spotted multiplies the odds by 0.30. These are odds multipliers, so they give diminishing returns as the probability approaches 100%. A spotted Pokémon can also swat away a ball thrown from within 45° of its forward direction half the time, before the catch roll. An easy-to-catch species starts with better odds.

A failed catch or contact with Red sends the animal fleeing. It follows its habitat to a reachable edge, or fades near the edge it can reach. A fresh attempt means finding or drawing another individual. [Wildlife senses and catch calculation](../../runtime/mod/safari_wildlife.lua) · [Throw resolution](../../runtime/mod/safari_overworld.lua)

## Bait, return visits and the clock

Bait within five tiles in the animal’s forward 120° cone can attract it. While it eats, it keeps the heading from its approach. For an empty habitat, leave bait on a valid tile and move until the bait is at least three tiles **beyond the screen edge**, or leave and revisit the area. New unattended bait replaces nearby uneaten bait within ten tiles. Residents persist for five seconds after you leave a map. On a longer absence the old residents clear and remaining bait can draw replacements.

Time passes while walking, standing, aiming and visiting rest houses. Menus, dialogue and catch sequences pause it. Check the outdoor counter or open the Start menu for time and balls remaining. If a test compares front and rear throws, use the same species at the same release distance and record whether it had spotted Red. A single breakout can happen in either case. [Habitat and pathfinding](../../runtime/mod/safari_habitat.lua)
