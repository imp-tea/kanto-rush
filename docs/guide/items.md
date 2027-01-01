# Items and equipment

[Player guide](README.md) · [Passive abilities](passives.md) · [Controls](controls.md) · [Quests and evolutions](quests.md)

A Leppa Berry has three uses in Kanto Rush. Give it to a Pokémon and it can rescue a nearly empty stamina bar. Select it yourself during a fight for a smaller, immediate refill. Open the Bag outside combat and you can restore one move’s PP. Check **where** and **how** you are using an item when comparing two results.

[Ability Capsule](#ability-capsule) · [Battle Bag](#using-the-battle-bag) · [Held equipment](#held-equipment) · [Berries](#berries-and-berry-juice) · [Type boosters](#type-boosters) · [Training and travel](#training-and-travel)

## Free Premier Ball

At a Poké Mart, you get **one free Premier Ball for every 10 balls of any type** you buy in a single purchase. Buying 20 Great Balls earns two Premier Balls, as does buying 29. Leftovers don’t carry over to the next purchase. Make sure you have room in your Bag. A Premier Ball has the same catch rate as a standard Poké Ball.

## Ability Capsule

Buy this new item for **¥2,000** from the **vitamin clerk on Celadon Department Store 5F**. Open the regular Bag outside battle, choose the capsule and select a party Pokémon. The game draws uniformly from the other passives allowed by that Pokémon’s permanent type or types. You always get a different ability on a successful use. The result message names both abilities. Eggs are ineligible, and the capsule is spent only when an ability changes. [All 51 abilities](passives.md) · [Capsule and shop](../../runtime/mod/ability_capsule.lua)

## Using the battle Bag

Use D-pad up/down or Z/C to browse items, then X to use the selection. With [Hold to Use Item](controls.md#in-a-field-battle) on, hold your Use Item button for 0.5 seconds. Release before the bar fills to cancel. Stay within 25 tiles of Red. Ordinary battle item use has a shared 1.35-second cooldown. Most medicine acts on the Pokémon you are controlling. [Well Nourished](passives.md#passive-well-nourished) doubles the HP or stamina it restores. A Revive automatically targets your only fainted teammate. If several have fainted, it opens a party menu so you can choose. [Battle items](../../runtime/mod/items.lua) · [Battle controls](controls.md#in-a-field-battle)

In [Adventure Together](controls.md#catching-and-sharing-rewards), both players use their own battle items in wild and trainer fights. Your cooldown, quantities and last used item are yours alone. The game deducts consumables from your Bag when the two games confirm the result. Healing, cures and Revives carry over to your regular party, as do damage, fainting and any remaining major conditions.

| Item | What happens |
|---|---|
| Potion, Super Potion, Hyper Potion, Max Potion | Restore up to 20, 50, 200 or all missing HP. Full Restore also clears applicable conditions. |
| Revive, Max Revive | Bring back the selected fainted teammate at half or full HP. You can then switch it in. |
| Antidote, Burn Heal, Ice Heal, Awakening, Parlyz Heal | Cure poison, burn, freeze, sleep or numbness respectively. The Poké Flute wakes sleeping fighters on the field, including opponents. |
| Ether or Leppa Berry / Elixir / Max Ether or Max Elixir | Restore 25 / 50 / 100 stamina in a fight, up to the Pokémon’s [maximum stamina](battle.md#how-stamina-grows). In the regular Bag, Ether or Leppa restores up to 10 PP to one move, Elixir up to 10 per move. Max versions refill the relevant PP. |
| PP Up, PP Max | Increase maximum PP on a native move slot. Field stamina cost and cooldown are independent of PP. |
| X Attack, X Defend, X Special | Raise the matching stat for 10 seconds. Repeated doses can build the stage bonus to its cap. |
| X Speed, X Accuracy, Dire Hit | For 10 seconds, gain 50% walking speed, ignore accuracy/evasion penalties on a connecting attack, or raise critical-hit chance respectively. You still need to land an attack with X Accuracy. |
| Guard Spec. | Protects against stat drops for 10 seconds. The protection follows your side through a switch. |
| Dive Ball, Timer Ball, Master Ball | Dive Ball checks whether the target is in water. Timer Ball improves every five combat seconds up to its cap. Master Ball asks for confirmation. Cycle targets first in a group fight. Safari Balls use the park’s separate throwing rules. |

TMs are single-use and HMs are reusable. A compatible Pokémon keeps a taught field move in **Known Moves** and can reassign it later. An HM can work on the map while all four combat buttons hold other moves. In **Bag → TM Case**, select a TM and choose **Details** to read its full move description, stamina cost, cooldown and combat stats. Scroll with Up and Down. Back returns to the same TM without using it. Hidden Power, Return and Frustration show power ranges until you view them on a specific Pokémon. [Equipping and learning](controls.md#known-moves) · [TM Case](../../runtime/mod/item_text.lua) · [Safari throws](safari.md)

## Held equipment

Give the item to the individual you want to benefit. A *use* below is one activation of a move. Several hits from the same activation can share a roll.

| Item | Trigger and effect |
|---|---|
| Quick Claw | Each holder’s first four move uses start at ×1.5 speed. Status moves count. Switching preserves the count. Manual charging still takes time. |
| Choice Band | First move used after entering locks that holder to that move. Direct move damage increases 50%, including special attacks. Switch out to release the lock. |
| King’s Rock | On first damage from an eligible move, roll 10% for an extra 0.5 seconds of stagger per target per use. Scratch and Bullet Seed qualify. Ember and Bite have different hit effects. Startup armor resists the stagger. |
| Focus Band | A lethal direct attack gets one 10% rescue roll per use against the holder. A success leaves 1 HP and gives two seconds of protection. The band can rescue that holder once per battle and stays equipped. |
| Leftovers | Every four seconds spent injured on the field restores 1/32 maximum HP, up to five times per battle. Benching the holder pauses its progress. |
| Shell Bell | Recovers 1/8 of direct HP damage dealt to opponents, rounded down with a minimum of 1 for a damaging use. A volley that deals 24 total damage returns 3 HP. |
| BrightPowder, Lax Incense | A connecting move checks accuracy once for that target and use. The multipliers are ×0.90 and ×0.95 respectively. Evasion-ignoring effects can get through. |
| Scope Lens, Lucky Punch, Stick | A damaging use shares its critical roll across its hits. An ordinary move has a 1/8 chance with Scope Lens, or 1/4 for Chansey with Lucky Punch or Farfetch’d with Stick. A field critical deals ×1.5 damage. |
| White Herb, Mental Herb | White Herb clears the holder’s stat drops and guards against more for 10 seconds. Mental Herb clears confusion and infatuation and guards against both for 10 seconds. Each is consumed. |
| Smoke Ball | In an escapable wild battle, the active holder can flee with a 0.25-second flee hold, including through Mean Look. The normal hold takes one second. |
| Light Ball, Thick Club | Pikachu gains 50% Special Attack with Light Ball. Cubone and Marowak gain 50% Attack with Thick Club. Match the move’s damage category to that stat. |
| Metal Powder, Soul Dew | Untransformed Ditto gets double Defense from Metal Powder. Soul Dew’s species bonus applies to Latias and Latios. |

[Held-item rules](../../runtime/mod/held_items.lua) · [Solo evolution requirements](quests.md#evolving-without-a-trade)

## Berries and Berry Juice

A holder consumes its item once when its condition is met. HP berries can heal a holder that survives a hit. Thresholds for HP include the exact value shown.

| Held item | When it activates | Effect |
|---|---|---|
| Oran, Berry Juice, Sitrus | At or below half HP | Heal 10, 20 or 30 HP respectively. |
| Figy, Wiki, Mago, Aguav, Iapapa | At or below half HP | Heal 1/8 max HP. A disliked flavor causes two seconds of confusion. The flavors in order are spicy, dry, sweet, bitter and sour. |
| Cheri, Chesto, Pecha, Rawst, Aspear, Persim | Matching condition | Cure numbness, sleep, poison, burn, freeze or confusion respectively. |
| Lum | Major ailment or confusion | Clears active major ailments and confusion together. |
| Leppa | **Below 20 stamina** | Gain 50 stamina. At exactly 20, the holder keeps the berry. |
| Liechi, Ganlon, Petaya, Apicot | At or below one-quarter HP | Raise Attack, Defense, Special Attack or Special Defense respectively for eight seconds. |
| Salac, Lansat, Starf | At or below one-quarter HP | Salac increases walking speed 25%. Lansat grants two critical stages. Starf sharply boosts one eligible random stat. Each lasts eight seconds. |

## Type boosters

A matching held item adds 10% inside the damage calculation. Rounding can hide the difference on a small hit. Choose by the move’s element. For instance, Ice Punch uses Attack and benefits from NeverMeltIce. Sea Incense also boosts Water, by 5%.

| Type | Item | Type | Item |
|---|---|---|---|
| Normal | Silk Scarf | Fire | Charcoal |
| Fighting | Black Belt | Water | Mystic Water |
| Flying | Sharp Beak | Grass | Miracle Seed |
| Poison | Poison Barb | Electric | Magnet |
| Ground | Soft Sand | Psychic | TwistedSpoon |
| Rock | Hard Stone | Ice | NeverMeltIce |
| Bug | SilverPowder | Dragon | Dragon Fang |
| Ghost | Spell Tag | Dark | BlackGlasses |
| Steel | Metal Coat | | |

## Training and travel

| Item | What to expect |
|---|---|
| Exp. Share, Lucky Egg | With Party EXP Share off, a benched holder can earn experience through Exp. Share. With party sharing on, eligible teammates already split the base award. Lucky Egg adds 50% to its holder’s award under either setting. |
| Macho Brace, Amulet Coin | Macho Brace doubles effort-value gains and slows the holder’s walking by 20% in battle. An Amulet Coin holder that participates doubles trainer payouts and collected Pay Day money. Multiple coins do not stack. |
| Soothe Bell, Everstone | Soothe Bell increases positive friendship gains. Everstone lets you retain the current form when an evolution would trigger. |
| Cleanse Tag | A lead holder reduces ordinary random encounters to about two-thirds of their usual frequency. Safari wildlife follows its own spawning rules. |
| Dragon Scale, Up-Grade, King’s Rock, Metal Coat | Hold the appropriate item at a qualifying level-up to evolve without trading. |
| MysticTicket | Earn this ferry pass in the postgame to visit Navel Rock. |

[Experience](../../runtime/mod/experience.lua) · [Party sharing](../../runtime/mod/party_share.lua) · [Tickets and evolutions](quests.md)
