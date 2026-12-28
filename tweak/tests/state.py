#!/usr/bin/env python3
"""Check how `encore-patch auto` starts and ends, with a made-up phone on the Mac: a state folder that is a link to nowhere, and runs that
are started although nothing is new (issue 110). On RootHide such a run must not write anything, or launchd starts the next one for it.
"""
import os
import plistlib
import struct
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

TOOL = Path(__file__).resolve().parents[2] / 'build/tweak/host/encore-patch'


class Phone:
    def __init__(self, root, system='16'):
        self.root, self.system, self.more = root, system, {}
        self.apps, self.state = root / 'var/containers/Bundle/Application', root / 'var/lib/encore-lite'
        self.choices, self.log = root / 'private/var/tmp/encore-choices', root / 'var/log/encore-patch.log'
        for p in (self.apps / '.jbroot-0123', self.state.parent, self.choices.parent, self.log.parent):
            p.mkdir(parents=True)

    def auto(self):
        """As launchd starts it. Says whether it was a whole run: that takes four seconds at least."""
        began = time.time()
        with self.log.open('a') as log:
            self.code = subprocess.run([TOOL, 'auto'], stdout=log, stderr=log, timeout=50,
                                       env={**os.environ, 'ENCORE_TEST_ROOT': str(self.root), 'ENCORE_SYSTEM': self.system, **self.more}).returncode
        return time.time() - began > 3.5

    def app(self, uuid, program=True, *, identifier=None, minimum='99.0', encrypted=True, load=None, version='1'):
        """One for an iOS that no Mac has either: it is listed, and nothing is done to it."""
        path = self.apps / uuid / 'App.app'
        path.mkdir(parents=True)
        (path / 'Info.plist').write_bytes(plistlib.dumps({'CFBundleExecutable': 'App', 'CFBundleIdentifier': identifier or 'com.example.' + uuid.lower(),
                                                          'MinimumOSVersion': minimum, 'CFBundleVersion': version}))
        if program:
            self.program(path, encrypted=encrypted, load=load)
        return path

    @staticmethod
    def program(path, encrypted=True, load=None):
        commands = struct.pack('<6I', 0x32, 24, 2, 15 << 16, 0, 0) + struct.pack('<6I', 0x2c, 24, 0x4000, 0x4000, 1 if encrypted else 0, 0)
        ncmds = 2
        if load:
            raw = load.encode() + b'\0'
            size = (24 + len(raw) + 7) & ~7
            commands += struct.pack('<6I', 0xc, size, 24, 0, 0, 0) + raw.ljust(size - 24, b'\0')
            ncmds += 1
        (path / 'App').write_bytes(struct.pack('<8I', 0xFEEDFACF, 0x100000C, 0, 2, ncmds, len(commands), 0, 0) + commands)

    def listed(self):
        return {a['id'] for a in plistlib.loads((self.state / 'status.plist').read_bytes())}

    def everything(self):
        """What launchd would take for a change."""
        return {p: (s.st_ino, s.st_mtime_ns, s.st_ctime_ns, s.st_size) for p in [self.root, *self.root.rglob('*')] for s in [p.lstat()]}


def quiet(phone, what):
    before = phone.everything()
    assert not phone.auto() and phone.code == 0, what + ': a whole run, although nothing is new'
    assert phone.everything() == before, what + ': it wrote something'


def whole(phone, what):
    assert phone.auto() and phone.code == 0, what + ': should have been a whole run'


def link(phone, target, aside=True):
    phone.state.symlink_to(target)
    phone.app('A')
    whole(phone, 'first')
    assert phone.state.is_symlink() != aside and phone.listed() == {'com.example.a'}
    kept = phone.state.with_name('encore-lite.broken')
    assert kept.is_symlink() == aside
    if aside:
        assert os.readlink(kept) == str(target) and str(target) in phone.log.read_text()
    quiet(phone, 'after a link')


def nowhere(phone): link(phone, phone.root / 'var/gone/encore-lite')
def itself(phone): link(phone, phone.state)


def somewhere(phone):
    (phone.root / 'kept').mkdir()
    (phone.root / 'kept/skip.plist').write_bytes(plistlib.dumps(['com.example.other']))
    link(phone, phone.root / 'kept', aside=False)
    assert plistlib.loads((phone.state / 'skip.plist').read_bytes()) == ['com.example.other']


def a_file(phone):
    phone.state.write_text('x')
    phone.state.with_name('encore-lite.broken').write_text('older')
    whole(phone, 'file')
    assert phone.state.is_dir() and phone.state.with_name('encore-lite.broken-2').read_text() == 'x'
    assert phone.state.with_name('encore-lite.broken').read_text() == 'older'


def impossible(phone):
    """Its reason is said once, not each time: the log is below what launchd watches."""
    phone.state.parent.rmdir()
    phone.state.parent.write_text('')
    assert not phone.auto() and phone.code == 1
    said = phone.log.read_text()
    assert said.startswith('encore-patch: cannot create ') and said.count('\n') == 1 and 'irectory' in said, said
    before = phone.everything()
    assert not phone.auto() and phone.code == 1 and phone.everything() == before, phone.log.read_text()


def arrival(phone):
    phone.app('A')
    whole(phone, 'first')
    (phone.apps / '.jbroot-0123/new').write_text('x')
    quiet(phone, "RootHide's folder")
    phone.app('B')
    whole(phone, 'new app')
    assert phone.listed() == {'com.example.a', 'com.example.b'}
    quiet(phone, 'after an app')


def replaced(phone):
    path = phone.app('A')
    whole(phone, 'first')
    phone.program(path)
    whole(phone, 'another program')
    phone.state.joinpath('status.plist').unlink()
    whole(phone, 'no list')
    quiet(phone, 'after a list')


def asked(phone):
    whole(phone, 'first')
    (phone.choices / 'clean').write_text('clean')
    whole(phone, 'request')
    (phone.choices / '.manual').write_text('')
    whole(phone, 'manual')
    quiet(phone, 'after manual')


def later(phone):
    whole(phone, 'first')
    seen = phone.state / 'seen'
    began, rest = seen.read_text().split('\n', 1)
    seen.write_text('%d\n%s' % (int(began) - 1600, rest))
    quiet(phone, 'after 27 minutes')
    for other in (int(began) - 1750, int(began) + 9000):
        seen.write_text('%d\n%s' % (other, rest))
        whole(phone, 'time')


def late(phone):
    """iOS 17: the program comes long after its folder, which stays as it was."""
    path = phone.app('A', program=False)
    timer = threading.Timer(8, phone.program, [path])
    timer.start()
    whole(phone, 'waiting')
    assert (path / 'App').exists() and phone.listed() == {'com.example.a'}
    quiet(phone, 'after waiting')


def libraries(phone):
    """An app for an old iOS is listed if a library in it was built for a newer one than this and cannot start without what this one lacks."""
    stub = phone.root / 'System.tbd'
    stub.write_text("--- !tapi-tbd\ntbd-version: 4\ntargets: [ arm64-ios ]\ninstall-name: '/usr/lib/libSystem.B.dylib'\nexports:\n"
                    "  - targets: [ arm64-ios ]\n    symbols: [ _encore_not_there, _getpid, dyld_stub_binder ]\n...\n")
    code = {'lacks': 'int encore_not_there(void); int f(void) { return encore_not_there(); }', 'has': 'int getpid(void); int f(void) { return getpid(); }',
            'weak': 'int encore_not_there(void) __attribute__((weak_import)); int f(void) { return encore_not_there ? 1 : 0; }'}
    for name, version in (('lacks', '99.0'), ('has', '99.0'), ('weak', '99.0'), ('old', '15.0')):
        path = phone.app(name)
        info = plistlib.loads((path / 'Info.plist').read_bytes())
        (path / 'Info.plist').write_bytes(plistlib.dumps({**info, 'MinimumOSVersion': '15.0'}))
        framework = path / 'Frameworks/Kit.framework'
        framework.mkdir(parents=True)
        (framework / 'Info.plist').write_bytes(plistlib.dumps({'CFBundleExecutable': 'Kit'}))
        (framework / 'Kit.c').write_text(code.get(name, code['lacks']))
        subprocess.run(['clang', '-target', 'arm64-apple-ios' + version, '-dynamiclib', '-nostdlib', '-isysroot', '/', framework / 'Kit.c', stub, '-o', framework / 'Kit'], check=True, capture_output=True)
    whole(phone, 'libraries')
    listed = {a['id']: a for a in plistlib.loads((phone.state / 'status.plist').read_bytes())}
    assert set(listed) == {'com.example.lacks'} and listed['com.example.lacks']['minimum'] == '99.0', listed
    waits = plistlib.loads((phone.choices.parent / 'encore-launch.plist').read_bytes())['waits']
    assert [Path(p).parent.name for p in waits] == ['lacks'], waits


def anyway(phone):
    """An app that runs without a patch is left as it is, unless that is asked for or it was patched before (HEPIQ, which lost its patch in an update)."""
    phone.more = {'ENCORE_TEST_IOS': '16.7' if phone.system == '16' else '17.3'}
    path = phone.app('A')
    (path / 'Info.plist').write_bytes(plistlib.dumps({**plistlib.loads((path / 'Info.plist').read_bytes()), 'MinimumOSVersion': '18.0'}))

    def state():
        return {a['id']: a['state'] for a in plistlib.loads((phone.state / 'status.plist').read_bytes())}['com.example.a']

    whole(phone, 'first')
    assert state() == 'runs' and 'decrypting' not in phone.log.read_text()
    (phone.choices / 'com.example.a').write_text('adapt')
    whole(phone, 'asked for')           # as far as it gets here: there is no helper that decrypts
    error = plistlib.loads((phone.state / 'result.plist').read_bytes())['com.example.a']['error']
    assert error.startswith('decryption failed') and state() == 'runs', (error, state())
    record = phone.state / 'apps/com.example.a/record.plist'
    record.parent.mkdir(parents=True, exist_ok=True)
    record.write_bytes(plistlib.dumps({'path': 'of the version before', 'version': '0', 'files': [], 'embedded': [], 'decrypted': False}))
    (phone.state / 'failures.plist').unlink()       # of asking: it counts as three tries
    tried = phone.log.read_text().count('decrypting')
    phone.program(path)
    os.utime(path)
    whole(phone, 'patched before')
    assert state() in ('waiting', 'failed') and phone.log.read_text().count('decrypting') > tried, state()


FIXTURE = 'dev.px86.encorecompatpatched'


def snapshot(path):
    return {str(p.relative_to(path)): (s.st_ino, s.st_mtime_ns, s.st_ctime_ns, s.st_size, p.read_bytes() if p.is_file() and not p.is_symlink() else None)
            for p in [path, *sorted(path.rglob('*'))] for s in [p.lstat()]}


def isolated(phone):
    """iOS 15.6 allows only the fixture: unrelated apps and stale launch records are never listed, held or changed."""
    phone.more = {'ENCORE_TEST_IOS': '15.6'}
    fixture = phone.app('F', identifier=FIXTURE, minimum='15.6', encrypted=False,
                        load='@loader_path/Frameworks/encore-lite/EncoreApps16.dylib')
    encrypted = phone.app('E', identifier='com.example.encrypted', minimum='17.0', encrypted=True)
    unrelated = phone.app('U', identifier='com.example.unrelated', minimum='16.0', encrypted=False)
    phone.state.mkdir(parents=True)
    state = phone.choices.parent / 'encore-launch.plist'
    state.write_bytes(plistlib.dumps({
        'left': [str(unrelated), str(encrypted)], 'waits': [str(unrelated), str(encrypted)],
        'failed': {str(unrelated): 'stale', str(encrypted): 'stale'},
    }))
    (phone.state / 'status.plist').write_bytes(plistlib.dumps([
        {'id': 'com.example.unrelated', 'name': 'Unrelated', 'minimum': '16.0', 'state': 'waiting',
         'restorable': False, 'kept': 0, 'version': '1'},
    ]))
    before = {p: snapshot(p) for p in (fixture, encrypted, unrelated)}
    whole(phone, 'iOS 15 first')
    assert phone.listed() == {FIXTURE}, phone.listed()
    assert plistlib.loads(state.read_bytes()) == {'left': [], 'waits': [], 'failed': {}}, plistlib.loads(state.read_bytes())
    assert all(snapshot(p) == before[p] for p in before), 'iOS 15 changed an unrelated or allowed app'
    quiet(phone, 'iOS 15 after an unrelated app')


def trialPolicy(phone):
    """iOS 15.6 allows the fixture and the exact AIDA64 trial build; other builds and apps stay untouched."""
    phone.more = {'ENCORE_TEST_IOS': '15.6'}
    patched = '@loader_path/Frameworks/encore-lite/EncoreApps16.dylib'
    fixture = phone.app('F', identifier=FIXTURE, minimum='15.6', encrypted=False, load=patched)
    trial = phone.app('A', identifier='com.finalwire.aida64', minimum='16.0', encrypted=False, load=patched,
                      version='1117')
    wrong = phone.app('W', identifier='com.finalwire.aida64', minimum='16.0', encrypted=False, load=patched,
                      version='1118')
    amazon = phone.app('M', identifier='com.amazon.Amazon', minimum='16.0', encrypted=False, load=patched,
                       version='910926.0')
    unrelated = phone.app('U', identifier='com.example.unrelated', minimum='16.0', encrypted=False, load=patched)
    before = {p: snapshot(p) for p in (fixture, trial, wrong, amazon, unrelated)}
    whole(phone, 'iOS 15 trial policy')
    assert phone.listed() == {FIXTURE, 'com.finalwire.aida64'}, phone.listed()
    assert all(snapshot(p) == before[p] for p in before), 'policy changed an app'
    status = {a['id']: a for a in plistlib.loads((phone.state / 'status.plist').read_bytes())}
    assert set(status) == {FIXTURE, 'com.finalwire.aida64'}, status
    quiet(phone, 'iOS 15 after trial policy')


def exportBlocked(phone):
    """Export fails before mutation both from the command line and from a queued request."""
    phone.more = {'ENCORE_TEST_IOS': '15.6'}
    fixture = phone.app('F', identifier=FIXTURE, minimum='15.6', encrypted=False,
                        load='@loader_path/Frameworks/encore-lite/EncoreApps16.dylib')
    before = snapshot(fixture)
    env = {**os.environ, 'ENCORE_TEST_ROOT': str(phone.root), 'ENCORE_SYSTEM': '15.6', 'ENCORE_TEST_IOS': '15.6'}
    result = subprocess.run([TOOL, 'export', FIXTURE], capture_output=True, text=True, timeout=20, env=env)
    assert result.returncode == 1 and 'exporting is not supported on iOS 15' in result.stderr, (result.returncode, result.stderr)
    exports = phone.root / 'private/var/tmp/encore-exports'
    assert not exports.exists() and snapshot(fixture) == before
    phone.choices.mkdir()
    (phone.choices / FIXTURE).write_text('export')
    whole(phone, 'iOS 15 export request')
    said = plistlib.loads((phone.state / 'result.plist').read_bytes())[FIXTURE]
    assert said['action'] == 'export' and 'exporting is not supported on iOS 15' in said['error'], said
    assert not exports.exists() and snapshot(fixture) == before


def main():
    cases = [(c, '16') for c in (anyway, libraries, nowhere, itself, somewhere, a_file, impossible, arrival, replaced, asked, later)] + [(c, '17') for c in (nowhere, late, arrival, anyway)]
    cases += [(c, '15.6') for c in (isolated, trialPolicy, exportBlocked)]

    def one(case):
        with tempfile.TemporaryDirectory(prefix='encore-state') as d:
            phone = Phone(Path(d).resolve(), case[1])
            try:
                case[0](phone)
            except Exception as e:
                return '%s on iOS %s: %r\n%s' % (case[0].__name__, case[1], e, phone.log.read_text() if phone.log.exists() else '')

    with ThreadPoolExecutor(len(cases)) as pool:         # they mostly sleep
        wrong = [w for w in pool.map(one, cases) if w]
    print('\n'.join(wrong) or '%d cases of how a run starts and ends' % len(cases))
    sys.exit(bool(wrong))


if __name__ == '__main__':
    main()
