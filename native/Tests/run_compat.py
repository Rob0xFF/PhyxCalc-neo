#!/usr/bin/env python3
"""Build test-only Qt and native probes; compare UTF-16/Unicode/container APIs."""
import argparse
from pathlib import Path
import subprocess


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-dir", type=Path, required=True)
    parser.add_argument("--qt-prefix", type=Path, default=Path("/opt/homebrew/opt/qt@5"))
    args = parser.parse_args()
    output = args.build_dir.resolve()
    output.mkdir(parents=True, exist_ok=True)
    total = 0
    for name in ("strings", "containers"):
        source = Path(__file__).with_name(f"compat_{name}.cpp").resolve()
        results = []
        for native in (False, True):
            destination = output / (name + ("-native" if native else "-reference"))
            command = ["xcrun", "clang++", "-std=c++17", "-O2", str(source), "-o", str(destination)]
            if native:
                command += ["-licucore"]
                if name == "containers":
                    command += ["-DNATIVE_CONTAINERS"]
            else:
                command += ["-F" + str(args.qt_prefix / "lib"), "-framework", "QtCore",
                            "-I" + str(args.qt_prefix / "lib/QtCore.framework/Headers")]
                if name == "strings":
                    command += ["-DQT_ORACLE"]
            subprocess.run(command, check=True)
            process = subprocess.run([str(destination)], capture_output=True, check=True)
            results.append(process.stdout.splitlines())
            destination.with_suffix(".txt").write_bytes(process.stdout)
        if len(results[0]) != len(results[1]):
            raise AssertionError(f"{name}: reference/native row counts differ")
        differences = [(i, a, b) for i, (a, b) in enumerate(zip(*results)) if a != b]
        if differences:
            raise AssertionError(f"{name}: {len(differences)} differences; first: {differences[:5]}")
        print(f"{name}: {len(results[0])} exact comparison rows; 0 differences")
        total += len(results[0])
    print(f"Compatibility total: {total} exact comparison rows; 0 differences")


if __name__ == "__main__":
    main()
