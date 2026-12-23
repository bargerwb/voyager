"""Portable helpers for the Voyager release. Python 3.9+, standard library only."""
import argparse
import ast
import base64
from fractions import Fraction
import hashlib
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / "docs"


def timeline():
    """Read the shot list without importing any production code."""
    tree = ast.parse((ROOT / "src" / "edit.py").read_text(encoding="utf-8"))
    shots = next(ast.literal_eval(n.value) for n in tree.body
                 if isinstance(n, ast.Assign) and isinstance(n.targets[0], ast.Name)
                 and n.targets[0].id == "SHOTS")
    # Use edit.conform with the published clock. Only the first shot opens
    # before the downbeat. Round absolute positions to avoid accumulating error.
    evidence = json.loads((DOCS / "measurements.json").read_text(encoding="utf-8"))
    clock = evidence["clock"]
    fps = Fraction(clock["fps"])
    cuts = [round((clock["beat"] + 120 * t / clock["bpm"]) * fps) if t else 0
            for t, _ in shots]
    cuts.append(evidence["signal_and_psychedelic"]["frames"])
    if cuts[0] or any(a >= b for a, b in zip(cuts, cuts[1:])):
        raise ValueError("invalid cut order")
    print("START       4K FRAME   LENGTH   SHOT")
    for (_, name), start, end in zip(shots, cuts, cuts[1:]):
        ms = (start * 1001 + 30) // 60
        print(f"{ms//60000:02d}:{ms//1000%60:02d}.{ms%1000:03d}   {start:8d}   {end-start:6d}   {name}")


def verify(paths):
    expected = {}
    for line in (DOCS / "SHA256SUMS").read_text(encoding="ascii").splitlines():
        digest, name = line.split("  ")
        if name in expected or not re.fullmatch("[a-f0-9]{64}", digest):
            raise ValueError("invalid checksum entry")
        expected[name] = digest
    if len(expected) != 6:
        raise ValueError("expected all six film checksums")
    ok = True
    for path in paths:
        if path.name not in expected:
            print(f"Unknown release filename: {path.name}", file=sys.stderr)
            ok = False
            continue
        digest = hashlib.sha256()
        with path.open("rb") as stream:
            for part in iter(lambda: stream.read(2 ** 20), b""):
                digest.update(part)
        match = digest.hexdigest() == expected[path.name]
        print("OK" if match else "MISMATCH", path.name)
        ok = ok and match
    return 0 if ok else 1


def pack(dest):
    """Embed the stills to build a single HTML file that opens offline."""
    page = (DOCS / "compare.html").read_text(encoding="utf-8")
    marker = "const embedded = {};"
    if page.count(marker) != 1:
        raise ValueError("expected the frame placeholder once")
    frames = {}
    scenes = re.findall(r"^  \['([a-z]+)', (\d+), ", page, flags=re.MULTILINE)
    exports = re.findall(r"^([a-z]+) (\d+)$",
                          (ROOT / "tools/extract-frames.sh").read_text(encoding="utf-8"),
                          flags=re.MULTILINE)
    if scenes != exports or len(set(scenes)) != 9:
        raise ValueError("frame numbers differ from the extraction script")
    for slug, _ in scenes:
        for cut in ("classic", "signal", "psychedelic"):
            key = f"{slug}-{cut}"
            path = DOCS / "frames" / f"{key}.jpg"
            if path.is_symlink() or path.resolve().parent != DOCS / "frames":
                raise ValueError(f"unexpected frame location for {key}")
            data = path.read_bytes()
            if not data.startswith(b"\xff\xd8") or not data.endswith(b"\xff\xd9"):
                raise ValueError(f"incomplete JPEG for {key}")
            frames[key] = "data:image/jpeg;base64," + base64.b64encode(data).decode("ascii")
    result = page.replace(marker, "const embedded = " + json.dumps(frames, sort_keys=True) + ";")
    with dest.open("xb") as stream:
        stream.write(result.encode("utf-8"))
    print(f"Packed {len(frames)} frames into {dest.name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="task", required=True)
    commands.add_parser("timeline", help="show the 35 cuts and their first 4K frames")
    check = commands.add_parser("verify", help="check one or more downloaded movies")
    check.add_argument("movies", type=Path, nargs="+")
    build = commands.add_parser("pack", help="write an offline viewer to a new file")
    build.add_argument("output", type=Path)
    args = parser.parse_args()
    try:
        if args.task == "verify":
            return verify(args.movies)
        if args.task == "pack":
            return pack(args.output)
        return timeline()
    except (ValueError, OSError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    sys.exit(main())
