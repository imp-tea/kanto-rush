"""Second authored pass: shared payloads, explicit move allowlists, source FX IDs.

Slot placement is a prototype convention, not a native choreography assertion.
No move is auto-enabled just because its source has base power or an FX slot.
"""


def extend(result, notes, source, families):
    common = "Prototype probabilities/durations; no type immunities or physical/special split. FX placement is approximate."

    def add(name, family="melee", note=common, **values):
        key = "MOVE_" + name
        assert key in source, key
        slots = source[key]["effect_slots"]
        fx = {"precast": slots["unk0"]}
        if family in ("projectile", "beam"):
            fx.update(release=slots["unk2"], impact=slots["unk4"])
            fx["projectile" if family == "projectile" else "beam"] = slots["unk6"]
            assert fx["projectile" if family == "projectile" else "beam"] is not None, key
            if family == "beam":
                fx["beam_spacing"] = 15
        else:
            fx["impact"] = slots["unk4"] or slots["unk2"]
        result[key] = dict(families[family], kind=family, **fx)
        result[key].update(values)
        notes[key] = note

    # Elemental/contact secondaries share one status system.
    for name, family, damage, status in [
        ("BITE", "melee", 13, "stun"),
        ("HEADBUTT", "melee", 14, "stun"),
        ("STOMP", "melee", 16, "stun"),
        ("BONE_CLUB", "melee", 16, "stun"),
        ("ROLLING_KICK", "melee", 17, "stun"),
        ("HYPER_FANG", "melee", 20, "stun"),
        ("ASTONISH", "melee", 11, "stun"),
        ("FAKE_OUT", "melee", 11, "stun"),
        ("FIRE_PUNCH", "melee", 18, "burn"),
        ("FIRE_BLAST", "projectile", 25, "burn"),
        ("THUNDERSHOCK", "melee", 12, "paralyze"),
        ("THUNDERPUNCH", "melee", 18, "paralyze"),
        ("BODY_SLAM", "melee", 20, "paralyze"),
        ("LICK", "melee", 10, "paralyze"),
        ("SPARK", "melee", 17, "paralyze"),
        ("ICE_PUNCH", "melee", 18, "freeze"),
        ("ICE_BEAM", "beam", 21, "freeze"),
        ("BLIZZARD", "beam", 25, "freeze"),
        ("CONFUSION", "melee", 13, "confuse"),
        ("DIZZY_PUNCH", "melee", 17, "confuse"),
        ("PSYBEAM", "projectile", 18, "confuse"),
        ("SIGNAL_BEAM", "beam", 19, "confuse"),
        ("WATER_PULSE", "projectile", 17, "confuse"),
        ("POISON_STING", "projectile", 9, "poison"),
        ("POISON_FANG", "melee", 17, "toxic"),
        ("SLUDGE", "projectile", 17, "poison"),
        ("SLUDGE_BOMB", "projectile", 23, "poison"),
        ("SMOG", "area", 10, "poison"),
        ("BUBBLE", "projectile", 12, "slow"),
        ("BUBBLEBEAM", "beam", 16, "slow"),
        ("CRUNCH", "melee", 20, "exposed"),
        ("PSYCHIC", "melee", 22, "exposed"),
        ("SHADOW_BALL", "projectile", 21, "exposed"),
        ("IRON_TAIL", "melee", 22, "exposed"),
        ("CONSTRICT", "melee", 10, "slow"),
        ("BIND", "melee", 10, "root"),
        ("CLAMP", "melee", 12, "root"),
        ("FIRE_SPIN", "melee", 12, "root"),
        ("SAND_TOMB", "melee", 12, "root"),
    ]:
        duration = 0.4 if status == "stun" else 1.2 if status == "freeze" else 4
        add(
            name,
            family,
            damage=damage,
            status=status,
            status_duration=duration,
            status_chance=0.25,
            status_multiplier=0.6 if status == "slow" else 1.3 if status == "exposed" else 1,
        )
    add(
        "THUNDERBOLT",
        "area",
        damage=20,
        range=55,
        radius=55,
        status="paralyze",
        status_duration=3,
        status_chance=0.25,
    )
    add(
        "HEAT_WAVE",
        "area",
        damage=20,
        range=90,
        radius=90,
        status="burn",
        status_duration=4,
        status_chance=0.25,
    )
    add(
        "POWDER_SNOW",
        "area",
        damage=12,
        range=60,
        radius=60,
        status="freeze",
        status_duration=1.2,
        status_chance=0.25,
    )
    add("DYNAMICPUNCH", damage=18, status="confuse", status_duration=3)
    add("ZAP_CANNON", "projectile", damage=25, status="paralyze", status_duration=3, cooldown=1.8)
    for name, family in [("ICY_WIND", "projectile"), ("MUD_SHOT", "projectile"), ("ROCK_TOMB", "melee")]:
        add(name, family, damage=15, status="slow", status_multiplier=0.6, status_duration=3)
    # Non-damaging conditions: control and immunity rules are implemented, not cosmetic labels.
    for name, family, status, fx in [
        ("POISONPOWDER", "area", "poison", 258),
        ("POISON_GAS", "area", "poison", 242),
        ("TOXIC", "melee", "toxic", None),
        ("STUN_SPORE", "area", "paralyze", 257),
        ("THUNDER_WAVE", "melee", "paralyze", 236),
        ("GLARE", "melee", "paralyze", 208),
        ("DISABLE", "melee", "paralyze", 434),
        ("CONFUSE_RAY", "melee", "confuse", 17),
        ("BLOCK", "melee", "root", 154),
        ("MEAN_LOOK", "melee", "root", 254),
        ("IMPRISON", "melee", "stun", 154),
        ("SCARY_FACE", "melee", "slow", 208),
        ("FLASH", "melee", "inaccurate", 135),
        ("KINESIS", "melee", "inaccurate", 262),
        ("FAKE_TEARS", "melee", "exposed", 62),
        ("FEATHERDANCE", "melee", "weaken", 134),
    ]:
        add(
            name,
            family,
            damage=0,
            range=45,
            radius=10 if family == "melee" else 45,
            impact=fx,
            status=status,
            status_duration=1 if status == "stun" else 4,
            status_multiplier=0.55 if status in ("slow", "inaccurate") else 1.5,
            damage_multiplier=0.5,
            cooldown=3,
        )
    for name, status in [
        ("SUPERSONIC", "confuse"),
        ("WILL_O_WISP", "burn"),
        ("SMOKESCREEN", "inaccurate"),
    ]:
        add(
            name, "projectile", damage=0, status=status, status_duration=4, status_multiplier=0.55, cooldown=3
        )
    add(
        "SAND_ATTACK", "beam", range=48, fixed_range=True, cone_degrees=35, radius=0, damage=0,
        status="inaccurate", status_duration=4, status_multiplier=0.55, cooldown=3,
        beam=None, procedural_beam=True,
    )
    add("SPORE", "area", damage=0, range=80, radius=80, status="sleep", status_duration=2, cooldown=4)
    add("LOVELY_KISS", "area", damage=0, status="sleep", status_duration=2, cooldown=3.5)
    # Generic stat buffs are explicitly unified until the combat rules are refined.
    for name, status, scale in [
        ("GROWTH", "power", 1.3),
        ("SHARPEN", "power", 1.3),
        ("AMNESIA", "guard", 0.6),
        ("REFLECT", "guard", 0.5),
        ("LIGHT_SCREEN", "guard", 0.5),
        ("COSMIC_POWER", "guard", 0.6),
        ("FOCUS_ENERGY", "critical", 0.5),
        ("MINIMIZE", "evasion", 0.3),
    ]:
        add(name, "self", status=status, status_duration=4, status_multiplier=scale)
    add(
        "DOUBLE_TEAM",
        "self",
        status="evasion",
        status_duration=4,
        status_multiplier=0.3,
        impact=None,
        note="Temporary evasion chance. Native descriptor 232 is nonvisual; body pose is used without a fake FX sprite.",
    )
    for name in ("BULK_UP", "CALM_MIND"):
        add(
            name,
            "self",
            status="power",
            status_duration=4,
            status_multiplier=1.3,
            additional_status={"status": "guard", "status_duration": 4, "status_multiplier": 0.75},
        )
    add(
        "DRAGON_DANCE",
        "self",
        status="power",
        status_duration=4,
        status_multiplier=1.3,
        additional_status={"status": "haste", "status_duration": 4, "status_multiplier": 1.4},
    )
    for name, status in [
        ("PROTECT", "protect"),
        ("DETECT", "protect"),
        ("ENDURE", "endure"),
        ("SAFEGUARD", "safeguard"),
        ("MIST", "mist"),
    ]:
        add(
            name,
            "self",
            status=status,
            status_duration=1 if status in ("protect", "endure") else 4,
            cooldown=5,
        )
    for name in ("REFRESH", "AROMATHERAPY"):
        add(
            name,
            "self",
            cleanse=True,
            note="Cures the user in this duel; ally targeting awaits team battles.",
        )
    add(
        "REST",
        "self",
        rest=True,
        status="sleep",
        status_duration=2,
        cooldown=8,
        note="Sleep for two seconds, then heal half HP and cleanse. Damage interrupts the rest and cancels healing.",
    )
    # Critical moves and explicit simple attacks.
    for name, family, damage in [
        ("KARATE_CHOP", "melee", 14),
        ("SLASH", "melee", 18),
        ("CRABHAMMER", "melee", 22),
        ("CROSS_CHOP", "melee", 23),
        ("AIR_CUTTER", "projectile", 13),
    ]:
        add(name, family, damage=damage, crit_chance=0.3)
    for name, family, damage in [
        ("DRAGON_CLAW", "melee", 20),
        ("WATERFALL", "melee", 20),
        ("ROCK_THROW", "melee", 14),
        ("EGG_BOMB", "projectile", 22),
        ("HYPER_VOICE", "projectile", 21),
        ("MEGAHORN", "projectile", 25),
    ]:
        add(name, family, damage=damage)
    for name, family in [
        ("AERIAL_ACE", "melee"),
        ("SHADOW_PUNCH", "melee"),
        ("FAINT_ATTACK", "melee"),
        ("SWIFT", "projectile"),
        ("MAGICAL_LEAF", "projectile"),
        ("SHOCK_WAVE", "projectile"),
    ]:
        add(
            name,
            family,
            damage=16,
            sure_hit=True,
            note="Bypasses evasion/accuracy rolls; still needs physical contact and respects walls, protection and dodge.",
        )
    for name in ("TAKE_DOWN", "DOUBLE_EDGE", "SUBMISSION"):
        add(
            name,
            damage=23,
            recoil_fraction=0.25,
            note="Recoil is one quarter of actual HP damage. A lethal trade can draw the round.",
        )
    for name, family in [
        ("PIN_MISSILE", "projectile"),
        ("BULLET_SEED", "projectile"),
        ("ICICLE_SPEAR", "projectile"),
        ("SPIKE_CANNON", "projectile"),
        ("ROCK_BLAST", "projectile"),
        ("BARRAGE", "projectile"),
        ("BONE_RUSH", "projectile"),
    ]:
        add(
            name,
            family,
            damage=6,
            hit_count=3,
            hit_interval=0.28,
            cooldown=1.8,
            note="Three aimed shots in place of the native two-to-five roll. Interruption stops unreleased shots.",
        )
    add(
        "BONEMERANG",
        "projectile",
        damage=10,
        hit_count=2,
        hit_interval=0.28,
        cooldown=1.5,
        note="Two outgoing shots approximate the two hits; the returning bone path is deferred.",
    )
    add(
        "TWINEEDLE",
        "projectile",
        damage=8,
        hit_count=2,
        hit_interval=0.28,
        status="poison",
        status_chance=0.25,
        status_duration=4,
    )
    add("FURY_CUTTER", damage=9, hit_count=2, hit_interval=0.28, cooldown=1.2)
    add("EXTREMESPEED", damage=18, lunge_distance=40, lunge_seconds=0.16, cooldown=1.3)
    add("MACH_PUNCH", damage=13, lunge_distance=25, lunge_seconds=0.14, cooldown=0.9)
    add(
        "DREAM_EATER",
        damage=22,
        drain_fraction=0.5,
        requires_sleep=True,
        note="Only connects against sleeping foes; damage wakes them and half of actual damage heals the user.",
    )
    add("FALSE_SWIPE", damage=24, nonlethal=True)
    add("SUPER_FANG", damage=1, damage_mode="half_target")
    add("ENDEAVOR", damage=1, damage_mode="hp_difference")
    for name in ("FLAIL", "REVERSAL"):
        add(name, damage=8, damage_mode="low_hp", damage_bonus=24)
    add("DRAGON_RAGE", "projectile", damage=20, damage_mode="fixed")
    add("SONICBOOM", "projectile", damage=15, damage_mode="fixed")
    add(
        "EARTHQUAKE",
        "area",
        damage=23,
        range=90,
        radius=90,
        cooldown=2,
        note="Local shockwave instead of whole-room damage. Underground damage bonus awaits digging states.",
    )
    add("VACUUM_CUT", "area", damage=15, range=90, radius=90, cooldown=1.6)
    for name, family in [
        ("HYPER_BEAM", "beam"),
        ("HYDRO_CANNON", "beam"),
        ("FRENZY_PLANT", "projectile"),
        ("BLAST_BURN", "melee"),
    ]:
        add(
            name,
            family,
            damage=32,
            recovery=1.2,
            cooldown=3,
            note="High damage followed by committed recovery approximates the native Paused state.",
        )
    for name in ("EMBER", "FLAMETHROWER"):
        result["MOVE_" + name].update(status="burn", status_chance=0.25, status_duration=4)
        notes["MOVE_" + name] = common

    # Explicit placeholder presentation policies keep known gaps visible while allowing rough play.
    for name in ("CONFUSION", "DREAM_EATER", "KINESIS", "PSYBEAM", "PSYCHIC"):
        result["MOVE_" + name]["precast"] = None
        result["MOVE_" + name]["presentation_gaps"] = ["Native background FX 222 omitted."]
        notes["MOVE_" + name] = "Native background flash omitted. " + notes["MOVE_" + name]
    for name in ("HEAT_WAVE", "POWDER_SNOW"):
        result["MOVE_" + name]["impact"] = None
        result["MOVE_" + name]["presentation_gaps"] = [
            "Native background layer omitted; procedural area outline."
        ]
        notes["MOVE_" + name] = (
            "Native background layer omitted; procedural radius and generic hit feedback only. "
            + notes["MOVE_" + name]
        )
    for name in ("CUT", "BONE_RUSH", "BONEMERANG", "EGG_BOMB"):
        result["MOVE_" + name]["body_policy"] = "spin_idle" if name == "CUT" else "idle_cast"
        notes["MOVE_" + name] = (
            "Placeholder idle pose replaces the unresolved native rotating selector. " + notes["MOVE_" + name]
        )
