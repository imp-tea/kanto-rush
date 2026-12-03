# Kanto Rush

Kanto Rush is a real-time field combat mod for FireRed. This checkout builds and runs the normal story demo (0.33.0) from your local FireRed and Red Rescue Team ROMs.

## Set up and play

Install Git, Python 3.10 or newer, and LÖVE 11.5. Run these commands in the repository root with the two ROM revisions listed below. Setup fetches a pinned engine revision from GitHub, imports both ROMs and generates the story mod. The playable installation loads the Kanto Rush mod and its follower. Later launches run locally. The [engine source](https://github.com/bryanthaboi/gen1recomp) and [LÖVE downloads](https://love2d.org/) are available from their projects.

**macOS and Linux**

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
.venv/bin/python play.py setup --firered "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba"
.venv/bin/python play.py play
```

**Windows (PowerShell)**

```powershell
py -3 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe play.py setup --firered "C:\ROMs\FireRed.gba" --rescue-team "C:\ROMs\Red Rescue Team.gba"
.\.venv\Scripts\python.exe play.py play
```

At the title screen, confirm **New Game**, then follow Oak's introduction and choose a starter. The first rival battle in the lab uses field combat. In battle, keyboard **1–4** or controller **LB / RB / LT / RT** use the four equipped moves. **Space / A** dodges. Walking into grass on Route 1 can trigger wild encounters.

Setup and play use the dedicated `kanto-rush` LÖVE profile. Its location is printed after setup. You can rerun setup after editing the source. It replaces the generated runtime, mod and imports and preserves the saves. Use `--identity kanto-rush-test` before a command for an independent profile. A custom LÖVE location can be supplied with `--love "/path/to/love"` before the command. For offline setup with dependencies already installed, add `--engine-source "/path/to/gen1recomp"` after `setup` to fetch the pinned commit from a local Git repository.

### Runtime verification and modifications

Run `play.py verify` with the same Python interpreter. It creates a disposable profile with no save, selects New Game, answers Oak, walks from the bedroom to Pallet Town, follows Oak to the lab and chooses Charmander. It plays the rival battle with controller inputs and checks that exploration resumes. Player saves stay in their original profile. The [verification driver](runtime/verify.lua) contains the route and controls.

The [story engine patches](runtime/engine/) apply to upstream commit `d85a61768fd554c9fe7faa05a8fadab3ab783a63`. Setup checks the field engine tree and then the Ability Capsule tree (`500f520d65a63e502fbe41f0b94bf61ab773428a`) before applying the direct story startup changes. The three Ability Capsule edits accept the icon override in the item schema, retain it during item lookup and draw the selected icon in the bag. The upstream license is preserved with the patches. The command-line launcher and in-game title credit the original project.

Edit [the mod scripts](runtime/mod/) for field gameplay and [the kernel](runtime/kernel/) for combat simulation. The [runtime assembler](runtime/assemble.py) builds the kernel and its size table, maps and graphics. Original map cells and event positions come from the player's FireRed import when the 47 story map edits load. [Authored backdrop rows](runtime/backdrop.json) reference locally imported tiles. The [audio generator](runtime/audio_profiles.py) binds imported FireRed sounds to the generated story moves. See the [release inventory](docs/release-inventory.md) for the broader publication work.

## Build the combat library

Use Python 3.10 or newer and your own local copies of these two GBA ROMs. The builder checks both files before it writes any output.

| Input | Supported SHA-1 |
|---|---|
| Pokémon FireRed | `41cb23d8dccc8ebd7c649cd8fbb58eeace6e2fdc` |
| Pokémon Mystery Dungeon: Red Rescue Team | `9f4cfc5b5f4859d17169a485462e977c7aac2b89` |

Run these commands from the repository root. Replace the two ROM paths with the paths on your machine. Choose a new output directory for each build.

**macOS and Linux**

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
.venv/bin/python combat/build.py --firered "/path/to/FireRed.gba" --rescue-team "/path/to/Red Rescue Team.gba" --output build/story-combat
```

**Windows (PowerShell)**

```powershell
py -3 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe combat/build.py --firered "C:\ROMs\FireRed.gba" --rescue-team "C:\ROMs\Red Rescue Team.gba" --output build/story-combat
```

The finished directory contains `library.lua`, the Lua files it lists, and the body, shiny and effect images they use. Keep this generated directory local. The builder leaves existing installations and saves alone. After Pillow is installed, the build runs offline.

## Modify and verify combat

| Change | Edit |
|---|---|
| Move behavior, balance and eligibility | The [move batches](combat/rules/batches/), [arena templates](combat/arena_templates.py), and [field compiler](combat/field.py) |
| Sprite fitting and reviewed visual choices | The [fit policy](combat/rules/policy.json), [fit overrides](combat/rules/overrides.json), and [arena review](combat/arena_review.py) |
| Story loadouts | [Ordered move choices](combat/rules/story-loadouts.json). These preserve the installed demo's defaults for 238 species. The compiler derives the other defaults from the move pools. |
| Body clips, effect frames or palettes | The [body decoder](combat/sprites.py), [effect decoder](combat/effects.py), [shiny palette generator](combat/shiny.py), and [reviewed clip labels](combat/rules/animation-labels.json) |

The ROM readers supply the native frames, palettes, learnsets and move selectors. The field rules also retain 54 move-category exceptions for the later physical/special split used by the demo. Research recordings, emulator states, decompilation checkouts and prior builds are unnecessary.

To compare with an installed demo, pass the directory containing its `library.lua` as the first argument and your new output as the second. Use the same virtual environment as the build. On Windows the interpreter is `.\.venv\Scripts\python.exe`.

```sh
.venv/bin/python combat/compare.py "/path/to/mods/kanto_field" build/story-combat
```

The comparator checks records by ID, including move timings, release events, body clips and loadout order. It compares image dimensions and decoded RGBA pixels. Missing, extra or changed gameplay records or images produce a nonzero exit code. It reports research annotations and PNG encoding differences separately.

### Verified against demo 0.33.0

On macOS with Python 3.14.6 and Pillow 12.3.0, all 243 body records, 243 effect records, 9,376 species/move records, 243 species move pools and 17 top-level library entries matched. All 774 images matched pixel-for-pixel, including 270 body sheets and 270 shiny sheets. Those 540 sheets use a different PNG encoding from the installed demo.

The capture-free build omits historical clip evidence on 151 bodies, effect verification on 242 effects and capture flags on 2,712 move records. A second build with reads from the development workspace and installed profiles blocked, apart from the two ROMs, reproduced all 989 output files byte-for-byte.

With the generated pack in a disposable copy of the demo runtime, gamepad inputs made Charmander release Scratch against Rattata and Ember against Pidgey on Route 1. Both encounters returned to exploration after scripted wins. Native Windows and Linux builds and gameplay still need testing.

Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC ([github.com/bryanthaboi/gen1recomp](https://github.com/bryanthaboi/gen1recomp)).
