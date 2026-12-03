"""Assemble the combat roster's sprite sheets and tracks from PMD AX archives."""

import math
import struct
from functools import lru_cache
from PIL import Image
from rom import pointer

DIRECTIONS = "south southeast east northeast north northwest west southwest".split()
SHAPES = (
    ((8, 8), (16, 16), (32, 32), (64, 64)),
    ((16, 8), (32, 8), (32, 16), (64, 32)),
    ((8, 16), (8, 32), (16, 32), (32, 64)),
)
TICK = dict(clock_hz=16777216, cycles_per_tick=280896, seconds_per_tick=280896 / 16777216)
POSTGAME = {
    154,
    160,
    161,
    162,
    163,
    164,
    165,
    166,
    167,
    168,
    169,
    170,
    171,
    172,
    173,
    174,
    175,
    176,
    177,
    178,
    179,
    180,
    181,
    182,
    183,
    184,
    185,
    186,
    187,
    188,
    189,
    191,
    192,
    193,
    194,
    195,
    196,
    197,
    198,
    199,
    200,
    201,
    202,
    203,
    204,
    205,
    206,
    207,
    208,
    209,
    210,
    211,
    212,
    213,
    214,
    215,
    217,
    218,
    219,
    220,
    221,
    222,
    223,
    224,
    225,
    226,
    227,
    228,
    229,
    230,
    231,
    232,
    233,
    235,
    236,
    237,
    238,
    239,
    240,
    241,
    242,
    243,
    244,
    245,
    246,
    247,
    248,
    249,
    250,
    298,
    360,
    386,
}


def sheet(rom, monster, dex, key, folder):
    root = pointer(rom, pointer(rom, 0x510018 + (monster - 1) * 8 + 4) + 4)
    poses, animations, count, sprites, positions = struct.unpack_from("<5I", rom, root)
    poses, animations, sprites, positions = [p - 0x8000000 for p in (poses, animations, sprites, positions)]
    pose_count = (positions - poses) // 4
    if not 1 <= pose_count <= 1024:
        raise ValueError(f"Invalid pose count for monster {monster}")
    palette_id = rom[0x357B98 + monster * 72 + 8]
    pal = pointer(rom, 0x510018 + 496 * 8 + 4)
    palette = bytes(rom[pal + i * 4 + j] for i in range(224) for j in range(3))

    @lru_cache(None)
    def chunk(index):
        off = pointer(rom, sprites + 4 * index)
        result = bytearray()
        while True:
            addr, size = struct.unpack_from("<II", rom, off)
            if not size:
                return result
            start = addr - 0x8000000
            result.extend(rom[start : start + size] if addr else bytes(size))
            off += 8

    bounds = [0, 0, 1, 1]
    layers = []
    for pose in range(pose_count):
        p = pointer(rom, poses + 4 * pose)
        parts, tiles = [], bytearray()
        while True:
            sprite, tag, depth, f1, f2, f3 = struct.unpack_from("<hBbHHH", rom, p)
            if sprite == -1 and tag == 255 and depth == -1:
                break
            if sprite >= 0:
                tiles.extend(chunk(sprite))
            x, y = (f2 & 511) - 256, (f1 & 1023) - 512
            w, h = SHAPES[f1 >> 14][f2 >> 14]
            bounds = [min(bounds[0], x), min(bounds[1], y), max(bounds[2], x + w), max(bounds[3], y + h)]
            bank = f3 >> 12 if f2 & 1024 else palette_id
            parts.append((depth, -len(parts), x, y, w, h, f3 & 1023, f2, bank))
            p += 10
        layers.append((sorted(parts), tiles))
    left, top, right, bottom = bounds
    width, height = right - left, bottom - top
    columns = min(8, pose_count)
    atlas = Image.new("P", (width * columns, height * math.ceil(pose_count / columns)))
    atlas.putpalette(bytes(3) + palette[3:])
    for pose, (parts, tiles) in enumerate(layers):
        for _, __, x, y, w, h, tile, flags, bank in parts:
            # GBA sprite tiles are 8x8, with two four-bit indices per byte.
            start = tile * 32
            linear = bytearray(w * h)
            for by in range(0, h, 8):
                for bx in range(0, w, 8):
                    for row in range(8):
                        dest = (by + row) * w + bx
                        for bi in range(4):
                            c = tiles[start]
                            start += 1
                            linear[dest + 2 * bi] = c & 15
                            linear[dest + 2 * bi + 1] = c >> 4
            im = Image.frombytes("P", (w, h), bytes(linear))
            im = im.point([bank * 16 + i if i else 0 for i in range(16)] + [0] * 240)
            if flags & 4096:
                im = im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            if flags & 8192:
                im = im.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
            atlas.paste(
                im,
                (pose % columns * width + x - left, pose // columns * height + y - top),
                im.point([0] + [255] * 255, "L"),
            )
    path = f"assets/body/{key}.png"
    atlas.save(folder / path, transparency=0)
    seq_ids, sequences, groups = {}, [], []
    for aid in range(count):
        p = pointer(rom, animations + 4 * aid)
        group = []
        for face in range(8):
            off = pointer(rom, p + 4 * face)
            if off not in seq_ids:
                seq_ids[off] = len(sequences) + 1
                frames = []
                at = off
                while rom[at]:
                    ticks, flags, pose, x, y, sx, sy = struct.unpack_from("<BBhhhhh", rom, at)
                    frames.append([pose + 1, ticks, x, y, sx, sy, flags])
                    at += 12
                sequences.append(frames)
            group.append(seq_ids[off])
        groups.append(group)
    layout = dict(
        frameWidth=width,
        frameHeight=height,
        frameColumns=columns,
        anchorX=-left,
        anchorY=-top,
        directions=DIRECTIONS,
        monsterId=monster,
        paletteId=palette_id,
        dexNumber=dex,
    )
    return dict(animations=groups, sequences=sequences, sprite=layout, frames=pose_count, image=path)
