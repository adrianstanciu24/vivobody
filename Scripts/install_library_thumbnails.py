#!/usr/bin/env python3
#
#  install_library_thumbnails.py
#  vivobody
#
#  Copies the stills baked by --bake-library-thumbnails into the
#  LibraryThumbnails asset folder, one image set per catalog ID, and removes
#  image sets whose exercise left the catalog.
#
#  Bake first:
#    READY_TIMEOUT=1500 TAB=library \
#      LAUNCH_ARGS="--bake-library-thumbnails $PWD/.verify/thumbnails" Scripts/verify.sh
#  then run this script. Add --bake-only <id,id> to the launch arguments to
#  re-render a subset; this script only replaces the stills it finds.

import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / ".verify" / "thumbnails"
FOLDER = ROOT / "vivobody" / "Assets.xcassets" / "LibraryThumbnails"
CATALOG = ROOT / "vivobody" / "Resources" / "catalog.json"


def main() -> int:
    if not (SOURCE / "bake.done").exists():
        print(f"No finished bake in {SOURCE}.", file=sys.stderr)
        return 1
    ids = {record["catalogID"] for record in json.loads(CATALOG.read_text())}
    FOLDER.mkdir(exist_ok=True)
    (FOLDER / "Contents.json").write_text(json.dumps(
        {"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": True}},
        indent=2) + "\n")
    installed = 0
    for still in sorted(SOURCE.glob("*.png")):
        if still.stem not in ids:
            continue
        imageset = FOLDER / f"{still.stem}.imageset"
        imageset.mkdir(exist_ok=True)
        shutil.copyfile(still, imageset / "still.png")
        (imageset / "Contents.json").write_text(json.dumps(
            {"images": [{"filename": "still.png", "idiom": "universal", "scale": "3x"}],
             "info": {"author": "xcode", "version": 1},
             # HEVC in the compiled catalog; halves the shipped size with no visible loss at 68pt.
             "properties": {"compression-type": "lossy"}}, indent=2) + "\n")
        installed += 1
    stale = [path for path in FOLDER.glob("*.imageset") if path.name.removesuffix(".imageset") not in ids]
    for path in stale:
        shutil.rmtree(path)
    missing = sorted(ids - {path.name.removesuffix(".imageset") for path in FOLDER.glob("*.imageset")})
    print(f"Installed {installed} stills, removed {len(stale)} stale, missing {len(missing)}.")
    for catalog_id in missing:
        print(f"  missing: {catalog_id}")
    return 1 if missing else 0


if __name__ == "__main__":
    raise SystemExit(main())
