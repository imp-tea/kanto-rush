"""Strict, CLI-safe move-batch loading and recipe patching (no profile writes)."""

import json
import math
from copy import deepcopy
from pathlib import Path

HERE = Path(__file__).resolve().parent
DIRECTORIES = dict(
    A="a-melee",
    B="b-contact",
    C="c-status-shots",
    D="d-beams",
    E="e-multihit",
    F="f-support",
    G="g-early-kanto",
    H="h-early-setups",
    I="i-early-strikes",
    J="j-early-zones",
    K="k-early-tricks",
    L="l-early-finishers",
    M="m-moon-intro",
    N="n-complex-setups",
)
DIRECTORIES.update(
    {
        "O": "o-contact-momentum",
        "P": "p-shots-beams",
        "Q": "q-status-timing",
        "R": "r-stats-size",
        "S": "s-fields-terrain",
        "T": "t-battle-flow",
    }
)

EXPECTED = {
    "N": "METRONOME MIMIC FUTURE_SIGHT TELEPORT CURSE STOCKPILE SPIT_UP SWALLOW".split(),
    "M": "WRAP SING DISABLE SPLASH ASTONISH ENCORE METAL_SOUND CHARGE".split(),
    "L": "MIRROR_MOVE BLAST_BURN FRENZY_PLANT HYDRO_CANNON".split(),
    "K": "DOUBLE_TEAM ENDEAVOR RAIN_DANCE SEISMIC_TOSS SILVER_WIND SOLARBEAM SWAGGER THRASH".split(),
    "A": "POUND PECK HEADBUTT MEGA_PUNCH MEGA_KICK WING_ATTACK STOMP HORN_ATTACK".split(),
    "B": "LEECH_LIFE MEGA_DRAIN GIGA_DRAIN LICK CRUNCH IRON_TAIL TAKE_DOWN DOUBLE_EDGE".split(),
    "C": "POISON_STING SLUDGE PSYBEAM ICY_WIND MUD_SHOT WILL_O_WISP POISONPOWDER STRING_SHOT".split(),
    "D": "AURORA_BEAM SIGNAL_BEAM BUBBLEBEAM DRAGONBREATH FIRE_BLAST HYDRO_PUMP ZAP_CANNON MAGICAL_LEAF".split(),
    "E": "FURY_ATTACK FURY_SWIPES DOUBLESLAP COMET_PUNCH TWINEEDLE BULLET_SEED PIN_MISSILE SPIKE_CANNON".split(),
    "F": "RECOVER SOFTBOILED MOONLIGHT SYNTHESIS REFRESH SAFEGUARD MIST AROMATHERAPY".split(),
    "G": "TAIL_WHIP LEER WITHDRAW LOW_KICK CONFUSION KARATE_CHOP HYPER_FANG LEECH_SEED".split(),
    "J": "DRAGON_RAGE FIRE_SPIN HEAT_WAVE LIGHT_SCREEN FEATHERDANCE SWEET_SCENT SKULL_BASH SUPER_FANG".split(),
    "I": "RAGE PURSUIT SLASH SLAM DRILL_PECK CROSS_CHOP SCARY_FACE RAPID_SPIN".split(),
    "H": "BIND MUD_SPORT SCREECH STUN_SPORE SLEEP_POWDER SUPERSONIC FOCUS_ENERGY GROWTH".split(),
}
EXPECTED.update(
    {
        "O": [
            "BODY_SLAM",
            "FLAIL",
            "HORN_DRILL",
            "MEGAHORN",
            "METEOR_MASH",
            "SUPERPOWER",
            "THIEF",
            "ROLLOUT",
        ],
        "P": [
            "ACID",
            "AIR_CUTTER",
            "CONFUSE_RAY",
            "HYPER_BEAM",
            "HYPER_VOICE",
            "ICICLE_SPEAR",
            "ROCK_BLAST",
            "WATER_PULSE",
        ],
        "Q": ["ATTRACT", "FLATTER", "GLARE", "HYPNOSIS", "KINESIS", "POISON_FANG", "SPORE", "YAWN"],
        "R": ["CALM_MIND", "COSMIC_POWER", "DRAGON_DANCE", "MINIMIZE", "REFLECT", "ROLE_PLAY", "HAZE"],
        "S": [
            "EARTHQUAKE",
            "MAGNITUDE",
            "PETAL_DANCE",
            "POISON_GAS",
            "PSYCHIC",
            "SECRET_POWER",
            "SMOG",
            "WATER_SPORT",
        ],
        "T": ["EXPLOSION", "FOLLOW_ME", "HELPING_HAND", "MEAN_LOOK", "SELFDESTRUCT", "TRICK", "TWISTER"],
    }
)

DIRECTORIES["U"] = "u-surge"
EXPECTED["U"] = "SHOCK_WAVE SONICBOOM SPARK ROAR CONSTRICT MUD_SLAP SAND_TOMB TRI_ATTACK".split()

DIRECTORIES["V"] = "v-vermilion"
EXPECTED["V"] = "PAY_DAY FAINT_ATTACK FAKE_OUT KNOCK_OFF FURY_CUTTER SWORDS_DANCE MEDITATE FLASH".split()

DIRECTORIES["W"] = "w-surge-finale"
EXPECTED["W"] = "FALSE_SWIPE FISSURE PSYCH_UP NIGHTMARE BARRIER SUBSTITUTE RECYCLE BATON_PASS".split()
DIRECTORIES["X"] = "x-sandstorm"
EXPECTED["X"] = ["SANDSTORM"]

DIRECTORIES["Y"] = "y-erika-road"
EXPECTED["Y"] = "BONE_CLUB FORESIGHT ROCK_SLIDE ODOR_SLEUTH FLAME_WHEEL BARRAGE UPROAR INGRAIN".split()

DIRECTORIES["Z"] = "z-erika-families"
EXPECTED["Z"] = (
    "REVENGE VITAL_THROW SUBMISSION DYNAMICPUNCH EXTREMESPEED MIRROR_COAT ACID_ARMOR OUTRAGE".split()
)

DIRECTORIES["AA"] = "aa-celadon"
EXPECTED["AA"] = "GRUDGE IMPRISON CONVERSION CONVERSION_2 SHARPEN LOCK_ON COUNTER SHADOW_BALL".split()

DIRECTORIES["AB"] = "ab-lavender"
EXPECTED["AB"] = "TAUNT FRUSTRATION BONEMERANG BONE_RUSH SPITE NIGHT_SHADE DREAM_EATER SHADOW_PUNCH".split()

DIRECTORIES["AC"] = "ac-scope-finale"
EXPECTED["AC"] = ["SNATCH", "DESTINY_BOND", "FLY"]

DIRECTORIES["AD"] = "ad-roster"
EXPECTED["AD"] = (
    "AEROBLAST AMNESIA ANCIENTPOWER BEAT_UP BELLY_DRUM BLIZZARD BLOCK BOUNCE BULK_UP CAMOUFLAGE CHARM CLAMP COTTON_SPORE COVET CRABHAMMER DETECT DIVE DIZZY_PUNCH DRAGON_CLAW EGG_BOMB ENDURE FACADE FAKE_TEARS FOCUS_PUNCH GUILLOTINE HAIL HI_JUMP_KICK IRON_DEFENSE JUMP_KICK LOVELY_KISS MACH_PUNCH MEMENTO MIND_READER MORNING_SUN OCTAZOOKA OVERHEAT PAIN_SPLIT PERISH_SONG POWDER_SNOW PSYWAVE RETURN REVERSAL ROLLING_KICK SACRED_FIRE SHEER_COLD SKILL_SWAP SKY_ATTACK SKY_UPPERCUT SLEEP_TALK SLUDGE_BOMB SNORE SPIDER_WEB SPIKES SUNNY_DAY SURF SWEET_KISS TICKLE TORMENT TOXIC TRANSFORM TRIPLE_KICK VACUUM_CUT VICEGRIP VOLT_TACKLE WATERFALL WIDE_SLASH WISH".split()
)

RESCUE_EQUIVALENTS = {"MOVE_VACUUM_CUT": "MOVE_AIR_CUTTER", "MOVE_WIDE_SLASH": "MOVE_SLASH"}
ALIASES = dict(
    MOVE_ANCIENTPOWER="MOVE_ANCIENT_POWER",
    MOVE_VICEGRIP="MOVE_VICE_GRIP",
    MOVE_DYNAMICPUNCH="MOVE_DYNAMIC_PUNCH",
    MOVE_EXTREMESPEED="MOVE_EXTREME_SPEED",
    MOVE_SONICBOOM="MOVE_SONIC_BOOM",
    MOVE_THUNDERSHOCK="MOVE_THUNDER_SHOCK",
    MOVE_THUNDERPUNCH="MOVE_THUNDER_PUNCH",
    MOVE_POISONPOWDER="MOVE_POISON_POWDER",
    MOVE_BUBBLEBEAM="MOVE_BUBBLE_BEAM",
    MOVE_DRAGONBREATH="MOVE_DRAGON_BREATH",
    MOVE_DOUBLESLAP="MOVE_DOUBLE_SLAP",
    MOVE_SOFTBOILED="MOVE_SOFT_BOILED",
    MOVE_FEATHERDANCE="MOVE_FEATHER_DANCE",
    MOVE_SOLARBEAM="MOVE_SOLAR_BEAM",
    MOVE_SELFDESTRUCT="MOVE_SELF_DESTRUCT",
)
SCOPES = ("behavior", "tuning", "presentation")
ASSISTANCE = set(
    "approach_step approach_seconds tracking_commit tracking_turn contact_half_angle melee_active_seconds".split()
)
FX_ROLES = set(
    "projectile impact stone_fx debris_fx beam release precast charge_effect status_effect area_effect".split()
)
FX_ROLES.update({"terrain_leaf_fx", "terrain_stone_fx", "terrain_water_fx"})
BOOLEAN = set(
    "startup_armor allow_body_fallback allow_fx_fallback blink body_stationary chain_stun channel cleanse emerge_attack expire_impact finish_body fixed_knockback fixed_range ground_fx nonlethal preview_only procedural_beam projectile_fit_lifetime radial_push requires_sleep rest status_on_last_hit strict_range sure_hit track_target_on_release".split()
)
STRINGS = set(
    "kind status body_policy damage_mode electric_kind phase_kind projectile_art projectile_variant release_variant weather status_cue".split()
)
NUMBERS = (
    set(
        "beam_spacing body_speed charge_body_speed charge_seconds channel_windup cone_degrees cooldown crit_chance damage damage_bonus damage_fraction damage_multiplier drain_fraction finisher_push forecast_seconds fork_degrees freeze_slowed_seconds ground_seconds heal_fraction hit_count hit_interval hit_stun impact_speed interrupt_stun knockback knockback_seconds lunge_distance lunge_seconds min_range next_hit obstacle_radius post_release_speed precast_speed projectile_animation_speed projectile_far_power projectile_min_range projectile_power_threshold projectile_scale pulse_cost pulse_interval radial_falloff radius range recoil_distance recoil_fraction recoil_seconds recovery release_delay release_speed ring_waves shake_px speed spread_degrees status_chance status_duration status_multiplier stockpile stream_seconds stream_turn turn_degrees vine_closing vine_early_power vine_extend vine_extension_power vine_retract vine_snap_end vine_snap_start vine_stun vine_sweet_padding vine_sweet_power wall_stun warning_seconds wave_speed arc_height".split()
    )
    | ASSISTANCE
)
NUMBERS.update({"throw_seconds", "landing_radius"})
NUMBERS.update({"end_stun", "regen_fraction", "strafe_power", "status_stages", "impact_scale", "min_hit_stop"})
NUMBERS.update({"finisher_hit_stop", "finisher_hit_stun", "conductive_status_chance",
                "sludge_status_chance", "confused_status_chance", "slippery_status_chance"})
BOOLEAN.update({"center_on_feet", "impact_on_miss"})
BOOLEAN.update(
    {"breaks_startup_armor", "through_walls", "move_while_cast", "impact_follow", "no_damage", "pull"}
)
STRINGS.update({"revision", "cover_material"})
NUMBERS.update({"cover_seconds", "cleanse_radius", "wind_push", "steal_stamina", "taunt_steal"})
NUMBERS.update({"roam_speed", "roam_range", "capture_seconds"})
FIELDS = (
    BOOLEAN | STRINGS | NUMBERS | FX_ROLES | {"additional_status", "cleanse_statuses", "presentation_gaps"}
)
STATUSES = set(
    "sleep weaken exposed slow numb poison burn toxic freeze paralyze stun confuse root inaccurate seed yawn recovery_lock protect defense_up safeguard mist haste evasion critical endure regenerate sleepless sure_shot camouflage".split()
)
STATUSES.update(
    {
        "odor_sleuth",
        "acid_armor",
        "vital_throw",
        "mirror_coat",
        "identified",
        "curse_boost",
        "haunted",
        "disabled",
        "encore",
        "special_exposed",
        "charged",
        "bound",
        "focus",
        "growth",
        "rage",
        "light_screen",
        "scented",
        "decoy",
    }
)
STATUSES.update(
    {"item_suppressed", "nightmare", "barrier", "mud_blind", "q_attract", "q_kinesis", "p_acid", "s_psychic"}
)
STATUSES.update(
    {
        "detect",
        "torment",
        "snatch",
        "destiny_bond",
        "taunt",
        "grudge",
        "imprison",
        "conversion",
        "sharpen",
        "missile_lock",
        "counter_ready",
    }
)
REQUIRED = {"kind", "range", "radius", "damage", "cooldown", "recovery"}


def fail(where, message):
    raise ValueError(f"{where}: {message}")


def number(value):
    return type(value) in (int, float) and math.isfinite(value)


def validate_fields(values, where):
    if not isinstance(values, dict):
        fail(where, "expected an object")
    for key, value in values.items():
        if key not in FIELDS:
            fail(where, f"unknown recipe key {key!r}")
        if value is None:
            if key in REQUIRED:
                fail(where, f"cannot remove required recipe key {key!r}")
            continue
        if key == "additional_status":
            validate_fields(value, where + ".additional_status")
            if not value.get("status"):
                fail(where, "additional_status requires a status")
        elif key == "cleanse_statuses":
            if (
                not isinstance(value, list)
                or not value
                or any(not isinstance(s, str) or s not in STATUSES for s in value)
                or len(set(value)) != len(value)
            ):
                fail(where, "cleanse_statuses must be a nonempty array of distinct known statuses")
        elif key == "presentation_gaps":
            if not isinstance(value, list) or any(not isinstance(s, str) for s in value):
                fail(where, "presentation_gaps must be a string array")
        elif key in BOOLEAN:
            if type(value) is not bool:
                fail(where, f"{key} must be boolean")
        elif key in FX_ROLES:
            if type(value) is not int or value < 0:
                fail(where, f"{key} must be a nonnegative effect ID")
        elif key in STRINGS:
            if not isinstance(value, str) or not value.strip():
                fail(where, f"{key} must be a nonempty string")
            if key == "kind" and value not in {
                "melee",
                "projectile",
                "beam",
                "self",
                "area",
                "strike",
                "ground",
                "electric",
                "vines",
                "phase",
            }:
                fail(where, f"unknown delivery kind {value!r}")
            if key == "status" and value not in STATUSES:
                fail(where, f"unknown status {value!r}")
        elif not number(value) or value < 0:
            fail(where, f"{key} must be a finite nonnegative number")
        if key in {"hit_count", "ring_waves"} and (type(value) is not int or value < 1):
            fail(where, f"{key} must be a positive integer")
        if (
            key
            in {
                "status_chance",
                "drain_fraction",
                "recoil_fraction",
                "heal_fraction",
                "regen_fraction",
                "crit_chance",
            }
            and value > 1
        ):
            fail(where, f"{key} must be at most 1")
        if (
            key
            in {
                "speed",
                "hit_interval",
                "lunge_seconds",
                "beam_spacing",
                "approach_seconds",
                "cooldown",
                "recovery",
                "impact_scale",
            }
            and value == 0
        ):
            fail(where, f"{key} must be positive when supplied")


def validate_recipe(recipe):
    tune = recipe["adaptation"]
    where = recipe["id"]
    if REQUIRED - set(tune):
        fail(where, f"missing required fields {sorted(REQUIRED - set(tune))}")
    if tune["kind"] == "projectile" and not (number(tune.get("speed")) and tune["speed"] > 0):
        fail(where, "projectiles require positive speed")
    if tune.get("hit_count", 1) > 1 and not (number(tune.get("hit_interval")) and tune["hit_interval"] > 0):
        fail(where, "multihits require a positive hit_interval")
    if tune.get("lunge_distance", 0) > 0 and not (
        number(tune.get("lunge_seconds")) and tune["lunge_seconds"] > 0
    ):
        fail(where, "lunges require positive lunge_seconds")
    if "cover_material" in tune or "cover_seconds" in tune:
        if tune.get("cover_material") not in {"ice", "stone", "hedge"}:
            fail(where, "temporary cover requires a known material")
        if any(not number(tune.get(k)) or tune[k] <= 0 for k in ("obstacle_radius", "cover_seconds")):
            fail(where, "temporary cover requires positive obstacle_radius and cover_seconds")
    if tune.get("regen_fraction") is not None and (
        tune.get("status") != "regenerate"
        or type(tune.get("status_duration")) is not int
        or tune["status_duration"] < 1
    ):
        fail(where, "fractional regeneration requires regenerate and a positive whole-second duration")


def _unique(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            fail("JSON", f"duplicate key {key!r}")
        result[key] = value
    return result


def load_batches(directory=None):
    """Only atomically submitted moves.json documents participate; partial files fail."""
    directory = Path(directory) if directory is not None else HERE / "rules/batches"
    definitions, batches = {}, set()
    for path in sorted(directory.glob("*/moves.json")):
        try:
            document = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=_unique)
        except (ValueError, OSError) as exc:
            fail(path, str(exc))
        if not isinstance(document, dict) or set(document) != {"schema_version", "batch", "moves"}:
            fail(path, "expected only schema_version, batch and moves")
        batch = document["batch"]
        if type(document["schema_version"]) is not int or document["schema_version"] != 1:
            fail(path, "unsupported schema_version")
        if not isinstance(batch, str) or batch not in DIRECTORIES or batch in batches:
            fail(path, f"unknown or duplicate batch ID {batch!r}")
        batches.add(batch)
        if path.parent.name != DIRECTORIES[batch]:
            fail(path, f"batch {batch} belongs in {DIRECTORIES[batch]}")
        moves = document["moves"]
        expected = {"MOVE_" + key for key in EXPECTED[batch]}
        if not isinstance(moves, dict) or set(moves) != expected:
            fail(path, f"completed batch must contain exactly {sorted(expected)}")
        for key, move in moves.items():
            where = f"{path}:{key}"
            if key in definitions:
                fail(where, "duplicate move key")
            required = {"cost", "description", *SCOPES, "assistance", "deferred"}
            if not isinstance(move, dict) or set(move) != required:
                fail(where, f"expected only {sorted(required)}")
            if not number(move["cost"]) or not 0 < move["cost"] <= 100:
                fail(where, "cost must be finite and in (0, 100]")
            if (
                not isinstance(move["description"], str)
                or not move["description"].strip()
                or "\n" in move["description"]
            ):
                fail(where, "description must be a nonempty single line")
            if not isinstance(move["deferred"], list) or any(
                not isinstance(s, str) or not s.strip() for s in move["deferred"]
            ):
                fail(where, "deferred must be a string array")
            seen = set()
            for scope in SCOPES:
                validate_fields(move[scope], where + "." + scope)
                if seen.intersection(move[scope]):
                    fail(where, "override keys must appear in only one scoped section")
                seen.update(move[scope])
            validate_fields(move["assistance"], where + ".assistance")
            if set(move["assistance"]) - ASSISTANCE:
                fail(where, "assistance may only contain melee assistance keys")
            if move["assistance"] and move["behavior"].get("kind") != "melee":
                fail(where, "assistance exceptions require kind=melee")
            definitions[key] = move
    return definitions


def eligible(recipe):
    learned = recipe["source"]["selection"]["learned_by"]
    return bool(learned["levels"] or learned["tm_hm"] or learned.get("tutor") or learned.get("starter"))


def patch_recipe(source, definition):
    """Replace whole fields, eliminating stale values in every other recipe view."""
    recipe = deepcopy(source)
    recipe.pop("_arena", None)
    for scope in SCOPES:
        for key, value in definition[scope].items():
            for view in (*SCOPES, "adaptation"):
                recipe[view].pop(key, None)
            if value is not None:
                recipe[scope][key] = deepcopy(value)
                recipe["adaptation"][key] = deepcopy(value)
    recipe["field_description"] = definition["description"]
    # Required effects include native auxiliary tracks as well as scoped roles.
    # Remove obsolete roles, but retain any ID still referenced by another role.
    old = {source[s].get(k) for s in SCOPES for k in FX_ROLES} - {None}
    new = {recipe[s].get(k) for s in SCOPES for k in FX_ROLES} - {None}
    recipe["required_effects"] = sorted((set(source["required_effects"]) - old) | new)
    return recipe


def apply_field_pose(recipe, species_moves):
    if recipe["id"].endswith(":MOVE_MUD_SLAP"):
        dex = recipe["id"].split(":")[0]
        melee = species_moves[f"{dex}:MOVE_REGULAR_ATTACK"]
        recipe["body_clip"] = melee["body_clip"]
        recipe["release_events"] = deepcopy(melee["release_events"])
        recipe["visual_gaps"] = []


def apply_assistance(recipe, definition):
    if definition["assistance"]:
        if recipe["adaptation"]["kind"] != "melee":
            fail(recipe["id"], "assistance exceptions are melee-only")
        for key, value in definition["assistance"].items():
            for scope in (*SCOPES, "adaptation"):
                recipe[scope].pop(key, None)
            if value is not None:
                recipe["tuning"][key] = value
                recipe["adaptation"][key] = value
