"""Derive the Lab's sprite grid and natural move pools locally."""

import re
import struct
import zlib

from PIL import Image

from rom import learnset, move_tables, pmd_string, pointer
from serialize import lua


def build_catalog(mod, pmd):
    root = mod / "lab"
    root.mkdir(exist_ok=True)
    _, _, keys, selectors = move_tables(pmd)
    catalog = {}
    for monster in range(1, 420):
        base = 0x357B98 + monster * 72
        dex = struct.unpack_from("<H", pmd, base + 60)[0]
        if not 1 <= dex <= 251 or dex in catalog:
            continue
        name = pmd_string(pmd, pointer(pmd, base))
        levels, machines = learnset(pmd, monster, keys)
        entry = dict(name=name, natural=sorted({row["move"] for row in levels}), machines=sorted(set(machines)))
        catalog[dex] = entry
        # Only species-specific overrides need to accompany the shared animation selectors.
        entry["poses"] = {k: special[monster] for k, (_, special) in selectors.items() if monster in special}
    assert len(catalog) == 251
    (root / "catalog.lua").write_text("return " + lua(dict(
        species=catalog, poses={k: default for k, (default, _) in selectors.items()}
    )), encoding="utf-8")


def build_portraits(mod):
    root = mod / "lab"
    root.mkdir(exist_ok=True)
    portraits = Image.new("RGBA", (24 * 18, 24 * 14))
    # The compact grid uses FireRed front sprites, cropped to their visible ink.
    front = mod.parents[1] / "firered/data/generated/gba/pokemon/front"
    mapping = (front.parent / "national.lua").read_text(encoding="utf-8")
    ids = {int(dex): int(species) for dex, species in re.findall(r"M\.toSpecies\[(\d+)\] = (\d+)", mapping)}
    for dex in range(1, 252):
        blob = (front / f"{ids[dex]}.rgba").read_bytes()
        pixels = Image.frombytes("RGBA", (64, 64), zlib.decompress(blob)[:64 * 64 * 4])
        thumb = pixels.crop(pixels.getbbox())
        thumb.thumbnail((22, 22), Image.Resampling.NEAREST)
        col, row = (dex - 1) % 18, (dex - 1) // 18
        portraits.paste(thumb, (col * 24 + (24 - thumb.width) // 2, row * 24 + (24 - thumb.height) // 2))
    portraits.save(root / "species.png")
