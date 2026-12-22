#!/usr/bin/env python3
"""Build PhyxCalc neo for iPhone/iPad, or explicitly build a Mac Catalyst preview."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import argparse
import hashlib
import importlib.util
import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True

IOS = Path(__file__).resolve().parent
NATIVE = IOS.parent
REPO = NATIVE.parent
PROJECT = IOS / 'Project/PhyxCalc neo.xcodeproj'


def run(command, *, env=None, capture=False, **kwargs):
    return subprocess.run([str(x) for x in command], env=env, check=True, text=True,
                          stdout=subprocess.PIPE if capture else None,
                          stderr=subprocess.PIPE if capture else None, **kwargs)


def query(command, env):
    return run(command, env=env, capture=True).stdout.strip()


def verify_core():
    run([sys.executable, NATIVE / 'Engine/generate_core.py', '--check'])
    manifest = json.loads((NATIVE / 'Engine/Core/source-hashes.json').read_text())
    for name, expected in manifest.items():
        if hashlib.sha256((REPO / name).read_bytes()).hexdigest() != expected:
            raise RuntimeError('Rechenkern wurde verändert: ' + name)


def source_lists():
    spec = importlib.util.spec_from_file_location('phyx_ios_project', IOS / 'generate-project.py')
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module.swift_sources(), module.engine_sources()


def local_setting(name):
    path = IOS / 'BuildSettings/Local.xcconfig'
    if not path.exists():
        return None
    for line in path.read_text().splitlines():
        match = re.fullmatch(r'\s*' + re.escape(name) + r'\s*=\s*(.*?)\s*;?\s*', line)
        if match and not match.group(1).startswith('//'):
            value = match.group(1).split('//', 1)[0].strip().strip('"')
            return os.path.expandvars(os.path.expanduser(value))
    return None


def dependency_paths(args):
    boost = Path(args.boost_include or os.environ.get('BOOST_HEADER_ROOT') or os.environ.get('BOOST_INCLUDEPATH') or local_setting('BOOST_HEADER_ROOT') or '/opt/homebrew/opt/boost/include').expanduser().resolve()
    if not (boost / 'boost/multiprecision/cpp_bin_float.hpp').is_file():
        raise RuntimeError('Boost-Header fehlen. --boost-include /Pfad/zum/include verwenden oder BOOST_HEADER_ROOT in BuildSettings/Local.xcconfig setzen. Es werden keine Boost-Laufzeitbibliotheken benötigt.')
    icu_value = args.icu_include or os.environ.get('ICU_HEADER_ROOT') or local_setting('ICU_HEADER_ROOT')
    icu = Path(icu_value).expanduser().resolve() if icu_value else None
    if icu and not (icu / 'unicode/uregex.h').is_file():
        raise RuntimeError('ICU_HEADER_ROOT muss den Ordner unicode/ mit Apples ICU-C-Headern enthalten.')
    return boost, icu


def sdk_path(name, env):
    try:
        return Path(query(['xcrun', '--sdk', name, '--show-sdk-path'], env))
    except subprocess.CalledProcessError as error:
        detail = (error.stderr or error.stdout or '').strip()
        if error.returncode == 69 or re.search(r'licen[sc]e|first[ -]?(?:launch|run)', detail, re.IGNORECASE):
            raise RuntimeError(f'Xcode kann das SDK „{name}“ noch nicht bereitstellen (Exit {error.returncode}).\n'
                               + (detail + '\n' if detail else '')
                               + 'Xcode normal öffnen und die Lizenz sowie die Ersteinrichtung dort abschließen. '
                               'Dieser Preflight akzeptiert keine Lizenz und verändert die Xcode-Auswahl nicht.')
        selected = env.get('DEVELOPER_DIR') or query(['xcode-select', '-p'], env)
        raise RuntimeError(f'SDK „{name}“ fehlt. Ausgewählte Entwicklerwerkzeuge: {selected}\n'
                           'Für iPhone/iPad wird vollständiges Xcode mit iOS-Plattform benötigt. '
                           'In Xcode > Settings > Components die iOS-Plattform und einen Simulator installieren. '
                           'Danach --developer-dir /Applications/Xcode.app/Contents/Developer verwenden. '
                           'Nur Command Line Tools reichen dafür nicht. --host-preview erstellt ausschließlich eine lokale UIKit-Vorschau auf diesem Mac.')


def compiler_flags(sdk, target, boost, icu, *, catalyst=False):
    flags = ['-target', target, '-isysroot', str(sdk), '-std=c++17', '-I' + str(NATIVE / 'Engine'), '-I' + str(boost)]
    if icu:
        flags += ['-I' + str(icu)]
    if catalyst:
        flags += ['-F' + str(sdk / 'System/iOSSupport/System/Library/Frameworks')]
    return flags


def probe(sdk, target, boost, icu, env, *, catalyst=False):
    include = icu or sdk / 'usr/include'
    missing = [name for name in ('uchar.h', 'ustring.h', 'uregex.h') if not (include / 'unicode' / name).is_file()]
    if missing:
        raise RuntimeError('Benötigte ICU-C-Header fehlen: ' + ', '.join(missing) + '. --icu-include auf einen separaten Ordner mit Apples passenden unicode/-Headern setzen; nicht das gesamte macOS-SDK als iPhone-Includepfad verwenden. Keine Homebrew-ICU-Bibliothek einbinden.')
    compiler = query(['xcrun', '--find', 'clang++'], env)
    # Force the linker to resolve every ICU C entry point actually used by the
    # unchanged string/regex compatibility layer, not just regex construction.
    symbols = sorted(set(re.findall(r'\b(?:u|uregex)_[A-Za-z0-9_]+', '\n'.join(
        (NATIVE / 'Engine/Compat' / name).read_text() for name in ('string.hpp', 'regex.hpp')))))
    symbol_refs = ','.join('reinterpret_cast<void(*)()>(&' + name + ')' for name in symbols)
    source = '#import <Foundation/Foundation.h>\n#include "Compat/regex.hpp"\n#include "Core/NativeNumeric.h"\n' + \
        'int main(){ void (*volatile symbols[])()={' + symbol_refs + '}; QRegularExpression r("x"); return r.isValid() && symbols[0] ? 0 : 1; }\n'
    with tempfile.TemporaryDirectory(prefix='phyx-ios-probe-') as temp:
        path = Path(temp)
        (path / 'probe.mm').write_text(source)
        run([compiler, *compiler_flags(sdk, target, boost, icu, catalyst=catalyst), '-fobjc-arc', path / 'probe.mm', '-framework', 'Foundation', '-licucore', '-o', path / 'probe'], env=env)
    print('Compilerprobe bestanden: C++17, Boost, Foundation und System-ICU für ' + target, flush=True)


def host_preview(args, env, boost, icu):
    sdk = sdk_path('macosx', env)
    overlay = sdk / 'System/iOSSupport'
    if not (overlay / 'System/Library/Frameworks/UIKit.framework/Headers/UIKit.h').is_file():
        raise RuntimeError('Dieses macOS-SDK enthält kein Mac-Catalyst/UIKit-Overlay. Vollständiges Xcode installieren.')
    target = 'arm64-apple-ios26.0-macabi'
    probe(sdk, target, boost, icu, env, catalyst=True)
    if args.preflight:
        print('Mac-Catalyst-Vorschau möglich. Ein iPhone-/Simulator-SDK wurde damit nicht geprüft.')
        return
    app_sources, core_sources = source_lists()
    if not any(p.parent.name == 'App' and p.parent.parent == IOS for p in app_sources):
        raise RuntimeError('Unter native/iOS/App fehlen noch Swift-Appquellen.')
    build = (args.build_dir or IOS / 'build/host-preview').resolve()
    build.mkdir(parents=True, exist_ok=True)
    swift = query(['xcrun', '--find', 'swiftc'], env)
    swift_flags = ['-swift-version', '5', '-target', target, '-sdk', str(sdk), '-F', str(overlay / 'System/Library/Frameworks'), '-I', str(overlay / 'usr/lib/swift'), '-L', str(overlay / 'usr/lib/swift'), '-module-cache-path', str(build / 'swift-cache'), '-module-name', 'PhyxCalcNeoMobile', '-parse-as-library', '-D', 'PHYX_HOST_PREVIEW', '-import-objc-header', str(NATIVE / 'Engine/PhyxEngine.h')]
    if args.typecheck_only:
        run([swift, '-typecheck', *swift_flags, *app_sources], env=env)
        print('UIKit-/SwiftUI-Typecheck für Mac Catalyst bestanden; kein iPhone-Build.')
        return
    compiler = query(['xcrun', '--find', 'clang++'], env)
    flags = compiler_flags(sdk, target, boost, icu, catalyst=True) + ['-O2', '-DNDEBUG']
    object_dir = build / 'engine'
    object_dir.mkdir(exist_ok=True)
    headers = sorted((NATIVE / 'Engine').rglob('*.h')) + sorted((NATIVE / 'Engine').rglob('*.hpp')) + [REPO / 'phynumeric.h']
    header_digest = hashlib.sha256(b''.join(p.read_bytes() for p in headers)).hexdigest()
    def compile_one(source):
        obj = object_dir / (source.stem + '.o')
        signature_file = obj.with_suffix('.sha256')
        signature = hashlib.sha256(source.read_bytes() + header_digest.encode() + json.dumps(flags).encode()).hexdigest()
        if obj.exists() and signature_file.exists() and signature_file.read_text() == signature:
            return obj
        run([compiler, *flags, *(['-fobjc-arc'] if source.suffix == '.mm' else []), '-c', source, '-o', obj], env=env)
        signature_file.write_text(signature)
        return obj
    with ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
        objects = list(pool.map(compile_one, core_sources))
    archive = build / 'libPhyxNativeEngineCatalyst.a'
    run(['ar', 'rcs', archive, *objects], env=env)
    cli = build / 'native_engine_cli_catalyst'
    run([compiler, *flags, NATIVE / 'Engine/engine_cli.cpp', archive, '-framework', 'Foundation', '-licucore', '-o', cli], env=env)
    run(['codesign', '--force', '--sign', '-', cli], env=env)
    print('Catalyst-Kern für direkte Paritätsprüfungen: ' + str(cli), flush=True)
    output = (args.output_dir or IOS / 'dist').resolve()
    version = (IOS / 'version.txt').read_text().strip() if (IOS / 'version.txt').exists() else '2.2.0'
    bundle = output / f'PhyxCalc neo iOS Preview {version}.app'
    executable = bundle / 'Contents/MacOS/PhyxCalcNeoMobilePreview'
    executable.parent.mkdir(parents=True, exist_ok=True)
    run([swift, '-O', *swift_flags, *app_sources, archive, '-Xlinker', '-lc++', '-Xlinker', '-licucore', '-Xlinker', '-rpath', '-Xlinker', '/System/iOSSupport/System/Library/Frameworks', '-framework', 'Foundation', '-framework', 'UIKit', '-framework', 'SwiftUI', '-o', executable], env=env)
    resources = bundle / 'Contents/Resources'
    resources.mkdir(parents=True, exist_ok=True)
    shutil.copytree(REPO / 'licenses', resources / 'licenses', dirs_exist_ok=True)
    if (IOS / 'Resources').exists():
        shutil.copytree(IOS / 'Resources', resources / 'Resources', dirs_exist_ok=True)
    icon_plist = build / 'app-icon.plist'
    run([sys.executable, NATIVE / 'compile-app-icon.py', '--build-dir', build / 'app-icon',
         '--resources', resources, '--plist-output', icon_plist], env=env)
    shutil.copy2(IOS / 'PrivacyInfo.xcprivacy', resources / 'PrivacyInfo.xcprivacy')
    info = plistlib.loads((IOS / 'Info.plist').read_bytes())
    info.update({'CFBundleDisplayName': 'PhyxCalc neo iOS Preview', 'CFBundleName': 'PhyxCalc neo iOS Preview', 'CFBundleExecutable': executable.name, 'CFBundleIdentifier': 'org.phyxcalc.neo.mobile.preview', 'CFBundleShortVersionString': version, 'CFBundleVersion': version, 'CFBundleSupportedPlatforms': ['MacOSX'], 'LSMinimumSystemVersion': '26.0', 'CFBundleIconFile': 'AppIcon.icns', 'NSHighResolutionCapable': True, 'UIApplicationSupportsIndirectInputEvents': True, 'LSRequiresIPhoneOS': False})
    info.update(plistlib.loads(icon_plist.read_bytes()))
    (bundle / 'Contents/Info.plist').write_bytes(plistlib.dumps(info))
    dependencies = query(['otool', '-L', executable], env)
    for line in dependencies.splitlines()[1:]:
        name = line.strip().split(' (', 1)[0]
        if not name.startswith(('/System/', '/usr/lib/')) or re.search(r'Qt|Qwt|homebrew', name):
            raise RuntimeError('Unerwartete Vorschau-Laufzeitbibliothek: ' + name)
    run(['xattr', '-cr', bundle], env=env)
    run(['codesign', '--force', '--sign', '-', bundle], env=env)
    run(['codesign', '--verify', '--deep', '--strict', bundle], env=env)
    print(bundle)
    print('Echte UIKit-/SwiftUI-App als lokale Mac-Catalyst-Vorschau. Kein iPhone-/iPad-Paket und kein Simulator-Test.')


def available_test_simulator(devices):
    candidates = []
    for runtime, entries in devices.items():
        version = re.search(r'\.iOS-(\d+)(?:-(\d+))?(?:-(\d+))?$', runtime)
        if not version or int(version.group(1)) < 26:
            continue
        number = tuple(int(part or 0) for part in version.groups())
        for device in entries:
            if device.get('isAvailable') and device.get('name', '').startswith('iPhone'):
                candidates.append((number, device.get('name', ''), device))
    return max(candidates, key=lambda item: (item[0], item[1]))[2] if candidates else None


def ios_build(args, env, boost, icu):
    sdk = sdk_path(args.sdk, env)
    try:
        version = query(['xcodebuild', '-version'], env)
    except subprocess.CalledProcessError:
        raise RuntimeError('xcodebuild benötigt vollständiges Xcode. --developer-dir auf Xcode.app/Contents/Developer setzen.')
    sdk_version = query(['xcrun', '--sdk', args.sdk, '--show-sdk-version'], env)
    if int(sdk_version.split('.')[0]) < 26:
        raise RuntimeError('Für Liquid Glass wird mindestens das iOS-26-SDK benötigt.')
    print(version + '\nSDK: ' + sdk_version)
    target = 'arm64-apple-ios26.0' + ('-simulator' if args.sdk == 'iphonesimulator' else '')
    probe(sdk, target, boost, icu, env)
    if args.preflight:
        print('iOS-SDK und Kernabhängigkeiten sind bereit. App und Tests wurden noch nicht gebaut.')
        return
    if args.typecheck_only:
        raise RuntimeError('--typecheck-only wird nur zusammen mit --host-preview unterstützt. Für iOS xcodebuild verwenden.')
    run([sys.executable, IOS / 'generate-project.py'], env=env)
    build = (args.build_dir or IOS / 'build' / args.sdk).resolve()
    command = ['xcodebuild', '-project', str(PROJECT), '-scheme', 'PhyxCalc neo', '-configuration', args.configuration, '-sdk', args.sdk, '-derivedDataPath', str(build), 'BOOST_HEADER_ROOT=' + str(boost)]
    if icu:
        command += ['ICU_HEADER_ROOT=' + str(icu)]
    if args.team:
        command += ['DEVELOPMENT_TEAM=' + args.team]
    if args.bundle_id:
        command += ['PHYX_BUNDLE_IDENTIFIER=' + args.bundle_id]
    if args.sdk == 'iphonesimulator' or args.unsigned:
        command += ['CODE_SIGNING_ALLOWED=NO']
    if args.allow_provisioning_updates:
        command += ['-allowProvisioningUpdates']
    if args.action == 'test':
        # @testable imports must remain usable when explicitly testing Release.
        command += ['ENABLE_TESTABILITY=YES']
    destination = args.destination
    if not destination and args.action == 'test':
        if args.sdk != 'iphonesimulator':
            raise RuntimeError('Für Gerätetests --destination mit dem verbundenen iPhone oder iPad angeben.')
        devices = json.loads(query(['xcrun', 'simctl', 'list', 'devices', 'available', '--json'], env)).get('devices', {})
        device = available_test_simulator(devices)
        if not device:
            raise RuntimeError('Für Tests --destination angeben oder einen verfügbaren iPhone-Simulator mit iOS26 oder neuer in Xcode installieren.')
        destination = 'platform=iOS Simulator,id=' + device['udid']
        print('Testgerät: ' + device['name'])
    command += ['-destination', destination or ('generic/platform=iOS Simulator' if args.sdk == 'iphonesimulator' else 'generic/platform=iOS')]
    if args.action == 'archive':
        if args.sdk != 'iphoneos':
            raise RuntimeError('archive benötigt --sdk iphoneos.')
        command += ['-archivePath', str(build / 'PhyxCalc neo.xcarchive')]
    run(command + [args.action], env=env)


def developer_environment(args, initial=None, default_developer=Path('/Applications/Xcode.app/Contents/Developer')):
    env = dict(os.environ if initial is None else initial)
    if args.developer_dir:
        env['DEVELOPER_DIR'] = str(args.developer_dir.expanduser().resolve())
    elif not args.host_preview and not env.get('DEVELOPER_DIR') and default_developer.is_dir():
        # Select installed Xcode only inside this process tree. The user's
        # xcode-select setting and Catalyst/CLT workflow remain independent.
        env['DEVELOPER_DIR'] = str(default_developer)
    return env


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--sdk', choices=['iphonesimulator', 'iphoneos'], default='iphonesimulator')
    parser.add_argument('--action', choices=['build', 'test', 'archive'], default='build')
    parser.add_argument('--configuration', choices=['Debug', 'Release'], default='Debug')
    parser.add_argument('--developer-dir', type=Path)
    parser.add_argument('--boost-include', type=Path)
    parser.add_argument('--icu-include', type=Path)
    parser.add_argument('--build-dir', type=Path)
    parser.add_argument('--output-dir', type=Path)
    parser.add_argument('--destination')
    parser.add_argument('--team')
    parser.add_argument('--bundle-id')
    parser.add_argument('--unsigned', action='store_true')
    parser.add_argument('--allow-provisioning-updates', action='store_true')
    parser.add_argument('--preflight', action='store_true')
    parser.add_argument('--host-preview', action='store_true')
    parser.add_argument('--typecheck-only', action='store_true')
    parser.add_argument('--jobs', type=int, default=4)
    args = parser.parse_args()
    env = developer_environment(args)
    try:
        verify_core()
        boost, icu = dependency_paths(args)
        if args.host_preview:
            host_preview(args, env, boost, icu)
        else:
            ios_build(args, env, boost, icu)
    except (RuntimeError, subprocess.CalledProcessError, OSError) as error:
        print('Build nicht abgeschlossen:\n' + str(error), file=sys.stderr)
        return 2
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
