#!/usr/bin/env python3
"""Host selection and capability gates for the iOS 15 half (System.h, Capabilities.h), on the Mac."""
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TWEAK = ROOT / 'tweak'
MAIN = r'''
#import "System.h"
#import "Capabilities.h"
static void show(const ELSystem *s, int live) {
    if (!s) { printf("0 0 0 0 0 0 0 0 0 0 0 0 0\n"); return; }
    uint32_t bits = s->capabilities;
#define FLAG(cap) (live ? (ELCapabilityEnabled(cap) ? 1 : 0) : ((bits & cap) ? 1 : 0))
    printf("%d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d\n", s->major, s->oldestMinor, s->newestMinor,
           FLAG(ELCapPatch), FLAG(ELCapAutomatic), FLAG(ELCapLaunchGating), FLAG(ELCapInstaller),
           FLAG(ELCapStore), FLAG(ELCapEncrypted), FLAG(ELCapExport), FLAG(ELCapWidgets),
           (live ? (ELBundleAllowed(@"dev.px86.encorecompatpatched", @"8") ? 1 : 0) : 0),
           (live ? (ELBundleAllowed(@"com.example.unrelated", @"1") ? 1 : 0) : 0),
           (live ? (ELBundleAllowed(@"com.finalwire.aida64", @"1117") ? 1 : 0) : 0),
           (live ? (ELBundleAllowed(@"com.finalwire.aida64", @"1118") ? 1 : 0) : 0),
           (live ? (ELBundleAllowed(@"com.amazon.Amazon", @"910926.0") ? 1 : 0) : 0));
#undef FLAG
}
int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc == 4 && !strcmp(argv[1], "for")) {
            NSOperatingSystemVersion v = {atoi(argv[2]), atoi(argv[3]), 0};
            show(ELSystemFor(v), 0);
        } else if (argc == 2 && !strcmp(argv[1], "here")) {
            show(ELSystemHere(), 1);
        }
    }
    return 0;
}
'''


def main():
    with tempfile.TemporaryDirectory() as folder:
        work = Path(folder)
        (work / 'main.m').write_text(MAIN)
        binary = work / 'systems'
        subprocess.run(['clang', '-fobjc-arc', '-Wall', '-Werror', '-framework', 'Foundation', '-I', TWEAK,
                        work / 'main.m', '-o', binary], check=True)

        def run(args, env=None):
            out = subprocess.check_output([binary, *args], text=True, env=env).split()
            return (int(out[0]), int(out[1]), int(out[2])) if out else (0, 0, 0)

        unsupported = (0, 0, 0)
        cases = {
            (15, 5): unsupported, (15, 6): (15, 6, 6), (15, 7): unsupported,
            (16, 0): (16, 0, -1), (16, 7): (16, 0, -1),
            (17, 0): (17, 0, 3), (17, 3): (17, 0, 3), (17, 4): unsupported,
            (18, 0): unsupported,
        }
        for (major, minor), want in cases.items():
            got = run(['for', str(major), str(minor)])
            assert got == want, ((major, minor), got, want)
        assert run(['for', '15', '6']) == (15, 6, 6)
        # iOS 15.6 enables only fixture patching so far; every other shared feature stays disabled.
        flags = subprocess.check_output([binary, 'for', '15', '6'], text=True).split()
        assert flags[3:11] == ['1', '1', '1', '0', '0', '0', '0', '0'], flags
        for env, want in [({}, (16, 0, -1)), ({'ENCORE_SYSTEM': '16'}, (16, 0, -1)),
                          ({'ENCORE_SYSTEM': '15.6'}, (15, 6, 6)), ({'ENCORE_SYSTEM': '15.5'}, unsupported),
                          ({'ENCORE_SYSTEM': '17'}, (17, 0, 3)), ({'ENCORE_SYSTEM': '17.3'}, (17, 0, 3)),
                          ({'ENCORE_SYSTEM': '17.4'}, unsupported), ({'ENCORE_SYSTEM': '99'}, unsupported),
                          ({'ENCORE_SYSTEM': 'bogus'}, unsupported)]:
            got = run(['here'], env={**os.environ, **env})
            assert got == want, (env, got, want)
        allow = subprocess.check_output([binary, 'here'], text=True, env={**os.environ, 'ENCORE_SYSTEM': '15.6'}).split()
        assert allow[-5:] == ['1', '0', '1', '0', '0'], allow
        allow = subprocess.check_output([binary, 'here'], text=True, env={**os.environ, 'ENCORE_SYSTEM': '16'}).split()
        assert allow[-5:] == ['1', '1', '1', '1', '1'], allow
        print('%d host-selection cases passed' % (len(cases) + 9))


if __name__ == '__main__':
    main()
