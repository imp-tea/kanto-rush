"""Measure visible idle art once per species, in native pixels."""

from math import sqrt
from statistics import mean, median

from PIL import Image

REACH_STRENGTH = 1.25


def measure_idle(body, root):
    dex = body["species_id"]
    idle_id = f"body.{dex:03d}.07"
    idle = next(clip for clip in body["clips"] if clip["id"] == idle_id)
    directions = sorted(idle["directions"], key=lambda track: track["facing"])
    if [track["facing"] for track in directions] != list(range(8)):
        raise ValueError(f"{idle_id} requires eight distinct facings")

    dimensions = []
    with Image.open(root / body["image"]) as image:
        alpha = image.convert("RGBA").getchannel("A")
        for track in directions:
            x, y, w, h = track["frames"][0]["rect"]
            bounds = alpha.crop((x, y, x + w, y + h)).getbbox()
            if bounds is None:
                raise ValueError(f"{idle_id} facing {track['facing']} has an empty idle frame")
            left, top, right, bottom = bounds
            dimensions.append([right - left, bottom - top])

    return {
        "dex": dex,
        "name": body["name"],
        "idle_clip": idle_id,
        "visible_wh_by_facing": dimensions,
        "mean_side_px": mean((w + h) / 2 for w, h in dimensions),
    }


def size_catalog(profiles):
    reference = median(row["mean_side_px"] for row in profiles)
    for row in profiles:
        row["scale"] = round(sqrt(row["mean_side_px"] / reference), 6)
        row["range_scale"] = round(1 + REACH_STRENGTH * (row["scale"] - 1), 6)
    return {
        "schema": "kanto.arena-sizes/2",
        "measurement": "First idle frame per facing (0–7), bounding visible alpha pixels. Mean of all eight widths and heights.",
        "median_side_px": reference,
        "scale_formula": "sqrt(mean_side_px / median_side_px)",
        "applies_to": ["actor.hurt_radius", "actor.ground_radius"],
        "range_scale_formula": f"1 + {REACH_STRENGTH} * (scale - 1)",
        "range_scale_applies_to": ["attacker.melee.range", "attacker.beam.range", "attacker.area.range"],
        "species": profiles,
    }
