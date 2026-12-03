"""Offline silhouette fitting. Generated defaults never overwrite manual overrides."""

import json
import math
from copy import deepcopy
from pathlib import Path

from PIL import Image

FACES = ("S", "SE", "E", "NE", "N", "NW", "W", "SW")
DIRS = tuple((math.sin(i * math.pi / 4), math.cos(i * math.pi / 4)) for i in range(8))
VERSION = 1


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def frame_at(track, age, seconds):
    tick = max(0, age / seconds)
    for index, frame in enumerate(track["frames"]):
        if tick < frame["duration_ticks"]:
            return index
        tick -= frame["duration_ticks"]
    return len(track["frames"]) - 1


def body_age(age, release, start, tune, native_cue=None):
    """Mirror poses.select for the non-channel contact recipes selected by policy."""
    pose = max(0, age - start)
    tell = {"o_horn": 0.6, "o_megahorn": 0.45}.get(tune.get("revision"))
    if tell is not None and native_cue is not None:
        if pose < tell:
            return native_cue * pose / tell
        return native_cue + (pose - tell) * tune.get("body_speed", 1) * tune.get("post_release_speed", 1)
    count = tune.get("hit_count", 1)
    if count > 1:
        pose -= min(count - 1, math.floor(pose / tune["hit_interval"])) * tune["hit_interval"]
    pose *= tune.get("body_speed", 1)
    if tune.get("post_release_speed"):
        recovery = release + (count - 1) * tune.get("hit_interval", 0)
        if age >= recovery:
            pose = (
                max(0, release - start) * tune.get("body_speed", 1)
                + (age - recovery) * tune.get("body_speed", 1) * tune["post_release_speed"]
            )
    return pose


def windows(recipe, facing, seconds, rules):
    t = recipe["adaptation"]
    start = t.get("charge_seconds", 0)
    release = (
        max(
            0,
            recipe["release_events"][facing]["ticks"] * seconds / t.get("body_speed", 1)
            + t.get("release_delay", 0),
        )
        + start
    )
    tell = {"o_horn": 0.6, "o_megahorn": 0.45}.get(t.get("revision"))
    if tell is not None:
        release = start + tell
    active = max(
        t.get("melee_active_seconds", rules["combat"]["melee_active_seconds"]),
        t.get("lunge_seconds", 0),
        t.get("stream_seconds", 0),
    )
    count = t.get("hit_count", 1)
    interval = t.get("hit_interval", active)
    if t.get("revision") == "comet":
        count = min(2, count)
    return (
        start,
        release,
        [
            (
                release + i * interval,
                release + i * interval + (min(active, interval) if i < count - 1 else active),
            )
            for i in range(count)
        ],
    )


def validate_overrides(document):
    if set(document) != {"schema_version", "overrides"} or document["schema_version"] != 1:
        raise ValueError("Invalid sprite fitting override document")
    for key, pair in document["overrides"].items():
        if set(pair) - {"enabled", "directions", "note"}:
            raise ValueError(f"Unknown override field: {key}")
        if "enabled" in pair and type(pair["enabled"]) is not bool:
            raise ValueError(f"enabled must be boolean: {key}")
        for face, override in pair.get("directions", {}).items():
            if face not in FACES or set(override) - {"enabled", "add_px", "frames", "note"}:
                raise ValueError(f"Invalid direction override: {key}/{face}")
            if "enabled" in override and type(override["enabled"]) is not bool:
                raise ValueError(f"enabled must be boolean: {key}/{face}")
            values = [override.get("add_px", 0)] + list(override.get("frames", {}).values())
            if any(type(v) not in (int, float) or not math.isfinite(v) or abs(v) > 64 for v in values):
                raise ValueError(f"Offsets must be finite and within +/-64 px: {key}/{face}")
            if any(not str(i).isdigit() or int(i) < 1 for i in override.get("frames", {})):
                raise ValueError(f"Frame keys must be one-based indices: {key}/{face}")


class Fitter:
    def __init__(self, rules, seconds, sizes, folder, library):
        self.folder, self.library = Path(folder), Path(library)
        self.policy = read(self.folder / "policy.json")
        self.overrides = read(self.folder / "overrides.json")
        validate_overrides(self.overrides)
        self.rules, self.seconds, self.sizes = rules, seconds, sizes
        self.current = None
        self.sheet = None

    def prepare_body(self, body):
        if self.sheet:
            self.sheet.close()
        self.current, self.sheet, self.pixel_cache = body, None, {}
        self.image_path = self.library / body["image"]

    def pixels(self, frame):
        rect = tuple(frame["rect"])
        if rect not in self.pixel_cache:
            if self.sheet is None:
                with Image.open(self.image_path) as im:
                    self.sheet = im.convert("RGBA").getchannel("A")
            x, y, w, h = rect
            crop = self.sheet.crop((x, y, x + w, y + h))
            data = crop.get_flattened_data() if hasattr(crop, "get_flattened_data") else crop.getdata()
            self.pixel_cache[rect] = [
                (i % w + 0.5, i // w + 0.5) for i, alpha in enumerate(data) if alpha >= 128
            ]
        return self.pixel_cache[rect]

    def apply(self, recipe):
        key, t = recipe["id"], recipe["adaptation"]
        move = key.split(":MOVE_")[1]
        if move not in self.policy["moves"]:
            return
        if (
            t["kind"] != "melee"
            or t.get("channel")
            or t.get("body_stationary")
            or t.get("body_policy") == "spin_idle"
        ):
            raise ValueError(f"Unsupported fitting policy combination: {key}")
        clip = next(c for c in self.current["clips"] if c["id"] == recipe["body_clip"])
        reach_scale = 1 if t.get("fixed_range") else self.sizes[t["species"]]
        pair = self.generate(recipe, clip, t["range"] * reach_scale)
        override = self.overrides["overrides"].get(key, {})
        runtime = self.runtime(pair, override)
        if runtime is not None:
            recipe["sprite_fit"] = runtime

    def generate(self, recipe, clip, reach):
        t, p = recipe["adaptation"], self.policy
        goal = reach + t["radius"] - p["edge_inset_px"]
        pair = {
            "name": recipe["name"],
            "clip": clip["id"],
            "reach_px": round(reach, 6),
            "front_edge_px": round(goal, 6),
            "directions": {},
        }
        for facing, track in enumerate(clip["directions"]):
            dx, dy = DIRS[facing]
            scale = 1 / math.sqrt(2) if facing % 2 else 1
            start, release, spans = windows(recipe, facing, self.seconds, self.rules)
            active_frames = set()
            checks = {}
            for begin, end in spans:
                samples = max(1, math.ceil((end - begin) * 480))
                for i in range(samples):
                    age = begin + (end - begin) * i / samples + 1e-8
                    index = frame_at(
                        track,
                        body_age(
                            age, release, start, t, recipe["release_events"][facing]["ticks"] * self.seconds
                        ),
                        self.seconds,
                    )
                    active_frames.add(index)
                    checks.setdefault(index, []).append(age)
            forwards = [
                frame["offset"][0] * scale * dx + frame["offset"][1] * scale * dy for frame in track["frames"]
            ]
            native_max = max(forwards[i] for i in active_frames)
            # Fit the extended striking pose, not the entire forgiving hit window.
            # Earlier/later frames inherit the correction in proportion to their
            # native extension, preserving the windup and the returning lunge.
            contact = {i for i in active_frames if forwards[i] >= native_max - 0.5}
            cap = min(p["max_correction_px"], max(p["minimum_limit_px"], reach * p["range_fraction_limit"]))
            if native_max < 2:
                cap = min(cap, p["no_lunge_limit_px"])
            rows = []
            flags = set()
            if native_max < 2:
                flags.add("little_native_lunge")
            reference = []
            for degrees in p["angle_samples_degrees"]:
                angle = math.radians(degrees)
                ux, uy = (
                    dx * math.cos(angle) - dy * math.sin(angle),
                    dx * math.sin(angle) + dy * math.cos(angle),
                )
                fronts = []
                for i in contact:
                    frame = track["frames"][i]
                    fronts.extend(
                        (x - frame["origin"][0] + frame["offset"][0] * scale) * ux
                        + (y - frame["origin"][1] + frame["offset"][1] * scale) * uy
                        for x, y in self.pixels(frame)
                    )
                reference.append(goal - max(fronts) if fronts else 0)
            for index, frame in enumerate(track["frames"]):
                pixels = self.pixels(frame)
                if not pixels:
                    rows.append(
                        {"offsets": [0] * 5, "required_px": 0, "error_px": 0, "flags": ["empty_frame"]}
                    )
                    if index in contact:
                        flags.add("empty_contact_frame")
                    continue
                ox, oy = frame["offset"][0] * scale, frame["offset"][1] * scale
                points = [(x - frame["origin"][0] + ox, y - frame["origin"][1] + oy) for x, y in pixels]
                samples, errors, required, frame_flags = [], [], [], set()
                weight = max(0, min(1, forwards[index] / native_max)) if native_max >= 2 else 1
                for sample_index, degrees in enumerate(p["angle_samples_degrees"]):
                    angle = math.radians(degrees)
                    ux, uy = (
                        dx * math.cos(angle) - dy * math.sin(angle),
                        dx * math.sin(angle) + dy * math.cos(angle),
                    )
                    front, side = max((x * ux + y * uy, abs(x * uy - y * ux)) for x, y in points)
                    need = (goal - front) if index in contact else reference[sample_index] * weight
                    native_forward = ox * ux + oy * uy
                    # Do not reverse a natural lunge to pull a tall idle body
                    # backward. Such silhouettes need explicit review/overrides.
                    applied = max(-min(cap * weight, max(0, native_forward)), min(cap * weight, need))
                    residual = need - applied
                    samples.append(round(applied, 4))
                    errors.append(residual)
                    required.append(need)
                    if abs(residual) > p["tolerance_px"]:
                        frame_flags.add("bounded_correction")
                    if side > reach * math.sin(math.radians(t.get("contact_half_angle", 0))) + t["radius"]:
                        frame_flags.add("off_axis_leading_pixel")
                row = {
                    "offsets": samples,
                    "extension_weight": round(weight, 6),
                    "required_px": round(required[2], 4),
                    "error_px": round(errors[2], 4),
                    "worst_angle_error_px": round(max(map(abs, errors)), 4),
                    "flags": sorted(frame_flags),
                }
                rows.append(row)
                if index in contact:
                    flags.update(frame_flags)
            pair["directions"][FACES[facing]] = {
                "correction_limit_px": round(cap, 4),
                "native_forward_px": round(native_max, 4),
                "contact_frames": [i + 1 for i in sorted(contact)],
                "active_frames": [i + 1 for i in sorted(active_frames)],
                "windows": [[round(x, 7), round(y, 7)] for x, y in spans],
                "samples": [[round(ages[len(ages) // 2], 9), i + 1] for i, ages in sorted(checks.items())],
                "frames": rows,
                "flags": sorted(flags),
            }
        return pair

    def runtime(self, pair, override):
        if override.get("enabled") is False:
            return None
        result = {
            "version": VERSION,
            "blend_seconds": self.policy["blend_seconds"],
            "front_edge_px": pair["front_edge_px"],
            "angle_step": math.radians(11.25),
            "directions": [],
            "disabled_directions": [],
        }
        for face in FACES:
            rows = pair["directions"][face]["frames"]
            config = override.get("directions", {}).get(face, {})
            result["disabled_directions"].append(config.get("enabled") is False)
            for key in config.get("frames", {}):
                if int(key) > len(rows):
                    raise ValueError(f"Override frame outside {pair['clip']}/{face}: {key}")
            frames = []
            for i, row in enumerate(rows, 1):
                values = deepcopy(row["offsets"])
                if str(i) in config.get("frames", {}):
                    values = [config["frames"][str(i)]] * len(values)
                values = [round(v + config.get("add_px", 0), 4) for v in values]
                if any(abs(v) > 64 for v in values):
                    raise ValueError(f"Combined override exceeds +/-64 px: {pair['clip']}/{face}/{i}")
                frames.append(values if config.get("enabled", True) else [0] * len(values))
            result["directions"].append(frames)
        return result
