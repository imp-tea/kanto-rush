"""Adapt imported postgame sprite tracks to the same body and move formats as Kanto."""

from collections import defaultdict
from copy import deepcopy
import json

from inheritance import add_rock_slide, release_events


SIGNATURES = {201: "MOVE_HIDDEN_POWER", 225: "MOVE_PRESENT"}
STATES = {0: "Walk", 5: "Sleep", 6: "Hurt", 7: "Idle"}


def body(dex, species, seconds, raw):
    layout = raw["sprite"]
    w, h, cols = (layout[k] for k in ("frameWidth", "frameHeight", "frameColumns"))
    origin = [layout["anchorX"], layout["anchorY"]]
    tracks = []
    for seq in raw["sequences"]:
        frames = []
        for pose, ticks, x, y, sx, sy, flags in seq:
            assert 1 <= pose <= raw["frames"] and ticks > 0
            index = pose - 1
            frames.append(
                dict(
                    rect=[index % cols * w, index // cols * h, w, h],
                    origin=origin,
                    offset=[x, y],
                    shadow_offset=[sx, sy],
                    duration_ticks=ticks,
                    flags=flags,
                    native_pose_id=index,
                    source_pose_index=pose,
                )
            )
        tracks.append(frames)
    clips = []
    for aid, sequences in enumerate(raw["animations"]):
        assert len(sequences) == 8
        directions = []
        for facing, seq in enumerate(sequences):
            assert 1 <= seq <= len(tracks)
            frames = tracks[seq - 1]
            directions.append(
                dict(
                    facing=facing,
                    name=layout["directions"][facing],
                    source_sequence_id=seq,
                    frames=frames,
                    duration_ticks=sum(f["duration_ticks"] for f in frames),
                )
            )
        clips.append(
            dict(
                id=f"body.{dex:03}.{aid:02}",
                kind="body",
                image=raw["image"],
                native=dict(species_id=dex, body_animation_id=aid),
                label={"name": STATES.get(aid)},
                directions=directions,
            )
        )
    return dict(
        species_id=dex,
        name=species["name"],
        image=raw["image"],
        clips=clips,
        schema="kanto.animation-library/1",
        units="native pixels; +x right, +y down",
        timebase=seconds,
    )


class RescueRoster:
    def __init__(self, inheritance, inputs, data):
        self.data = data
        self.species = inputs["rescue"]
        self.donors = defaultdict(list)
        # Rock Slide has native RRT learners outside Kanto (e.g. Slugma).
        # Use the same authored donor as the Kanto tutor, then select their own pose.
        donor = dict(inheritance.sources[74])
        donor_body = json.loads((data / "body-074.json").read_text(encoding="utf-8"))
        add_rock_slide(74, donor_body, donor, inheritance.evidence["move:MOVE_ROCK_SLIDE"])
        self.donors["MOVE_ROCK_SLIDE"].append(donor["074:MOVE_ROCK_SLIDE"])
        self.move_info = inputs["moves"]
        self.inheritance = inheritance
        for rows in inheritance.sources.values():
            for recipe in rows.values():
                self.donors[recipe["id"].split(":")[1]].append(recipe)
        for dex, row in self.species.items():
            learned = defaultdict(lambda: {"level": 0, "machine": False})
            for item in row["levels"]:
                history = learned[item["move"]]
                history["level"] = min(history["level"] or item["level"], item["level"])
            for key in row["machines"]:
                learned[key]["machine"] = True
            inheritance.learnsets[str(dex)] = {
                k: v for k, v in learned.items() if k in inheritance.implemented or k == SIGNATURES.get(dex)
            }
            if row["parent"]:
                inheritance.parents[str(dex)] = row["parent"]

    def recipes(self, dex, body):
        row = self.species[dex]
        history = self.inheritance.learnsets
        own = history[str(dex)]
        keys = set(own) | {"MOVE_REGULAR_ATTACK"}
        sketches = {k: v for k, v in row.get("sketches", {}).items() if k in self.inheritance.implemented}
        keys.update(sketches)
        for ancestor in self.inheritance.ancestors(dex):
            keys.update(history[str(ancestor)])
        out = {}
        for move in sorted(keys):
            raw = row["selectors"][move]
            # Present has no Kanto learner. Start with the shared projectile behavior.
            donors = self.donors["MOVE_HIDDEN_POWER" if move == "MOVE_PRESENT" else move]
            if donors:
                donor = next(
                    (r for r in donors if r["source"]["selection"]["selection_value"] == raw), donors[0]
                )
            else:
                # Later-species exclusives have native move metadata and selectors but no
                # Kanto arena recipe. Their batch defines the delivery and tuning.
                info = self.move_info[move]
                slots = info["effect_slots"]
                art = {
                    role: slots[key]
                    for role, key in (("precast", "unk0"), ("release", "unk2"), ("impact", "unk4"))
                    if slots[key] is not None and (self.data / f"fx-{slots[key]:03}.json").is_file()
                }
                donor = dict(
                    id=move,
                    name=info["name"],
                    native_move_id=info["native_move_id"],
                    required_effects=sorted(set(art.values())),
                    presentation=art,
                    tuning={},
                    behavior={},
                    adaptation=dict(art),
                    visual_gaps=[],
                    source={"effect_slots": slots},
                )
            recipe = deepcopy(donor)
            key = f"{dex:03}:{move}"
            recipe["id"] = key
            recipe["source_recipe"] = donor["id"] if donors else None
            recipe["adaptation"]["species"] = dex
            learned = own.get(move, {"machine": False})
            selection = dict(
                learned_move=move,
                effective_move=move,
                selection_value=raw,
                body_animation_id=0 if raw in (98, 99) else raw,
                playback="rotating_facing_raw0" if raw in (98, 99) else "native_body_animation",
                learned_by=dict(
                    levels=[lv["level"] for lv in row["levels"] if lv["move"] == move],
                    tm_hm=learned["machine"],
                ),
            )
            recipe["source"] = dict(
                selection=selection,
                effect_slots=recipe["source"]["effect_slots"],
                capture_flags=[],
                rescue_monster_id=row["monster_id"],
            )
            if move in sketches:
                recipe["trainer_sketch"] = sketches[move]
            elif move not in own and move != "MOVE_REGULAR_ATTACK":
                recipe["inherited_only"] = True

            def clip_id(aid):
                return f"body.{dex:03}.{(7 if aid in (98, 99) else aid):02}"

            if recipe.get("charge_body_clip"):
                recipe["charge_body_clip"] = clip_id(raw)
                variant = donor["source"].get("release_selection", {}).get("effective_move")
                if variant:
                    raw = row["selectors"][variant]
            policy = donor["adaptation"].get("body_policy") if raw in (98, 99) else None
            if raw in (98, 99) and not policy:
                policy = "idle_cast"
            for section in ("adaptation", "behavior", "presentation", "tuning"):
                recipe[section].pop("body_policy", None)
            if policy:
                recipe["adaptation"]["body_policy"] = policy
                recipe["tuning"]["body_policy"] = policy
            clip = body["clips"][7 if policy else raw]
            recipe["body_clip"] = clip["id"]
            recipe["release_events"] = (
                [{"ticks": 10, "basis": "Authored windup for placeholder body policy"}] * 8
                if policy
                else release_events(clip)
            )
            if move == "MOVE_HIDDEN_POWER":
                recipe["presentation"]["projectile_art"] = recipe["adaptation"]["projectile_art"] = (
                    "stock_orb"
                )
            elif move == "MOVE_PRESENT":
                recipe.update(
                    name="Present",
                    native_move_id=277,
                    source_recipe=None,
                    field_description="A gift that misses at full range restores 18 stamina to the first fighter who needs it.",
                    required_effects=[22, 142],
                    visual_gaps=[],
                    design_note="Field adaptation of Delibird's gift toss.",
                )
                recipe["source"]["effect_slots"] = {"unk0": 22, "unk2": None, "unk4": None, "unk6": 142}
                recipe["presentation"] = {"precast": 22, "projectile": 142}
                recipe["adaptation"].update(precast=22, projectile=142)
                for section in ("tuning", "adaptation"):
                    recipe[section].update(min_hit_stop=0.105, hit_stun=0.29,
                                           gift_stamina=18, gift_seconds=3)
            out[key] = recipe
        return out
