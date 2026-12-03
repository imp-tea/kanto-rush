"""Animation-first authoring: lightweight arena stand-ins, with honest preview-only moves."""


def extend(result, notes, source, families):
    def add(
        name, family="melee", note="Simple arena stand-in; secondary and conditional rules omitted.", **values
    ):
        key = "MOVE_" + name
        assert key in source, key
        slots = source[key]["effect_slots"]
        fx = {"precast": slots["unk0"]}
        if family in ("projectile", "beam"):
            fx.update(release=slots["unk2"], impact=slots["unk4"])
            fx["projectile" if family == "projectile" else "beam"] = slots["unk6"]
            if family == "beam":
                fx["beam_spacing"] = 15
        else:
            fx["impact"] = slots["unk4"] or slots["unk2"]
        result[key] = dict(families[family], kind=family, **fx)
        result[key].update(allow_body_fallback=True, allow_fx_fallback=True, **values)
        notes[key] = note

    for name, family, damage in [
        ("ACID", "projectile", 14),
        ("ANCIENTPOWER", "melee", 17),
        ("BRICK_BREAK", "melee", 19),
        ("COVET", "melee", 12),
        ("THIEF", "melee", 12),
        ("KNOCK_OFF", "melee", 12),
        ("FACADE", "melee", 18),
        ("FLAME_WHEEL", "melee", 18),
        ("FRUSTRATION", "melee", 18),
        ("RETURN", "melee", 18),
        ("SURF", "area", 20),
        ("SKY_UPPERCUT", "melee", 21),
        ("TWISTER", "area", 16),
        ("HIDDEN_POWER", "projectile", 18),
        ("LOW_KICK", "melee", 16),
        ("MAGNITUDE", "area", 22),
        ("METAL_CLAW", "melee", 16),
        ("METEOR_MASH", "projectile", 22),
        ("PAY_DAY", "melee", 12),
        ("SILVER_WIND", "area", 19),
        ("STEEL_WING", "melee", 18),
        ("SECRET_POWER", "melee", 18),
        ("SEISMIC_TOSS", "melee", 20),
        ("NIGHT_SHADE", "area", 20),
        ("SUPERPOWER", "melee", 26),
    ]:
        add(name, family, damage=damage)
    add(
        "GUST",
        "projectile",
        damage=10,
        range=88,
        speed=95,
        radius=4,
        cooldown=3.6,
        projectile=83,
        impact=None,
        note="A single straight gust carries the native wind effect along its aim line.",
    )
    for name in ("HI_JUMP_KICK", "JUMP_KICK"):
        add(
            name,
            damage=22,
            lunge_distance=20,
            lunge_seconds=0.14,
            note="Short lunging kick; crash damage on misses omitted.",
        )
    for name in ("FISSURE", "GUILLOTINE", "HORN_DRILL", "SHEER_COLD"):
        add(
            name,
            damage=32,
            charge_seconds=0.6,
            cooldown=2.8,
            note="Heavy-strike stand-in for the one-hit-KO move; no instant-KO or immunity rules.",
        )
    add(
        "AURORA_BEAM",
        "beam",
        damage=18,
        status="weaken",
        status_duration=3,
        damage_multiplier=0.65,
        status_chance=0.25,
    )
    add("DRAGONBREATH", "beam", damage=18, status="paralyze", status_duration=2, status_chance=0.25)
    add("MUD_SLAP", "projectile", damage=12, status="inaccurate", status_duration=3, status_multiplier=0.6)
    add(
        "TRI_ATTACK",
        "projectile",
        damage=20,
        note="Native multicolor shot; random burn/paralysis/freeze omitted.",
    )
    add(
        "THUNDER",
        "area",
        damage=27,
        range=65,
        radius=65,
        status="paralyze",
        status_duration=2,
        status_chance=0.25,
        note="Local thunder strike; weather accuracy and airborne targeting omitted.",
    )
    add(
        "OVERHEAT",
        "area",
        damage=28,
        range=55,
        radius=55,
        recovery=0.6,
        cooldown=2,
        note="Fire burst with longer recovery; stat penalties and thawing omitted.",
    )
    add(
        "WIDE_SLASH",
        damage=20,
        range=30,
        radius=18,
        note="Wide contact capsule approximates the three-tile arc.",
    )
    for name in ("OUTRAGE", "PETAL_DANCE", "THRASH"):
        add(
            name,
            damage=9,
            hit_count=3,
            hit_interval=0.28,
            cooldown=1.8,
            note="Three committed hits; random directions and post-move confusion omitted.",
        )
    add(
        "ROLLOUT",
        damage=7,
        hit_count=5,
        hit_interval=0.28,
        cooldown=2,
        lunge_distance=30,
        lunge_seconds=0.14,
        note="Five-hit rolling lunge; increasing power and stop-on-miss rules omitted.",
    )
    add(
        "RAPID_SPIN",
        damage=14,
        range=25,
        radius=14,
        body_policy="spin_idle",
        note="Procedural spin using idle facings; binding/status removal omitted.",
    )
    for name, status in [("ATTRACT", "stun"), ("NIGHTMARE", "sleep"), ("METAL_SOUND", "exposed")]:
        add(
            name,
            "projectile" if name == "ATTRACT" else "melee",
            damage=0,
            range=70,
            status=status,
            status_duration=1.2 if status == "stun" else 3,
            status_multiplier=1.5,
            cooldown=3,
            note="Native effect with a simple temporary condition; original special rules omitted.",
        )
    for name in ("FLATTER", "SWAGGER"):
        add(
            name,
            damage=0,
            status="confuse",
            status_duration=3,
            cooldown=3,
            note="Confusion effect; target attack boost omitted.",
        )
    add(
        "TICKLE",
        damage=0,
        status="weaken",
        status_duration=3,
        damage_multiplier=0.65,
        additional_status={"status": "exposed", "status_duration": 3, "status_multiplier": 1.3},
    )
    add(
        "WRAP",
        damage=12,
        status="root",
        status_duration=2,
        note="Hit and briefly root the opponent; user is not immobilized.",
    )
    add(
        "CURSE",
        "area",
        damage=0,
        status="weaken",
        status_duration=4,
        damage_multiplier=0.5,
        note="Curse visual and temporary weakening; Ghost-specific branch and HP costs omitted.",
    )
    for name, damage in [("ROAR", 0), ("WHIRLWIND", 0), ("STRENGTH", 18)]:
        add(
            name,
            damage=damage,
            range=50,
            knockback=35,
            cooldown=1.5,
            note="Push the opponent, stopping at obstacles; collision damage and throws into others omitted.",
        )
    for name, fx in [("EXPLOSION", 249), ("SELFDESTRUCT", 248)]:
        add(
            name,
            "area",
            damage=30,
            range=65,
            radius=65,
            impact=None,
            release=fx,
            cooldown=2.5,
            note=f"Observed native explosion FX {fx}; simple radial damage without self-KO or terrain destruction.",
        )
    # Charge/release body mappings are species-specific; gameplay is deliberately just an anticipation and strike.
    for name, damage in [
        ("DIG", 25),
        ("DIVE", 25),
        ("FLY", 26),
        ("BOUNCE", 25),
        ("SKULL_BASH", 28),
        ("SKY_ATTACK", 30),
        ("FOCUS_PUNCH", 30),
    ]:
        variant = "MOVE_" + name + "_2ND_TURN"
        slots = source[variant]["effect_slots"]
        add(
            name,
            damage=damage,
            charge_seconds=0.8,
            charge_effect=source["MOVE_" + name]["effect_slots"]["unk2"],
            release=slots["unk0"],
            impact=slots["unk4"] or slots["unk6"],
            release_variant=variant,
            lunge_distance=26,
            lunge_seconds=0.14,
            cooldown=2,
            note="Anticipation plus native second-turn pose; no invulnerability, underground movement or terrain requirement.",
        )
    add(
        "REVENGE",
        damage=28,
        charge_seconds=1,
        cooldown=2,
        note="Charged counter-punch stand-in; incoming damage is not stored or doubled.",
    )
    for name in ("COUNTER", "MIRROR_COAT", "PURSUIT", "VITAL_THROW"):
        add(
            name,
            "self",
            status="guard",
            status_duration=2,
            status_multiplier=0.5,
            cooldown=3,
            note="Defensive stance with temporary damage reduction; reflection/automatic throws omitted.",
        )
    for name in ("BELLY_DRUM", "CHARGE", "RAGE"):
        add(
            name,
            "self",
            status="power",
            status_duration=4,
            status_multiplier=1.5,
            note="Simple temporary power boost; resource costs, type restrictions and reactive stacking omitted.",
        )
    for name in ("LOCK_ON", "MIND_READER"):
        add(
            name,
            "self",
            status="sure_shot",
            status_duration=4,
            note="Temporarily bypasses accuracy/evasion rolls; still needs contact and obeys walls/dodging.",
        )
    for name in ("SYNTHESIS", "MOONLIGHT"):
        add(
            name,
            "self",
            heal_fraction=0.5,
            note="Fixed half-HP recovery; weather and team healing rules omitted.",
        )
    add(
        "STOCKPILE",
        "self",
        stockpile="store",
        note="Store up to three charges; no stat or turn-system rules.",
    )
    add(
        "SWALLOW",
        "self",
        stockpile="heal",
        heal_fraction=0.2,
        note="Heal 20% per stored charge and consume it; works at 20% without setup for preview.",
    )
    add(
        "SPIT_UP",
        "projectile",
        stockpile="spend",
        damage=12,
        projectile=None,
        release=146,
        note="Procedural shot with native release FX; stored charges add damage, but setup is optional for preview.",
    )
    add(
        "LEECH_SEED",
        "projectile",
        damage=0,
        status="seed",
        status_duration=5,
        cooldown=3,
        note="Seed projectile; briefly drains HP to its owner. No type immunities.",
    )
    add(
        "INGRAIN",
        "self",
        status="regenerate",
        status_duration=5,
        additional_status={"status": "root", "status_duration": 5},
        note="Root in place and regenerate briefly; no terrain or switching rules.",
    )
    add(
        "YAWN",
        damage=0,
        status="yawn",
        status_duration=1.5,
        cooldown=3,
        note="Drowsy visual followed by two seconds of sleep.",
    )
    add(
        "UPROAR",
        "self",
        status="sleepless",
        status_duration=4,
        note="Sleep-prevention visual and short self buff; ally effects omitted.",
    )
    add(
        "TELEPORT",
        "self",
        impact=359,
        blink=45,
        note="Observed native FX 359 with a short forward blink, stopped by bodies/walls; no random map warp.",
    )
    add(
        "SPLASH",
        "self",
        impact=None,
        blink=12,
        note="Short forward hop; no collision damage. Nonvisual native descriptor 233 is omitted.",
    )
    for name, weather in [
        ("RAIN_DANCE", "rain"),
        ("SUNNY_DAY", "sun"),
        ("HAIL", "hail"),
        ("SANDSTORM", "sandstorm"),
        ("MUD_SPORT", "mud"),
        ("WATER_SPORT", "water"),
    ]:
        add(
            name,
            "self",
            weather=weather,
            preview_only=True,
            note="Animation preview: temporary procedural battlefield overlay; damage/weather modifiers omitted.",
        )
    # These have useful casting/recipient art even without inventory, ability, targeting-history or team systems.
    self_previews = "BATON_PASS CAMOUFLAGE CONVERSION CONVERSION_2 FOLLOW_ME FUTURE_SIGHT GRUDGE HELPING_HAND METRONOME MIMIC MIRROR_MOVE PSYCH_UP RECYCLE ROLE_PLAY SKILL_SWAP SLEEP_TALK SNATCH SPIKES TRANSFORM".split()
    target_previews = "DESTINY_BOND ENCORE FORESIGHT HAZE MEMENTO ODOR_SLEUTH PERISH_SONG ROCK_SMASH SNORE SPITE SUBSTITUTE SWEET_SCENT TAUNT TORMENT TRICK".split()
    for name in self_previews:
        add(
            name,
            "self",
            preview_only=True,
            note="Animation preview only: source body/effects; item, ability, copying or team mechanics are not simulated.",
        )
    for name in target_previews:
        add(
            name,
            "melee",
            damage=0,
            range=70,
            radius=10,
            preview_only=True,
            note="Animation preview only: source body/recipient effects; special combat or world mechanics are not simulated.",
        )
    # Destiny Bond has only a linking effect slot; show it on contact, without claiming a native tether trajectory.
    result["MOVE_DESTINY_BOND"]["impact"] = 121
