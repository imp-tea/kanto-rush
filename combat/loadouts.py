"""Apply authored story move order to the species' compiled move pools."""

import json

from compare import read_table
from serialize import lua


def equipped(dex, preferred, pool):
    available = {row["key"] for row in pool}
    keys = (f"{int(dex):03}:MOVE_{move}" for move in preferred)
    return [key for key in keys if key in available]


def update_loadouts(mod, source):
    # Changes to the set of overridden species use the compiler, which owns the
    # fallback order. Edits to existing overrides only need the installed pools.
    overrides = json.loads(source.read_text(encoding="utf-8"))
    path = mod / "library.lua"
    pack = read_table(path)
    defaults = pack["defaultFieldMoves"]
    original = '["defaultFieldMoves"]=' + lua(defaults)
    for part in pack["parts"]:
        if part.startswith("field-fieldMoves-"):
            for dex, pool in read_table(mod / part)["fieldMoves"].items():
                if dex in overrides:
                    defaults[dex] = equipped(dex, overrides[dex], pool)
    # Preserve the representation of every other table (including nil fields).
    text = path.read_text(encoding="utf-8")
    if text.count(original) != 1:
        raise ValueError("Cannot locate the compiled story loadouts in library.lua")
    path.write_text(text.replace(original, '["defaultFieldMoves"]=' + lua(defaults)),
                    encoding="utf-8", newline="\n")
