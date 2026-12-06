"""Transfer FireRed portrait palette pairs to the combat sprites."""

from collections import Counter
from functools import lru_cache
import struct
from PIL import Image
from rom import pointer

# PMD uses the same reds for multiple materials. For these distinctive sprites
# choose the corresponding FireRed skin / membrane ramps explicitly.
REFERENCES = {
    6: {"ff875f": "ff9442", "d73f00": "d66b52", "9f0000": "ad4200", "373f8f": "195273", "bfcff7": "29adbd"},
    130: {
        "0067b7": "3a3a63",
        "1f9fe7": "7b84a5",
        "7fcfff": "8cbdff",
        "47676f": "6b7b94",
        "7f8f97": "6b7b94",
        "afb7bf": "dee6f7",
    },
}


@lru_cache(None)
def lab(rgb):
    """OKLab coordinates of an sRGB color."""
    r, g, b = [v / 3294.6 if v <= 10 else ((v / 255 + 0.055) / 1.055) ** 2.4 for v in rgb]
    l = (0.41222147 * r + 0.53633254 * g + 0.05144599 * b) ** (1 / 3)
    m = (0.21190350 * r + 0.68069955 * g + 0.10739696 * b) ** (1 / 3)
    s = (0.08830246 * r + 0.28171884 * g + 0.62997870 * b) ** (1 / 3)
    return (
        0.21045426 * l + 0.79361779 * m - 0.00407205 * s,
        1.97799850 * l - 2.42859221 * m + 0.45059371 * s,
        0.02590404 * l + 0.78277177 * m - 0.80867577 * s,
    )


def match(color, pairs, dex):
    if color in (b"\x00" * 3, b"\xff" * 3):
        return color
    light, a, b = lab(color)

    def distance(ref):
        rl, ra, rb = lab(ref)
        return (0.85 * (light - rl)) ** 2 + (a - ra) ** 2 + (b - rb) ** 2

    override = REFERENCES.get(dex, {}).get(color.hex())
    ref = bytes.fromhex(override) if override else min(pairs, key=distance)
    shiny = pairs[ref]
    if shiny == ref:
        return color
    # Keep PMD's shading when several palette entries choose the same reference.
    delta = round(160 * (light - lab(ref)[0]))
    return bytes(max(0, min(255, v + delta)) for v in shiny)


def decompress(rom, start):
    if rom[start] != 0x10:
        raise ValueError("Invalid GBA LZ77 header")
    length = int.from_bytes(rom[start + 1 : start + 4], "little")
    data = bytearray()
    pos = start + 4
    while len(data) < length:
        flags = rom[pos]
        pos += 1
        for bit in range(7, -1, -1):
            if flags & (1 << bit):
                first, second = rom[pos : pos + 2]
                pos += 2
                distance = ((first & 15) << 8) + second + 1
                for _ in range(min((first >> 4) + 3, length - len(data))):
                    data.append(data[-distance])
            else:
                data.append(rom[pos])
                pos += 1
            if len(data) == length:
                break
    return data


def portrait_pairs(rom, species):
    def get(table):
        return decompress(rom, pointer(rom, table + species * 8))

    palettes = []
    for table in (0x23730C, 0x2380CC):
        colors = struct.unpack_from("<16H", get(table))
        palettes.append([bytes(round(((c >> s) & 31) * 255 / 31) for s in (0, 5, 10)) for c in colors])
    pairs = Counter()
    for table in (0x2350AC, 0x23654C):
        tiles = get(table)
        for y in range(64):
            for x in range(64):
                pos = (y // 8 * 8 + x // 8) * 32 + (y % 8) * 4 + (x % 8) // 2
                color = (tiles[pos] >> (4 * (x % 2))) & 15
                if color:
                    pairs[(palettes[0][color], palettes[1][color])] += 1
    result = {}
    for (base, shiny), _ in pairs.most_common():
        result.setdefault(base, shiny)
    return result


def build_shinies(rom, folder, target, names=None):
    species = {
        struct.unpack_from("<H", rom, 0x251FEE + (i - 1) * 2)[0]: i
        for i in range(1, 412)
        if not 252 <= i <= 276
    }
    dest = target / "assets/shiny"
    dest.mkdir(parents=True, exist_ok=True)
    body = folder / "assets/body"
    paths = body.glob("*.png") if names is None else (body / name for name in names)
    for path in sorted(paths):
        dex = int(path.stem) if path.stem.isnumeric() else 201
        pairs = portrait_pairs(rom, species[dex])
        with Image.open(path) as sheet:
            palette = bytes(sheet.getpalette())
            colors = b"".join(match(palette[i : i + 3], pairs, dex) for i in range(0, len(palette), 3))
            sheet.putpalette(colors)
            sheet.save(dest / path.name, transparency=0)
