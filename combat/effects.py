"""Decode Rescue Team effect poses, OAM ordering and palettes from the supported ROM."""

import hashlib
import math
import struct
from PIL import Image
from sprites import TICK, DIRECTIONS, SHAPES
from rom import pointer, write_json

DIRS = DIRECTIONS


def gba_color(v):
    return tuple((((v >> s) & 31) << 3) | (((v >> s) & 31) >> 2) for s in (0, 5, 10)) + (255,)


def extract_effect(rom, address):
    """Decode Efo AX tables. The archive directory supplies the load address."""

    def unpack(fmt, p):
        offset = p - 0x08000000
        assert 0 <= offset <= len(rom) - struct.calcsize(fmt), hex(p)
        return struct.unpack_from(fmt, rom, offset)

    def ptr(p):
        return unpack("<I", p)[0]

    assert unpack("<4s", address)[0] == b"SIRO"
    root = ptr(address + 4)
    poses, anims, count, sprites, positions, tiles, palette, tile_count = unpack("<8I", root)
    assert sprites == positions == 0 and 0 <= count < 1000
    seqs, groups, seen, pose_ids = [], [], {}, set()
    for a in range(count):
        table = ptr(anims + a * 4)
        if not table:
            groups.append(None)
            continue
        dirs = []
        for d in range(8):
            p = ptr(table + d * 4)
            if not p:
                dirs.append(None)
                continue
            if p not in seen:
                frames = []
                for n in range(4096):
                    ticks, flags, pose, x, y, sx, sy = unpack("<BBhhhhh", p + 12 * n)
                    if ticks == 0:
                        break
                    assert pose >= 0
                    pose_ids.add(pose)
                    frames.append(
                        {
                            "duration_ticks": ticks,
                            "flags": flags,
                            "pose_id": pose,
                            "offset": [x, y],
                            "shadow": [sx, sy],
                        }
                    )
                else:
                    raise ValueError("Unterminated effect animation")
                seen[p] = len(seqs)
                seqs.append({"frames": frames, "terminator": list(unpack("<BBhhhhh", p + 12 * n))})
            dirs.append(seen[p])
        groups.append(dirs)
    pose_data = {}
    for pose in sorted(pose_ids):
        p = ptr(poses + pose * 4)
        parts = []
        for n in range(256):
            sprite, u0, u1, f1, f2, f3 = unpack("<hBbHHH", p + 10 * n)
            if sprite == -1 and u0 == 255 and u1 == -1:
                break
            parts.append({"sprite": sprite, "unk2": [u0, u1], "flags": [f1, f2, f3]})
        else:
            raise ValueError("Unterminated effect pose")
        pose_data[str(pose)] = parts
    return {
        "format": "RRT Efo / AX",
        "native_animation_ids": "zero-based",
        "tick_rate": 60,
        "directions": DIRECTIONS,
        "animation_count": count,
        "animations": groups,
        "sequences": seqs,
        "poses": pose_data,
        "tile_count": tile_count,
        "palette_pointer": hex(palette),
        "tile_pointer": hex(tiles),
        "render_status": "Native components decoded; runtime transforms, placement, palette changes and compositing not baked.",
    }


def render_pose(tiles, native, metadata, pose_id, descriptor, palette):
    palettes = [list(p) for p in palette]
    # SetBGPaletteBufferColorRGB at brightness 31 uses channel*31/256, not >>3.
    palettes[14] = [
        gba_color(
            (native[i] * 31 // 256) | ((native[i + 1] * 31 // 256) << 5) | ((native[i + 2] * 31 // 256) << 10)
        )
        for i in range(0, 64, 4)
    ]
    parts = []
    for part in metadata["poses"][str(pose_id)]:
        f1, f2, f3 = part["flags"]
        assert part["sprite"] == -1 and part["unk2"][0] == 0, (
            "External tiles or runtime parts need separate support"
        )
        assert not f1 & 0x3C00, "OBJ mode/mosaic/8bpp requires explicit support"
        assert f1 >> 14 < 3
        w, h = SHAPES[f1 >> 14][f2 >> 14]
        # AX coordinates use biases of 256/512 before native OAM conversion.
        x, y = (f2 & 511) - 256, (f1 & 1023) - 512
        bank = (f3 >> 12) if f2 & 0x400 else descriptor["fields"]["unk8"]
        parts.append((x, y, w, h, f3 & 1023, bool(f2 & 4096), bool(f2 & 8192), bank, part["unk2"][1]))
    x0 = min(p[0] for p in parts)
    y0 = min(p[1] for p in parts)
    x1 = max(p[0] + p[2] for p in parts)
    y1 = max(p[1] + p[3] for p in parts)
    im = Image.new("RGBA", (x1 - x0, y1 - y0))
    pixels = im.load()
    # AddAxSprite sorts by base depth + signed part depth. Equal depths keep
    # reverse source-part order. Interleaving with other world objects is separate.
    ordered = [part for _, part in sorted(enumerate(parts), key=lambda pair: (pair[1][-1], -pair[0]))]
    for x, y, w, h, tile0, flipx, flipy, bank, depth in ordered:
        for yy in range(h):
            sy = h - 1 - yy if flipy else yy
            for xx in range(w):
                sx = w - 1 - xx if flipx else xx
                tile = tile0 + sy // 8 * (w // 8) + sx // 8
                byte = tiles[tile * 32 + (sy % 8) * 4 + (sx % 8) // 2]
                color = (byte >> (4 * (sx % 2))) & 15
                if color:
                    pixels[x - x0 + xx, y - y0 + yy] = palettes[bank][color]
    return im, [-x0, -y0]


def pack(images, path):
    # Unique source poses, each with an origin relative to its atlas rectangle.
    cellw = max(i.width for i in images)
    cellh = max(i.height for i in images)
    cols = min(8, len(images))
    sheet = Image.new("RGBA", (cellw * cols, cellh * math.ceil(len(images) / cols)))
    rects = []
    for n, im in enumerate(images):
        x = n % cols * cellw
        y = n // cols * cellh
        sheet.paste(im, (x, y))
        rects.append([x, y, im.width, im.height])
    sheet.save(path)
    return rects


def effect(id, desc, palette, m, rom, folder):
    asset = desc["asset"]
    tile_start = int(m["tile_pointer"], 16) - 0x08000000
    colors = int(m["palette_pointer"], 16) - 0x08000000
    tiles = rom[tile_start : tile_start + m["tile_count"] * 32]
    native = rom[colors : colors + 64]
    assert desc["fields"]["animType"] in (1, 2, 3), "Background effects require a separate renderer"
    base = desc["effect_animation_id"]
    native_ids = [base + (d if m["animation_count"] % 8 == 0 else 0) for d in range(8)]
    # Effect engine uses AxResInitUnorientedFile: direction lives in the outer ID
    # when animCount is divisible by 8, and the inner AX direction stays zero.
    seqs = [m["sequences"][m["animations"][a][0]]["frames"] for a in native_ids]
    pose_ids = sorted({f["pose_id"] for seq in seqs for f in seq})
    rendered = [render_pose(tiles, native, m, p, desc, palette) for p in pose_ids]
    image_path = f"assets/effects/fx-{id:03d}.png"
    rects = pack([im for im, origin in rendered], folder / image_path)
    poses = {p: (rect, origin) for p, rect, (_, origin) in zip(pose_ids, rects, rendered)}
    dirs = []
    for d, seq in enumerate(seqs):
        frames = [
            {
                "rect": poses[f["pose_id"]][0],
                "origin": poses[f["pose_id"]][1],
                "offset": f["offset"],
                "shadow_offset": f["shadow"],
                "duration_ticks": f["duration_ticks"],
                "flags": f["flags"],
                "native_pose_id": f["pose_id"],
            }
            for f in seq
        ]
        for frame in frames:
            depths = [p["unk2"][1] for p in m["poses"][str(frame["native_pose_id"])]]
            if len(set(depths)) > 1:
                frame["part_depth_offsets"] = depths
            elif depths[0]:
                frame["depth_offset"] = depths[0]
        dirs.append(
            {
                "facing": d,
                "name": DIRS[d],
                "native_animation_id": native_ids[d],
                "duration_ticks": sum(f["duration_ticks"] for f in frames),
                "frames": frames,
            }
        )
    result = {
        "schema": "kanto.animation-library/1",
        "id": f"fx.{id:03d}",
        "kind": "effect",
        "image": image_path,
        "units": "native pixels; +x right, +y down",
        "timebase": TICK,
        "native": {
            "descriptor_id": id,
            "asset": asset,
            "animation_id": base,
            "palette_bank": desc["fields"]["unk8"],
            "loop": bool(desc["fields"]["loop"]),
            "fields": desc["fields"],
        },
        "palette_binding": {
            "default": "retail default OBJ banks; bank 14 from effect asset",
            "pose_override_bit": "AX flags2 bit 0x400",
        },
        "directions": dirs,
    }

    digest = hashlib.sha256((folder / image_path).read_bytes()).hexdigest()
    target = f"assets/effects/{digest}.png"
    (folder / image_path).replace(folder / target)
    result["image"] = target
    return result


def build_effects(rom, folder):
    fields = "animType effectId unk8 animId unk10 unk14 unk18 unk1c unk20 loop".split()
    archive = {}
    for i in range(147):
        name_at = pointer(rom, 0x1740018 + i * 8)
        name = rom[name_at : rom.index(0, name_at)].decode("ascii")
        archive[name] = pointer(rom, 0x174001C + i * 8)
    colors = pointer(rom, 0x510018 + 496 * 8 + 4)
    palette = []
    # The monster palette contains 14 banks. Bank 14 is supplied by each effect.
    for bank in range(14):
        row = []
        for index in range(16):
            pos = colors + (bank * 16 + index) * 4
            rgb = [v * 31 // 256 for v in rom[pos : pos + 3]]
            row.append(gba_color(rgb[0] | rgb[1] << 5 | rgb[2] << 10))
        palette.append(row)
    palette.extend([[], []])
    metadata = {}
    available = set()
    for i in range(448):
        record = dict(zip(fields, struct.unpack_from("<I5iB3xi2b2x", rom, 0xB9CC4 + i * 36)))
        if record["animType"] not in (1, 2, 3):
            continue
        name = f"efob{record['effectId']:03d}"
        if name not in metadata:
            metadata[name] = extract_effect(rom, 0x08000000 + archive[name])
        desc = dict(fields=record, asset=name, effect_animation_id=record["animId"])
        clip = effect(i, desc, palette, metadata[name], rom, folder)
        write_json(folder / "data" / f"fx-{i:03}.json", clip)
        available.add(i)
    return available
