# Working on Kanto Rush

Start with the OS-specific Setup script in [README.MD](README.MD) and the two local inputs in [ROMs/](ROMs/README.md). Pass `--identity kanto-rush-dev` to keep development runs in their own LÖVE profile. Setup prepares dependencies and verifies the staged game before installation.

- Edit field gameplay in `runtime/mod/`, simulation in `runtime/kernel/`, and move definitions in `combat/rules/`. Rerun setup to install source changes. Edits to an installed profile are temporary.
- Keep ROMs, extracted images, audio, caches and saves local. Runtime build inputs are the two ROMs, the pinned engine revision, and the files in this checkout. Derive new assets during setup.
- The historical field engine and Ability Capsule patches have expected Git tree hashes in `play.py`. Keep direct-start changes in `runtime/engine/story-start.patch`. The story entry point uses the two native extractors and bypasses the upstream launcher.
- For combat-data changes, compare generated records and pixels with `combat/compare.py`. To repeat the runtime check against installed files, use the checkout’s virtual environment to run `play.py verify` (put `--identity` before the action). The verification command creates and removes its own save profile.
