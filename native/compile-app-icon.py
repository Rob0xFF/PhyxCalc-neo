#!/usr/bin/env python3
"""Compile the approved light/dark artwork into native macOS icon resources.

Icon Composer's document format is consumed by Apple's asset compiler. Keeping
both appearances in Assets.car lets Finder/Dock select them without launching
the app or changing any application/system appearance preferences.
"""
import argparse
import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess

NATIVE = Path(__file__).resolve().parent
ICON_NAME = 'PhyxCalcNeo'


def compile_icon(build, resources):
    build.mkdir(parents=True, exist_ok=True)
    resources.mkdir(parents=True, exist_ok=True)
    document = build / (ICON_NAME + '.icon')
    assets = document / 'Assets'
    assets.mkdir(parents=True, exist_ok=True)
    source = NATIVE / 'iOS/Assets.xcassets/AppIcon.appiconset'
    for original, destination in [('AppIcon-1024.png', 'Light.png'),
                                  ('AppIcon-dark-1024.png', 'Dark.png')]:
        shutil.copy2(source / original, assets / destination)
    # The artwork already contains its deliberately restrained material finish.
    # Do not add another glass/specular/translucency treatment to the image.
    specification = {
        'fill-specializations': [
            {'value': {'solid': 'srgb:0.95,0.95,0.95,1'}},
            {'appearance': 'dark', 'value': {'solid': 'srgb:0.075,0.09,0.12,1'}}
        ],
        'groups': [{
            'name': 'Artwork',
            'layers': [{
                'name': 'Calculator and sheet',
                'image-name-specializations': [
                    {'value': 'Light.png'},
                    {'appearance': 'dark', 'value': 'Dark.png'}
                ],
                'glass': False
            }],
            'specular': False,
            'shadow': {'kind': 'neutral', 'opacity': 0},
            'translucency': {'enabled': False, 'value': 0},
            'lighting': 'individual'
        }],
        'supported-platforms': {'squares': ['macOS']}
    }
    (document / 'icon.json').write_text(json.dumps(specification, indent=2) + '\n')
    env = dict(os.environ)
    developer = Path('/Applications/Xcode.app/Contents/Developer')
    if not env.get('DEVELOPER_DIR') and developer.is_dir():
        env['DEVELOPER_DIR'] = str(developer)
    try:
        subprocess.run(['xcrun', '--find', 'actool'], env=env, check=True,
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    except subprocess.CalledProcessError as error:
        raise RuntimeError('Native Hell-/Dunkel-Appicons benötigen vollständiges '
                           'Xcode 26 oder neuer mit actool. DEVELOPER_DIR auf '
                           'Xcode.app/Contents/Developer setzen.') from error
    compiled = build / 'compiled'
    compiled.mkdir(exist_ok=True)
    partial = build / 'app-icon.plist'
    subprocess.run(['xcrun', 'actool', '--compile', str(compiled),
                    '--platform', 'macosx', '--minimum-deployment-target', '26.0',
                    '--app-icon', ICON_NAME, '--output-partial-info-plist', str(partial),
                    '--output-format', 'human-readable-text', str(document)],
                   env=env, check=True)
    info = plistlib.loads(partial.read_bytes())
    if info.get('CFBundleIconName') != ICON_NAME:
        raise RuntimeError('Asset compiler did not emit the expected app icon.')
    for name in ['Assets.car', ICON_NAME + '.icns']:
        shutil.copy2(compiled / name, resources / name)
    # Preserve the established fallback filename for consumers of older bundles.
    shutil.copy2(compiled / (ICON_NAME + '.icns'), resources / 'PhyxCalc.icns')
    return info


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-dir', type=Path, required=True)
    parser.add_argument('--resources', type=Path, required=True)
    parser.add_argument('--plist-output', type=Path, required=True)
    args = parser.parse_args()
    info = compile_icon(args.build_dir.resolve(), args.resources.resolve())
    args.plist_output.write_bytes(plistlib.dumps(info))


if __name__ == '__main__':
    main()
