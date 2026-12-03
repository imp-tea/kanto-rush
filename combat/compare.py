"""Compare two story combat packs by gameplay record ID and decoded image pixels."""

import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import re

from PIL import Image

# Only handles the data-only table literal format produced by the packer.
# Never execute Lua from a reference pack.
TOKEN = re.compile(r'\s+|"(?:\\.|[^"\\])*"|-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?|[a-zA-Z_]+|[][{}=,]')


def read_table(path):
    text = path.read_text(encoding="utf-8")
    tokens = TOKEN.finditer(text)
    position = 0

    def pull():
        nonlocal position
        for match in tokens:
            if match.start() != position:
                raise ValueError(f"Invalid table in {path} at {position}")
            position = match.end()
            if not match.group().isspace():
                return match.group()
        if position != len(text):
            raise ValueError(f"Invalid tail in {path}")
        return None

    def expect(actual, expected):
        if actual != expected:
            raise ValueError(f"Expected {expected} in {path}, got {actual}")

    def value(token):
        if token == "{":
            token = pull()
            if token == "}":
                return []
            keyed = token == "["
            result = {} if keyed else []
            while True:
                if keyed:
                    expect(token, "[")
                    key = json.loads(pull())
                    expect(pull(), "]")
                    expect(pull(), "=")
                    if key in result:
                        raise ValueError(f"Duplicate key in {path}: {key}")
                    item = value(pull())
                    if item is not None:
                        result[key] = item
                else:
                    result.append(value(token))
                token = pull()
                if token == "}":
                    return result
                expect(token, ",")
                token = pull()
        if token in ("nil", "false", "true"):
            return {"nil": None, "false": False, "true": True}[token]
        if token and token.startswith('"'):
            return json.loads(token)
        if token and token[0] in "0123456789-":
            return float(token) if any(c in token for c in ".eE") else int(token)
        raise ValueError(f"Unexpected token in {path}: {token}")

    expect(pull(), "return")
    result = value(pull())
    expect(pull(), None)
    return result


def digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def inventory(root):
    meta = read_table(root / "library.lua")
    parts = meta.pop("parts")
    records = defaultdict(dict)
    provenance = defaultdict(dict)
    if len(set(parts)) != len(parts):
        raise ValueError(f"Duplicate part in {root / 'library.lua'}")
    for part in parts:
        match = re.fullmatch(r"field-(bodies|moves|effects|fieldMoves)-pack-\d+\.lua", part)
        if not match:
            raise ValueError(f"Unexpected library part {part}")
        group = match.group(1)
        contents = read_table(root / part)
        if not isinstance(contents, dict) or contents.keys() != {group}:
            raise ValueError(f"Expected a single {group} table in {part}")
        rows = contents[group]
        for key, row in rows.items():
            if key in records[group]:
                raise ValueError(f"Duplicate {group}/{key}")
            extra = {}
            if group == "bodies":
                for clip in row["clips"]:
                    if "evidence" in clip:
                        extra[clip["id"]] = clip.pop("evidence")
            elif group == "moves":
                if "capture_flags" in row["source"]:
                    extra["capture_flags"] = row["source"].pop("capture_flags")
            elif group == "effects" and "verification" in row:
                extra["verification"] = row.pop("verification")
            records[group][key] = digest(row)
            provenance[group][key] = digest(extra)
    records["library"] = {k: digest(v) for k, v in meta.items()}
    return records, provenance


def images(root):
    pixels, encoded = {}, {}
    for path in sorted((root / "assets").rglob("*.png")):
        rel = path.relative_to(root).as_posix()
        if not (
            rel.startswith(("assets/body/", "assets/effects/", "assets/shiny/"))
            or rel in ("assets/single-seed.png", "assets/single-pin.png")
        ):
            continue
        encoded[rel] = hashlib.sha256(path.read_bytes()).hexdigest()
        with Image.open(path) as im:
            rgba = im.convert("RGBA")
            pixels[rel] = (rgba.size, hashlib.sha256(rgba.tobytes()).hexdigest())
    return pixels, encoded


def difference(before, after):
    return dict(
        reference=len(before),
        generated=len(after),
        missing=sorted(before.keys() - after.keys()),
        extra=sorted(after.keys() - before.keys()),
        different=sorted(k for k in before.keys() & after.keys() if before[k] != after[k]),
    )


def compare(reference, generated):
    a, pa = inventory(reference)
    b, pb = inventory(generated)
    ap, ab = images(reference)
    bp, bb = images(generated)
    results = {g: difference(a[g], b[g]) for g in sorted(a.keys() | b.keys())}
    results["pixels"] = difference(ap, bp)
    if any(not a.get(group) or not b.get(group) for group in ("bodies", "moves", "effects", "fieldMoves")):
        raise ValueError("A pack is missing a required combat library group")
    for group, result in results.items():
        print(
            f"{group}: {result['reference']} reference, {result['generated']} generated, "
            f"{len(result['missing'])} missing, {len(result['extra'])} extra, {len(result['different'])} different"
        )
        for kind in ("missing", "extra", "different"):
            if result[kind]:
                print(f"  {kind}: {', '.join(result[kind][:10])}")
    print(
        "Research metadata differences:", {g: len(difference(pa[g], pb[g])["different"]) for g in sorted(pa)}
    )
    print("PNG encoding differences:", len(difference(ab, bb)["different"]))
    return all(not any(r[k] for k in ("extra", "missing", "different")) for r in results.values())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path)
    parser.add_argument("generated", type=Path)
    args = parser.parse_args()
    raise SystemExit(0 if compare(args.reference, args.generated) else 1)
