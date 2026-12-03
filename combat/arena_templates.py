"""Authored real-time rules. Source move tables remain immutable evidence.

Family defaults are design values, never a conversion of RRT damage formulas.
FX placement below is also an explicit arena adaptation, not inferred choreography.
"""

FAMILIES = {
    "melee": dict(range=22, radius=6, damage=12, recovery=0.22, cooldown=0.6),
    "projectile": dict(range=145, radius=3.5, damage=15, speed=125, recovery=0.25, cooldown=1),
    "beam": dict(range=150, radius=5, damage=20, recovery=0.3, cooldown=1.35),
    "area": dict(range=42, radius=42, damage=0, recovery=0.25, cooldown=2.5),
    "self": dict(range=0, radius=0, damage=0, recovery=0.3, cooldown=6),
}
FX_KEYS = {
    "precast",
    "release",
    "projectile",
    "impact",
    "beam",
    "charge_effect",
    "status_effect",
    "beam_spacing",
    "procedural_beam",
}
BEHAVIOR_KEYS = {"kind", "status", "hit_count"}


def split(tune):
    """Portable schema; flat adaptation is a generated compatibility projection."""
    return {
        "behavior": {k: v for k, v in tune.items() if k in BEHAVIOR_KEYS},
        "presentation": {k: v for k, v in tune.items() if k in FX_KEYS},
        "tuning": {k: v for k, v in tune.items() if k not in FX_KEYS | BEHAVIOR_KEYS | {"species"}},
    }


def templates(original, source):
    result = {
        key: {k: v for k, v in r["adaptation"].items() if k != "species"} for key, r in original.items()
    }
    notes = {}

    def add(name, family, note=None, **values):
        key = "MOVE_" + name
        result[key] = dict(FAMILIES[family], kind=family)
        result[key].update(values)
        if note:
            notes[key] = note

    add("REGULAR_ATTACK", "melee", range=19, damage=8, recovery=0.18, cooldown=0.48)
    add("TACKLE", "melee", range=20, radius=7, damage=11, recovery=0.2, cooldown=0.55)
    add("FLAMETHROWER", "beam", release=21, beam=74, impact=79, beam_spacing=13)
    add(
        "GROWL",
        "area",
        range=75,
        radius=75,
        precast=22,
        release=274,
        impact=404,
        status="weaken",
        status_duration=4,
        damage_multiplier=0.65,
    )
    add(
        "SLEEP_POWDER",
        "area",
        range=40,
        radius=40,
        recovery=0.3,
        cooldown=3.5,
        precast=22,
        impact=259,
        status="sleep",
        status_duration=2,
        status_effect=37,
    )
    add(
        "SOLARBEAM",
        "beam",
        range=175,
        radius=6,
        damage=30,
        recovery=0.45,
        cooldown=2.8,
        charge_seconds=1,
        charge_effect=221,
        release=247,
        impact=246,
        beam_spacing=16,
        procedural_beam=True,
    )

    for name, damage, impact in [
        ("POUND", 11, None),
        ("PECK", 10, None),
        ("WING_ATTACK", 13, 83),
        ("HORN_ATTACK", 14, 191),
        ("SLAM", 18, None),
        ("MEGA_PUNCH", 19, 131),
        ("MEGA_KICK", 21, 306),
        ("VICEGRIP", 14, 156),
        ("DRILL_PECK", 20, 322),
    ]:
        add(name, "melee", damage=damage, impact=impact, cooldown=0.55 + damage / 60)
    add(
        "QUICK_ATTACK",
        "melee",
        "Short committed dash; snapshot aim, stopped by walls and bodies.",
        range=22,
        damage=10,
        lunge_distance=30,
        lunge_seconds=0.14,
        cooldown=0.95,
        precast=22,
    )
    add("DOUBLE_KICK", "melee", damage=8, hit_count=2, hit_interval=0.28, cooldown=1.1, impact=153)
    for name, impact in [
        ("FURY_SWIPES", 120),
        ("FURY_ATTACK", 191),
        ("DOUBLESLAP", None),
        ("COMET_PUNCH", 127),
    ]:
        add(
            name,
            "melee",
            "Fixed three contact checks for predictable real-time combos; RRT rolls two to five hits.",
            damage=5,
            hit_count=3,
            hit_interval=0.28,
            cooldown=1.5,
            precast=22,
            impact=impact,
        )
    for name, damage, impact in [
        ("ABSORB", 10, 128),
        ("MEGA_DRAIN", 16, 128),
        ("GIGA_DRAIN", 22, 128),
        ("LEECH_LIFE", 12, 158),
    ]:
        add(
            name,
            "melee",
            "Heals half of actual HP damage dealt, capped at maximum HP.",
            damage=damage,
            drain_fraction=0.5,
            cooldown=1.6,
            precast=22,
            impact=impact,
        )
    add("RECOVER", "self", heal_fraction=0.5, precast=22, impact=221, cooldown=8)
    add(
        "SOFTBOILED",
        "self",
        "Self heal in the two-fighter arena; ally healing requires a team system.",
        heal_fraction=0.25,
        precast=22,
        impact=297,
        cooldown=5,
    )
    for name, fx, multiplier in [
        ("HARDEN", 84, 0.75),
        ("WITHDRAW", None, 0.75),
        ("DEFENSE_CURL", 141, 0.75),
        ("BARRIER", 313, 0.6),
        ("ACID_ARMOR", None, 0.6),
    ]:
        add(
            name,
            "self",
            "Temporary damage reduction; physical/special defense and stat stages are not yet modeled.",
            status="guard",
            status_duration=4,
            status_multiplier=multiplier,
            impact=fx,
        )
    for name, fx, multiplier in [("SWORDS_DANCE", 193, 1.5), ("MEDITATE", 22, 1.25)]:
        add(
            name,
            "self",
            "Temporary damage boost; physical/special attack and stat stages are not yet modeled.",
            status="power",
            status_duration=4,
            status_multiplier=multiplier,
            impact=fx,
        )
    add(
        "AGILITY",
        "self",
        "Temporary movement speed boost for the user; team effects are outside the duel.",
        status="haste",
        status_duration=4,
        status_multiplier=1.5,
        impact=80,
    )
    for name, fx, multiplier in [("TAIL_WHIP", None, 1.3), ("LEER", 287, 1.3), ("SCREECH", 52, 1.6)]:
        add(
            name,
            "melee",
            "Directional defense debuff; increases all damage taken temporarily.",
            damage=0,
            range=48,
            radius=10,
            status="exposed",
            status_duration=4,
            status_multiplier=multiplier,
            impact=fx,
            cooldown=2.5,
        )
    add(
        "STRING_SHOT",
        "projectile",
        damage=0,
        status="slow",
        status_duration=3,
        status_multiplier=0.55,
        release=44,
        projectile=45,
        impact=46,
        cooldown=2.5,
    )
    for name, release, projectile in [("SING", 60, 61), ("HYPNOSIS", 21, 225)]:
        add(
            name,
            "projectile",
            "Aimable sleep projectile; travel/range are arena choices.",
            damage=0,
            status="sleep",
            status_duration=2,
            status_effect=37,
            release=release,
            projectile=projectile,
            cooldown=3.5,
        )
    add(
        "WATER_GUN",
        "projectile",
        "Aimable water projectile; RRT short-range targeting is deliberately extended.",
        damage=14,
        release=21,
        projectile=333,
        impact=334,
    )
    add(
        "HYDRO_PUMP",
        "beam",
        damage=27,
        range=170,
        radius=6,
        release=21,
        beam=336,
        impact=334,
        beam_spacing=15,
        cooldown=1.8,
    )
    add(
        "CUT",
        "area",
        "Radial damage around the user, with arena line-of-sight checks.",
        damage=14,
        cooldown=1.2,
        precast=22,
        release=355,
    )
    from arena_wave2 import extend

    extend(result, notes, source, FAMILIES)
    from arena_wave3 import extend as extend_animation_pass

    extend_animation_pass(result, notes, source, FAMILIES)
    return result, notes
