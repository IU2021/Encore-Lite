#!/usr/bin/env python3
"""Build the ordinary iOS 16 fixture, patch it offline for iOS 15.6, and package its IPA."""
from hashlib import sha256
import json
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))
import macho  # noqa: E402
from build_compat_fixture import (  # noqa: E402
    EXPECTED_TEST_IMPORTS, WEAK_TEST_IMPORTS, expected_test_imports,
)

ORDINARY = ROOT / 'build/fixture-ordinary'
WORK = ROOT / 'build/fixture-patched'
LIBRARY = ROOT / 'build/ios15/19G71/compat/EncoreApps16.dylib'
NAME = 'EncoreCompatFixture'
COMPAT = '@loader_path/Frameworks/EncoreApps16.dylib'


def run(args, **kwargs):
    subprocess.run([str(a) for a in args], check=True, **kwargs)


def main():
    run([sys.executable, str(ROOT / 'scripts/build_fixture_ordinary.py')])
    app = ORDINARY / (NAME + '.app')
    if not app.is_dir():
        raise SystemExit(f'Missing ordinary fixture app: {app}')
    if WORK.exists():
        shutil.rmtree(WORK)
    WORK.mkdir(parents=True)
    report = WORK / 'patch-report.json'
    run([sys.executable, str(ROOT / 'scripts/patch_app_ios15.py'), str(app), str(WORK),
         '--embed-compat', '--report', str(report)])
    patch = json.loads(report.read_text())
    audit = patch['ios15_patch']['audit']
    if audit['mandatory_missing'] or audit['absent_strong_loads'] or audit['weak_linked']:
        raise ValueError('Patcher audit did not pass')

    patched_app = WORK / (NAME + '.app')
    exe = patched_app / NAME
    info = macho.parse_imports(exe.read_bytes())
    by_name = {entry['name']: entry for entry in info['entries']}
    names = set(by_name)
    test_imports = expected_test_imports(names)
    missing = EXPECTED_TEST_IMPORTS - test_imports
    if missing:
        raise ValueError('Patched fixture lost typed test imports: ' + ', '.join(sorted(missing)))
    for name in sorted(test_imports):
        entry = by_name[name]
        if entry['libpath'] != COMPAT:
            raise ValueError(f'{name} not bound to embedded EncoreApps16: {entry["libpath"]}')
        if entry['weak'] != (name in WEAK_TEST_IMPORTS):
            raise ValueError(f'Wrong weak flag for {name}: {entry["weak"]}')

    expected_redirects = {'UIKit-weak': 2, 'Foundation-forced': 6, 'Foundation-overlay': 17,
                          'Foundation': 10, 'SwiftUI': 1, 'libobjc': 10,
                          'libswiftCore-forced': 2}
    forced = {'_swift_getTypeByMangledNameInContext', '_swift_getTypeByMangledNameInContextInMetadataState'}
    if not all(by_name.get(name, {}).get('libpath') == COMPAT for name in forced):
        raise ValueError('Swift runtime lookup wrappers are not bound to Encore')
    array_bridge = '_$sSa10FoundationE19_bridgeToObjectiveCSo7NSArrayCyF'
    if by_name.get(array_bridge, {}).get('libpath') != '/usr/lib/swift/libswiftFoundation.dylib':
        raise ValueError('Array bridge must use the iOS 15.6 Foundation overlay')
    files = patch['files']
    if len(files) != 1 or files[0].get('by_lib') != expected_redirects or files[0].get('weak_missing') != 0:
        raise ValueError('Unexpected fixture rewrite report: ' + json.dumps(files))
    added = files[0].get('added_paths', [])
    if added != [COMPAT, '/usr/lib/swift/libswiftFoundation.dylib']:
        raise ValueError('Unexpected added dylibs: ' + json.dumps(added))

    embedded = patched_app / COMPAT[len('@loader_path/'):]
    library_exports = subprocess.check_output(['nm', '-gjU', str(LIBRARY)], text=True)
    embedded_exports = subprocess.check_output(['nm', '-gjU', str(embedded)], text=True)
    if embedded_exports != library_exports:
        raise ValueError('Embedded library exports do not match the current build')
    patched_info = plistlib.loads((patched_app / 'Info.plist').read_bytes())
    if patched_info.get('MinimumOSVersion') != '15.6':
        raise ValueError('Patched Info.plist minimum OS is not 15.6')

    stage = WORK / 'stage'
    payload = stage / 'Payload'
    payload.mkdir(parents=True)
    shutil.copytree(patched_app, payload / patched_app.name)
    ipa = WORK / (NAME + 'Patched.ipa')
    run(['ditto', '-c', '-k', '--sequesterRsrc', '--keepParent', 'Payload', ipa], cwd=stage)
    shutil.rmtree(stage)

    lines = [
        f'{NAME}Patched iOS 15.6 offline-patched fixture',
        f'dylib_sha256 {sha256(LIBRARY.read_bytes()).hexdigest()}',
        f'embedded_dylib_sha256 {sha256(embedded.read_bytes()).hexdigest()}',
        f'ipa_sha256 {sha256(ipa.read_bytes()).hexdigest()}',
        f'exe_sha256 {sha256(exe.read_bytes()).hexdigest()}',
        f'redirected_imports {audit["redirected"]}',
        f'encore_bound_imports {audit["encore_bound_imports"]}',
        f'typed_test_imports {len(test_imports)}',
        'weak_test_imports ' + str(len(WEAK_TEST_IMPORTS)),
        'mandatory_missing 0',
        'absent_strong_loads 0',
        'weak_loads_absent ' + (', '.join(audit['absent_weak_loads']) or 'none'),
        f'added_dylibs {", ".join(added)}',
        f'minimum_os {patched_info["MinimumOSVersion"]}',
        'install: install EncoreCompatFixturePatched.ipa with TrollStore/AppSync, then uicache.',
    ]
    (WORK / 'patch-info.txt').write_text('\n'.join(lines) + '\n')
    print('\n'.join(lines))


if __name__ == '__main__':
    main()
