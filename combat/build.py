"""Build the normal demo's combat library from local GBA files."""

import argparse
from pathlib import Path
import tempfile
from effects import build_effects
from inputs import make_inputs
from shiny import build_shinies
from variants import flame, projectiles
from rom import FIRERED_SHA1, RESCUE_SHA1, load_rom
from field import build_field
from sprites import sheet
from native_cache import NativeCache


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--firered", type=Path, required=True)
    parser.add_argument("--rescue-team", type=Path, required=True)
    parser.add_argument(
        "--output", type=Path, required=True, help="New directory for the private combat pack"
    )
    parser.add_argument("--all-species", action="store_true", help="Include every starter family in the story runtime")
    parser.add_argument("--native-cache", type=Path, help=argparse.SUPPRESS)
    parser.add_argument("--skip-shinies", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()
    if args.output.exists():
        parser.error("Choose a new output directory.")
    try:
        fr = load_rom(args.firered, FIRERED_SHA1)
        pmd = load_rom(args.rescue_team, RESCUE_SHA1)
    except (OSError, ValueError) as error:
        parser.error(str(error))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=args.output.parent) as work:
        library = Path(work) / "intermediates"
        target = Path(work) / "combat"
        for path in ("data", "assets/body", "assets/effects"):
            (library / path).mkdir(parents=True)
        target.mkdir()
        (target / ".gitignore").write_text("*\n", encoding="ascii", newline="\n")
        print("Decoding native effects", flush=True)
        cache = NativeCache(args.native_cache) if args.native_cache else None
        effects = cache.effect_ids(pmd, library) if cache else build_effects(pmd, library)
        flame(library)
        projectiles(library)
        print("Building body atlases and arena moves", flush=True)
        inputs = make_inputs(fr, pmd, library, effects, all_species=args.all_species,
                             body_sheet=cache.body if cache else sheet)
        print("Fitting and packing field moves", flush=True)
        if not args.skip_shinies:
            build_shinies(fr, library, target)
        build_field(target, library, inputs)
        if args.output.exists():
            raise FileExistsError(args.output)
        target.rename(args.output)
    print(args.output)


if __name__ == "__main__":
    main()
