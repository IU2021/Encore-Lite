#!/usr/bin/env python3
"""Build the app-neutral variant without private glyph assets or dummy symbol exports.

  build_mobile.py            iOS 16 library -> build/mobile/EncoreApps16.dylib
  build_mobile.py --ios15    iOS 15.4.1 (19E258) library -> build/ios15/19E258/compat/EncoreApps16.dylib
"""
from pathlib import Path
from hashlib import sha256
import subprocess
import tempfile
import sys
import build_local_compat as base

args = [a for a in sys.argv[1:] if a != '--ios15']
ios15 = '--ios15' in sys.argv[1:]
import traceback

import sys as _sys, traceback as _tb
def _hook(t, v, tb):
    print('::error::' + ''.join(_tb.format_exception(t, v, tb))[-1800:].replace(chr(10), ' | '), flush=True)
    _sys.__excepthook__(t, v, tb)
_sys.excepthook = _hook
print('::warning::stage start ' + __file__, flush=True)
try:
    missing_inputs = base.missing_mobile_inputs()
except Exception:
    print('::error::' + traceback.format_exc()[-1500:].replace(chr(10),' | ')); raise
if missing_inputs:
    raise SystemExit(f'Missing {len(missing_inputs)} local mobile build inputs\n' +
                     '\n'.join(str(path) for path in missing_inputs))
if args == ['--check-inputs']:
    print('Local mobile baseline present')
    sys.exit(0)

# build_missing compiles swift-6.4.2 runtime sources; fetch them if absent (CI has no build/ cache).
_swift = base.ROOT / 'build/modern/swiftrt/swift-6.4.2'
if not all((_swift / p).is_file() for p in ('include/swift/RemoteInspection/Records.h',
                                            'stdlib/public/LLVMSupport/SmallVector.cpp',
                                            'lib/Demangling/Demangler.cpp')):
    print('::warning::fetching swift-6.4.2 sources', flush=True)
    subprocess.run(['bash', str(Path(__file__).resolve().parent / 'modern/swiftrt/fetch_sources.sh')],
                   check=True, cwd=base.ROOT)

OUT = base.ROOT / ('build/ios15/19E258/compat' if ios15 else 'build/mobile')
OUT.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory(dir=OUT) as tmp:
    lib = base.compile_all(Path(tmp), mobile=True, diagnostics=[Path(d).resolve() for d in args], ios15=ios15)
    exports = set(subprocess.check_output(['nm', '-gjU', lib], text=True).splitlines())
    folders = ('mobile',) if ios15 else ('intents', 'mobile', 'widgets')
    required = {line.split()[0] for folder in folders
                for line in (base.SHIMS / folder / 'aliases.txt').read_text().splitlines() if line.strip()}
    required.update((base.SHIMS / 'mobile/ui-imports.txt').read_text().split())
    if not args:
        # RepresentableTracking.swift goes by this name; the diagnostics look for the view inside it.
        data = lib.read_bytes().replace(b'ChatGPTMessageInput.MessageInputUITextViewRepresentable', b'')
        for marker in (b'EncoreApps unsupported', b'EncoreApps callback', b'EncoreViewTrace', b'LoginScaffold',
                       b'MessageInputUITextView', b'ChatCollectionViewCell', b'ELGraph ',
                       b'ELWindow ', b'ELScene ', b'ELAsset ', b'encoreNoteTrace'):
            if marker in data:
                raise ValueError(f'Diagnostic code in release build: {marker!r}')
    required.update({'_$ss20__StaticArrayStorageCN', '_swift_getTypeByMangledNameInContext2'})
    if not ios15:
        required.update({'_$s10AppIntents18LiveActivityIntentMp', '_$s10AppIntents18LiveActivityIntentPAA06SystemE0Tb'})
    missing = required - exports
    if missing:
        raise ValueError(sorted(missing))
    # A function that returns "some View" comes with a description of that type, under the same name. Without it an app has the
    # function and a null type, and ends when the view is shown.
    functions = sorted(n for n in exports if n.startswith('_$s') and n.endswith(('F', 'vg', 'FZ', 'vgZ')) and 'Q' in n)
    names = subprocess.run(['xcrun', 'swift-demangle', '--compact'], input='\n'.join(functions), capture_output=True, text=True, check=True).stdout.splitlines()
    system = (base.ROOT / 'build/sdk131/ios16_tbds/SwiftUI.tbd').read_text()
    typeless = []
    for name, text in zip(functions, names):
        if not text.endswith(('-> some', ': some')):
            continue
        described = {name + 'QOMQ', name.removesuffix('Z').removesuffix('vg') + 'vp' + ('Z' if name.endswith('Z') else '') + 'QOMQ'}
        if not described & exports and not any(d[1:] in system for d in described):
            typeless.append(text)
    if typeless:
        raise ValueError('Functions without their result type: ' + '; '.join(typeless))
    subprocess.run(['codesign', '--verify', '--strict', lib], check=True)
    print(sha256(lib.read_bytes()).hexdigest(), len(exports), 'exports')
    lib.replace(OUT / 'EncoreApps16.dylib')
