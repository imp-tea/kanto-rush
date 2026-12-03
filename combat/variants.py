"""Repack FX 074 without its native upward drift; preserve every visible pixel."""

import copy
import hashlib
import json

from PIL import Image


def flame(folder):
    source = folder / "data/fx-074.json"
    native = json.loads(source.read_text(encoding="utf-8"))
    atlas = Image.open(folder / native["image"]).convert("RGBA")
    variant = copy.deepcopy(native)
    variant["id"] = "fx.flamethrower-centered"
    variant["image"] = "assets/effects/flamethrower-centered.png"
    variant.pop("verification", None)  # Native pixel/offset verification does not describe this derivative.
    variant["derivation"] = {
        "source": "Combat-library/data/fx-074.json",
        "source_image_sha256": hashlib.sha256((folder / native["image"]).read_bytes()).hexdigest(),
        "operation": "Center each visible alpha bounding box in a 32x32 cell; fixed origin (16,16), zero offsets. No scaling or recoloring.",
        "centering_tolerance_pixels": 0.5,
    }
    frames = {}
    for track in variant["directions"]:
        for frame in track["frames"]:
            rect = tuple(frame["rect"])
            if rect not in frames:
                x, y, w, h = rect
                pixels = atlas.crop((x, y, x + w, y + h))
                bounds = pixels.getchannel("A").getbbox()
                cell = Image.new("RGBA", (32, 32))
                if bounds:
                    visible = pixels.crop(bounds)
                    w, h = visible.size
                    assert w <= 32 and h <= 32
                    cell.paste(visible, ((32 - w) // 2, (32 - h) // 2))
                    centered = cell.getchannel("A").getbbox()
                    assert abs((centered[0] + centered[2]) / 2 - 16) <= 0.5
                    assert abs((centered[1] + centered[3]) / 2 - 16) <= 0.5
                    assert cell.crop(centered).tobytes() == visible.tobytes()
                frames[rect] = (len(frames), cell)
            index, _ = frames[rect]
            frame.update(
                rect=[index % 8 * 32, index // 8 * 32, 32, 32],
                origin=[16, 16],
                offset=[0, 0],
                shadow_offset=[0, 0],
            )
    sheet = Image.new("RGBA", (256, ((len(frames) + 7) // 8) * 32))
    for index, cell in frames.values():
        sheet.paste(cell, (index % 8 * 32, index // 8 * 32))
    destination = folder / variant["image"]
    destination.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(destination)
    (folder / "assets/flamethrower-centered.json").write_text(json.dumps(variant, indent=2) + "\n")
    print(
        f"Verified {len(frames)} centered frames across {len(variant['directions'])} directions: {destination}"
    )


def projectiles(folder):
    for fx, name in [(190, "single-seed"), (283, "single-pin")]:
        c = json.loads((folder / f"data/fx-{fx:03}.json").read_text(encoding="utf-8"))
        source = Image.open(folder / c["image"]).convert("RGBA")
        frames = []
        for track in c["directions"]:
            for f in track["frames"]:
                x, y, w, h = f["rect"]
                im = source.crop((x, y, x + w, y + h))
                pixels = im.load()
                todo = {(x, y) for y in range(h) for x in range(w) if pixels[x, y][3]}
                components = []
                while todo:
                    start = todo.pop()
                    group = {start}
                    stack = [start]
                    while stack:
                        px, py = stack.pop()
                        for dx in (-1, 0, 1):
                            for dy in (-1, 0, 1):
                                q = (px + dx, py + dy)
                                if q in todo:
                                    todo.remove(q)
                                    group.add(q)
                                    stack.append(q)
                    if len(group) > 2:
                        components.append(group)
                assert components
                group = min(
                    components,
                    key=lambda g: (
                        (sum(x for x, y in g) / len(g) - w / 2) ** 2
                        + (sum(y for x, y in g) / len(g) - h / 2) ** 2
                    ),
                )
                x0 = min(x for x, y in group)
                y0 = min(y for x, y in group)
                x1 = max(x for x, y in group) + 1
                y1 = max(y for x, y in group) + 1
                tile = Image.new("RGBA", (32, 32))
                ox = (32 - x1 + x0) // 2
                oy = (32 - y1 + y0) // 2
                for px, py in group:
                    tile.putpixel((ox + px - x0, oy + py - y0), pixels[px, py])
                i = len(frames)
                frames.append(tile)
                f.update(rect=[(i % 16) * 32, (i // 16) * 32, 32, 32], origin=[16, 16], offset=[0, 0])
        sheet = Image.new("RGBA", (512, ((len(frames) + 15) // 16) * 32))
        for i, im in enumerate(frames):
            sheet.paste(im, ((i % 16) * 32, (i // 16) * 32))
        c["id"] = name
        c["image"] = f"assets/{name}.png"
        dest = folder / "assets"
        sheet.save(dest / f"{name}.png")
        (dest / f"{name}.json").write_text(json.dumps(c))
        print(name, len(frames), "frames")
