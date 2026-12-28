#!/usr/bin/env python3
"""Build A/B/R fixture lifecycle IPAs and verify guards and exact rollback on the Mac."""
from hashlib import sha256
import json
from pathlib import Path
import plistlib
import shutil
import struct
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))
import build_fixture_ordinary as ordinary  # noqa: E402
import macho  # noqa: E402
from build_compat_fixture import (  # noqa: E402
    EXPECTED_TEST_IMPORTS, WEAK_TEST_IMPORTS, expected_test_imports,
)

WORK = ROOT / 'build/fixture-lifecycle'
LIBRARY = ROOT / 'build/ios15/19G71/compat/EncoreApps16.dylib'
NAME = ordinary.NAME
BUNDLE_ID = ordinary.DEFAULT_BUNDLE_ID
COMPAT = '@loader_path/Frameworks/EncoreApps16.dylib'
VARIANTS = [
    ('A', '1.2', '3', 'A'),
    ('B', '1.3', '4', 'B'),
    ('R', '1.4', '5', 'A'),
]
EXPECTED_REDIRECTS = {'UIKit-weak': 2, 'Foundation-forced': 6, 'Foundation-overlay': 21,
                      'Foundation': 10, 'SwiftUI': 1, 'libobjc': 10,
                      'libswiftCore-forced': 2}
FORCED_IMPORTS = {'_swift_getTypeByMangledNameInContext',
                  '_swift_getTypeByMangledNameInContextInMetadataState'}
ARRAY_BRIDGE = '_$sSa10FoundationE19_bridgeToObjectiveCSo7NSArrayCyF'


def run(args, **kwargs):
    subprocess.run([str(a) for a in args], check=True, **kwargs)


def file_hash(path):
    return sha256(Path(path).read_bytes()).hexdigest()


def tree_manifest(app):
    return {str(path.relative_to(app)): file_hash(path)
            for path in sorted(Path(app).rglob('*')) if path.is_file() and not path.is_symlink()}


def tree_dirs(app):
    return {str(path.relative_to(app)) for path in Path(app).rglob('*') if path.is_dir()}


def restore_to_original(original, target):
    """Put every original file back and remove files/directories the patch added; return exactness."""
    original_manifest = tree_manifest(original)
    target_manifest = tree_manifest(target)
    for rel in sorted(set(target_manifest) - set(original_manifest)):
        (Path(target) / rel).unlink()
    for rel in sorted(original_manifest):
        destination = Path(target) / rel
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(Path(original) / rel, destination)
    for rel in sorted(tree_dirs(target) - tree_dirs(original), key=lambda p: p.count('/'), reverse=True):
        directory = Path(target) / rel
        if directory.exists() and not any(directory.iterdir()):
            directory.rmdir()
    return tree_manifest(target) == original_manifest and tree_dirs(target) == tree_dirs(original)


def verify_patch(variant, patched_app, report_path, short_version, build, revision):
    report = json.loads(Path(report_path).read_text())
    audit = report['ios15_patch']['audit']
    if audit['mandatory_missing'] or audit['absent_strong_loads'] or audit['weak_linked']:
        raise ValueError(f'{variant}: patcher audit failed: {audit}')
    files = report['files']
    if len(files) != 1 or files[0].get('by_lib') != EXPECTED_REDIRECTS or files[0].get('weak_missing') != 0:
        raise ValueError(f'{variant}: unexpected rewrite report: {files}')
    if files[0].get('added_paths') != [COMPAT, '/usr/lib/swift/libswiftFoundation.dylib']:
        raise ValueError(f'{variant}: unexpected added dylibs: {files[0].get("added_paths")}')
    info = plistlib.loads((patched_app / 'Info.plist').read_bytes())
    if (info.get('CFBundleIdentifier') != BUNDLE_ID or info.get('CFBundleShortVersionString') != short_version
            or info.get('CFBundleVersion') != build or info.get('EncoreFixtureRevision') != revision
            or info.get('MinimumOSVersion') != '15.6'):
        raise ValueError(f'{variant}: unexpected patched Info.plist: {info}')
    parsed = macho.parse_imports((patched_app / NAME).read_bytes())
    by_name = {entry['name']: entry for entry in parsed['entries']}
    names = set(by_name)
    test_imports = expected_test_imports(names)
    if EXPECTED_TEST_IMPORTS - test_imports:
        raise ValueError(f'{variant}: missing expected test imports: {EXPECTED_TEST_IMPORTS - test_imports}')
    for name in test_imports:
        entry = by_name[name]
        if entry['libpath'] != COMPAT or entry['weak'] != (name in WEAK_TEST_IMPORTS):
            raise ValueError(f'{variant}: wrong binding for {name}: {entry}')
    if not all(by_name.get(name, {}).get('libpath') == COMPAT for name in FORCED_IMPORTS):
        raise ValueError(f'{variant}: forced runtime wrapper is not bound to Encore')
    if by_name.get(ARRAY_BRIDGE, {}).get('libpath') != '/usr/lib/swift/libswiftFoundation.dylib':
        raise ValueError(f'{variant}: NSArray bridge must use the iOS 15.6 Foundation overlay')
    embedded = patched_app / COMPAT[len('@loader_path/'):]
    if not embedded.is_file():
        raise ValueError(f'{variant}: embedded dylib is missing')
    # codesign changes the embedded copy's bytes after signing; confirm its exports match.
    if subprocess.check_output(['nm', '-gjU', str(embedded)]) != subprocess.check_output(['nm', '-gjU', str(LIBRARY)]):
        raise ValueError(f'{variant}: embedded dylib does not match the current build')
    return audit


def package_ipa(variant, patched_app, version, build):
    stage = WORK / 'ipa-stage' / variant
    payload = stage / 'Payload'
    payload.mkdir(parents=True)
    shutil.copytree(patched_app, payload / patched_app.name)
    ipa = WORK / 'ipa' / f'{variant}-EncoreCompatFixture-{version}-{build}.ipa'
    ipa.parent.mkdir(parents=True, exist_ok=True)
    run(['ditto', '-c', '-k', '--sequesterRsrc', '--keepParent', 'Payload', ipa], cwd=stage)
    shutil.rmtree(stage)
    return ipa


def expect_rejected(label, app, scope_id, out_dir):
    if out_dir.exists():
        shutil.rmtree(out_dir)
    result = subprocess.run([sys.executable, str(ROOT / 'scripts/patch_app_ios15.py'), str(app), str(out_dir),
                             '--embed-compat', '--scope-bundle-id', scope_id],
                            capture_output=True, text=True)
    if result.returncode == 0:
        raise ValueError(f'{label}: patcher accepted rejected input')
    if out_dir.exists():
        raise ValueError(f'{label}: patcher wrote output before rejecting')
    if 'Refusing' not in result.stderr:
        raise ValueError(f'{label}: unexpected rejection message: {result.stderr[-200:]}')
    return result.stderr.strip().splitlines()[-1]


def guard_tests(ordinary_a, patched_a, manifest):
    negatives = WORK / 'negative'
    negatives.mkdir(parents=True)
    # 1. Another bundle identifier.
    other = negatives / 'Other.app'
    shutil.copytree(ordinary_a, other)
    info = plistlib.loads((other / 'Info.plist').read_bytes())
    info['CFBundleIdentifier'] = 'org.example.unrelated'
    (other / 'Info.plist').write_bytes(plistlib.dumps(info))
    checks = {'other-bundle-id': expect_rejected('other bundle id', other, BUNDLE_ID, negatives / 'out-other')}
    # 2. Malformed metadata.
    malformed = negatives / 'Malformed.app'
    shutil.copytree(ordinary_a, malformed)
    (malformed / 'Info.plist').write_bytes(b'not a plist')
    checks['malformed-metadata'] = expect_rejected('malformed metadata', malformed, BUNDLE_ID, negatives / 'out-malformed')
    # 3. Already patched input.
    checks['already-patched'] = expect_rejected('already patched', patched_a, BUNDLE_ID, negatives / 'out-patched')
    # 4. Encrypted input (synthetic Mach-O with LC_ENCRYPTION_INFO_64 cryptid = 1).
    encrypted = negatives / 'Encrypted.app'
    encrypted.mkdir()
    enc_info = plistlib.loads((ordinary_a / 'Info.plist').read_bytes())
    (encrypted / 'Info.plist').write_bytes(plistlib.dumps(enc_info))
    command = struct.pack('<IIIIII', 0x2C, 24, 0x4000, 0x4000, 1, 0)
    header = struct.pack('<IIIIIIII', 0xFEEDFACF, 0x0100000C, 0, 2, 1, len(command), 0, 0)
    (encrypted / NAME).write_bytes(header + command)
    checks['encrypted-input'] = expect_rejected('encrypted input', encrypted, BUNDLE_ID, negatives / 'out-encrypted')
    # 5. Simulated rollback restores the original tree exactly.
    simulated = negatives / 'SimulatedInstalled.app'
    shutil.copytree(patched_a, simulated)
    if not restore_to_original(ordinary_a, simulated):
        raise ValueError('simulated rollback did not restore the original bundle exactly')
    if tree_manifest(ordinary_a) != manifest:
        raise ValueError('immutable original bundle changed during lifecycle checks')
    checks['simulated-rollback'] = 'exact original manifest restored'
    return checks


def main():
    if WORK.exists():
        shutil.rmtree(WORK)
    WORK.mkdir(parents=True)
    manifest = {'bundle': BUNDLE_ID, 'variants': {}}
    originals = {}
    patched = {}
    manifests = {}
    for variant, version, build, revision in VARIANTS:
        ordinary_dir = WORK / f'ordinary-{variant}'
        app = ordinary.build(ordinary_dir, bundle_id=BUNDLE_ID,
                             short_version=version, build_number=build, revision=revision)
        original = WORK / 'originals' / variant / app.name
        original.parent.mkdir(parents=True)
        shutil.copytree(app, original)
        originals[variant] = original
        manifests[variant] = tree_manifest(original)
        patched_dir = WORK / f'patched-{variant}'
        report = patched_dir / 'patch-report.json'
        run([sys.executable, str(ROOT / 'scripts/patch_app_ios15.py'), str(app), str(patched_dir),
             '--embed-compat', '--scope-bundle-id', BUNDLE_ID, '--report', str(report)])
        patched_app = patched_dir / app.name
        patched[variant] = patched_app
        audit = verify_patch(variant, patched_app, report, version, build, revision)
        ipa = package_ipa(variant, patched_app, version, build)
        embedded = patched_app / COMPAT[len('@loader_path/'):]
        manifest['variants'][variant] = {
            'short_version': version, 'build': build, 'revision': revision,
            'ordinary_exe_sha256': file_hash(original / NAME),
            'patched_exe_sha256': file_hash(patched_app / NAME),
            'dylib_sha256': file_hash(LIBRARY),
            'embedded_dylib_sha256': file_hash(embedded),
            'ipa_sha256': file_hash(ipa),
            'ipa': str(ipa.relative_to(ROOT)),
            'manifest': manifests[variant],
            'audit': audit,
        }
        if tree_manifest(original) != manifests[variant]:
            raise ValueError(f'{variant}: original bundle was modified')
    checks = guard_tests(originals['A'], patched['A'], manifests['A'])
    manifest['guards'] = checks
    (WORK / 'lifecycle-manifest.json').write_text(json.dumps(manifest, indent=1))
    lines = [
        'EncoreCompatFixture iOS 15.6 lifecycle variants',
        f'bundle {BUNDLE_ID}',
    ]
    for variant, version, build, revision in VARIANTS:
        item = manifest['variants'][variant]
        lines += [
            f'{variant}: v{version} ({build}) revision {revision}',
            f'  ipa {item["ipa"]}',
            f'  ipa_sha256 {item["ipa_sha256"]}',
            f'  exe_sha256 {item["patched_exe_sha256"]}',
        ]
    lines += [
        f'guards {len(checks)} passed: ' + ', '.join(sorted(checks)),
        'device order: install A -> cold launches/Increment -> install B (same installation UUID, revision B) -> install R (revision A, same UUID, data preserved)',
        'control: EncoreProbe15.ipa (unrelated, no Encore images, same hash/UUID/providers throughout)',
    ]
    (WORK / 'lifecycle-info.txt').write_text('\n'.join(lines) + '\n')
    print('\n'.join(lines))


if __name__ == '__main__':
    main()
