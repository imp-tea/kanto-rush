"""Field-only inherited recipes. Extracted RRT learnsets/art stay immutable."""

import json
from copy import deepcopy

CAPE_BRINK = {"MOVE_FRENZY_PLANT": 3, "MOVE_BLAST_BURN": 6, "MOVE_HYDRO_CANNON": 9}


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def release_events(clip):
    events = []
    for direction in clip["directions"]:
        elapsed, cue = 0, None
        for frame in direction["frames"]:
            if cue is None and frame["flags"] & 2:
                cue = elapsed
            elapsed += frame["duration_ticks"]
        events.append(
            {
                "ticks": cue if cue is not None else round(elapsed * 0.5),
                "basis": "native body flag 0x2" if cue is not None else "proposed midpoint",
            }
        )
    return events


class Inheritance:
    def __init__(self, implemented, inputs, data):
        self.parents = inputs["parents"].copy()
        self.implemented = {"MOVE_" + k.removeprefix("MOVE_") for k in implemented}
        self.evidence = inputs["evidence"]
        self.sources = {dex: read(data / f"arena-moves-{dex:03}.json") for dex in range(1, 152)}
        self.learnsets = {}
        for dex, rows in self.sources.items():
            self.learnsets[str(dex)] = {}
            for key, row in rows.items():
                move = key.split(":")[1]
                how = row["source"]["selection"]["learned_by"]
                if move in self.implemented and move not in CAPE_BRINK and (how["levels"] or how["tm_hm"]):
                    self.learnsets[str(dex)][move] = {
                        "level": min(how["levels"]) if how["levels"] else 0,
                        "machine": how["tm_hm"],
                    }
        self.mappings = []

    def ancestors(self, dex):
        seen = {dex}
        while str(dex) in self.parents:
            dex = self.parents[str(dex)]
            assert dex not in seen, "Evolution cycle"
            seen.add(dex)
            yield dex

    def recipes(self, dex, body):
        out = deepcopy(self.sources[dex])
        clips = {c["id"]: c for c in body["clips"]}
        for ancestor in self.ancestors(dex):
            for move in sorted(self.learnsets[str(ancestor)]):
                key = f"{dex:03}:{move}"
                if key in out:
                    continue
                donor_key = f"{ancestor:03}:{move}"
                recipe = deepcopy(self.sources[ancestor][donor_key])
                ev = self.evidence["move:" + move]
                selector = ev["species_selection_map"][str(dex)]
                raw = 0 if selector in (98, 99) else ev["species_animation_map"][str(dex)]
                native_clip = f"body.{dex:03}.{raw:02}"
                assert native_clip in clips, (key, native_clip)
                selection = deepcopy(recipe["source"]["selection"])
                selection.update(
                    body_animation_id=raw,
                    selection_value=selector,
                    playback="rotating_facing_raw0" if selector in (98, 99) else "native_body_animation",
                    learned_by={"levels": [], "tm_hm": False, "additional_requirement": None},
                    condition="Field inheritance only; not a direct RRT learnset entry",
                )
                recipe["source"] = {
                    "selection": selection,
                    "effect_slots": recipe["source"]["effect_slots"],
                    "capture_flags": [],
                    "inheritance": {
                        "donor": donor_key,
                        "ancestor": ancestor,
                        "evidence_id": ev["id"],
                        "note": "Native target-species selection and target body release cues; donor supplies authored move behavior only.",
                    },
                }
                recipe["id"] = key
                recipe["adaptation"]["species"] = dex
                recipe["body_clip"] = native_clip
                recipe.pop("charge_body_clip", None)
                # Only Leech Seed among this wave has a rotating source selector;
                # keep its already-authored policy using the TARGET idle sprite.
                if selector in (98, 99):
                    policy = recipe["adaptation"].get("body_policy")
                    assert policy in ("idle_cast", "spin_idle"), (key, "Unreviewed special playback")
                    recipe["body_clip"] = f"body.{dex:03}.07"
                    recipe["release_events"] = [
                        {"ticks": 10, "basis": "Authored windup for placeholder body policy"}
                        for _ in range(8)
                    ]
                else:
                    for scope in ("adaptation", "tuning", "presentation", "behavior"):
                        recipe[scope].pop("body_policy", None)
                    recipe["release_events"] = release_events(clips[native_clip])
                recipe["source_recipe"] = donor_key
                recipe["inherited_only"] = True
                recipe["visual_gaps"] = [g for g in recipe.get("visual_gaps", []) if "body" not in g.lower()]
                if selector in (98, 99):
                    recipe["visual_gaps"].append(
                        "Rotating native selector uses the existing authored idle policy on the evolved sprite."
                    )
                out[key] = recipe
                self.mappings.append(
                    {
                        "key": key,
                        "donor": donor_key,
                        "selector": selector,
                        "native_body_clip": native_clip,
                        "body_clip": recipe["body_clip"],
                        "release_events": recipe["release_events"],
                    }
                )
        return out


def add_rock_slide(dex, body, moves, evidence):
    """Map the FireRed tutor to the target's eight-direction Rescue Team cast."""
    key = f"{dex:03}:MOVE_ROCK_SLIDE"
    if key in moves:
        moves[key]["source"]["selection"]["learned_by"]["tutor"] = True
        return
    regular = moves[f"{dex:03}:MOVE_REGULAR_ATTACK"]
    clip_by_id = {c["id"]: c for c in body["clips"]}
    raw = evidence["species_animation_map"].get(str(dex))
    clip = clip_by_id.get(f"body.{dex:03}.{raw:02}" if raw is not None else "")
    if not clip:
        clip = clip_by_id[regular["body_clip"]]
    raw = int(clip["id"].split(".")[-1])
    r = deepcopy(regular)
    r.update(
        id=key,
        name="Rock Slide",
        native_move_id=30,
        body_clip=clip["id"],
        source_recipe=key,
        release_events=release_events(clip),
        required_effects=[],
        visual_gaps=[],
        design_note="FireRed's Rock Tunnel tutor; RRT rockfall.",
    )
    r.pop("inherited_only", None)
    r["presentation"] = {}
    r["source"] = dict(
        selection=dict(
            learned_move="MOVE_ROCK_SLIDE",
            effective_move="MOVE_ROCK_SLIDE",
            learned_by=dict(levels=[], tm_hm=False, tutor=True),
            body_animation_id=raw,
            selection_value=raw,
            playback="native_body_animation",
            evidence_id=evidence["id"],
        ),
        effect_slots=dict(unk0=22, unk2=None, unk4=55, unk6=None),
        capture_flags=[],
    )
    moves[key] = r


TUTOR_DONORS = {
    "MOVE_MEGA_PUNCH": 107,
    "MOVE_MEGA_KICK": 106,
    "MOVE_COUNTER": 107,
    "MOVE_SWORDS_DANCE": 83,
    "MOVE_BODY_SLAM": 31,
    "MOVE_DOUBLE_EDGE": 39,
    "MOVE_SEISMIC_TOSS": 56,
    "MOVE_MIMIC": 39,
    "MOVE_METRONOME": 35,
    "MOVE_SOFTBOILED": 113,
    "MOVE_DREAM_EATER": 92,
    "MOVE_THUNDER_WAVE": 25,
    "MOVE_EXPLOSION": 74,
    "MOVE_SUBSTITUTE": 122,
    **CAPE_BRINK,
}
TEACHING_DONORS = {**TUTOR_DONORS, "MOVE_SHADOW_BALL": 12, "MOVE_TAUNT": 19, "MOVE_FRUSTRATION": 1}


def add_field_teaching(dex, body, moves, sources, evidence, rescue_selectors, teaching):
    for move, species in teaching.items():
        if dex not in species:
            continue
        key = f"{dex:03}:{move}"
        if key not in moves:
            donor = TEACHING_DONORS[move]
            recipe = deepcopy(sources[donor][f"{donor:03}:{move}"])
            raw = (
                rescue_selectors.get(move)
                if rescue_selectors
                else evidence["move:" + move]["species_animation_map"].get(str(dex))
            )
            clips = {clip["id"]: clip for clip in body["clips"]}
            body_id = f"body.{dex:03}.{raw:02}" if raw is not None else None
            clip = clips.get(body_id) or clips[moves[f"{dex:03}:MOVE_REGULAR_ATTACK"]["body_clip"]]
            selection = recipe["source"]["selection"]
            raw = int(clip["id"].split(".")[-1])
            selection.update(
                body_animation_id=raw,
                selection_value=raw,
                playback="native_body_animation",
                learned_by={"levels": [], "tm_hm": False},
            )
            recipe.update(
                id=key,
                source_recipe=f"{donor:03}:{move}",
                body_clip=clip["id"],
                release_events=release_events(clip),
            )
            recipe["adaptation"]["species"] = dex
            recipe.pop("charge_body_clip", None)
            moves[key] = recipe
        recipe = moves[key]
        recipe.pop("inherited_only", None)
        learned = recipe["source"]["selection"]["learned_by"]
        learned["tutor" if move in TUTOR_DONORS else "tm_hm"] = True
        if move in CAPE_BRINK:
            # Story uses FireRed's friendship tutor. Keep the original RRT evidence on disk.
            learned.update(levels=[], additional_requirement=None)
