#!/usr/bin/env python3
"""Build the ordinary unencrypted iOS 16 fixture app without test-only Encore linkage."""
import argparse
from hashlib import sha256
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'diagnostics/compat-fixture'
DEFAULT_WORK = ROOT / 'build/fixture-ordinary'
NAME = 'EncoreCompatFixture'
DEFAULT_BUNDLE_ID = 'dev.px86.encorecompatpatched'
DEFAULT_DISPLAY_NAME = 'Encore Patched Fixture'


def run(args, **kwargs):
    subprocess.run([str(a) for a in args], check=True, **kwargs)


def output(*args):
    return subprocess.check_output([str(a) for a in args], text=True)


def sign(path, entitlements):
    ldid = shutil.which('ldid')
    if ldid:
        for extra in (['-Cadhoc'], []):
            if subprocess.run([ldid, *extra, f'-S{entitlements}', str(path)], capture_output=True).returncode == 0:
                return
        raise SystemExit(f'ldid failed to sign {path}')
    run(['codesign', '-f', '-s', '-', '--entitlements', entitlements, path])
    run(['codesign', '--verify', '--strict', path])


def build(work=DEFAULT_WORK, *, bundle_id=DEFAULT_BUNDLE_ID, display_name=DEFAULT_DISPLAY_NAME,
          short_version='1.1', build_number='2', revision='base'):
    work = Path(work)
    if work.exists():
        shutil.rmtree(work)
    app = work / (NAME + '.app')
    app.mkdir(parents=True)
    sdk = output('xcrun', '--sdk', 'iphoneos', '--show-sdk-path').strip()

    main_obj = work / 'main.o'
    swift_obj = work / 'Fixture.o'
    run(['xcrun', '--sdk', 'iphoneos', 'clang', '-target', 'arm64-apple-ios16.0', '-isysroot', sdk,
         '-mcpu=apple-a9', '-fobjc-arc', '-O2', '-Wall', '-Werror', '-c',
         SOURCE / 'main.m', '-o', main_obj])
    swift_flags = ['xcrun', '--sdk', 'iphoneos', 'swiftc', '-sdk', sdk,
                   '-target', 'arm64-apple-ios16.0', '-target-cpu', 'apple-a9',
                   '-swift-version', '5', '-O', '-parse-as-library', '-no-stdlib-rpath',
                   '-Xfrontend', '-disable-availability-checking']
    run([*swift_flags, '-emit-object', SOURCE / 'Fixture.swift', '-o', swift_obj])
    executable = app / NAME
    run([*swift_flags, swift_obj, main_obj, '-framework', 'UIKit', '-framework', 'Foundation',
         '-o', executable])

    info = plistlib.loads((SOURCE / 'Info.plist').read_bytes())
    info['CFBundleIdentifier'] = bundle_id
    info['CFBundleDisplayName'] = display_name
    info['CFBundleShortVersionString'] = short_version
    info['CFBundleVersion'] = str(build_number)
    info['EncoreFixtureRevision'] = revision
    info['MinimumOSVersion'] = '16.0'
    (app / 'Info.plist').write_bytes(plistlib.dumps(info))
    entitlements = plistlib.loads((SOURCE / 'entitlements.plist').read_bytes())
    entitlements['application-identifier'] = bundle_id
    ent_path = work / 'entitlements.plist'
    ent_path.write_bytes(plistlib.dumps(entitlements))
    sign(executable, ent_path)
    return app


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=DEFAULT_WORK)
    parser.add_argument('--bundle-id', default=DEFAULT_BUNDLE_ID)
    parser.add_argument('--display-name', default=DEFAULT_DISPLAY_NAME)
    parser.add_argument('--short-version', default='1.1')
    parser.add_argument('--build', default='2')
    parser.add_argument('--revision', default='base')
    args = parser.parse_args()
    app = build(args.out, bundle_id=args.bundle_id, display_name=args.display_name,
                short_version=args.short_version, build_number=args.build, revision=args.revision)
    executable = app / NAME
    print(f'app {app}')
    print(f'exe_sha256 {sha256(executable.read_bytes()).hexdigest()}')
    print('\n'.join(output('xcrun', 'vtool', '-show-build', executable).strip().splitlines()[-5:]))


if __name__ == '__main__':
    main()
