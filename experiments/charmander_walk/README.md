# Charmander walk study

This standalone experiment uses the [combat sprite decoder](../../combat/sprites.py) and the supported [Red Rescue Team ROM](../../ROMs/README.md). It leaves the game installation and saves alone. Only the local ROM, the checkout, Python 3.11+ and the project's pinned Pillow are needed.

## Rebuild the comparison

From the repository root, use the [development environment](../../docs/development.md#set-up-a-development-profile).

```sh
.venv/bin/python experiments/charmander_walk/build.py
```

On Windows use `.venv\Scripts\python.exe`. Pass `--rom PATH` for a ROM outside `ROMs/`. The default destination is `build/charmander-walk/`. Choose another folder with `--output PATH`. A rebuild replaces files of the same names. Keep generated files local.

- `comparison.gif` shows the five independently edited directions. GIF timing rounds to hundredths of a second.
- `all-poses.png` compares the automatic and hand-edited poses for all eight directions.
- `automatic.png` and `redrawn.png` are transparent 48 × 128 strips. Each row has three 16 × 16 cells. Rows run south, southeast, east, northeast, north, northwest, west, southwest.
- `timing.json` contains each direction's source pose IDs, zero-based column order, durations and seconds per tick. Play columns 0, 1, 0, 2 for 6, 8, 6, 8 ticks.
- `edit-master.png` contains the first five rows of the redraw. The other three rows are reflected during assembly.

## Reproduce or revise the edits

The generator checks the ROM SHA-1, extracts Charmander in a temporary directory and reads the walk track. It verifies the mirrored source poses before deriving the white-body conversion. The 21-pixel scale reference in [white_body.py](white_body.py) fixes the original automatic sheet's scale for this subset.

[walk.delta.json](walk.delta.json) contains source-relative pixel changes. Keys identify a zero-based row and column, then a scanline inside the cell. Each hexadecimal mask holds 16 two-bit XOR differences, leftmost first. A zero difference leaves the automatic pixel unchanged. The generator checks SHA-256 digests of the 48 × 80 palette indices before and after applying the changes. A change to the automatic conversion needs a new patch against that baseline.

For another pass, copy `edit-master.png` to `build/my-walk.png` and edit that copy. Use transparent pixels, black, #969696 gray and white. Preserve the 48 × 80 canvas. Record the relative changes against a fresh extraction with

```sh
.venv/bin/python experiments/charmander_walk/build.py --record build/my-walk.png --output build/walk-revision
```

This writes and checks `build/walk-revision/walk.delta.json`. To adopt a revision, replace the experiment's delta with the reviewed file and rebuild. Keep ROMs, pictures, previews and edited masters outside version control.
