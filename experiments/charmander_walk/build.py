"""Rebuild the Charmander walk study from the player's Red Rescue Team ROM."""

import argparse
import hashlib
import json
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

from PIL import Image
from white_body import render

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "combat"))
from rom import RESCUE_SHA1, load_rom
from sprites import TICK, sheet

PALETTE = bytes([0, 0, 0, 0, 0, 0, 150, 150, 150, 255, 255, 255])
PATCH = HERE / "walk.delta.json"
# West-facing rows mirror the corresponding east-facing rows.
SOURCE_ROWS = (0, 1, 2, 3, 4, 3, 2, 1)


def extract(rom_path):
    rom = load_rom(rom_path, RESCUE_SHA1)
    with TemporaryDirectory() as tmp:
        folder = Path(tmp)
        (folder / "assets/body").mkdir(parents=True)
        data = sheet(rom, 4, 4, "004", folder)
        with Image.open(folder / data["image"]) as im:
            atlas = im.convert("RGBA")
    layout = data["sprite"]
    w, h = layout["frameWidth"], layout["frameHeight"]

    def crop(pose):
        y, x = divmod(pose - 1, layout["frameColumns"])
        frame = atlas.crop((x * w, y * h, x * w + w, y * h + h))
        return frame.crop(frame.getbbox())

    frames = []
    tracks = []
    for row, seq in enumerate(data["animations"][0]):
        records = data["sequences"][seq - 1]
        ids = list(dict.fromkeys(r[0] for r in records))
        if len(ids) != 3:
            raise ValueError("Unexpected walk pose count")
        frames.append([crop(i) for i in ids])
        tracks.append(
            {
                "direction": layout["directions"][row],
                "columns": [ids.index(r[0]) for r in records],
                "ticks": [r[1] for r in records],
                "romPoses": ids,
            }
        )
    for row in range(5, 8):
        for source, mirror in zip(frames[SOURCE_ROWS[row]], frames[row], strict=True):
            if (
                source.size != mirror.size
                or source.transpose(Image.Transpose.FLIP_LEFT_RIGHT).tobytes()
                != mirror.tobytes()
            ):
                raise ValueError("Walk directions no longer mirror one another")
    base = Image.new("P", (48, 80))
    base.putpalette(PALETTE)
    for y, group in enumerate(frames[:5]):
        for x, frame in enumerate(group):
            base.paste(render(frame), (16 * x, 16 * y))
    return base, tracks


def digest(im):
    return hashlib.sha256(im.tobytes()).hexdigest()


def encode(base, edit):
    """Store only changed row segments, relative to the ROM-derived indices."""
    if edit.size != base.size:
        raise ValueError("Expected a 48 x 80 edit master")
    rgba = edit.convert("RGBA")
    indexed = base.copy()
    for y in range(base.height):
        for x in range(base.width):
            r, g, b, a = rgba.getpixel((x, y))
            if not a:
                value = 0
            elif a == 255 and r == g == b and r in (0, 150, 255):
                value = (0, 150, 255).index(r) + 1
            else:
                raise ValueError(f"Off-palette pixel at {x},{y}")
            indexed.putpixel((x, y), value)
    original, changed = base.tobytes(), indexed.tobytes()
    delta = {}
    for row in range(5):
        for col in range(3):
            lines = {}
            for y in range(16):
                start = (16 * row + y) * base.width + 16 * col
                diff = [
                    a ^ b
                    for a, b in zip(
                        original[start : start + 16],
                        changed[start : start + 16],
                        strict=True,
                    )
                ]
                if any(diff):
                    # Two bits per pixel, leftmost first.
                    lines[str(y)] = (
                        f"{sum(v << (30 - 2 * x) for x, v in enumerate(diff)):08x}"
                    )
            if lines:
                delta[f"{row},{col}"] = lines
    return {
        "baseSHA256": digest(base),
        "resultSHA256": digest(indexed),
        "xorRows": delta,
    }


def apply(base, patch):
    if digest(base) != patch["baseSHA256"]:
        raise ValueError("Automatic walk does not match the edit baseline")
    result = base.copy()
    for tile, lines in patch["xorRows"].items():
        row, col = map(int, tile.split(","))
        for line, bits in lines.items():
            mask = int(bits, 16)
            for x in range(16):
                pos = (16 * col + x, 16 * row + int(line))
                result.putpixel(pos, base.getpixel(pos) ^ (mask >> (30 - 2 * x) & 3))
    if digest(result) != patch["resultSHA256"]:
        raise ValueError("Redrawn walk failed its pixel checksum")
    return result


def expand(master):
    out = Image.new("P", (48, 128))
    out.putpalette(PALETTE)
    out.paste(master)
    for row in range(5, 8):
        y = 16 * SOURCE_ROWS[row]
        for x in (0, 16, 32):
            cell = master.crop((x, y, x + 16, y + 16))
            out.paste(cell.transpose(Image.Transpose.FLIP_LEFT_RIGHT), (x, 16 * row))
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--rom", type=Path, help="Red Rescue Team .gba (default: search ROMs/ by SHA-1)"
    )
    parser.add_argument("--output", type=Path, default=ROOT / "build/charmander-walk")
    parser.add_argument(
        "--record",
        type=Path,
        metavar="EDITED_PNG",
        help="Write a new delta to the output directory instead of rendering",
    )
    args = parser.parse_args()
    rom = args.rom or next(
        (
            p
            for p in (ROOT / "ROMs").glob("*.gba")
            if hashlib.sha1(p.read_bytes()).hexdigest() == RESCUE_SHA1
        ),
        None,
    )
    if not rom:
        parser.error("No supported Red Rescue Team ROM found. Specify --rom.")
    base, tracks = extract(rom)
    folder = args.output
    folder.mkdir(parents=True, exist_ok=True)
    if args.record:
        with Image.open(args.record) as edited:
            patch = encode(base, edited)
        apply(base, patch)
        new = folder / PATCH.name
        if new.resolve() == PATCH.resolve():
            parser.error(
                "Record into a separate directory to protect the current patch"
            )
        new.write_text(json.dumps(patch, indent=2) + "\n")
        return
    master = apply(base, json.loads(PATCH.read_text()))
    original, redrawn = expand(base), expand(master)
    for name, im in [
        ("automatic", original),
        ("redrawn", redrawn),
        ("edit-master", master),
    ]:
        im.save(folder / f"{name}.png", bits=2, transparency=0)
    info = {"cell": 16, "secondsPerTick": TICK["seconds_per_tick"], "rows": tracks}
    (folder / "timing.json").write_text(json.dumps(info, indent=2) + "\n")
    from compare_walk import compare

    compare(folder, original, redrawn, info)
    print(f"Verified and rendered all eight directions in {folder}")


if __name__ == "__main__":
    main()
