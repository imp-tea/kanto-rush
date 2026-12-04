"""Derive the Lab's sprite grid, missing field bodies and natural move pools locally."""

import re
import struct
import zlib
from math import sqrt

from PIL import Image

from arena_sizes import measure_idle, REACH_STRENGTH
from rescue_bodies import body
from rom import learnset, move_tables, pmd_string, pointer
from serialize import lua
from sprites import POSTGAME, TICK, sheet


def build_lab_assets(mod, pmd, median):
    root = mod / "lab"
    (root / "assets/body").mkdir(parents=True, exist_ok=True)
    _, _, keys, selectors = move_tables(pmd)
    catalog = {}
    portraits = Image.new("RGBA", (24 * 18, 24 * 22))
    for monster in range(1, 420):
        base = 0x357B98 + monster * 72
        dex = struct.unpack_from("<H", pmd, base + 60)[0]
        if not 1 <= dex <= 386 or dex in catalog or (dex == 386 and monster != 417):
            continue
        name = pmd_string(pmd, pointer(pmd, base))
        levels, machines = learnset(pmd, monster, keys)
        entry = dict(name=name, natural=sorted({row["move"] for row in levels}), machines=sorted(set(machines)))
        catalog[dex] = entry
        # Only species-specific overrides need to accompany the shared animation selectors.
        entry["poses"] = {k: special[monster] for k, (_, special) in selectors.items() if monster in special}
        if dex > 151 and dex not in POSTGAME:
            raw = sheet(pmd, monster, dex, f"{dex:03}", root)
            data = body(dex, entry, TICK, raw)
            metrics = measure_idle(data, root)
            dimensions = metrics["visible_wh_by_facing"]
            data.update(idle_width=max(w for w, h in dimensions), idle_height=max(h for w, h in dimensions))
            entry["size"] = sqrt(metrics["mean_side_px"] / median)
            entry["reach"] = 1 + REACH_STRENGTH * (entry["size"] - 1)
            data["image"] = "lab/" + raw["image"]
            for clip in data["clips"]:
                clip["image"] = data["image"]
            (root / f"{dex:03}.lua").write_text("return " + lua(data), encoding="utf-8")
    assert len(catalog) == 386
    # The compact grid uses FireRed front sprites, cropped to their visible ink.
    front = mod.parents[1] / "firered/data/generated/gba/pokemon/front"
    mapping = (front.parent / "national.lua").read_text(encoding="utf-8")
    ids = {int(dex): int(species) for dex, species in re.findall(r"M\.toSpecies\[(\d+)\] = (\d+)", mapping)}
    for dex in catalog:
        blob = (front / f"{ids[dex]}.rgba").read_bytes()
        pixels = Image.frombytes("RGBA", (64, 64), zlib.decompress(blob)[:64 * 64 * 4])
        thumb = pixels.crop(pixels.getbbox())
        thumb.thumbnail((22, 22), Image.Resampling.NEAREST)
        col, row = (dex - 1) % 18, (dex - 1) // 18
        portraits.paste(thumb, (col * 24 + (24 - thumb.width) // 2, row * 24 + (24 - thumb.height) // 2))
    portraits.save(root / "species.png")
    (root / "catalog.lua").write_text("return " + lua(dict(
        species=catalog, poses={k: default for k, (default, _) in selectors.items()}
    )), encoding="utf-8")
