"""Keep production inputs, render caches and output out of the source tree."""
from pathlib import Path
import argparse
import os

project = Path(__file__).resolve().parents[1]
root = Path(os.environ.get("VOYAGER_WORK", project / "work")).expanduser()
if not root.is_absolute():
    raise ValueError("VOYAGER_WORK must be an absolute path")
root = root.resolve()
layout = ("inputs/assets", "inputs/voice", "data/proof", "cache",
          "output/Edit/maps", "output/Film", "output/Extras", "delivery")


def mount(start=False):
    """Initialize a new work directory or check an existing one."""
    if start:
        if root.exists() and any(root.iterdir()):
            raise FileExistsError("Choose an empty work directory for --init")
        for relative in layout:
            (root / relative).mkdir(parents=True, exist_ok=True)
    for relative in layout:
        path = root / relative
        if not path.is_dir() or path.resolve() != path:
            raise FileNotFoundError(
                f"Expected a local directory at {path}. Run python3 src/attach.py --init once."
            )
    return root / "output"


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--init", action="store_true", help="create a new workspace")
    cli.add_argument("--cache", action="store_true", help="print the build directory")
    args = cli.parse_args()
    folder = mount(args.init)
    print(root / "cache" if args.cache else folder)
