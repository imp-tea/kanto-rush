# Working on Kanto Rush

Use the setup and play commands in [README.MD](README.MD). A separate `--identity kanto-rush-dev` keeps development runs in their own LÖVE profile.

- Edit field gameplay in `runtime/mod/`, simulation in `runtime/kernel/`, and move definitions in `combat/rules/`. Rerun setup to install source changes. Edits to an installed profile are temporary.
- Keep ROMs, extracted images, audio, caches and saves local. Runtime build inputs are the two ROMs, the pinned engine revision, and the files in this checkout. Derive new assets during setup.
- The historical field engine and Ability Capsule patches have expected Git tree hashes in `play.py`. Keep direct-start changes in `runtime/engine/story-start.patch`. The story entry point uses the two native extractors and bypasses the upstream launcher.
- For combat-data changes, compare generated records and pixels with `combat/compare.py`. For runtime changes, run `play.py verify` after setup. The verification command creates and removes its own save profile.
