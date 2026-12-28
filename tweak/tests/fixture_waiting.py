#!/usr/bin/env python3
"""Check iOS 15.6 fixture launch gating in tweak/launch/Waiting.h on the Mac."""
import plistlib
import struct
import subprocess
import tempfile
from pathlib import Path

LAUNCH = Path(__file__).resolve().parents[1] / 'launch'
MAIN = '''#import "Waiting.h"
int main(int c, char **v) {
    @autoreleasepool {
        uint32_t host = ELVersionNumber(@"15.6");
        for (int i = 3; i < c; i++) {
            BOOL waits = encoreWaitsOn(@(v[i]), @(v[1]), @(v[2]), host);
            puts(waits ? "1" : encoreFailure(@(v[i]), @(v[1]), host).length ? "2" : "0");
        }
    }
}'''


def macho(*, built=16, patch=0, encrypted=0, load=None):
    commands = struct.pack('<6I', 0x32, 24, 2, built << 16, 0, 0)
    commands += struct.pack('<6I', 0x2c, 24, 0x4000, 0x4000, encrypted, 0)
    ncmds = 2
    if load:
        raw = load.encode() + b'\0'
        size = (24 + len(raw) + 7) & ~7
        commands += struct.pack('<6I', 0xc, size, 24, 0, 0, 0) + raw.ljust(size - 24, b'\0')
        ncmds += 1
    return struct.pack('<8I', 0xFEEDFACF, 0x100000C, 0, 2, ncmds, len(commands), 0, 0) + commands


with tempfile.TemporaryDirectory() as folder:
    work = Path(folder).resolve()
    (work / 'main.m').write_text(MAIN)
    subprocess.run(['clang', '-fobjc-arc', '-Wall', '-Werror', '-framework', 'Foundation', '-I', LAUNCH,
                    work / 'main.m', '-o', work / 'waits'], check=True)
    root = work / 'containers/Bundle/Application'

    def app(name, identifier, binary, minimum='15.6', version='8'):
        path = root / name / 'App.app'
        path.mkdir(parents=True)
        (path / 'Info.plist').write_bytes(plistlib.dumps({
            'CFBundleExecutable': 'App', 'CFBundleIdentifier': identifier, 'MinimumOSVersion': minimum, 'CFBundleVersion': version}))
        (path / 'App').write_bytes(binary)
        return path

    fixture = 'dev.px86.encorecompatpatched'
    unpatched = app('u', fixture, macho())
    patched = app('p', fixture, macho(load='@loader_path/Frameworks/encore-lite/EncoreApps16.dylib'))
    unrelated = app('x', 'com.example.unrelated', macho())
    newer = app('n', 'com.example.encrypted-newer', macho(built=17, encrypted=1), minimum='17.0')
    trial = app('a', 'com.finalwire.aida64', macho(built=16), minimum='16.0', version='1117')
    trial_patched = app('ap', 'com.finalwire.aida64', macho(built=16, load='@loader_path/Frameworks/encore-lite/EncoreApps16.dylib'),
                        minimum='16.0', version='1117')
    trial_other = app('ao', 'com.finalwire.aida64', macho(built=16), minimum='16.0', version='1118')
    trial_failed = work / 'trial-failed.plist'
    trial_failed.write_bytes(plistlib.dumps({'left': [str(trial)], 'failed': {str(trial): 'why'}}))
    empty = work / 'empty.plist'
    empty.write_bytes(plistlib.dumps({'left': [], 'failed': {}}))
    left = work / 'left.plist'
    left.write_bytes(plistlib.dumps({'left': [str(unpatched)], 'failed': {}}))
    failed = work / 'failed.plist'
    failed.write_bytes(plistlib.dumps({'left': [str(unpatched)], 'failed': {str(unpatched): 'why'}}))
    failed_patched = work / 'failed-patched.plist'
    failed_patched.write_bytes(plistlib.dumps({'left': [], 'failed': {str(patched): 'stale'}}))
    stale = work / 'stale.plist'
    stale.write_bytes(plistlib.dumps({'left': [str(newer)], 'waits': [str(newer), str(unrelated)],
                                      'failed': {str(newer): 'should not stay', str(unrelated): 'nor this'}}))
    marks = work / 'marks'
    marks.mkdir()
    cases = [
        ('unpatched fixture', empty, unpatched, '1'),
        ('patched fixture', empty, patched, '0'),
        ('restored fixture', left, unpatched, '0'),
        ('failed fixture', failed, unpatched, '2'),
        ('patched fixture with stale failure', failed_patched, patched, '0'),
        ('unrelated', empty, unrelated, '0'),
        ('unrelated with stale records', stale, unrelated, '0'),
        ('encrypted newer', empty, newer, '0'),
        ('encrypted newer with stale records', stale, newer, '0'),
        ('allowed trial pending', empty, trial, '1'),
        ('allowed trial patched', empty, trial_patched, '0'),
        ('allowed trial wrong build', empty, trial_other, '0'),
        ('allowed trial failed', trial_failed, trial, '2'),
        ('wrong build failed record ignored', trial_failed, trial_other, '0'),
        ('missing state still holds fixture', work / 'none.plist', unpatched, '1'),
    ]
    for label, state, path, want in cases:
        got = subprocess.check_output([work / 'waits', str(state), str(marks), str(path)], text=True).strip()
        assert got == want, (label, got, want)
    print('%d fixture launch-gating cases passed' % len(cases))
