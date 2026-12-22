#!/usr/bin/env python3
"""Check all 21 precision settings against a pre-rewrite reference digest."""
import argparse
from hashlib import sha256
import json
import os
from pathlib import Path
import subprocess

HERE = Path(__file__).resolve().parent
REFERENCE = "5757ff498cbe41b8c087917561d19d1be1f109b56638249524f1145a70384ca5"
COUNT = 108465


def vectors(engine, library):
    exe = engine / "fraction_vectors"
    includes = os.environ.get("BOOST_INCLUDEPATH", "/opt/homebrew/opt/boost/include")
    subprocess.run(["xcrun", "clang++", "-std=c++17", "-O2", "-mmacosx-version-min=26.0",
                    "-I" + str(HERE.parent / "Engine"), "-I" + includes,
                    str(HERE / "fraction_vectors.cpp"), str(library),
                    "-framework", "Foundation", "-licucore", "-o", str(exe)], check=True)
    return subprocess.check_output([str(exe)], timeout=120)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("engine", type=Path, help="directory produced by build_engine.py")
    parser.add_argument("--previous", type=Path, help="optional earlier libPhyxNativeEngine.a")
    args = parser.parse_args()
    engine = args.engine.resolve()
    data = vectors(engine, engine / "libPhyxNativeEngine.a")
    if args.previous:
        reference = vectors(engine, args.previous.resolve())
        if data != reference:
            for a, b in zip(data.splitlines(), reference.splitlines()):
                if a != b:
                    raise SystemExit(f"First mismatch (new / previous): {a!r} / {b!r}")
            raise SystemExit("Different record counts")
    actual = sha256(data).hexdigest()
    if data.count(b"\n") != COUNT or actual != REFERENCE:
        raise SystemExit(f"Unexpected fraction output {actual}. Compare with --previous.")
    samples = {"0,125": "1/8", "-1/8": "-1/8", "12/7": "12/7",
               "(-1+2i)/3": "-1/3+2/3i", "1/3*1m": "(1/3)m", "0": "0", "{1g}": "1/1000"}
    rows = subprocess.check_output([str(engine / "native_engine_cli"), *samples], text=True)
    result = {obj["expression"]: obj["fraction"] for obj in map(json.loads, rows.splitlines())}
    if result != samples:
        raise SystemExit(f"Fraction formatting mismatch: {result}")
    print(f"PASS: {COUNT} numerator/denominator pairs, {len(samples)} display cases")


if __name__ == "__main__":
    main()
