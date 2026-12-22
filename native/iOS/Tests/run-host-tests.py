#!/usr/bin/env python3
"""Run shared Foundation/Combine and original-core checks with macOS CLT.

This is a macOS host test, not a simulator/device or UIKit test. Pass the macOS
archive built by native/Engine/build_engine.py; no iOS SDK is required here.
"""
import argparse
from pathlib import Path
import subprocess


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine-library", type=Path, required=True)
    parser.add_argument("--build-dir", type=Path, required=True)
    parser.add_argument("--plot-checks", action="store_true", help="Also check SwiftUI plot projection and UTF-16 editor helpers on the macOS host")
    args = parser.parse_args()
    tests = Path(__file__).resolve().parent
    shared = tests.parent / "Shared"
    native = tests.parents[1]
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=True)
    sdk = subprocess.check_output(["xcrun", "--show-sdk-path"], text=True).strip()
    executable = build / "neo-model-host"
    extra_sources = []
    if args.plot_checks:
        extra_sources = ["-DNEO_PLOT_HOST_TEST", str(tests / "NeoPlotHost.swift"),
                         str(tests.parent / "UI/NeoEditor.swift"), str(tests.parent / "UI/NeoPlotView.swift")]
    subprocess.run([
        "xcrun", "swiftc", "-swift-version", "5", "-parse-as-library", "-DNEO_HOST_TEST",
        "-target", "arm64-apple-macosx26.0", "-sdk", sdk,
        "-module-cache-path", str(build / "swift-cache"),
        "-import-objc-header", str(native / "Engine/PhyxEngine.h"),
        str(shared / "NeoModel.swift"), str(shared / "NeoStore.swift"),
        str(tests / "NeoModelTests.swift"), str(tests / "NeoModelHost.swift"),
        *extra_sources,
        str(args.engine_library.resolve()), "-Xlinker", "-lc++", "-Xlinker", "-licucore",
        "-framework", "Foundation", "-framework", "Combine", "-o", str(executable),
    ], check=True)
    subprocess.run([str(executable), str(build)], check=True)


if __name__ == "__main__":
    main()
