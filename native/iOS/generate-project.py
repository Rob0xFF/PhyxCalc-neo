#!/usr/bin/env python3
"""Generate the real iPhone/iPad Xcode project using only Python's stdlib."""
from pathlib import Path
import argparse
import hashlib
import json
import plistlib
import re
import sys
import xml.etree.ElementTree as ET

IOS = Path(__file__).resolve().parent
NATIVE = IOS.parent
REPO = NATIVE.parent
PROJECT = IOS / 'Project' / 'PhyxCalc neo.xcodeproj'
NAME = 'PhyxCalc neo'
MODULE = 'PhyxCalcNeoMobile'


def identifier(value):
    return hashlib.sha256(value.encode()).hexdigest()[:24].upper()


def quoted(value):
    return '"' + str(value).replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n') + '"'


def openstep(value, depth=0):
    indent = '\t' * depth
    if isinstance(value, dict):
        return '{\n' + ''.join(indent + '\t' + quoted(k) + ' = ' + openstep(v, depth + 1) + ';\n' for k, v in value.items()) + indent + '}'
    if isinstance(value, list):
        return '(\n' + ''.join(indent + '\t' + openstep(v, depth + 1) + ',\n' for v in value) + indent + ')'
    return quoted(value)


def swift_sources():
    return sorted(p for folder in ('App', 'UI', 'Shared') for p in (IOS / folder).glob('*.swift')) + [NATIVE / 'App/NativeLatexFormatter.swift']


def engine_sources():
    engine = NATIVE / 'Engine'
    return sorted((engine / 'Core').glob('*.cpp')) + sorted((engine / 'Compat').glob('*.cpp')) + sorted((engine / 'Compat').glob('*.mm')) + [engine / 'PhyxEngine.cpp']


def generate():
    version_file = IOS / 'version.txt'
    version = version_file.read_text().strip() if version_file.exists() else '2.2.0'
    if not re.fullmatch(r'\d+\.\d+\.\d+', version):
        raise ValueError('native/iOS/version.txt muss eine Version wie 2.2.0 enthalten.')
    objects = {}
    def obj(key, isa, **fields):
        ref = identifier(key)
        if ref in objects:
            raise ValueError('Duplicate project object: ' + key)
        objects[ref] = {'isa': isa, **fields}
        return ref
    def file(path, kind=None):
        path = Path(path)
        relative = __import__('os').path.relpath(path, IOS / 'Project')
        kinds = {'.swift': 'sourcecode.swift', '.cpp': 'sourcecode.cpp.cpp', '.mm': 'sourcecode.cpp.objcpp', '.h': 'sourcecode.c.h', '.xcconfig': 'text.xcconfig', '.plist': 'text.plist.xml', '.xcassets': 'folder.assetcatalog', '.xcprivacy': 'text.xml'}
        return obj('file:' + relative, 'PBXFileReference', lastKnownFileType=kind or kinds.get(path.suffix, 'text'), name=path.name, path=relative, sourceTree='SOURCE_ROOT')
    def build(ref, purpose):
        return obj('build:' + purpose + ':' + ref, 'PBXBuildFile', fileRef=ref)
    source_files = [file(p) for p in swift_sources() + engine_sources()]
    tests = sorted((IOS / 'Tests').glob('*Tests.swift'))
    test_files = [file(p) for p in tests]
    ui_tests = sorted((IOS / 'UITests').glob('*UITests.swift'))
    ui_test_files = [file(p) for p in ui_tests]
    header_files = [file(NATIVE / 'Engine/PhyxEngine.h'), file(REPO / 'phynumeric.h')]
    resources = [file(IOS / 'Assets.xcassets'), file(IOS / 'PrivacyInfo.xcprivacy'), file(REPO / 'licenses', 'folder')]
    if (IOS / 'Resources').exists():
        resources.append(file(IOS / 'Resources', 'folder'))
    metadata = [file(IOS / 'Info.plist')]
    base = file(IOS / 'BuildSettings/Base.xcconfig')
    debug = file(IOS / 'BuildSettings/Debug.xcconfig')
    release = file(IOS / 'BuildSettings/Release.xcconfig')
    metadata += [base, debug, release, file(IOS / 'BuildSettings/Local.xcconfig.example'), file(IOS / 'BuildSettings/Version.xcconfig')]
    product = obj('app-product', 'PBXFileReference', explicitFileType='wrapper.application', includeInIndex='0', path=NAME + '.app', sourceTree='BUILT_PRODUCTS_DIR')
    test_product = obj('test-product', 'PBXFileReference', explicitFileType='wrapper.cfbundle', includeInIndex='0', path='PhyxCalcNeoTests.xctest', sourceTree='BUILT_PRODUCTS_DIR')
    ui_test_product = obj('ui-test-product', 'PBXFileReference', explicitFileType='wrapper.cfbundle', includeInIndex='0', path='PhyxCalcNeoUITests.xctest', sourceTree='BUILT_PRODUCTS_DIR')
    products = obj('products', 'PBXGroup', children=[product, test_product, ui_test_product], name='Products', sourceTree='<group>')
    source_group = obj('sources', 'PBXGroup', children=source_files + header_files, name='App and shared engine', sourceTree='<group>')
    test_group = obj('tests', 'PBXGroup', children=test_files, name='Tests', sourceTree='<group>')
    ui_test_group = obj('ui-tests', 'PBXGroup', children=ui_test_files, name='UI Tests', sourceTree='<group>')
    resource_group = obj('resources', 'PBXGroup', children=resources + metadata, name='Resources and build settings', sourceTree='<group>')
    main_group = obj('main', 'PBXGroup', children=[source_group, test_group, ui_test_group, resource_group, products], sourceTree='<group>')
    app_sources = obj('app-sources', 'PBXSourcesBuildPhase', buildActionMask='2147483647', files=[build(ref, 'source') for ref in source_files], runOnlyForDeploymentPostprocessing='0')
    test_sources = obj('test-sources', 'PBXSourcesBuildPhase', buildActionMask='2147483647', files=[build(ref, 'test') for ref in test_files], runOnlyForDeploymentPostprocessing='0')
    ui_test_sources = obj('ui-test-sources', 'PBXSourcesBuildPhase', buildActionMask='2147483647', files=[build(ref, 'ui-test') for ref in ui_test_files], runOnlyForDeploymentPostprocessing='0')
    app_resources = obj('app-resources', 'PBXResourcesBuildPhase', buildActionMask='2147483647', files=[build(ref, 'resource') for ref in resources], runOnlyForDeploymentPostprocessing='0')
    framework_files = []
    for name, path in [('Foundation.framework', 'System/Library/Frameworks/Foundation.framework'), ('libicucore.tbd', 'usr/lib/libicucore.tbd')]:
        ref = obj('framework-file:' + name, 'PBXFileReference', lastKnownFileType='wrapper.framework' if name.endswith('.framework') else 'sourcecode.text-based-dylib-definition', name=name, path=path, sourceTree='SDKROOT')
        framework_files.append(build(ref, 'framework'))
        objects[resource_group]['children'].append(ref)
    frameworks = obj('app-frameworks', 'PBXFrameworksBuildPhase', buildActionMask='2147483647', files=framework_files, runOnlyForDeploymentPostprocessing='0')
    test_frameworks = obj('test-frameworks', 'PBXFrameworksBuildPhase', buildActionMask='2147483647', files=[], runOnlyForDeploymentPostprocessing='0')
    ui_test_frameworks = obj('ui-test-frameworks', 'PBXFrameworksBuildPhase', buildActionMask='2147483647', files=[], runOnlyForDeploymentPostprocessing='0')
    verification = obj('verify-engine', 'PBXShellScriptBuildPhase', name='Verify unchanged calculator sources', buildActionMask='2147483647', files=[], inputPaths=[], outputPaths=[], runOnlyForDeploymentPostprocessing='0', alwaysOutOfDate='1', shellPath='/bin/sh', shellScript='set -eu\n/usr/bin/python3 "${SRCROOT}/../../Engine/generate_core.py" --check\n')
    def configurations(name, settings):
        refs = []
        for config, config_ref in [('Debug', debug), ('Release', release)]:
            refs.append(obj(name + '-config-' + config, 'XCBuildConfiguration', baseConfigurationReference=config_ref, buildSettings=settings, name=config))
        return obj(name + '-configs', 'XCConfigurationList', buildConfigurations=refs, defaultConfigurationIsVisible='0', defaultConfigurationName='Release')
    project_configs = configurations('project', {})
    app_settings = {'PRODUCT_NAME': NAME, 'PRODUCT_MODULE_NAME': MODULE, 'PRODUCT_BUNDLE_IDENTIFIER': '$(PHYX_BUNDLE_IDENTIFIER)', 'INFOPLIST_FILE': '$(SRCROOT)/../Info.plist', 'GENERATE_INFOPLIST_FILE': 'NO', 'ASSETCATALOG_COMPILER_APPICON_NAME': 'AppIcon', 'SWIFT_OBJC_BRIDGING_HEADER': '$(SRCROOT)/../../Engine/PhyxEngine.h', 'LD_RUNPATH_SEARCH_PATHS': ['$(inherited)', '@executable_path/Frameworks'], 'ENABLE_USER_SCRIPT_SANDBOXING': 'NO'}
    app_configs = configurations('app', app_settings)
    app_target = obj('app-target', 'PBXNativeTarget', buildConfigurationList=app_configs, buildPhases=[verification, app_sources, frameworks, app_resources], buildRules=[], dependencies=[], name=NAME, productName=NAME, productReference=product, productType='com.apple.product-type.application')
    project_ref = identifier('project')
    proxy = obj('app-proxy', 'PBXContainerItemProxy', containerPortal=project_ref, proxyType='1', remoteGlobalIDString=app_target, remoteInfo=NAME)
    dependency = obj('test-dependency', 'PBXTargetDependency', target=app_target, targetProxy=proxy)
    test_settings = {'PRODUCT_NAME': 'PhyxCalcNeoTests', 'PRODUCT_MODULE_NAME': 'PhyxCalcNeoTests', 'PRODUCT_BUNDLE_IDENTIFIER': '$(PHYX_BUNDLE_IDENTIFIER).tests', 'GENERATE_INFOPLIST_FILE': 'YES', 'ASSETCATALOG_COMPILER_APPICON_NAME': '', 'SWIFT_OBJC_BRIDGING_HEADER': '$(SRCROOT)/../../Engine/PhyxEngine.h', 'BUNDLE_LOADER': '$(TEST_HOST)', 'TEST_HOST[sdk=iphone*]': '$(BUILT_PRODUCTS_DIR)/PhyxCalc neo.app/PhyxCalc neo', 'TEST_HOST[sdk=macosx*]': '$(BUILT_PRODUCTS_DIR)/PhyxCalc neo.app/Contents/MacOS/PhyxCalc neo', 'TEST_TARGET_NAME': NAME, 'ENABLE_TESTING_SEARCH_PATHS': 'YES', 'LD_RUNPATH_SEARCH_PATHS': ['$(inherited)', '@executable_path/Frameworks', '@loader_path/Frameworks']}
    test_configs = configurations('tests', test_settings)
    test_target = obj('test-target', 'PBXNativeTarget', buildConfigurationList=test_configs, buildPhases=[test_sources, test_frameworks], buildRules=[], dependencies=[dependency], name='PhyxCalcNeoTests', productName='PhyxCalcNeoTests', productReference=test_product, productType='com.apple.product-type.bundle.unit-test')
    ui_proxy = obj('ui-app-proxy', 'PBXContainerItemProxy', containerPortal=project_ref, proxyType='1', remoteGlobalIDString=app_target, remoteInfo=NAME)
    ui_dependency = obj('ui-test-dependency', 'PBXTargetDependency', target=app_target, targetProxy=ui_proxy)
    # UI tests run in Xcode's separate runner and drive the application through
    # accessibility. They neither load its executable nor import the C bridge.
    ui_test_settings = {'PRODUCT_NAME': 'PhyxCalcNeoUITests', 'PRODUCT_MODULE_NAME': 'PhyxCalcNeoUITests', 'PRODUCT_BUNDLE_IDENTIFIER': '$(PHYX_BUNDLE_IDENTIFIER).uitests', 'GENERATE_INFOPLIST_FILE': 'YES', 'ASSETCATALOG_COMPILER_APPICON_NAME': '', 'TEST_TARGET_NAME': NAME, 'ENABLE_TESTING_SEARCH_PATHS': 'YES', 'LD_RUNPATH_SEARCH_PATHS': ['$(inherited)', '@executable_path/Frameworks', '@loader_path/Frameworks']}
    ui_test_configs = configurations('ui-tests', ui_test_settings)
    ui_test_target = obj('ui-test-target', 'PBXNativeTarget', buildConfigurationList=ui_test_configs, buildPhases=[ui_test_sources, ui_test_frameworks], buildRules=[], dependencies=[ui_dependency], name='PhyxCalcNeoUITests', productName='PhyxCalcNeoUITests', productReference=ui_test_product, productType='com.apple.product-type.bundle.ui-testing')
    obj('project', 'PBXProject', attributes={'BuildIndependentTargetsInParallel': 'YES', 'LastUpgradeCheck': '2600', 'TargetAttributes': {app_target: {'CreatedOnToolsVersion': '26.0', 'ProvisioningStyle': 'Automatic'}, test_target: {'CreatedOnToolsVersion': '26.0', 'TestTargetID': app_target}, ui_test_target: {'CreatedOnToolsVersion': '26.0', 'TestTargetID': app_target}}}, buildConfigurationList=project_configs, compatibilityVersion='Xcode 14.0', developmentRegion='de', hasScannedForEncodings='0', knownRegions=['de', 'en', 'Base'], mainGroup=main_group, productRefGroup=products, projectDirPath='', projectRoot='', targets=[app_target, test_target, ui_test_target])
    pbx = '// !$*UTF8*$!\n' + openstep({'archiveVersion': '1', 'classes': {}, 'objectVersion': '56', 'objects': objects, 'rootObject': project_ref}) + '\n'

    scheme = ET.Element('Scheme', LastUpgradeVersion='2600', version='1.7')
    build_action = ET.SubElement(scheme, 'BuildAction', parallelizeBuildables='YES', buildImplicitDependencies='YES')
    entries = ET.SubElement(build_action, 'BuildActionEntries')
    def reference(parent, ref, product, name):
        return ET.SubElement(parent, 'BuildableReference', BuildableIdentifier='primary', BlueprintIdentifier=ref, BuildableName=product, BlueprintName=name, ReferencedContainer='container:PhyxCalc neo.xcodeproj')
    for ref, product_name, target_name, app in [(app_target, NAME + '.app', NAME, True), (test_target, 'PhyxCalcNeoTests.xctest', 'PhyxCalcNeoTests', False), (ui_test_target, 'PhyxCalcNeoUITests.xctest', 'PhyxCalcNeoUITests', False)]:
        entry = ET.SubElement(entries, 'BuildActionEntry', buildForTesting='YES', buildForRunning='YES' if app else 'NO', buildForProfiling='YES' if app else 'NO', buildForArchiving='YES' if app else 'NO', buildForAnalyzing='YES')
        reference(entry, ref, product_name, target_name)
    test_action = ET.SubElement(scheme, 'TestAction', buildConfiguration='Debug', selectedDebuggerIdentifier='Xcode.DebuggerFoundation.Debugger.LLDB', selectedLauncherIdentifier='Xcode.IDEFoundation.Launcher.LLDB', shouldUseLaunchSchemeArgsEnv='YES')
    testables = ET.SubElement(test_action, 'Testables')
    testable = ET.SubElement(testables, 'TestableReference', skipped='NO')
    reference(testable, test_target, 'PhyxCalcNeoTests.xctest', 'PhyxCalcNeoTests')
    ui_testable = ET.SubElement(testables, 'TestableReference', skipped='NO', parallelizable='NO')
    reference(ui_testable, ui_test_target, 'PhyxCalcNeoUITests.xctest', 'PhyxCalcNeoUITests')
    launch = ET.SubElement(scheme, 'LaunchAction', buildConfiguration='Debug', selectedDebuggerIdentifier='Xcode.DebuggerFoundation.Debugger.LLDB', selectedLauncherIdentifier='Xcode.IDEFoundation.Launcher.LLDB', launchStyle='0', useCustomWorkingDirectory='NO', ignoresPersistentStateOnLaunch='NO', debugDocumentVersioning='YES', debugServiceExtension='internal', allowLocationSimulation='NO')
    reference(ET.SubElement(launch, 'BuildableProductRunnable', runnableDebuggingMode='0'), app_target, NAME + '.app', NAME)
    profile = ET.SubElement(scheme, 'ProfileAction', buildConfiguration='Release', shouldUseLaunchSchemeArgsEnv='YES', savedToolIdentifier='', useCustomWorkingDirectory='NO', debugDocumentVersioning='YES')
    reference(ET.SubElement(profile, 'BuildableProductRunnable', runnableDebuggingMode='0'), app_target, NAME + '.app', NAME)
    ET.SubElement(scheme, 'AnalyzeAction', buildConfiguration='Debug')
    ET.SubElement(scheme, 'ArchiveAction', buildConfiguration='Release', revealArchiveInOrganizer='YES')
    ET.indent(scheme)
    scheme_text = ET.tostring(scheme, encoding='utf-8', xml_declaration=True).decode() + '\n'
    manifest = {'version': version, 'module': MODULE, 'appSources': [str(p.relative_to(REPO)) for p in swift_sources()], 'engineSources': [str(p.relative_to(REPO)) for p in engine_sources()], 'testSources': [str(p.relative_to(REPO)) for p in tests], 'uiTestSources': [str(p.relative_to(REPO)) for p in ui_tests], 'engineFingerprint': hashlib.sha256((NATIVE / 'Engine/Core/source-hashes.json').read_bytes()).hexdigest()}
    return {
        PROJECT / 'project.pbxproj': pbx.encode(),
        PROJECT / 'xcshareddata/xcschemes/PhyxCalc neo.xcscheme': scheme_text.encode(),
        PROJECT / 'project.xcworkspace/contents.xcworkspacedata': b'<?xml version="1.0" encoding="UTF-8"?>\n<Workspace version="1.0"><FileRef location="self:"/></Workspace>\n',
        IOS / 'Project/source-manifest.json': (json.dumps(manifest, indent=2, ensure_ascii=False) + '\n').encode(),
        IOS / 'BuildSettings/Version.xcconfig': f'MARKETING_VERSION = {version}\nCURRENT_PROJECT_VERSION = {version}\n'.encode(),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Nur prüfen; keine Dateien verändern.')
    args = parser.parse_args()
    stale = []
    for path, data in generate().items():
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                stale.append(str(path.relative_to(REPO)))
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            if not path.exists() or path.read_bytes() != data:
                path.write_bytes(data)
    if stale:
        print('Xcode-Projekt ist veraltet. Bitte generate-project.py ausführen:\n' + '\n'.join(stale), file=sys.stderr)
        return 1
    print('Projekt unverändert und vollständig.' if args.check else PROJECT)
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
