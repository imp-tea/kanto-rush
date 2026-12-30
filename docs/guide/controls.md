# Controls and settings

[Player guide](README.md) · [Field moves](moves.md) · [Battlefield and terrain](terrain.md)

In Oak’s lab, walk toward the exit after choosing your starter. When the rival challenges you, the left stick begins moving your **Pokémon**. Red stays on the field as your point of return. Close the gap, face the rival’s Pokémon, and use the move named beside your first shoulder button. Watch the blue stamina bar as well as HP.

## Story save profiles

Choose **New Game**, adjust the options, then choose **Start Game** to start another trainer. When you finish Oak’s introduction, the game creates a separate profile and saves in the bedroom. If you quit during the introduction, you can start again from **New Game**.

Choose **Continue**, highlight a profile, and select **Load**. Each row shows the save number, trainer name, badge count and play time. The field save menu, F1 and F2 all use the loaded profile. An existing story save appears in this list after updating. Older profiles with Hoenn Pokémon or a previous wild shuffle show a conversion preview. Confirm to play on a separate copy. Converted Pokémon retain their level, nickname and held item and receive moves for their new species. The updated habitat layout uses the original seed.

To erase a playthrough, choose **Continue**, select the profile, then choose **Delete**. Check the trainer and save number on the confirmation screen. **Cancel** is selected first. Choosing **Delete** again permanently removes that profile and its backup. A profile marked **Unavailable** can also be deleted here.

## Private Union Room

**Experimental multiplayer for trusted friends.** Keep your room code private. Anyone with it can join first or read room traffic. The game checks incoming Pokémon, but a modified game can still send invented stats or moves that pass those checks.

Once both trainers have the Pokédex and at least two Pokémon in their parties, go upstairs in a Pokémon Center and talk to the Union Room clerk. In Viridian City, use the left counter. Both computers need the same Kanto Rush build and an internet connection.

1. One player chooses **Host a room** and selects a connection preference. Privately share the three groups of four characters. The invitation expires after ten minutes or when the host cancels.
2. The other player chooses **Join with a code**. Type the 12 characters and press Enter. Backspace deletes a character. On a controller, move with the D-pad, press A to add a character, X to delete and Start to join. Esc or B goes back.
3. After entering the code, choose a connection preference. **Use relay only** is selected first. Both players must choose **Allow direct P2P** for the clerk to try a direct connection. If either player requests relay or the direct check fails, **Cancel connection** is selected. Choose **Use slower relay** if you’re willing to play with extra delay. Both trainers must agree before the clerk lets you in.
4. Once paired, both players follow the clerk’s save prompts. Face your friend and press A or Enter. Choose **Say hello**, **Trade Pokémon** or **Battle**. The host can also invite you to [Adventure Together](#adventure-together).
5. Leave through the south door. If your friend disconnects, use the same door and host a new room to meet again.

The game encrypts trainer names, avatar details, movement, trade offers and battle data before sending them through a public relay. For a trade, the games exchange data about the offered Pokémon. For a battle, they exchange each eligible fighter’s original trainer details, stats, held item and equipped moves. Your save file stays on your computer.

Direct play shares your local and public IP addresses with your partner and may contact a Google STUN server to find your public address. Relay only skips both steps for both players. The public relay can still see your IP address and connection timing. The choice resets every time you connect. The room uses the relay for invitations, walking and trades even with a direct battle connection.

If a direct connection drops briefly, the games give it a chance to recover. If it stays down, the relay prompt appears again. A battle waits for both players to agree. Cancelling disconnects you and ends the battle without a result. Use the south door to leave.

If a room cannot be found, check the code and make sure the host is still waiting. If the game cannot connect, rerun Setup online and check whether your network allows outbound connections to the relay on TCP port 8883.

### Adventure Together

As host, face your friend and choose **Adventure Together**. **Friendly fire** starts **OFF** on every new invitation. To change it, press **X** on the keyboard or controller before choosing **Invite**. The guest sees the setting and chooses **Accept** or **Decline**. Decline is selected first.

**Each trainer keeps their own team, moves, Bag, PC storage and Pokédex.** The guest brings their whole Bag. Only the host advances the story.

With **Friendly fire ON**, your partner can intercept your shot or trigger a trap such as Spikes. In both wild and trainer battles, your attacks can hurt your partner’s active Pokémon, inflict status conditions or cause it to faint. Lock-on and Poké Balls still target opponents. Opponents can’t hurt their own teammates. The setting lasts until the adventure ends.

#### Exploring together

The host leaves the clerk in their own Pokémon Center. The guest visits that world while their story player stays in the Union Room. You can start from different Centers, with different badges, starters, randomizers and story progress.

- Walk independently with the usual field controls. You can walk across a connected outdoor boundary independently, so one trainer can stay in town while the other steps onto the next route. Join the host on the same map to talk to NPCs or trigger encounters. Doors, ladders, teleporters, Fly and ferries still take both players with the host. The guest travels with the host and can move on water while the host surfs. The host’s unlocks govern Cut, Strength, the bike and other field actions. The guest can press **Start** or **Esc** and choose **Regroup**. Beyond 28 tiles on either axis the guest rejoins automatically.
- Both players can talk to ordinary NPCs, shop at Poké Marts, heal their own party at a Pokémon Center and use their own PC. Face the person, counter or PC and press **A** or **Enter**. Each player spends their own money and manages their own Pokémon and items. The guest saves personal changes after healing or closing the menu.
- As a guest, press **Start** or **Esc** and choose **Pokémon**, or press **RB**. Rearrange your party, change held items or choose **Summary → [Known Moves](#known-moves)** to edit move slots. **LB**, **Y** or **M** opens the lead’s moves directly. Your partner can keep walking. If a battle starts, finish editing and close the menu to join with your updated team.
- Choose **Bag** from the same menu. You can use medicine on your party, give items and open your TM Case or Berry Pouch. The host handles travel and items that change the field, including Repels.
- Story and special dialogue appear on both screens. If the guest is talking to someone, healing or using a menu, the host waits for them to finish. The host then advances the shared text and makes choices. The host also operates switches, gates, puzzles and minigames. Movies and special sequences such as the Safari Game and unidentified Tower ghosts play on the host’s screen.
- Continue from [Cerulean](#pewter-to-cerulean) to the S.S. Anne, follow the [quest gates](quests.md), face Team Rocket and the rival, and take on the [League](bosses.md#lorelei). The host can also lead [Sevii travel](travel.md) and postgame rematches. Badges, unique gifts, pickups, keys, story choices, the Hall of Fame and travel permissions belong to the host. Wait for post-battle dialogue to finish before leaving. If you close the game during a reward prompt, Continue can restore your personal rewards, but the host may have to repeat the battle. Use the usual Save command for travel and story progress between battles.
- To leave, the host presses **F6** or controller **Back** in the field. The guest presses **Esc** or **Start**. Choose **End adventure**. The host continues where they are. The guest returns to their own plaza and leaves through the south door. A disconnect has the same destinations. Finish any pending reward prompts before closing the game. Meet at the desk again to start another session.

The two games exchange movement, visible map changes, time, dialogue and battle data through the private room connection. For battles the games exchange the eligible items and counts for each trainer. Wild encounters also check how many catches each player can store (up to two) and whether they’ve caught those species before. Each save stays on its own computer.

#### Wild doubles

Either player can draw a wild encounter. The host rolls encounters using the [local habitat, clock, Repel and wild shuffle](encounters.md). Expect pairs on land and water, including caves and fishing where the pool allows a second opponent. A Repel can screen out the second roll. Scripted and roaming encounters stay single. Only the host can catch a unique opponent. The mother Marowak in Pokémon Tower cannot be caught.

- **Level Sync** temporarily caps the guest at the average level of the host’s three strongest eligible Pokémon, rounded up, plus two levels. If fewer qualify, use all eligible Pokémon. Lower levels stay the same. The guest keeps their species, moves and HP percentage. Stats and stamina use the temporary level.
- When either player starts a fight, they hold their position while their partner runs over, even across obstacles. In trainer battles, both then take their places. The battlefield keeps the local [terrain](terrain.md). Pokémon can cross the pool in Cerulean Gym, and cave walls block movement in Mt. Moon. Each camera returns to its player after both finish the battle messages.
- Each trainer controls one Pokémon. Use the [usual battle controls](#in-a-field-battle). Press **B** or **E** to cycle opponents. Your Pokémon is at bottom right and your current target is at top left. You can focus on the same opponent or split up.
- **Start**, **P** or **Esc** pauses combat for both players. Browsing teammates or items also freezes the fight. Your partner sees who they’re waiting for. The player who paused can resume with Start, switch with **Y** or **Tab**, or use the selected item with **X**. Moving or attacking also leaves a selector pause. Either player can still run or concede for the team.
- When you switch, combat pauses for both players while you recall your Pokémon and send out its replacement. If your Pokémon faints, both players see the faint message before your selected healthy reserve comes in.
- If your whole party faints, you can watch your partner finish. **If your partner wins, the Pokémon you sent out first gets back up with 1 HP.** This clears its status and costs no item. Your other fainted Pokémon stay down. Catch or defeat both wild Pokémon to win. Either trainer can hold **Back** or **R** for one second to run.
- **Damage, healing, fainting and major conditions carry over** after a win, escape or defeat. A Pokémon still asleep, frozen, burned, poisoned or paralyzed at the end keeps that condition. Cures and Revives carry over too. Confusion, stat boosts and changes to held items end with the battle.
- Level Sync converts changed HP back to the guest’s normal scale. Unchanged HP stays exact. If you escape or lose with no healthy Pokémon, use a Revive or visit a Pokémon Center before the next fight. A defeat follows the host’s usual blackout or scripted loss rules. The guest keeps their own location and money.

#### Catching and sharing rewards

In wild and trainer battles, use **D-pad up/down** or **Z/C** to browse [your own battle items](items.md#using-the-battle-bag), then **X** to use one. [Hold to Use Item](#in-a-field-battle) applies. Each trainer has a separate cooldown. Medicine helps your active Pokémon. A Revive brings back one of your own fainted Pokémon.

If several teammates have fainted, choose one with **D-pad up/down** or **Z/C**. Use the same controls to confirm a Master Ball throw, which starts on **No**. Press **A** or **Space** to accept, **B** or **E** to cancel. Combat waits for your choice.

In wild battles you can also throw a ball at your current target or use a Poké Doll or Fluffy Tail to escape together. Safari Balls stay in the Safari Game. With a full party, your catch goes to your PC. If both are full, you keep your ball.

Combat pauses during a throw. If you both throw at the same target at once, only one throw goes through. The other trainer keeps their ball. A breakout costs the thrower a ball and releases the target. Each catch belongs to the thrower. To catch one each, keep your starting targets and throw before either Pokémon faints. After a catch, both trainers automatically target the remaining Pokémon.

Both trainers earn **65% of normal EXP per defeated or caught opponent** and normal EVs. Your own participants, [Party EXP Share](battle.md#switching-rewards-and-evolution) and held items determine who benefits. Level Sync never changes the level you earn EXP toward. Resolve move and evolution prompts after the fight.

Clearing a wild encounter pays each trainer **¥10 times the sum of the wild levels** plus any Pay Day coins you collected. The **Wild battle bonus** gives each trainer a separate one-in-four chance to find a Potion if there’s Bag space. If you run or lose, you still keep catches and EXP for opponents already cleared, and spent balls stay spent.

**Party health, rewards and spent items save automatically** once the games agree on the result. Each player pays for their own consumables, even on a loss or escape. Finish the prompts and wait for your partner. If saving fails, retry before quitting. If interrupted after the first save, Continue finishes your pending rewards. If you disconnect before agreement, your party and Bag stay as they were before the fight. Neither trainer advances the other’s story.

#### Co-op trainer battles

Head north from Viridian City. Stay on the west side of Route 2 and enter the south gate. In **Viridian Forest**, head east, follow the path north, then loop west to the north gate. Cross the upper stretch of Route 2 to Pewter City. The Gym is northwest of the Pokémon Center.

- Either player can step into a trainer’s line of sight or face them and press **A** or **Enter**. The host handles the dialogue before you both enter battle. The guest can alert ordinary sight trainers while the host is free. Only the host starts scripted challenges. Talk to Brock at the back of the Gym to challenge him.
- The host’s defeated trainers and randomized teams apply during the adventure. A trainer the guest has beaten can still challenge you here. After a win, that trainer stays beaten in the host’s game.
- Trainers send out two Pokémon when possible. When your target faints, you lock onto its replacement or the remaining opponent. A single opponent fights alone. Use **B** or **E** to cycle targets. Trainer Pokémon cannot be caught. Either player can hold **Back** or **R** to concede. Defeat or concession leaves the trainer available to retry.
- Both players earn **80% of trainer EXP**, or **100% against Gym Leaders, Giovanni, the Elite Four and the Champion**. A victory pays the host the normal prize and the guest 75%. Trainer Tower has no trainer prize. Both keep their own EXP, EVs, money and Pickup items. Only the host receives badges, story items and TMs. If the host has no Bag space for a Gym TM, talk to the leader again after making room.
- Finish the reward prompts before ending the adventure. The guest’s badges, trainer victories and story events stay as they were.

#### Pewter to Cerulean

1. Beat Brock for the **Boulder Badge** and **TM39 Rock Tomb**. Walk east out of Pewter and have the host accept the **Running Shoes**. Both players can then hold **B** on a controller or **X** on the keyboard to run where allowed. Follow Route 3 east, then north to Route 4 and Mt. Moon.
2. Take the northwest ladder on 1F and follow the passage down to B2F. Beat Super Nerd Miguel, then have the host face a fossil and press **A** or **Enter** to choose **Dome** or **Helix**. The [first fossil choice](quests.md#getting-both-mt-moon-fossils) belongs to the host. Take the ladders to Route 4 and head east over the ledges.
3. In **Cerulean City**, enter the Gym east of the Pokémon Center. Follow the right edge around the pool, cross the back and turn south toward [Misty](bosses.md#misty). Talk to her to battle for the **Cascade Badge** and **TM03 Water Pulse**.
4. You can also go north before or after the Gym. Beat the rival for the **Fame Checker**, the five **Nugget Bridge** trainers and the Rocket recruiter for a **Nugget**. Follow Route 25 east to the Sea Cottage. The host talks to Bill to run the separator, then talks to him again for the **S.S. Ticket**.
5. Back in Cerulean, enter the robbed house in the northeast. Step through the back wall and defeat the Rocket for **TM28 Dig**. Continue south through Route 5.

### Battling a friend

Face the other trainer, press Enter or A and choose **Battle**. Use the arrows or D-pad to pick a rule. Press Enter or A to toggle it, then select **Send challenge**. Your friend sees all three settings before choosing **Accept** or **Decline**. Decline is selected first. Each new challenge starts with the defaults below.

| Rule | Default | When enabled |
| --- | --- | --- |
| Trainer items | Off | Each trainer gets one Potion, one Full Heal and one Ether for the whole battle. Use **Z** and **C** or D-pad up and down to choose, then **X** to use the item on your active Pokémon. Each player’s [Hold to Use Item](#in-a-field-battle) setting applies independently. An item with no effect stays in the kit. |
| Held items | On | Pokémon keep the effects of their held items during the match. Turn this off to set them aside temporarily. |
| Equalize strength | Off | Each eligible Pokémon starts at Level 50 with full HP. Stamina uses level 50 and the original met level, capped at 50. Each stat keeps half its earned EVs, rounded down. Species, evolution, IVs, nature, passives and equipped moves stay the same. |

For example, a Pokémon with 252 Special Attack EVs fights with 126. That adds 15 or 16 points to Special Attack at Level 50 with a neutral nature. The rest of the EVs stay where you trained them, each at half value. A Squirtle still uses Squirtle’s base stats, and a Blastoise uses Blastoise’s.

After acceptance, both games share the eligible teams and equipped moves. The trainers step aside and the battle starts on the Union Room floor after a three-second countdown. Each player sees the regular field battle display with their own moves and party.

- Each trainer starts with the first conscious, hatched Pokémon in their party. With the default rules, levels, current HP, held items and equipped field moves carry into the match. A gold marker identifies your fighter.
- Use the usual [battle controls](#in-a-field-battle) to move, aim, attack and dodge. Use **[** or **]** to select a reserve and **Tab** to switch, or D-pad left/right and **Y**. Selecting a teammate keeps the fight running. Switching has a three-second cooldown.
- A fainted fighter is replaced automatically by the selected healthy teammate. Defeat the opposing team to win, or hold **R** or controller **Back** for one second to concede. A simultaneous final knockout is a draw.
- Friendly battles have no pause, Bag, catches, badge boosts, EXP or prize money. After the fight, both trainers resume where they were standing with their original parties intact. A connection loss or disagreement between games ends the match without a result.

The battle display shows **P2P** for a direct connection or **Relay** for the fallback. Both show recent round-trip time in milliseconds and the percentage of incoming messages missed or too late to use. The relay can deliver delayed messages in order, so 0% loss can still feel choppy. Both games adjust prediction and add up to three frames of input delay to absorb uneven arrivals. The room owner can start on either side of the arena.

Your game predicts the next few moments while it waits for your friend’s inputs. A late dodge can undo an apparent hit. Both games must agree on the result. If either party has Mimic equipped, movement and attack windups still respond locally, but hits and switches wait for confirmation.

### Trading Pokémon

1. Talk to your friend and select **Trade Pokémon**. The other trainer chooses **Accept**. Either trainer can start a trade.
2. Each player chooses one party Pokémon. Keep another healthy Pokémon in your party. Eggs, Mail, key items and HMs cannot be sent. A regular held item goes with its Pokémon.
3. Check **You give** and **You receive**. The cards show species, nickname, level, original trainer and held item. **Cancel** is selected first. Both trainers must select **Trade and save** for this pair.
4. Keep both games open until **Trade complete!** appears. Your new Pokémon takes the offered Pokémon’s slot and keeps its original trainer, learned field moves and controls. Trade evolutions happen immediately when eligible. An item used for evolution is consumed. [Solo evolution options](quests.md#evolving-without-a-trade) still work.

Before either game gives up its Pokémon, it saves and verifies a local backup. **Save backup failed** cancels the exchange. Check disk space and try again. Both games save automatically after the swap. Continuing after a trade puts you safely back in the Pokémon Center. If a save fails, check free space and retry before closing the game.

**Trade pending** means the exchange was interrupted between saves. The game holds the offered Pokémon separately so it cannot be used twice. Leave room in your party, then use the same two trainer saves and a fresh code at the upstairs counter. The clerk checks the original decision before admitting you. If the trade went through, you receive the new Pokémon. Otherwise your original Pokémon returns. The original partner’s save is required for this check.

**Emergency backups.** Try the desk recovery first. If a save becomes unusable, close both games and copy both save folders somewhere safe. Look beside the affected slot’s `.lua` file for `.lua.pretrade` and, after another attempt, `.lua.pretrade.prev`. Check the dates together. To undo an exchange, both players should copy the corresponding pre-trade snapshots over their own matching `.lua` files. This rolls back all progress since those snapshots. Restoring only one side can duplicate or lose a Pokémon. Deleting a save slot also deletes its snapshots.

## New Game options

The **Randomizer** screen shows example Pokémon for starters, wild encounters and trainer teams. Your actual choices are revealed during play. All settings start at **No** for each new trainer. Highlight a setting and press left or right to change it. Choose **Start Game** when you’re ready.

- **Skip Intro?** takes you straight to the boy or girl choice, your name and your rival’s name. You’ll see your trainer shrink into the overworld sprite and start in your bedroom.
- **Randomize Starters?** changes the three Poké Balls in Oak’s lab. **No** gives you Bulbasaur, Charmander and Squirtle. **Yes (3-stage)** draws three different base species that can evolve at least twice in FireRed. Pichu qualifies through Pikachu and Raichu. **Yes (all)** draws from non-fossil base species in Kanto and Johto, including Eevee, whose evolutions are all one step away, and Ditto, which never evolves.
- **Shuffle wild encounters?** shuffles the Kanto and Johto populations. Both settings track all 251 Pokédex entries from the start. The Pokédex Area page and the Cerulean scientist follow your trainer’s shuffle. [How the shuffle works](encounters.md#wild-encounter-shuffle)
- **Randomize trainer teams?** changes the Pokémon that other trainers send into battle. Each Gym and Elite Four member gets a different specialty. Your rival keeps the starter he picked and raises his own returning partners. [Trainer team rules](bosses.md#randomized-trainer-teams)

Inspect each ball to see its Pokémon before choosing. The three choices are saved with your trainer. Your rival takes one of the other two and keeps that Pokémon in later battles.

A randomized starter begins at level 5 with its usual field moves. If it needs an attack, it gets its earliest damaging level-up field move immediately. For example, Magikarp gets Tackle. Abra gets Confusion and Smeargle gets Quick Attack because neither has a damaging level-up field move. Ditto keeps Transform and can copy the opponent’s equipped moves. The same rule applies to your rival’s starter.

If the opening matchup stalls, hold **Back** on the controller or **R** on the keyboard to concede the practice battle and continue the story.

## On foot

Use the left stick or D-pad to navigate the title menu, the Start menu and the Combat Lab editor. The tables below show the defaults. [Change your controls](#changing-controls) from **Start → Option → Controls**.

**Start** shows your trainer’s [in-game clock](encounters.md#day-and-night) in the upper left. The sun marks daytime and the crescent marks night. The clock pauses while you browse the menu.

**Start → Tips** opens a pocket guide while exploring. Up and Down jump between **Field**, **Battle**, **Status** and **Kanto**. Left and Right page through tips, including the controls for Fly and where to buy [habitat reports](encounters.md#why-the-odds-change). Confirm advances to the next tip. Back returns to the same Start menu row.

**Summary → Skills** shows your Pokémon’s passive. Press A on a controller, press Z or Enter on a keyboard, or click the ability to read its [full effect](passives.md). Left and Right show the other abilities available to that species. Browsing leaves your current ability alone.

| Action | Controller (Xbox labels) | Keyboard |
|---|---|---|
| Walk Red | Left stick or D-pad | WASD or arrow keys |
| Talk, inspect or confirm / back out of a menu | A / B | Enter, Z or Space / X or Backspace |
| Face your follower one tile away and check friendship | A | Enter, Z or Space |
| Open the Start menu | Start (Menu) | Esc or keypad Enter |
| Open party | RB | Esc → Pokémon |
| Open the lead Pokémon’s Known Moves | LB or Y | M |
| Take control of your follower to practice, or return to Red | X | X |
| Take off with an eligible party member / try to land | Click left stick | Use Fly from the party menu / Confirm to land |
| Save or reload in the field | In-game save menu / Continue from title | F1 saves, F2 reloads |

When you stop walking, Murkrow keeps flapping, Gastly’s vapors drift and Charmander’s tail flame flickers. Dugtrio follows you with all three heads visible above a small mound.

To check friendship, stop walking and tap the direction toward your follower. Press Confirm. Your follower plays its cry as the friendship message opens. The message changes at 1, 50, 100, 150, 200 and 255 friendship. “Adores you” means friendship is at its maximum. Talking leaves friendship unchanged.

Every 128 steps, the Pokémon visibly following you on that step gains 1 friendship before bonuses. Each other non-Egg party member has its own 50% chance. When your follower is out of sight, including while biking or surfing, the 50% chance applies to your lead too.

Practice requires a healthy, visible lead follower and room to deploy. While you control your Pokémon, its species and [Speed stat](battle.md#does-speed-matter) set the same walking pace as in battle. Try your four moves against the ground or cover, then press your Practice button again or use Pause to return. If you also use the Practice button to move, aim or attack, use Pause to return. The camera pans back to Red while your Pokémon runs to its follower position. If the path is blocked, it fades back into place.

Practice uses a copy of the lead. Red handles doors, dialogue and item use. With the Cascade Badge, a follower using Cut can actually clear a nearby Cut tree. [Practice](../../runtime/mod/field_practice.lua) · [Flight guide](travel.md)

## In a field battle

| Action | Controller | Keyboard |
|---|---|---|
| Move / aim independently | Left stick / right stick | WASD or arrows / IJKL |
| Steer knockback (directional influence) | Hold left stick across the hit | Hold WASD or arrows across the hit |
| Toggle target lock / cycle to another target | Click right stick / B | Q / E |
| Use move slots 1, 2, 3, 4 | LB, RB, LT, RT | 1, 2, 3, 4 |
| Dodge, or backstep with movement centered | A | Space |
| Select teammate / send it out | D-pad left or right / Y | [ or ] / Tab |
| Select Bag item / use it | D-pad up or down / X | Z or C / X |
| Pause / resume | Start (Menu) | P or Esc |
| Flee a wild encounter | Hold Back (View) for 1 s | Hold R for 1 s |
| Advance a battle message | A | Space, Enter or left click |

**Holding to use an item.** To prevent accidental uses, turn on **Start → Option → Battle Options → Hold to Use Item**. Hold **Use Item** (X by default) for half a second. The bar fills above the selected item’s name. Release early or change the selection to cancel. Each hold uses at most one item.

This setting also applies to Poké Balls in ordinary wild battles, Combat Lab supplies and Union Room trainer items. Follower practice and [Safari Zone throws](safari.md) keep their own controls.

**Running away.** Hold Back (View or Select) or R for one second to leave a wild encounter. Ordinary trainer battles require you to finish the fight.

**Aiming.** You start locked to a target. Manual aim temporarily overrides that direction. The gold bracket at your Pokémon’s feet shows where you are aiming. A locked target can still move away before a committed attack lands. Cycle targets before throwing a ball in a group.

**Reading the HUD.** The four quadrants show which moves are equipped and which are ready. A dim move can be cooling down, disabled or too expensive. The underline shows cooldown or charge. The badge by each nameplate identifies its [passive](passives.md). A yellow trainer arrow helps you find Red. Beyond 25 tiles from him, you must come closer before using a Bag item or voluntarily switching.

**Pausing to choose.** Browsing the item or teammate selector freezes the fight. Another action or deliberate stick movement resumes it. If you pause with Start (P or Esc), you can still browse both selectors. Press Y (Tab) to resume and switch, X to resume and use the selected item, or Start again to resume without acting. With Hold to Use Item on, releasing X early leaves the fight paused. Switching requires a healthy teammate, a finished action and a ready switch timer. The shared switch cooldown is three seconds.

**Spending stamina.** Each Pokémon has its own [stamina maximum and recovery rate](battle.md#how-stamina-grows). An ordinary dodge costs 10. Spending stamina on a move starts a one-second recovery delay. A dodge leaves that delay alone. Base recovery is 13–15 per combat second on the field and 8 on the bench. A short sidestep can be a better answer to a wide, slow shot than spending your last dodge. [Stamina](../../runtime/mod/stamina.lua) · [Battle input](../../runtime/mod/main.lua) · [Trainer distance](../../runtime/mod/battle_flow.lua)

## Known Moves

On foot, open the lead’s moves with LB, Y or M. For another Pokémon, choose **Summary → Known Moves**. The first four rows are your equipped slots. Hold Up or Down to scroll, or click a red arrow to reveal the next row. The preview shows the move’s cost (STA) and cooldown (CD). Below the list, **Max STA** and **+…/s** show the Pokémon’s capacity and active recovery rate.

- **Read a move.** Highlight it and press Right, click the preview or choose **View Details**. Scroll with Up and Down. Left and Right cycle through moves, skipping empty slots. Reach is in pixels, with 16 pixels per tile.
- **Assign a move.** Choose **Assign to Slot** and move the blue cursor to see which move you’ll replace. Confirm to set it, or go back to leave the slots alone. You can also click a destination.
- **Use a shortcut.** From the list or slot picker, press LB, RB, LT, RT or the matching number key (1–4) to equip the highlighted move immediately. These shortcuts follow your battle bindings. If a button also navigates the menu, use **Assign to Slot** instead. Moving an equipped move frees its previous slot. The replaced move stays in the list.

When a Pokémon learns a move, you can decline immediate assignment and equip it later. Taught moves and input assignments follow the individual into PC storage. Replacing a native PP move is a separate decision. During a forced replacement you can inspect the list before choosing the next fighter. [Move list and detail screen](../../runtime/mod/summary_moves.lua) · [Learning and loadouts](../../runtime/mod/loadout.lua)

**Learning moves with Cut.** Teach a Pokémon [Cut](moves.md#move-cut) with HM01. After it gains **5 levels** it learns [Wide Slash](moves.md#move-wide-slash), then **5 levels later** it learns [Vacuum-Cut](moves.md#move-vacuum-cut). Each move gets its own assignment prompt. You can leave Cut and Wide Slash unequipped. Evolution, PC storage and trades preserve progress.

For example, a Charmander taught Cut at Lv. 12 learns Wide Slash at Lv. 17 and Vacuum-Cut at Lv. 22, even if it evolves into Charmeleon at Lv. 16. On older saves, Pokémon that already know Cut start counting from their level when you first load the save after updating. Carrying HM01 alone grants neither move.

## Changing controls

Open **Start → Option → Controls**. Left and Right switch between **Battle**, **Team**, **Aim**, **Field**, **Menus** and **Walk**. Use Up and Down to highlight an action.

1. Press **A** or **Enter**, or click the action.
2. Press the key or gamepad button you want to use. Only that device’s column changes. For example, to dodge with a back grip, choose **Battle → Dodge** and squeeze the grip.
3. If another action uses that input, check the proposed swap before confirming. To cancel while listening, hold **B**, press **Esc**, click or wait eight seconds. A quick tap of B assigns it.

The icons in Controls, Known Moves and the battle display follow your bindings. A square keycap indicates a keyboard key. Gamepad prompts show the button, trigger, bumper or stick.

Changes are saved immediately and apply to every trainer in this installation. **Reset all** restores both columns after confirmation. The arrow keys, Enter and Backspace still work in menus. The left and right sticks still move and aim in battle.

**Extra buttons and Steam Deck grips.** Try the button directly first. A separate controller button can appear as a number such as **Btn 17**. If the game sees a duplicate button or nothing at all, use [Steam Input](https://partner.steamgames.com/doc/features/steam_controller/legacy_mode) to send **F6** from **L4**, **F7** from **R4**, **F8** from **L5** and **F9** from **R5**. Then assign the grips in Controls. Kanto Rush shows them in the Gamepad column as L4, R4, L5 and R5.

## Options and display

| Setting | Where to change it | What changes |
|---|---|---|
| Battle Camera | Start → Option → Battle Options → Battle Camera | [Dynamic](battle.md#how-the-battle-camera-follows-you) adjusts the zoom and shows knockout close-ups. Static keeps your usual map zoom. New games start on Dynamic. |
| Party EXP Share | Start → Option → Battle Options → Party EXP Share | Off by default. Participants and Exp. Share holders earn EXP. Turn it on to split the base award among all eligible party members. Lucky Egg boosts its holder’s award either way. |
| Hold to Use Item | Start → Option → Battle Options → Hold to Use Item | Off by default. Turn it on to require a [half-second hold](#in-a-field-battle) on your Use Item button. |
| Zoom | − / = or the mouse wheel | Changes how many tiles fit in view. A wider view helps track Red or a second opponent. |
| Windowed / borderless | Option → Video → Video Mode, or F11 | Toggles the display mode. Some Mac keyboards require Fn–F11. |
| Performance | Start → Option → Performance | Low caps the frame rate at 60 FPS and limits how far you can zoom out. |
| Tactical readout | F5 in a normal field battle | Toggles the opponent diagnostic. Useful when checking why an opponent held position or chose a move. |

Under **Option**, **Audio** has separate music and sound-effect volume controls. **Video** holds window mode, layout, frame-rate and sync options. **Graphics** lets you choose the window frame.

For a separate test save, pass `--identity kanto-rush-test` to the OS Setup script. Open `Play-Kanto-Rush-test` for that save, or the regular Play launcher for your story save. [Test profiles](../development.md#set-up-a-development-profile) · [Party sharing](../../runtime/mod/party_share.lua)
