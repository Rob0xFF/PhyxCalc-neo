#!/usr/bin/env python3
"""Build and package the native AppKit app using Apple's Xcode tools, without Qt."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess

parser = argparse.ArgumentParser()
parser.add_argument('--build-dir', type=Path)
parser.add_argument('--output-dir', type=Path)
parser.add_argument('--skip-engine', action='store_true')
args = parser.parse_args()
native = Path(__file__).resolve().parent
root = native.parent
build = (args.build_dir or native / 'build').resolve()
output = (args.output_dir or native / 'dist').resolve()
build.mkdir(parents=True, exist_ok=True)
output.mkdir(parents=True, exist_ok=True)
version = (native / 'version.txt').read_text().strip()
if not re.fullmatch(r'\d+\.\d+\.\d+', version):
    raise SystemExit('Invalid native version')
subprocess.run(['python3', str(native / 'Engine/generate_core.py'), '--check'], check=True)

# A stale mechanical port must never be silently built against newer math code.
manifest = json.loads((native / 'Engine/Core/source-hashes.json').read_text())
for name, digest in manifest.items():
    if hashlib.sha256((root / name).read_bytes()).hexdigest() != digest:
        raise SystemExit(f'Core source changed: {name}. Regenerate and rerun differential parity first.')
if not args.skip_engine:
    subprocess.run(['python3', str(native / 'Engine/build_engine.py'), str(build / 'engine')], check=True)
sdk = subprocess.check_output(['xcrun', '--show-sdk-path'], text=True).strip()
executable = build / 'PhyxCalcNeo'
subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-O', '-sdk', sdk,
                '-target', 'arm64-apple-macosx26.0', '-module-cache-path', str(build / 'swift-cache'),
                '-import-objc-header', str(native / 'Engine/PhyxEngine.h'),
                *[str(p) for p in sorted((native / 'App').glob('*.swift'))],
                str(build / 'engine/libPhyxNativeEngine.a'), '-Xlinker', '-lc++',
                '-Xlinker', '-licucore', '-framework', 'Foundation', '-framework', 'AppKit',
                '-framework', 'WebKit', '-o', str(executable)], check=True)
bundle = output / f'PhyxCalc neo {version}.app'
contents = bundle / 'Contents'
resources = contents / 'Resources'
(contents / 'MacOS').mkdir(parents=True, exist_ok=True)
resources.mkdir(parents=True, exist_ok=True)
shutil.copy2(executable, contents / 'MacOS/PhyxCalcNeo')
(resources / 'doc').mkdir(exist_ok=True)
for language in ['de', 'en']:
    shutil.copy2(native / 'Resources' / f'doc_{language}.html', resources / 'doc' / f'doc_{language}.html')
(resources / 'licenses').mkdir(exist_ok=True)
for name in ['GPL-3.0.txt', 'BSL-1.0.txt']:
    shutil.copy2(root / 'licenses' / name, resources / 'licenses' / name)
icon_plist = build / 'app-icon.plist'
subprocess.run(['python3', str(native / 'compile-app-icon.py'),
                '--build-dir', str(build / 'app-icon'), '--resources', str(resources),
                '--plist-output', str(icon_plist)], check=True)
shutil.copy2(native / 'Engine/Core/source-hashes.json', resources / 'source-hashes.json')
for language in ['de', 'en']:
    (resources / (language + '.lproj')).mkdir(exist_ok=True)
plist = {
    'CFBundleName': 'PhyxCalc neo', 'CFBundleDisplayName': 'PhyxCalc neo',
    'CFBundleExecutable': 'PhyxCalcNeo', 'CFBundleIdentifier': 'org.phyxcalc.native',
    'CFBundlePackageType': 'APPL', 'CFBundleIconFile': 'PhyxCalc',
    'CFBundleShortVersionString': version, 'CFBundleVersion': version,
    'CFBundleDevelopmentRegion': 'de', 'CFBundleLocalizations': ['de', 'en'],
    'LSMinimumSystemVersion': '26.0', 'NSHighResolutionCapable': True,
    'NSPrincipalClass': 'NSApplication', 'NSSupportsAutomaticTermination': False,
    'CFBundleDocumentTypes': [{
        'CFBundleTypeName': 'PhyxCalc Document', 'CFBundleTypeRole': 'Editor',
        'LSHandlerRank': 'Alternate', 'LSItemContentTypes': ['public.plain-text'],
        'CFBundleTypeExtensions': ['txt'], 'NSDocumentClass': 'NSDocument'
    }],
    'NSHumanReadableCopyright': 'PhyxCalc neo – GNU GPL 3 or later'
}
plist.update(plistlib.loads(icon_plist.read_bytes()))
(contents / 'Info.plist').write_bytes(plistlib.dumps(plist))
links = subprocess.check_output(['otool', '-L', str(contents / 'MacOS/PhyxCalcNeo')], text=True)
for line in links.splitlines()[1:]:
    dependency = line.strip().split(' (')[0]
    if not dependency.startswith(('/System/Library/', '/usr/lib/')):
        raise SystemExit(f'Non-system runtime dependency: {dependency}')
    if re.search(r'Qt|Qwt|homebrew', dependency):
        raise SystemExit(f'Forbidden runtime dependency: {dependency}')
subprocess.run(['xattr', '-cr', str(bundle)], check=True)
subprocess.run(['codesign', '--force', '--sign', '-', str(bundle)], check=True)
subprocess.run(['codesign', '--verify', '--deep', '--strict', str(bundle)], check=True)
environment = dict(os.environ, PHYX_NATIVE_DATA_DIR=str(build / 'smoke-preferences'))
subprocess.run([str(contents / 'MacOS/PhyxCalcNeo'), '--smoke-test'], env=environment, check=True)
archive = output / f'PhyxCalc-neo-macOS-{version}.zip'
subprocess.run(['ditto', '-c', '-k', '--sequesterRsrc', '--keepParent', str(bundle), str(archive)], check=True)
print(bundle)
print(f'SHA256 {hashlib.sha256(archive.read_bytes()).hexdigest()}  {archive.name}')
subprocess.run(['python3', str(native / 'package-source.py'), '--output-dir', str(output)], check=True)
