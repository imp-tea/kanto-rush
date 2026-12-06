# Kanto Rush

Kanto Rush is a real-time field combat mod for FireRed. This checkout builds and runs the normal story demo (0.33.0) from your local FireRed and Red Rescue Team ROMs.

**[Open the player guide](https://imp-tea.github.io/kanto-rush/)** to search moves and passives, look up boss teams, or find a new encounter. The [Markdown edition](docs/guide/README.md) is included in every checkout.

## Set up and play

1. Open the cloned `kanto-rush` folder. Copy your unzipped **Pokémon FireRed** and **Pokémon Mystery Dungeon: Red Rescue Team** files into [ROMs/](ROMs/README.md). Keep the `.gba` extension. Setup recognizes each game by checksum, so you can keep their original filenames.
2. Run the Setup script for your system. Allow any system dependency installation prompts and leave the terminal open until it shows the Play launcher.
3. Start the game using the OS-specific Play launcher that appears beside Setup. Play also works offline.

| System | Run once | To play |
|---|---|---|
| Windows | Double-click [Setup-Windows.cmd](Setup-Windows.cmd) | Double-click `Play-Windows.cmd` |
| macOS | Double-click [Setup-macOS.command](Setup-macOS.command) | Double-click `Play-macOS.command` |
| Linux | In the checkout, run [./Setup-Linux.sh](Setup-Linux.sh) | Run `./Play-Linux.sh` |

**Tested on macOS.** A clean install reached the first rival battle. A manual test also confirmed that **Continue** loaded the saved game after rerunning Setup. Native Windows and Linux testing is planned for a future build.

First setup needs an internet connection and a graphical desktop. It checks for Git, Python 3.10+ and LÖVE 11.5. Windows uses WinGet (Microsoft App Installer) for missing Git or Python. macOS uses Apple’s Command Line Tools for Git, and Homebrew or the signed Python.org installer for Python. Linux uses APT, DNF or pacman for missing system dependencies. On other distributions, install the listed packages with your package manager and rerun Setup. Run Setup as your own user. It requests administrator access only when a system package needs it.

Setup installs Pillow in the checkout’s `.venv`. If LÖVE 11.5 is missing on macOS, Windows or x86-64 Linux, setup downloads the official release into `build/` and checks its SHA-256. Other Linux CPUs need a distribution build of LÖVE 11.5. The installer fetches the pinned engine, extracts both ROMs locally, builds the mod and plays through the first rival battle in a temporary profile. When verification passes it installs the game in your `kanto-rush` LÖVE profile and prints its location.

Choose **Combat Lab** from the title menu for free practice with configurable fighters and four arenas. [Combat Lab controls and setup](docs/guide/combat-lab.md)

To play the story, choose **New Game**, set **Skip Intro?**, **Randomize Starters?**, **Shuffle wild encounters?** and **Randomize trainer teams?** as desired, then choose **Start Game**. All four default to **No**. Finishing Oak’s introduction creates a new save profile in the bedroom. Choose **Continue** to load or delete a trainer. [Story save profiles](docs/guide/controls.md#story-save-profiles)

Choose a starter in Oak’s lab. The first rival battle in the lab uses field combat. Keyboard **1–4** or controller **LB / RB / LT / RT** use the four equipped moves. **Space / A** dodges. Walking into grass on Route 1 can trigger wild encounters.

The regular Play launcher checks the current branch’s public GitHub upstream on startup. If your clean checkout is behind, Play fast-forwards it and runs Setup automatically before starting the game. If you already pulled or pushed the latest commit, Play compares the regular profile’s installation receipt with the game files in the checkout. It runs Setup when those inputs differ. Each profile has its own installation and receipt. Your regular story saves stay in place.

Local edits, untracked source files, unpublished commits, detached HEADs and branches without a same-name GitHub upstream skip the update. Ignored files such as ROMs and saves can stay in place. If the update check is offline or Setup fails, Play tries to start the installed game. Named profiles such as `kanto-rush-dev` still offer published updates in a terminal and skip the check on noninteractive launches. If your launcher predates the update check, pull the changes and run Setup once to replace it. To install local development edits, run Setup for the intended profile.

Setup records which inputs produced each set of installed files. A gameplay or menu edit stages the changed files and runs a short boot, save and Continue check. Edits to save profiles, starter selection or lab Poké Balls also run the story verification. Changes to the verification driver alone leave the installed game current.

Generated assets update independently. For example, a backdrop edit rebuilds the backdrop, and a shiny palette edit runs the shiny generator against the installed body sheets. Reordering an existing story loadout updates the library index from the installed move pools. A change to shared combat rules recompiles the combat pack. Its native sprite and effect decodes are cached locally in `build/native-combat/`. Setup checks the resulting files and updates dependent assets when their inputs change. Engine patches rebuild the patched engine. Changes affecting a native extractor also rerun the corresponding ROM import. Setup publishes changed files after verification and keeps story saves in place.

A first install or an installation without a usable receipt gets a full build. Pass `--force` for a full rebuild and verification, or `--identity kanto-rush-test` to install into a separate save profile with its own named Play launcher. The regular Play launcher opens `kanto-rush`. If an older test installation redirected that launcher and **Continue** disappeared, rerun Setup without an identity to reconnect it to your usual story slot.

For manual setup, install Git, Python 3.10+, Pillow from `requirements.txt` and LÖVE 11.5. Run `python play.py setup` using that Python. To keep your ROMs elsewhere, append `--firered "path/to/FireRed.gba" --rescue-team "path/to/Red Rescue Team.gba"`. Use `python play.py play` to launch. The manual commands accept `--love "path/to/love"` and `--identity kanto-rush-test` **before** the action. For offline setup with dependencies already installed, pass `--engine-source "path/to/gen1recomp"` to the Setup script or after `play.py setup`. This must be a Git repository containing the pinned commit.

### Runtime verification and modifications

Run `play.py verify` with the same Python interpreter. It creates a disposable profile with no save, selects New Game, answers Oak, walks from the bedroom to Pallet Town, follows Oak to the lab and chooses Charmander. It plays the rival battle with controller inputs, checks that exploration resumes, then restarts the game to verify save selection, quick saves, deletion, the shortened intro, randomized starters and saved wild encounter shuffles. Player saves stay in their original profile. The [verification driver](runtime/verify.lua) contains the route and controls. To check the 251-species roster, 256 wild shuffles, habitat report purchases, Pokédex Area maps, Oak’s postgame review and randomized trainer teams against an installation, run `python play.py --identity kanto-rush-dev verify --encounters`.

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

Setup passes `--all-species` to include field combat data for all 251 Kanto and Johto species. Add that flag to the standalone command to match the installed game.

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

With the generated pack in a disposable copy of the demo runtime, gamepad inputs made Charmander release Scratch against Rattata and Ember against Pidgey on Route 1. Both encounters returned to exploration after scripted wins.

Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC ([github.com/bryanthaboi/gen1recomp](https://github.com/bryanthaboi/gen1recomp)).
