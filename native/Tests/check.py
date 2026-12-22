#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Build a native calculator and run the standalone checks on macOS."""
import argparse
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]


def run(script, *args):
    print(f"\n--- {script} ---", flush=True)
    subprocess.run([sys.executable, "-B", ROOT / script, *args], cwd=ROOT, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-dir", type=Path, default=ROOT / "native/build/check")
    parser.add_argument("--pascal-probe", type=Path, help="optional PhyxCalc 2.5.3 reference executable")
    parser.add_argument("--previous", type=Path, help="optional earlier libPhyxNativeEngine.a")
    args = parser.parse_args()
    engine = args.build_dir.resolve()
    cli = engine / "native_engine_cli"
    run("native/Engine/generate_core.py", "--check")
    run("native/iOS/generate-project.py", "--check")
    run("native/Engine/build_engine.py", engine)
    for suite in ("regression", "numeric_regression", "decimal_regression",
                  "numeric_edge_regression", "radix_regression", "unit_properties"):
        run("tests/" + suite + ".py", cli)
    run("native/Tests/delphi_syntax.py", cli)
    previous = ["--previous", args.previous.resolve()] if args.previous else []
    run("native/Tests/fractions.py", engine, *previous)
    if args.pascal_probe:
        run("native/Tests/compare_pascal.py", cli, args.pascal_probe.resolve())
    print("\nAll selected checks passed.")


if __name__ == "__main__":
    main()
