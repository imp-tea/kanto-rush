"""Choose the story move sounds from the locally imported FireRed battle animations."""

from move_batches import ALIASES, RESCUE_EQUIVALENTS
from serialize import lua

PILOT = {"SCRATCH", "EMBER", "FLAMETHROWER", "HYDRO_PUMP", "THUNDER_WAVE"}
CURATED = {
    "TACKLE": (136, 132),
    "SWORDS_DANCE": (184, 184),
    "GROWTH": (195, 195),
    "BELLY_DRUM": (178, 178),
    "BULK_UP": (207, 207),
    "AGILITY": (128, 128),
    "FOCUS_ENERGY": (206, 206),
    "CALM_MIND": (204, 204),
    "COSMIC_POWER": (236, 236),
    "RECOVER": (188, 188),
    "SOFTBOILED": (218, 218),
    "MORNING_SUN": (221, 221),
    "MOONLIGHT": (204, 204),
    "REFRESH": (161, 161),
    "REST": (190, 190),
    "WISH": (199, 199),
    "RECYCLE": (217, 217),
    "PROTECT": (200, 200),
    "DETECT": (202, 202),
    "COUNTER": (115, 132),
    "MIRROR_COAT": (201, 214),
    "BARRIER": (201, 201),
    "REFLECT": (200, 200),
    "LIGHT_SCREEN": (204, 204),
    "SAFEGUARD": (188, 188),
    "HARDEN": (113, 113),
    "DEFENSE_CURL": (137, 137),
    "AMNESIA": (179, 179),
    "MEDITATE": (206, 206),
    "SHARPEN": (184, 184),
    "RAGE": (187, 187),
    "MINIMIZE": (197, 197),
    "TELEPORT": (196, 196),
    "LEER": (185, 237),
    "GLARE": (193, 131),
    "SCARY_FACE": (182, 237),
    "MEAN_LOOK": (189, 163),
    "FORESIGHT": (203, 202),
    "TICKLE": (122, 117),
    "YAWN": (230, 118),
    "WHIRLWIND": (125, 126),
    "ATTRACT": (219, 220),
    "CHARM": (205, 238),
    "LOVELY_KISS": (204, 230),
    "SWEET_KISS": (188, 237),
    "SWAGGER": (186, 187),
    "SWEET_SCENT": (229, 229),
    "SMOKESCREEN": (161, 152),
    "FLASH": (185, 185),
    "BLOCK": (168, 113),
    "DISABLE": (202, 163),
    "ENCORE": (215, 216),
    "IMPRISON": (201, 149),
    "LOCK_ON": (203, 203),
    "MIND_READER": (202, 202),
    "ODOR_SLEUTH": (125, 125),
    "PSYCH_UP": (193, 232),
    "CAMOUFLAGE": (183, 183),
    "DOUBLE_TEAM": (128, 128),
    "ENDURE": (207, 207),
    "SUBSTITUTE": (217, 217),
    "PAIN_SPLIT": (173, 172),
    "PERISH_SONG": (166, 166),
    "CURSE": (114, 114),
    "SPLASH": (160, 117),
    "RETURN": (153, 127),
    "FRUSTRATION": (164, 132),
    "FACADE": (152, 186),
    "ENDEAVOR": (160, 133),
    "COVET": (205, 129),
    "STOCKPILE": (203, 203),
    "SPIT_UP": (145, 186),
    "SWALLOW": (114, 114),
    "CRABHAMMER": (153, 116),
    "CLAMP": (121, 149),
    "CONSTRICT": (121, 163),
    "WRAP": (136, 163),
    "BIND": (152, 163),
    "MEGA_PUNCH": (152, 186),
    "MEGA_KICK": (153, 133),
    "SLASH": (121, 148),
    "SLAM": (136, 124),
    "VITAL_THROW": (155, 207),
    "SUBMISSION": (136, 132),
    "REVERSAL": (153, 128),
    "REVENGE": (152, 186),
    "GUILLOTINE": (121, 148),
    "STRENGTH": (136, 132),
    "SUPER_FANG": (153, 124),
    "TAKE_DOWN": (136, 128),
    "BARRAGE": (117, 129),
    "PRESENT": (189, 186),
    "FLAIL": (155, 127),
    "CUT": (121, 148),
    "POUND": (155, 127),
    "COMET_PUNCH": (155, 132),
    "WIDE_SLASH": (121, 148),
    "FURY_SWIPES": (153, 148),
    "VICEGRIP": (136, 124),
    "DIZZY_PUNCH": (189, 128),
    "FURY_ATTACK": (136, 129),
    "DOUBLESLAP": (155, 127),
    "FALSE_SWIPE": (121, 115),
    "STOMP": (152, 128),
    "KARATE_CHOP": (155, 128),
    "LOW_KICK": (136, 127),
    "CROSS_CHOP": (121, 133),
    "DOUBLE_KICK": (155, 116),
    "TRIPLE_KICK": (155, 127),
    "BRICK_BREAK": (136, 124),
    "FOCUS_PUNCH": (152, 186),
    "SEISMIC_TOSS": (155, 207),
    "SKY_UPPERCUT": (231, 133),
    "ROLLING_KICK": (121, 127),
    "ROCK_SMASH": (136, 124),
    "JUMP_KICK": (155, 116),
    "HI_JUMP_KICK": (153, 128),
    "DYNAMICPUNCH": (152, 186),
    "SUPERPOWER": (133, 132),
    "CONFUSION": (189, 177),
    "PSYBEAM": (182, 193),
    "PSYWAVE": (177, 201),
    "PSYCHIC": (196, 186),
    "FUTURE_SIGHT": (203, 214),
    "HYPNOSIS": (179, 204),
    "DREAM_EATER": (114, 192),
    "KINESIS": (200, 202),
    "GUST": (125, 126),
    "WATER_GUN": (117, 135),
    "BUBBLE": (117, 119),
    "RAZOR_LEAF": (153, 129),
    "VINE_WHIP": (136, 148),
    "THUNDERBOLT": (111, 112),
    "THUNDER": (131, 214),
}
FALLBACK = dict(
    NORMAL=136,
    FIGHTING=136,
    FLYING=125,
    FIRE=144,
    WATER=117,
    GRASS=153,
    ELECTRIC=111,
    ICE=130,
    BUG=122,
    POISON=141,
    GROUND=152,
    ROCK=124,
    PSYCHIC=182,
    GHOST=189,
    DARK=183,
    DRAGON=164,
    STEEL=191,
)


def sound_commands(pack, move_id):
    found, seen = [], set()

    def walk(rows):
        for row in rows:
            if "se" in row:
                found.append((row["se"], row.get("pan", row.get("from", 0))))
            elif row.get("task") == "SoundTask_LoopSEAdjustPanning":
                found.append(tuple(row["args"][:2]))
            elif row.get("task") == "SoundTask_FireBlast":
                found.extend(zip(row["args"][:2], (-64, 63)))
            if row.get("callback") == "BulletSeed":
                found.append((159, 63))
            for name in ("label", "label1", "label2"):
                label = row.get(name)
                if label in pack["labels"] and label not in seen:
                    seen.add(label)
                    walk(pack["labels"][label])

    walk(pack["moves"].get(str(move_id), []))
    return list(dict.fromkeys(found))


def generate(pack, recipes, output):
    clips, profiles = {}, {}

    def cue(sound, loop=False):
        name = f"auto_{'loop' if loop else 'se'}_{sound}"
        clips[name] = dict(id=sound, loop=True, autoLoop=True) if loop else dict(id=sound, to=1.2)
        return name

    for key, recipe in sorted(recipes.items()):
        move = key.removeprefix("MOVE_")
        native_id = pack["ids"][RESCUE_EQUIVALENTS.get(key, ALIASES.get(key, key))]
        rows = sound_commands(pack, native_id)
        t = recipe["adaptation"]
        kind = t["kind"]
        status = "pilot" if move in PILOT else "curated_next_wave" if move in CURATED else "provisional"
        profile = dict(kind=kind, status=status, native_move_id=native_id)
        if move in PILOT:
            profile["manual"] = True
        else:
            fallback = FALLBACK.get(recipe["move_type"], 136)
            attacker = [sound for sound, pan in rows if pan < 0]
            target = [sound for sound, pan in rows if pan > 0]
            launch = (attacker or [sound for sound, pan in rows] or [fallback])[0]
            hit = (target or [sound for sound, pan in rows] or [13])[0]
            if move in CURATED:
                launch, hit = CURATED[move]
            elif kind in ("melee", "vines") and not attacker:
                launch = None
            profile["release"] = cue(launch) if launch else "scratch_swing"
            profile["release_gain"] = 0.24 if launch else 0.15
            if kind != "self" or move in ("VITAL_THROW", "COUNTER", "MIRROR_COAT"):
                profile["impact"] = cue(hit)
                profile["impact_gain"] = 0.30
            if t.get("channel"):
                sustain = {"BUBBLEBEAM": 175, "AURORA_BEAM": 176, "MEGA_DRAIN": 173}.get(move, launch or hit)
                profile.update(sustain=cue(sustain, True), sustain_gain=0.18, channel=True)
            if move == "SOLARBEAM":
                profile.update(
                    charge=cue(206, True), release=cue(194), impact=cue(194), charge_field="solarCharge"
                )
            if move == "GROWL":
                profile.update(release=cue(190), release_gain=0.22)
                profile.pop("impact", None)  # A growling placeholder, not a punch on the target.

        profiles[move] = profile
    output.write_text("return " + lua(dict(clips=clips, moves=profiles)) + "\n", encoding="utf-8")
