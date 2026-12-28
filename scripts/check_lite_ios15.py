"""Audit the iOS 15.6 reference library for missing imports and loads."""
from collections import Counter
from pathlib import Path
import re
import struct
import subprocess

from build_local_compat import ROOT, absent_imports, provider_declaration
from macho import lib_leaf

out = ROOT / 'build/ios15/19G71/compat'
folder = ROOT / 'build/ios15/19G71/tbds'
if not (folder / 'SwiftUI.tbd').is_file():
    raise SystemExit('Missing iOS 15.6 declarations')
listing = subprocess.check_output(['nm', '-m', out / 'EncoreApps16.dylib'], text=True)
missing = sorted(absent_imports(listing, folder, binary=out / 'EncoreApps16.dylib'))
providers = set(re.findall(r'\(undefined\) external \S+ \(from ([^)]*)\)', listing))
unknown = sorted(lib for lib in providers if provider_declaration(folder, lib) is None)
counts = Counter(line.rsplit(' ', 1)[1] for line in missing)
summary = [f'{len(missing)} mandatory imports missing from known iOS 15.6 providers',
           *[f'{provider} {count}' for provider, count in counts.most_common()],
           'Providers without declarations (unchecked): ' + ', '.join(unknown)]

# Every strong dependency must exist on iOS 15.6 or dyld rejects the dylib before binding symbols.
data = (out / 'EncoreApps16.dylib').read_bytes()
ncmds = struct.unpack_from('<I', data, 16)[0]
offset, absent_loads, minos = 32, [], None
for _ in range(ncmds):
    command, size = struct.unpack_from('<II', data, offset)
    if command == 0x32:  # LC_BUILD_VERSION
        minos, = struct.unpack_from('<I', data, offset + 12)
    if command in (0xC, 0x8000001F, 0x80000023):  # load, re-export, upward
        start = offset + struct.unpack_from('<I', data, offset + 8)[0]
        path = data[start:data.index(b'\0', start)].decode()
        if lib_leaf(path) != 'EncoreApps16' and provider_declaration(folder, lib_leaf(path)) is None:
            absent_loads.append(path)
    offset += size
summary.append('Minimum OS: ' + (('%d.%d' % (minos >> 16, minos >> 8 & 0xff)) if minos is not None else 'missing'))
summary.append('Strong loads absent from iOS 15.6: ' + (', '.join(absent_loads) or 'none'))
print('\n'.join(summary))
(out / 'ios15-imports.txt').write_text('\n'.join(summary + [''] + missing) + '\n')
if absent_loads:
    raise SystemExit('Strong load commands absent from iOS 15.6: ' + ', '.join(absent_loads))
if minos is None or minos > 0x0f0600:
    raise SystemExit('Minimum OS is above iOS 15.6')
if missing:
    raise SystemExit(f'{len(missing)} mandatory imports missing from iOS 15.6: ' + ', '.join(missing))
