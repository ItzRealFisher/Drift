#!/usr/bin/env python3
"""Build the standalone Drift distribution from ordered lexical source fragments."""
from pathlib import Path
import argparse
import re

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
VERSION = re.fullmatch(r'return\s+"(\d+\.\d+\.\d+)"\s*', (SRC / "core/Version.lua").read_text(encoding="utf-8"))
if not VERSION:
    raise SystemExit("Invalid version source")
version = VERSION.group(1)
pattern = re.compile(r"^-- @include ([-\w/]+\.lua)\n?$")
def expand(name, stack=()):
    if name in stack:
        raise ValueError(f"Include cycle: {stack + (name,)}")
    path = (SRC / name).resolve()
    if not path.is_relative_to(SRC.resolve()):
        raise ValueError(f"Invalid source path: {name}")
    output = []
    for line in path.read_text(encoding="utf-8").splitlines(keepends=True):
        match = pattern.fullmatch(line)
        output.append(expand(match.group(1), stack + (name,)) if match else line)
    return "".join(output)

dist = expand("main.lua").replace("@DRIFT_VERSION@", version).replace("@DRIFT_CODE@", version.replace(".", ""))
parser = argparse.ArgumentParser()
parser.add_argument("--check", action="store_true")
args = parser.parse_args()
target = ROOT / "dist/Drift.lua"
if args.check:
    if not target.exists() or target.read_bytes() != dist.encode("utf-8"):
        raise SystemExit("Distribution differs; run python scripts/build.py")
    print(f"Drift V{version}: distribution matches")
else:
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(dist.encode("utf-8"))
    print(f"Built Drift V{version}: {target.relative_to(ROOT)}")
