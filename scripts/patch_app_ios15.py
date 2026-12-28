#!/usr/bin/env python3
"""Minimal offline patcher for an iOS 15.6 app bundle.

Runs rewrite_app.py with the 19G71 provider declarations, embeds
EncoreApps16.dylib when requested, lowers the Mach-O/Info.plist minimum OS to
15.6, signs the rewritten files, and audits mandatory imports and loads.
"""
import argparse
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import struct
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))
import macho  # noqa: E402
from ios15_foundation import read_symbols  # noqa: E402

DEFAULT_TBDS = ROOT / 'build/ios15/19G71/tbds'
DEFAULT_LIBRARY = ROOT / 'build/ios15/19G71/compat/EncoreApps16.dylib'
MINIMUM_OS = (15, 6)
MINIMUM_HEX = 0x0f0600


def run(args, **kwargs):
    subprocess.run([str(a) for a in args], check=True, **kwargs)


def output(*args):
    return subprocess.check_output([str(a) for a in args], text=True)


def version_tuple(text):
    return tuple(int(part) for part in str(text).split('.')[:2])


def provider_table(folder):
    table = {}
    for tbd in sorted(Path(folder).glob('*.tbd')):
        text = tbd.read_text(errors='ignore')
        match = re.search(r"install-name:\s*'([^']+)'", text)
        if match:
            table[match.group(1)] = read_symbols(tbd)
    return table


def load_commands(path):
    data = path.read_bytes()
    if struct.unpack_from('<I', data, 0)[0] != 0xfeedfacf:
        raise ValueError(f'Expected thin arm64 Mach-O at {path}')
    result = []
    offset = 32
    for _ in range(struct.unpack_from('<I', data, 16)[0]):
        command, size = struct.unpack_from('<II', data, offset)
        if command in (0xC, 0x80000018, 0x8000001F, 0x20, 0x80000023):
            start = offset + struct.unpack_from('<I', data, offset + 8)[0]
            end = data.index(b'\0', start)
            result.append((command == 0x80000018, data[start:end].decode()))
        offset += size
    return result


def validate_input(app, scope_bundle_ids):
    info_path = app / 'Info.plist'
    if not info_path.is_file():
        raise ValueError(f'Missing Info.plist in {app}')
    try:
        info = plistlib.loads(info_path.read_bytes())
    except Exception as exc:
        raise ValueError(f'Malformed Info.plist: {exc}') from exc
    if not isinstance(info, dict):
        raise ValueError('Info.plist is not a dictionary')
    bundle_id = info.get('CFBundleIdentifier')
    exe_name = info.get('CFBundleExecutable')
    if not isinstance(bundle_id, str) or not bundle_id or not isinstance(exe_name, str) or not exe_name:
        raise ValueError('Info.plist is missing CFBundleIdentifier or CFBundleExecutable')
    if scope_bundle_ids and bundle_id not in scope_bundle_ids:
        raise ValueError(f'Bundle {bundle_id} is outside the scoped fixture allowlist')
    exe = app / exe_name
    if not exe.is_file():
        raise ValueError(f'Missing executable {exe_name}')
    data = exe.read_bytes()
    if len(data) < 32 or struct.unpack_from('<I', data, 0)[0] != 0xfeedfacf:
        raise ValueError(f'{exe_name} is not a thin arm64 Mach-O')
    ncmds, sizeofcmds = struct.unpack_from('<II', data, 16)
    if 32 + sizeofcmds > len(data):
        raise ValueError('Malformed load command table')
    offset = 32
    for _ in range(ncmds):
        if offset + 8 > len(data):
            raise ValueError('Truncated load command')
        command, size = struct.unpack_from('<II', data, offset)
        if size < 8 or offset + size > len(data):
            raise ValueError('Malformed load command size')
        if command in (0x21, 0x2C):
            cryptid, = struct.unpack_from('<I', data, offset + 16)
            if cryptid:
                raise ValueError('Encrypted input is not supported')
        if command in (0x0C, 0x80000018, 0x8000001F, 0x20, 0x80000023):
            start = offset + struct.unpack_from('<I', data, offset + 8)[0]
            end = data.index(b'\0', start, offset + size)
            path = data[start:end].decode('utf-8', 'replace')
            if 'EncoreApps16' in path or path.startswith('/usr/lib/Encore') or '/encore-lite/' in path:
                raise ValueError('Input is already patched with Encore')
        offset += size
    if offset != 32 + sizeofcmds:
        raise ValueError('Load commands do not match sizeofcmds')
    try:
        macho.parse_imports(data)
    except Exception as exc:
        raise ValueError(f'Unsupported or malformed import table: {exc}') from exc
    return info, exe


def lower_minimum(path, minimum=MINIMUM_HEX):
    data = bytearray(path.read_bytes())
    if struct.unpack_from('<I', data, 0)[0] != 0xfeedfacf:
        raise ValueError(f'Expected thin arm64 Mach-O at {path}')
    found = False
    offset = 32
    for _ in range(struct.unpack_from('<I', data, 16)[0]):
        command, size = struct.unpack_from('<II', data, offset)
        if command == 0x32:  # LC_BUILD_VERSION
            platform, minos, _sdk = struct.unpack_from('<III', data, offset + 8)
            if platform != 2:
                raise ValueError(f'Unexpected platform {platform} in {path}')
            if minos > minimum:
                struct.pack_into('<I', data, offset + 12, minimum)
            found = True
        elif command == 0x25:  # LC_VERSION_MIN_IPHONEOS
            version, = struct.unpack_from('<I', data, offset + 8)
            if version > minimum:
                struct.pack_into('<I', data, offset + 8, minimum)
            found = True
        offset += size
    if not found:
        raise ValueError(f'No minimum OS load command in {path}')
    path.write_bytes(bytes(data))


def lower_info_plists(app):
    for info_path in sorted(app.rglob('Info.plist')):
        info = plistlib.loads(info_path.read_bytes())
        current = info.get('MinimumOSVersion')
        if current and version_tuple(current) > MINIMUM_OS:
            info['MinimumOSVersion'] = '%d.%d' % MINIMUM_OS
            info_path.write_bytes(plistlib.dumps(info))


def sign(path, entitlements=None, signer='codesign'):
    if signer == 'ldid':
        ldid = shutil.which('ldid')
        if not ldid:
            raise SystemExit('ldid is not installed')
        if entitlements is not None:
            with tempfile.NamedTemporaryFile(suffix='.plist', delete=False) as f:
                plistlib.dump(entitlements, f)
                ent = f.name
            try:
                run([ldid, f'-S{ent}', '-Cadhoc', path])
            finally:
                os.unlink(ent)
        else:
            run([ldid, '-Cadhoc', path])
        return
    if entitlements is not None:
        with tempfile.NamedTemporaryFile(suffix='.plist', delete=False) as f:
            plistlib.dump(entitlements, f)
            ent = f.name
        try:
            run(['codesign', '-f', '-s', '-', '--entitlements', ent, path])
        finally:
            os.unlink(ent)
    else:
        run(['codesign', '-f', '-s', '-', path])
    run(['codesign', '--verify', '--strict', path])


def audit(app, compat_path, library, tbds, report):
    exe_name = plistlib.loads((app / 'Info.plist').read_bytes())['CFBundleExecutable']
    exe = app / exe_name
    old = provider_table(tbds)
    encore_exports = set(output('nm', '-gjU', library).splitlines())
    library_data = Path(library).read_bytes()
    offset = 32
    for _ in range(struct.unpack_from('<I', library_data, 16)[0]):
        command, size = struct.unpack_from('<II', library_data, offset)
        if command == 0x8000001F:  # LC_REEXPORT_DYLIB
            start = offset + struct.unpack_from('<I', library_data, offset + 8)[0]
            path = library_data[start:library_data.index(b'\0', start)].decode()
            encore_exports |= old.get(path, set())
        offset += size
    data = exe.read_bytes()
    info = macho.parse_imports(data)
    if compat_path not in info['ord_libs']:
        raise ValueError('Patched app does not link the compat dylib')
    loaded = {path for _, path in load_commands(exe)}
    flat_lookup = set().union(*(old.get(path, set()) for path in loaded))
    mandatory_missing = []
    weak_unresolved = []
    encore_bound = 0
    for entry in info['entries']:
        path, name = entry['libpath'], entry['name']
        if path == compat_path:
            if name not in encore_exports:
                raise ValueError(f'Compat dylib does not export {name}')
            encore_bound += 1
        elif path is None:
            if name in flat_lookup:
                continue
            if not entry['weak']:
                mandatory_missing.append(f'{name} (ordinal 0)')
            else:
                weak_unresolved.append(f'{name} (ordinal 0)')
        elif path not in old:
            if entry['weak']:
                weak_unresolved.append(f'{name} ({path})')
            else:
                mandatory_missing.append(f'{name} ({path})')
        elif name not in old[path]:
            if entry['weak']:
                weak_unresolved.append(f'{name} ({path})')
            else:
                mandatory_missing.append(f'{name} ({path})')
    absent_strong_loads = []
    absent_weak_loads = []
    for weak, path in load_commands(exe):
        if path == compat_path:
            if weak:
                raise ValueError('Compat dylib is weak-loaded')
        elif path not in old:
            (absent_weak_loads if weak else absent_strong_loads).append(path)
    plat_minos = []
    offset = 32
    for _ in range(struct.unpack_from('<I', data, 16)[0]):
        command, size = struct.unpack_from('<II', data, offset)
        if command == 0x32:
            platform, minos, _sdk = struct.unpack_from('<III', data, offset + 8)
            if platform != 2:
                raise ValueError(f'Unexpected Mach-O platform {platform}')
            plat_minos.append(minos)
        offset += size
    if not plat_minos or any(m > MINIMUM_HEX for m in plat_minos):
        raise ValueError(f'Mach-O minimum OS was not lowered: {plat_minos}')
    declared = plistlib.loads((app / 'Info.plist').read_bytes()).get('MinimumOSVersion')
    if not declared or version_tuple(declared) > MINIMUM_OS:
        raise ValueError(f'Info.plist minimum OS was not lowered: {declared}')
    skipped = [f for f in report.get('files', []) if 'skipped' in f]
    weak_linked = sum(f.get('weak_missing', 0) for f in report.get('files', []))
    redirected = sum(f.get('redirected', 0) for f in report.get('files', []))
    result = {
        'mandatory_missing': mandatory_missing,
        'absent_strong_loads': absent_strong_loads,
        'absent_weak_loads': absent_weak_loads,
        'weak_unresolved': weak_unresolved,
        'encore_bound_imports': encore_bound,
        'redirected': redirected,
        'weak_linked': weak_linked,
        'skipped_files': skipped,
        'minos': '15.6',
        'info_minimum': declared,
    }
    if mandatory_missing or absent_strong_loads or weak_linked or skipped:
        raise ValueError('Patcher audit failed: ' + json.dumps(result, indent=1))
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('app')
    parser.add_argument('out')
    parser.add_argument('--tbds', default=str(DEFAULT_TBDS))
    parser.add_argument('--library', default=str(DEFAULT_LIBRARY))
    parser.add_argument('--compat', default='@loader_path/Frameworks/EncoreApps16.dylib')
    parser.add_argument('--forced', default=str(ROOT / 'shims/mobile/forced.txt'))
    parser.add_argument('--embed-compat', action='store_true')
    parser.add_argument('--scope-bundle-id', action='append', default=[])
    parser.add_argument('--signer', choices=('codesign', 'ldid'), default='codesign')
    parser.add_argument('--report', default=None)
    args = parser.parse_args()

    app = Path(args.app).resolve()
    if not app.is_dir():
        raise SystemExit(f'Not an app bundle: {app}')
    tbds = Path(args.tbds).resolve()
    library = Path(args.library).resolve()
    if not (tbds / 'Foundation.tbd').is_file():
        raise SystemExit(f'Missing iOS 15.6 provider declarations under {tbds}')
    if not library.is_file():
        raise SystemExit(f'Missing compatibility library: {library}')
    if args.embed_compat and not args.compat.startswith('@loader_path/'):
        raise SystemExit('--embed-compat needs a @loader_path/ compat path')
    try:
        info, input_exe = validate_input(app, set(args.scope_bundle_id))
    except ValueError as exc:
        raise SystemExit(f'Refusing {app}: {exc}')
    exe_name = info['CFBundleExecutable']
    entitlements = macho.read_entitlements(str(input_exe))

    out = Path(args.out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    work = out / '.patch-work'
    if work.exists():
        shutil.rmtree(work)
    work.mkdir()
    empty_catalog = work / 'catalog.tsv'
    empty_catalog.write_text('')
    empty_missing = work / 'missing.json'
    empty_missing.write_text('{}')
    rewrite_report = out / 'rewrite-report.json'
    env = os.environ.copy()
    env['ENCORE_IOS16_TBDS'] = str(tbds)
    env['ENCORE_PREFER_HOST_PROVIDERS'] = '1'
    cmd = [sys.executable, '-B', str(ROOT / 'scripts/rewrite_app.py'), str(app), str(out),
           '--compat', args.compat, '--compat-lib', str(library),
           '--catalog', str(empty_catalog), '--missing', str(empty_missing),
           '--forced', str(Path(args.forced).resolve()),
           '--no-sign', '--report', str(rewrite_report)]
    run(cmd, cwd=ROOT, env=env)
    report = json.loads(rewrite_report.read_text())
    dest_app = out / app.name

    for macho_path in sorted(dest_app.rglob('*')):
        if macho_path.is_file() and not macho_path.is_symlink() and macho.is_thin_arm64_macho(macho_path):
            lower_minimum(macho_path)
    lower_info_plists(dest_app)
    if args.embed_compat:
        rel = args.compat[len('@loader_path/'):]
        dest_library = dest_app / rel
        dest_library.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(library, dest_library)
        sign(dest_library, signer=args.signer)
    dest_exe = dest_app / exe_name
    sign(dest_exe, entitlements, args.signer)
    checks = audit(dest_app, args.compat, library, tbds, report)
    report['ios15_patch'] = {
        'compat': args.compat,
        'library': str(library),
        'embedded_library': str(dest_app / args.compat[len('@loader_path/'):]) if args.embed_compat else None,
        'entitlements': entitlements,
        'audit': checks,
    }
    report_path = Path(args.report).resolve() if args.report else out / 'patch-report.json'
    report_path.write_text(json.dumps(report, indent=1))
    print('patched %s -> %s' % (app, dest_app))
    print(json.dumps(checks, indent=1))
    shutil.rmtree(work)


if __name__ == '__main__':
    main()
