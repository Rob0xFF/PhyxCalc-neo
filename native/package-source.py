#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Build a verified source archive from a reviewed file list, also outside Git."""
import argparse
import hashlib
from pathlib import Path, PurePosixPath
import re
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = "native/source-files.txt"
REQUIRED = {
    MANIFEST, "README.md", "LICENSE", "NOTICE.md", "licenses/BSL-1.0.txt",
    "native/Engine/Core/source-hashes.json", "native/Engine/generate_core.py",
    "native/build-native.py", "native/iOS/build-ios.py", "native/iOS/Info.plist",
    "native/iOS/Project/PhyxCalc neo.xcodeproj/project.pbxproj",
    "native/iOS/BuildSettings/Local.xcconfig.example", "tests/numeric_cases.tsv",
    "native/Tests/delphi_probe.pas", "native/Tests/check.py", "native/Tests/fractions.py",
}
EXCLUDED = {".git", ".codex", ".agents", "xcuserdata", "local.xcconfig", ".ds_store",
            "build", "dist", "deriveddata", "archiv", "outputs", "work", "__pycache__"}
PRIVATE = {".mobileprovision", ".provisionprofile", ".p8", ".p12", ".pem", ".key",
           ".cer", ".xcuserstate", ".ipa", ".bundle", ".zip", ".log"}


def validate(names):
    if names != sorted(set(names)) or REQUIRED.difference(names):
        raise SystemExit(f"Unsorted, duplicate or missing files: {sorted(REQUIRED.difference(names))}")
    for name in names:
        rel = PurePosixPath(name)
        path = ROOT / rel
        if (not name or rel.is_absolute() or str(rel) != name or ".." in rel.parts
                or any(c in name for c in "\r\n\\:") or rel.suffix.lower() in PRIVATE
                or any(p.lower() in EXCLUDED or p.lower().startswith((".env", "._"))
                       for p in rel.parts)
                or path.resolve() != path or not path.is_file()):
            raise SystemExit(f"Refusing non-source file: {name}")


def tracked():
    if not (ROOT / ".git").exists():
        raise SystemExit("Refreshing the list requires the project Git repository.")
    raw = subprocess.check_output(["git", "-C", ROOT, "ls-files", "-z", "--cached"])
    return sorted(set(raw.decode().split("\0")[:-1]) | {MANIFEST})


def source_files(refresh=False):
    manifest = ROOT / MANIFEST
    if manifest.is_symlink():
        raise SystemExit("Invalid manifest path")
    if refresh:
        names = tracked()
        if not manifest.exists():
            manifest.touch()
        validate(names)
        manifest.write_text("\n".join(names) + "\n", encoding="utf-8")
    names = manifest.read_text(encoding="utf-8").splitlines()
    validate(names)
    if (ROOT / ".git").exists() and tracked() != names:
        raise SystemExit("Git file list changed. Review staged paths, then run with --refresh.")
    return names


def archive_sources(output, universal=False):
    names = source_files()
    version = (ROOT / "native/version.txt").read_text().strip()
    if not re.fullmatch(r"\d+\.\d+\.\d+", version) or version != (ROOT / "native/iOS/version.txt").read_text().strip():
        raise SystemExit("Invalid or inconsistent version numbers")
    stem = "PhyxCalc-neo-" + ("Universal-" if universal else "") + version
    prefix = stem + ("/" if universal else "-source/")
    output.mkdir(parents=True, exist_ok=True)
    archive = output / (stem + "-Quellcode.zip")
    with tempfile.TemporaryDirectory(dir=output) as temp:
        candidate = Path(temp) / archive.name
        with zipfile.ZipFile(candidate, "w") as package:
            for name in names:
                path = ROOT / name
                entry = zipfile.ZipInfo(prefix + name, (1980, 1, 1, 0, 0, 0))
                entry.create_system = 3
                entry.external_attr = (0o100755 if path.stat().st_mode & 0o111 else 0o100644) << 16
                package.writestr(entry, path.read_bytes(), zipfile.ZIP_DEFLATED, 9)
        with zipfile.ZipFile(candidate) as package:
            if package.namelist() != [prefix + name for name in names] or package.testzip():
                raise SystemExit("Invalid source archive")
            for name in names:
                if package.read(prefix + name) != (ROOT / name).read_bytes():
                    raise SystemExit(f"Source changed while packaging: {name}")
        candidate.replace(archive)
    print(f"Source archive: {len(names)} files, byte-identical to source tree")
    print(f"SHA256 {hashlib.sha256(archive.read_bytes()).hexdigest()}  {archive.name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=ROOT / "native/dist")
    actions = parser.add_mutually_exclusive_group()
    actions.add_argument("--refresh", action="store_true", help="update list from the reviewed Git index")
    actions.add_argument("--check", action="store_true", help="validate paths without packaging")
    args = parser.parse_args()
    if args.check or args.refresh:
        print(f"Verified {len(source_files(args.refresh))} source paths")
    else:
        archive_sources(args.output_dir)


if __name__ == "__main__":
    main()
