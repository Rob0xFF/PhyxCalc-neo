#!/usr/bin/env python3
"""Snapshot/check calculator source identity during changes to the native GUI.

Reads production files only. The snapshot is an explicit external test artifact;
capture refuses to overwrite an existing baseline.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess


ROOT = Path(__file__).resolve().parents[2]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def sources():
    manifest_path = ROOT / "native/Engine/Core/source-hashes.json"
    manifest = json.loads(manifest_path.read_text())
    for name, expected in manifest.items():
        if digest(ROOT / name) != expected:
            raise SystemExit(f"Original-source hash mismatch: {name}")
    subprocess.run(["python3", str(ROOT / "native/Engine/generate_core.py"), "--check"], check=True)
    paths = {ROOT / name for name in manifest}
    paths.add(manifest_path)
    paths.update(path for path in (ROOT / "native/Engine").rglob("*")
                 if path.is_file() and path.suffix in {".cpp", ".h", ".hpp", ".mm"})
    return {str(path.relative_to(ROOT)): digest(path) for path in sorted(paths)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operation", choices=["capture", "check"])
    parser.add_argument("baseline", type=Path)
    parser.add_argument("--engine-library", type=Path)
    parser.add_argument("--engine-cli", type=Path)
    args = parser.parse_args()
    current = {"sources": sources(), "binaries": {}}
    for name, path in (("engine-library", args.engine_library), ("engine-cli", args.engine_cli)):
        if path:
            current["binaries"][name] = {"path": str(path.resolve()), "sha256": digest(path)}
    if args.operation == "capture":
        args.baseline.parent.mkdir(parents=True, exist_ok=True)
        with args.baseline.open("x") as stream:
            json.dump(current, stream, indent=2, sort_keys=True)
            stream.write("\n")
        print(f"Captured {len(current['sources'])} source files and {len(current['binaries'])} binaries.")
        return
    baseline = json.loads(args.baseline.read_text())
    before, after = baseline["sources"], current["sources"]
    differences = [name for name in sorted(set(before) | set(after)) if before.get(name) != after.get(name)]
    for name, item in baseline["binaries"].items():
        path = Path(current["binaries"].get(name, item)["path"])
        if not path.is_file() or digest(path) != item["sha256"]:
            differences.append(f"{name}: {path}")
    if differences:
        raise SystemExit("Calculator identity changed:\n" + "\n".join(differences))
    print(f"Unchanged calculator: {len(before)} source files and {len(baseline['binaries'])} binaries; SHA-256 exact.")


if __name__ == "__main__":
    main()
