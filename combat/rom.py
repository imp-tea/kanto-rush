"""Binary data readers for the two supported US GBA revisions."""

import hashlib
import json
import re
import struct

TYPES = "NONE NORMAL FIRE WATER GRASS ELECTRIC ICE FIGHTING POISON GROUND FLYING PSYCHIC BUG ROCK GHOST DRAGON DARK STEEL".split()
SPECIAL = [
    "UNK_19D",
    "WEATHER_BALL_SUNNY",
    "WEATHER_BALL_HAIL",
    "WEATHER_BALL_RAIN",
    "WEATHER_BALL_SANDSTORM",
    "DIG_2ND_TURN",
    "RAZOR_WIND_2ND_TURN",
    "FOCUS_PUNCH_2ND_TURN",
    "SKY_ATTACK_2ND_TURN",
    "SOLARBEAM_2ND_TURN",
    "FLY_2ND_TURN",
    "DIVE_2ND_TURN",
    "BOUNCE_2ND_TURN",
    "SKULL_BASH_2ND_TURN",
    "CURSE_GHOST",
    "SNORE_ATTACK",
    "SLEEP_TALK_ATTACK",
]
ALIASES = {
    0: "NOTHING",
    355: "REGULAR_ATTACK",
    356: "IS_WATCHING",
    357: "BIDE_2",
    358: "DOLLAR_1",
    359: "DOLLAR_2",
    404: "MD1",
    405: "PROJECTILE",
    411: "MD1_2",
}


FIRERED_SHA1 = "41cb23d8dccc8ebd7c649cd8fbb58eeace6e2fdc"
RESCUE_SHA1 = "9f4cfc5b5f4859d17169a485462e977c7aac2b89"


def load_rom(path, sha1):
    data = path.read_bytes()
    if hashlib.sha1(data).hexdigest() != sha1:
        raise ValueError(f"Unsupported ROM at {path}. Expected SHA-1 {sha1}")
    return data


def write_json(path, value):
    path.write_text(json.dumps(value, separators=(",", ":"), ensure_ascii=False), encoding="utf-8")


def pointer(rom, pos):
    return struct.unpack_from("<I", rom, pos)[0] - 0x08000000


def pmd_string(rom, pos):
    raw = rom[pos : rom.index(0, pos)]
    try:
        return raw.decode("shift_jis")
    except UnicodeDecodeError:
        return raw.decode("latin1")


def move_tables(rom):
    moves, evidence, keys, selectors = {}, {}, [], {}
    for i in range(430):
        if i < 413:
            off = 0x3679A0 + 36 * i
            name = pmd_string(rom, pointer(rom, off))
            key = ALIASES.get(i, re.sub("[^A-Z0-9]+", "_", name.upper()).strip("_"))
            move_type = TYPES[rom[off + 6]]
        else:
            key = SPECIAL[i - 413]
            name = "MOVE_" + key
            move_type = "NONE"
        key = "MOVE_" + key
        keys.append(key)
        off = 0xBDBC4 + 36 * i
        slots = dict(
            zip(("unk0", "unk2", "unk4", "unk6"), (v or None for v in struct.unpack_from("<4h", rom, off)))
        )
        default, count, start = struct.unpack_from("<i8xii", rom, off + 16)
        overrides = {}
        for j in range(start, start + count):
            species, raw = struct.unpack_from("<hh", rom, 0xC183C + 12 * j)
            overrides.setdefault(species, raw)
        selectors[key] = (default, overrides)
        mapping = {str(n): overrides.get(n, default) for n in range(1, 152)}
        evidence["move:" + key] = dict(
            id="move:" + key,
            species_selection_map=mapping,
            species_animation_map={n: v for n, v in mapping.items() if v not in (98, 99)},
        )
        moves[key] = dict(
            native_move_id=i, name=name, properties={"type": "TYPE_" + move_type}, effect_slots=slots
        )
    return moves, evidence, keys, selectors


def learnset(rom, monster, keys):
    levels, machines = [], []
    for part in range(2):
        pos = pointer(rom, 0x3725F8 + monster * 8 + part * 4)
        while rom[pos]:
            value = rom[pos]
            pos += 1
            if value & 128:
                value = (value & 127) * 128 + (rom[pos] & 127)
                pos += 1
            if part:
                machines.append(keys[value])
            else:
                levels.append(dict(move=keys[value], level=rom[pos]))
                pos += 1
    return levels, machines


# The field rules use the later physical/special split. Apply the mod's exceptions
# to FireRed's original type-based categories. Numbers are FireRed move IDs.
PHYSICAL = {
    7,
    8,
    9,
    22,
    44,
    75,
    127,
    128,
    152,
    168,
    172,
    185,
    200,
    209,
    221,
    228,
    242,
    251,
    282,
    291,
    299,
    301,
    302,
    331,
    333,
    337,
    344,
    348,
}
SPECIAL_ATTACK = {
    13,
    16,
    49,
    51,
    63,
    101,
    123,
    124,
    129,
    161,
    173,
    177,
    188,
    189,
    237,
    246,
    247,
    253,
    255,
    304,
    311,
    314,
    318,
    324,
    341,
    353,
}
TUTORS = "MEGA_PUNCH SWORDS_DANCE MEGA_KICK BODY_SLAM DOUBLE_EDGE COUNTER SEISMIC_TOSS MIMIC METRONOME SOFTBOILED DREAM_EATER THUNDER_WAVE EXPLOSION ROCK_SLIDE SUBSTITUTE".split()
SKETCH_IDS = (340, 238, 91, 291, 146, 38, 223, 245, 252, 19, 264, 224, 5, 182, 98, 120)


def firered_rules(rom, pmd_keys):
    categories, names = {}, {}
    for i in range(1, 355):
        pos = 0x247094 + i * 13
        raw = rom[pos : pos + 13].split(b"\xff")[0]
        name = "".join(
            (chr(c - 0xBB + 65) if c >= 0xBB else str(c - 0xA1))
            for c in raw
            if 0xBB <= c <= 0xD4 or 0xA1 <= c <= 0xAA
        )
        power, typ = rom[0x250C04 + i * 12 + 1 : 0x250C04 + i * 12 + 3]
        category = "status" if not power else "physical" if typ < 10 else "special"
        categories[name] = "physical" if i in PHYSICAL else "special" if i in SPECIAL_ATTACK else category
        names[i] = name
    normalized = {k[5:].replace("_", ""): k for k in pmd_keys}
    sketches = {normalized[names[i]]: i for i in SKETCH_IDS}
    national = {i: struct.unpack_from("<H", rom, 0x251FEE + (i - 1) * 2)[0] for i in range(1, 412)}
    parents, teaching = {}, {}
    for i, dex in national.items():
        if 252 <= i <= 276:
            continue
        tutor_bits = struct.unpack_from("<H", rom, 0x459B7E + i * 2)[0]
        tm_bits = struct.unpack_from("<Q", rom, 0x252BC8 + i * 8)[0]
        for j, key in enumerate(TUTORS):
            if tutor_bits >> j & 1:
                teaching.setdefault("MOVE_" + key, []).append(dex)
        for j, key in [(11, "TAUNT"), (20, "FRUSTRATION"), (29, "SHADOW_BALL")]:
            if tm_bits >> j & 1:
                teaching.setdefault("MOVE_" + key, []).append(dex)
        for slot in range(5):
            method, _, target = struct.unpack_from("<HHH", rom, 0x259754 + 40 * i + 8 * slot)
            if method:
                parents[national[target]] = dex
    rock = set(teaching.pop("MOVE_ROCK_SLIDE"))
    for move, dex in [("FRENZY_PLANT", 3), ("BLAST_BURN", 6), ("HYDRO_CANNON", 9)]:
        teaching["MOVE_" + move] = [dex]
    return categories, parents, teaching, rock, sketches
