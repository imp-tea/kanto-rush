"""Apply the arena's authored move templates to each native learnset and body."""

from arena_templates import templates as make_templates, split
from arena_review import apply_review
from inheritance import release_events
from pilot_rules import PILOT

FX_FIELDS = ("precast", "release", "projectile", "impact", "beam", "charge_effect", "status_effect")
# Compatibility decisions from the original arena review, indexed by native effect ID.
# These labels select fallback behavior. They do not attest a fresh emulator run.
CONTEXTUAL = {88, 89, 90, 91, 92, 93, 94, 171, 172, 173, 174, 438}


def status_for(i, effects):
    if i not in effects:
        return "unsupported"
    if i in CONTEXTUAL:
        return "verified_contextual"
    if 227 <= i <= 235:
        return "verified_nonvisual"
    if i == 0:
        return "verified_sentinel"
    return "passed"


def design(moves):
    templates, notes = make_templates({key: {"adaptation": v} for key, v in PILOT.items()}, moves)
    return templates, notes, apply_review(templates, notes)


def adapt(dex, source, body, effects, design_rules):
    templates, notes, review_evidence = design_rules
    available = {}
    clips = {c["id"]: c for c in body["clips"]}
    for r in source["recipes"]:
        if r["learned_move"] != r["effective_move"]:
            continue
        key = r["learned_move"]
        reason = None
        gaps = []
        tune = dict(templates[key], species=dex) if key in templates else None
        if tune:
            gaps.extend(tune.get("presentation_gaps", []))
        body_clip = r["body_clip"]
        charge_clip = None
        variant = None
        if tune is None:
            continue
        elif any(f"body.{dex:03d}.{id:02d}" not in clips for id in (0, 5, 6, 7)):
            reason = "Movement/sleep/hurt roles unavailable"
        if tune:
            special = r["selection"]["playback"] != "native_body_animation" or body_clip not in clips
            if special and tune.get("allow_body_fallback"):
                tune["body_policy"] = "idle_cast"
                gaps.append("Unresolved source body selector: using an explicitly authored idle cast.")
            elif special and not (
                r["selection"]["playback"] == "rotating_facing_raw0"
                and tune.get("body_policy") in ("spin_idle", "idle_cast")
            ):
                reason = "Special body playback needs adaptation"
            if tune.get("body_policy"):
                body_clip = f"body.{dex:03d}.07"
                if not gaps:
                    gaps.append("Authored idle-pose substitute for source playback.")
            variant_key = tune.get("release_variant") or (
                "MOVE_SOLARBEAM_2ND_TURN" if key == "MOVE_SOLARBEAM" else None
            )
            if variant_key:
                variant = next(
                    (
                        x
                        for x in source["recipes"]
                        if x["learned_move"] == key and x["effective_move"] == variant_key
                    ),
                    None,
                )
                charge_clip = body_clip
                if (
                    variant
                    and variant["body_clip"] in clips
                    and variant["selection"]["playback"] == "native_body_animation"
                ):
                    body_clip = variant["body_clip"]
                    tune.pop("body_policy", None)
                elif tune.get("allow_body_fallback"):
                    body_clip = f"body.{dex:03d}.07"
                    tune["body_policy"] = "idle_cast"
                    gaps.append("Release-body mapping unresolved: idle cast placeholder.")
                else:
                    reason = "Charge/release body mapping missing"
            for field in FX_FIELDS:
                id = tune.get(field)
                if id is None:
                    continue
                status = status_for(id, effects)
                if status != "passed":
                    if tune.get("allow_fx_fallback"):
                        tune[field] = None
                        gaps.append(f"{field}: native FX {id} omitted ({status}).")
                    else:
                        reason = f"Effect verification unresolved: {id}"
            if tune.get("weather"):
                gaps.append("Native battlefield background replaced by a procedural visual overlay.")
            if tune["kind"] == "projectile" and tune.get("projectile") is None:
                gaps.append("Projectile graphic unavailable: procedural moving orb placeholder.")
            required = {int(tune[k]) for k in FX_FIELDS if tune.get(k) is not None} | {9, 10}
        runtime_id = f"{dex:03d}:{key}"
        note = notes.get(key, "Authored real-time timing, targeting and FX placement.")
        if gaps:
            note = "Visual fallback: " + note
        if reason is None:
            release = (
                [{"ticks": 10, "basis": "Authored windup for placeholder body policy"} for _ in range(8)]
                if tune.get("body_policy")
                else release_events(clips[body_clip])
            )
            adapted = {
                "id": runtime_id,
                "name": "Attack" if key == "MOVE_REGULAR_ATTACK" else r["name"],
                "native_move_id": r["source_move"]["native_move_id"],
                "body_clip": body_clip,
                "source": {
                    "selection": r["selection"],
                    "effect_slots": r["source_move"]["effect_slots"],
                    "capture_flags": [],
                },
                "release_events": release,
                "adaptation": tune,
                "required_effects": sorted(required),
                "schema": "kanto.arena-move/1",
                **split(tune),
                "design_note": note,
                "visual_gaps": gaps,
                "implementation_level": "animation_preview" if tune.get("preview_only") else "rough_behavior",
                "adaptation_status": "Authored real-time approximation; not full RRT choreography or mechanics",
                "source_recipe": r["id"],
            }
            if charge_clip:
                adapted["charge_body_clip"] = charge_clip
            if key in review_evidence:
                adapted["review_changes"] = review_evidence[key]
            if variant:
                adapted["source"]["release_selection"] = variant["selection"]
            available[runtime_id] = adapted
    return available
