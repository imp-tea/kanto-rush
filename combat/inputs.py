"""Generate private intermediates consumed by the field packer."""

import json
import struct
from pathlib import Path

from arena import adapt, design
from arena_sizes import measure_idle, size_catalog
from rescue_bodies import body
from rom import firered_rules, learnset, move_tables, pointer, pmd_string, write_json
from sprites import POSTGAME, TICK, sheet

BASE = "Base move selection; conditional variants may replace this"
CONDITIONAL = "MoveHasSpecialEffect(entity, move) == TRUE; see source for status/type/weather conditions"


def recipes(dex, levels, machines, moves, selectors, starter_moves=()):
    learned = {}
    for entry in levels:
        learned.setdefault(entry["move"], dict(levels=[], tm_hm=False))["levels"].append(entry["level"])
    for key in machines:
        learned.setdefault(key, dict(levels=[], tm_hm=False))["tm_hm"] = True
    for key in starter_moves:
        learned.setdefault(key, dict(levels=[], tm_hm=False))["starter"] = True
    rows = []
    for key in sorted(learned):
        how = learned[key]
        how["additional_requirement"] = (
            dict(minimum_iq=333, source="src/pokemon.c:1092; src/dungeon_data.c:504")
            if moves[key]["native_move_id"] in (238, 239, 272, 354)
            else None
        )
        variants = [(key, BASE)]
        for suffix in ("_2ND_TURN", "_ATTACK", "_GHOST", "_SUNNY", "_SANDSTORM", "_RAIN", "_HAIL"):
            alt = key + suffix
            if alt in moves and moves[alt]["native_move_id"] >= 414:
                condition = (
                    "Weather branch in GetEffectiveMoveId: " + suffix[1:]
                    if key == "MOVE_WEATHER_BALL"
                    else CONDITIONAL
                )
                variants.append((alt, condition))
        for effective, condition in variants:
            default, others = selectors[effective]
            raw = others.get(dex, default)
            special = raw in (98, 99)
            selection = dict(
                learned_move=key,
                effective_move=effective,
                learned_by=how,
                condition=condition,
                body_animation_id=0 if special else raw,
                selection_value=raw,
                playback="rotating_facing_raw0" if special else "native_body_animation",
                evidence_id="move:" + effective,
            )
            rows.append(selection)
    key = "MOVE_REGULAR_ATTACK"
    rows.append(
        dict(
            learned_move=key,
            effective_move=key,
            learned_by={"intrinsic_action": True},
            condition="Intrinsic action; normal turn-scheduler trigger remains unverified",
            body_animation_id=1,
            selection_value=1,
            playback="native_body_animation",
            evidence_id="move:" + key,
        )
    )
    return {
        "recipes": [
            dict(
                id=f"{dex:03}:{s['learned_move']}:{s['effective_move']}",
                learned_move=s["learned_move"],
                effective_move=s["effective_move"],
                name=moves[s["learned_move"]]["name"],
                selection=s,
                body_clip=f"body.{dex:03}.{s['body_animation_id']:02}",
                source_move=moves[s["effective_move"]],
            )
            for s in rows
        ]
    }


def make_inputs(fr, pmd, folder, effects, all_species=False, body_sheet=sheet):
    moves, evidence, keys, selectors = move_tables(pmd)
    categories, parents, teaching, rock_slide, sketches = firered_rules(fr, keys)
    parents = {child: parent for child, parent in parents.items() if parent <= 251}
    rescue, sprites, forms = {}, {}, {}
    data = folder / "data"
    labels = json.loads((Path(__file__).parent / "rules/animation-labels.json").read_text(encoding="utf-8"))
    sizes = []
    designs = design(moves)
    for mon in range(1, 420):
        base = 0x357B98 + mon * 72
        dex = struct.unpack_from("<H", pmd, base + 60)[0]
        if not 1 <= dex <= 251:
            continue
        if not all_species and dex > 151 and dex not in POSTGAME:
            continue
        key = f"{dex:03}"
        if dex == 201 and mon != 201:
            suffix = {415: "emark", 416: "qmark"}.get(mon, chr(97 + mon - 201))
            key = "unown_" + suffix
        raw = body_sheet(pmd, mon, dex, key, folder)
        if key.startswith("unown_"):
            forms[key] = raw
            continue
        levels, machines = learnset(pmd, mon, keys)
        name = pmd_string(pmd, pointer(pmd, base))
        name = {29: "Nidoran_F", 32: "Nidoran_M", 83: "Farfetch", 122: "MrMime"}.get(dex, name)
        if dex > 151:
            row = dict(
                name=name,
                levels=levels,
                machines=machines,
                parent=(
                    parents.get(dex)
                    if all_species or parents.get(dex, 0) in POSTGAME or parents.get(dex, 0) <= 151
                    else None
                ),
                monster_id=mon,
                selectors={k: o.get(mon, v) for k, (v, o) in selectors.items()},
            )
            if dex == 235:
                row["sketches"] = sketches
            rescue[dex] = row
            sprites[dex] = raw
        else:
            b = body(dex, {"name": name}, TICK, raw)
            for clip, tag in zip(b["clips"], labels[str(dex)], strict=True):
                method, label = tag.split("/", 1)
                clip["label"] = {"name": label, "method": method}
            write_json(data / f"body-{dex:03}.json", b)
            sizes.append(measure_idle(b, folder))
            # Oak can teach a randomized Abra Confusion with its own native pose.
            starter_moves = ("MOVE_CONFUSION",) if all_species and dex == 63 else ()
            source = recipes(dex, levels, machines, moves, selectors, starter_moves)
            write_json(data / f"arena-moves-{dex:03}.json", adapt(dex, source, b, effects, designs))
    write_json(data / "arena-sizes.json", size_catalog(sizes))
    return dict(
        moves=moves,
        evidence=evidence,
        categories=categories,
        teaching=teaching,
        parents={str(k): v for k, v in parents.items() if k <= 151 and v <= 151},
        rock_slide=rock_slide,
        rescue=rescue,
        sprites=sprites,
        forms=forms,
    )
