#!/usr/bin/env python3
"""Verify a native release's version, resources, source provenance and linkage."""
import argparse
import hashlib
import json
from pathlib import Path
import plistlib
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[2]


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def audit(bundle, archive=None):
    bundle = bundle.resolve()
    contents = bundle / "Contents"
    plist = plistlib.loads((contents / "Info.plist").read_bytes())
    version = (ROOT / "native/version.txt").read_text().strip()
    require(plist.get("CFBundleShortVersionString") == version, "App marketing version differs from native/version.txt")
    require(plist.get("CFBundleVersion") == version, "App build version differs from native/version.txt")
    require(plist.get("CFBundleDisplayName") == "PhyxCalc neo" and plist.get("CFBundleName") == "PhyxCalc neo", "Native app branding differs")
    executable = contents / "MacOS" / plist["CFBundleExecutable"]
    require(executable.is_file(), "Bundle executable is missing")
    resources = contents / "Resources"
    for relative in ("PhyxCalc.icns", "licenses/GPL-3.0.txt", "licenses/BSL-1.0.txt",
                     "doc/doc_de.html", "doc/doc_en.html", "source-hashes.json"):
        path = resources / relative
        require(path.is_file() and path.stat().st_size > 0, f"Missing/empty native resource: {relative}")
    for language in ("de", "en"):
        require((resources / f"{language}.lproj").is_dir(), f"Missing language bundle: {language}")
    require(plist.get("CFBundleIconName") == "PhyxCalcNeo", "Appearance-aware app icon is not configured")
    require((resources / (plist["CFBundleIconFile"] + ".icns")).is_file(), "App icon fallback is missing")
    require((resources / "Assets.car").is_file(), "App icon asset catalog is missing")
    icon_assets = json.loads(subprocess.check_output(
        ["/usr/bin/assetutil", "--info", str(resources / "Assets.car")], text=True))
    icon_appearances = {entry.get("Appearance") for entry in icon_assets
                       if entry.get("AssetType") == "IconImageStack" and entry.get("Name") == "PhyxCalcNeo"}
    require({"NSAppearanceNameAqua", "NSAppearanceNameDarkAqua"} <= icon_appearances,
            "Compiled light/dark app icon variants are missing")
    icon_images = {entry.get("Name"): entry.get("SHA1Digest") for entry in icon_assets
                   if entry.get("AssetType") == "Image"}
    light_icon = icon_images.get("PhyxCalcNeo_Assets/Light")
    dark_icon = icon_images.get("PhyxCalcNeo_Assets/Dark")
    require(light_icon and dark_icon and light_icon != dark_icon,
            "Compiled dark icon does not contain distinct dark artwork")
    manifest = json.loads((ROOT / "native/Engine/Core/source-hashes.json").read_text())
    packaged_manifest = json.loads((resources / "source-hashes.json").read_text())
    require(manifest == packaged_manifest, "Packaged engine provenance differs from current engine")
    for relative, digest in manifest.items():
        require(hashlib.sha256((ROOT / relative).read_bytes()).hexdigest() == digest,
                f"Engine source changed since native generation: {relative}")
    subprocess.run(["python3", str(ROOT / "native/Engine/generate_core.py"), "--check"], check=True)
    binaries = []
    for path in contents.rglob("*"):
        if not path.is_file() or path.is_symlink():
            continue
        with path.open("rb") as stream:
            magic = stream.read(4)
        if magic not in (b"\xcf\xfa\xed\xfe", b"\xce\xfa\xed\xfe", b"\xca\xfe\xba\xbe", b"\xca\xfe\xba\xbf"):
            continue
        binaries.append(path)
        linked = subprocess.check_output(["otool", "-L", str(path)], text=True)
        for line in linked.splitlines()[1:]:
            dependency = line.strip().split(" (compatibility", 1)[0]
            require("Qt" not in dependency and "qwt" not in dependency.lower(), f"Qt/Qwt dependency: {dependency}")
            require(dependency.startswith(("/System/Library/", "/usr/lib/")),
                    f"Dependency is not supplied by macOS: {dependency}")
    require(executable in binaries, "Executable is not a recognized Mach-O binary")
    subprocess.run(["codesign", "--verify", "--deep", "--strict", str(bundle)], check=True)
    print(f"Native app {version}: {len(binaries)} Mach-O binaries, only macOS system dependencies")
    print(f"Source provenance: {len(manifest)} unchanged source/resource hashes; generated code matches")
    print("Required resources, both language bundles and ad-hoc signature verified")
    if archive:
        with zipfile.ZipFile(archive) as package:
            require(package.testzip() is None, "ZIP integrity error")
            for path in bundle.rglob("*"):
                if not path.is_file() or path.is_symlink():
                    continue
                member = str(path.relative_to(bundle.parent))
                require(package.read(member) == path.read_bytes(), f"ZIP differs from verified app: {member}")
        print("ZIP content matches verified app")
        print("SHA-256:", hashlib.sha256(Path(archive).read_bytes()).hexdigest())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("--zip", type=Path)
    args = parser.parse_args()
    audit(args.bundle, args.zip)


if __name__ == "__main__":
    main()
