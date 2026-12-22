#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Build the universal source ZIP with the shared verified file list."""
import argparse
from pathlib import Path
import runpy

IOS = Path(__file__).resolve().parent


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=IOS / "dist")
    args = parser.parse_args()
    package = runpy.run_path(str(IOS.parent / "package-source.py"))
    package["archive_sources"](args.output_dir, universal=True)
