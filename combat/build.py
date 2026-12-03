"""Build the normal demo's combat library from local GBA files."""

import argparse
from pathlib import Path
import tempfile
from effects import build_effects
from inputs import make_inputs
from shiny import build_shinies
from variants import flame, projectiles
from rom import load_rom
from field import build_field


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--firered", type=Path, required=True)
    parser.add_argument("--rescue-team", type=Path, required=True)
    parser.add_argument(
        "--output", type=Path, required=True, help="New directory for the private combat pack"
    )
    args = parser.parse_args()
    if args.output.exists():
        parser.error("Choose a new output directory.")
    try:
        fr = load_rom(args.firered, "41cb23d8dccc8ebd7c649cd8fbb58eeace6e2fdc")
        pmd = load_rom(args.rescue_team, "9f4cfc5b5f4859d17169a485462e977c7aac2b89")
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
        effects = build_effects(pmd, library)
        flame(library)
        projectiles(library)
        print("Building body atlases and arena moves", flush=True)
        inputs = make_inputs(fr, pmd, library, effects)
        print("Fitting and packing field moves", flush=True)
        build_shinies(fr, library, target)
        build_field(target, library, inputs)
        if args.output.exists():
            raise FileExistsError(args.output)
        target.rename(args.output)
    print(args.output)


if __name__ == "__main__":
    main()
