"""Authored changes from the first move review. Numeric choices are absolute."""

import json
from pathlib import Path

PASS_FILE = Path(__file__).resolve().parent / "rules/review-01.json"


def apply_review(templates, notes):
    source = json.loads(PASS_FILE.read_text(encoding="utf-8"))
    inspected = set(source["inspected_moves"])
    evidence = {}

    def apply(names, origin, reason, **values):
        for name in names.split():
            key = "MOVE_" + name
            assert (key in inspected) == (origin != "inferred"), key
            templates[key].update(values)
            evidence.setdefault(key, []).append({"origin": origin, "reason": reason, "values": values})

    for key, values in source["shared_values"].items():
        apply(key.removeprefix("MOVE_"), "export", "Saved shared parameter values.", **values)

    def direct(names, reason, **values):
        apply(names, "note", reason, **values)

    def infer(names, reason, **values):
        apply(names, "inferred", reason, **values)

    direct("ACID_ARMOR", "Green shimmer while the guard is active.", status_cue="acid")
    direct("FUTURE_SIGHT", "A brief forecast marker accompanies the preview.", forecast_seconds=1.2)
    direct("AIR_CUTTER", "Gentle steering toward a moving target.", turn_degrees=42)
    direct("DRAGON_RAGE", "The projectile curves toward its target.", turn_degrees=70)
    direct(
        "BONEMERANG",
        "Two curved throws start on opposite sides of the aim line.",
        fork_degrees=30,
        turn_degrees=210,
    )
    direct("BARRAGE", "Each shot picks an angle within 15 degrees of aim.", spread_degrees=15)
    direct("BULLET_SEED", "The burst scatters around the aim line.", spread_degrees=10)
    direct("BOUNCE", "Landing a hit pushes the target back.", knockback=22)
    direct(
        "COMET_PUNCH",
        "Brief hit-stun links punches. The last punch pushes the target.",
        chain_stun=True,
        finisher_push=18,
    )
    direct("DOUBLE_KICK DOUBLESLAP", "Brief hit-stun links successive contacts.", chain_stun=True)
    direct("CROSS_CHOP", "A heavy hit holds the hurt reaction a little longer.", hit_stun=0.3)
    direct(
        "EARTHQUAKE",
        "The ground shakes at release and damage falls with distance.",
        shake_px=2.8,
        radial_falloff=True,
    )
    direct("BLIZZARD", "A cone of snow widens away from the user.", cone_degrees=24)
    direct(
        "BLAST_BURN",
        "Three concentric perimeter hits follow the three visible fire rings. Outer rings deal less damage.",
        kind="area",
        impact=None,
        release=132,
        ring_waves=True,
    )
    direct(
        "FLAMETHROWER",
        "The flame advances outward and steers during a sustained cast.",
        stream_seconds=0.85,
        stream_turn=85,
    )
    direct(
        "EMBER",
        "Three short-range embers scatter and briefly burn where they land.",
        hit_count=3,
        hit_interval=0.16,
        damage=6,
        range=44,
        spread_degrees=14,
        ground_seconds=1.0,
    )
    direct(
        "GIGA_DRAIN DESTINY_BOND",
        "A close dead zone creates a sweet spot. Minimum distance uses the target center.",
        min_range=22,
    )
    direct(
        "DETECT",
        "Stores one automatic evade until the next incoming contact.",
        status="detect",
        next_hit=True,
    )
    direct(
        "CAMOUFLAGE",
        "Brief translucency breaks target lock and prevents projectile steering.",
        preview_only=False,
        status="camouflage",
        status_duration=3,
    )
    direct(
        "COUNTER",
        "A two-second stance answers a damaging hit with a short lunging basic strike.",
        status="countering",
        status_duration=2,
    )
    for name, mode in [("DIG", "earth"), ("DIVE", "water"), ("FLY", "sky")]:
        direct(
            name,
            "Steer during the concealed phase. Reappearing damages nearby opponents.",
            phase_kind=mode,
            kind="area",
            charge_seconds=1.6,
            range=32,
            radius=32,
            cooldown=5.5,
        )
        templates["MOVE_" + name].pop("lunge_seconds", None)
        templates["MOVE_" + name].pop("lunge_distance", None)

    infer(
        "MAGICAL_LEAF SWIFT SHOCK_WAVE",
        "Air Cutter and Dragon Rage suggest steering for these already sure-hit projectiles.",
        turn_degrees=65,
    )
    infer(
        "PIN_MISSILE SPIKE_CANNON ICICLE_SPEAR",
        "Barrage and Bullet Seed suggest modest scatter for volleys of small projectiles.",
        spread_degrees=8,
    )
    infer(
        "MEGA_DRAIN",
        "Range and contact width lie between the reviewed Absorb and Giga Drain.",
        range=31,
        radius=8,
    )
    infer("SLAM", "Use the 28 px reach chosen for Body Slam.", range=28)
    infer("PSYCHIC", "Use the 38 px reach chosen for Confusion.", range=38)
    infer(
        "MEDITATE SWORDS_DANCE SHARPEN RAGE",
        "Use the five-second power buff chosen for Bulk Up, Calm Mind and Charge.",
        status_duration=5,
    )
    infer(
        "MAGNITUDE",
        "Use the distance falloff and a smaller shake from Earthquake.",
        radial_falloff=True,
        shake_px=1.8,
    )
    infer(
        "SELFDESTRUCT",
        "The large area blast gets a brief impact shake, as requested for heavy impacts.",
        shake_px=2.2,
    )

    for key, entries in evidence.items():
        changes = [e["reason"] for e in entries if e["origin"] != "export"]
        if changes:
            # Older summaries may describe the superseded delivery or range.
            notes[key] = " ".join(changes)
    return evidence
