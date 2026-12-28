#!/usr/bin/env python3
"""Build the signed EncoreLoaderProbe.app / IPA for iOS 15.6."""
from hashlib import sha256
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'diagnostics/loader-probe'
LIBRARY = ROOT / 'build/ios15/19G71/compat/EncoreApps16.dylib'
WORK = ROOT / 'build/loader-probe'


def run(args, **kwargs):
    subprocess.run([str(a) for a in args], check=True, **kwargs)


def main():
    if not LIBRARY.is_file():
        raise SystemExit(f'Missing {LIBRARY}; build the library first')
    if WORK.exists():
        shutil.rmtree(WORK)
    payload = WORK / 'stage/Payload'
    app = payload / 'EncoreLoaderProbe.app'
    frameworks = app / 'Frameworks'
    frameworks.mkdir(parents=True)
    sdk = subprocess.check_output(['xcrun', '--sdk', 'iphoneos', '--show-sdk-path'], text=True).strip()
    executable = app / 'EncoreLoaderProbe'
    run(['xcrun', '--sdk', 'iphoneos', 'clang', '-target', 'arm64-apple-ios15.6',
         '-Werror=unguarded-availability-new', '-isysroot', sdk, '-mcpu=apple-a9', '-fobjc-arc',
         '-O2', '-Wall', '-framework', 'UIKit', '-framework', 'Foundation',
         SOURCE / 'main.m', '-o', executable])
    shutil.copy2(SOURCE / 'Info.plist', app / 'Info.plist')
    shutil.copy2(LIBRARY, frameworks / 'EncoreApps16.dylib')

    # Sign the dylib and app so platform-application entitlements survive on RootHide.
    ldid = shutil.which('ldid')
    if ldid:
        signed = False
        for extra in (['-Cadhoc'], []):
            result = subprocess.run([ldid, *extra, f'-S{SOURCE / "entitlements.plist"}', str(executable)],
                                    capture_output=True, text=True)
            if result.returncode == 0:
                signed = True
                break
        if not signed:
            raise SystemExit('ldid failed to sign EncoreLoaderProbe')
        for extra in (['-Cadhoc'], []):
            result = subprocess.run([ldid, *extra, str(frameworks / 'EncoreApps16.dylib')],
                                    capture_output=True, text=True)
            if result.returncode == 0:
                break
        else:
            raise SystemExit('ldid failed to sign the embedded dylib')
    else:
        run(['codesign', '-f', '-s', '-', '--entitlements', SOURCE / 'entitlements.plist', executable])
        run(['codesign', '-f', '-s', '-', frameworks / 'EncoreApps16.dylib'])

    ipa = WORK / 'EncoreLoaderProbe.ipa'
    run(['ditto', '-c', '-k', '--sequesterRsrc', '--keepParent', 'Payload', ipa], cwd=WORK / 'stage')
    app_zip = WORK / 'EncoreLoaderProbe.app.zip'
    run(['ditto', '-c', '-k', '--sequesterRsrc', '--keepParent', 'EncoreLoaderProbe.app', app_zip], cwd=payload)
    info = [
        'EncoreLoaderProbe iOS 15.6 loader probe',
        f'dylib_sha256 {sha256(LIBRARY.read_bytes()).hexdigest()}',
        f'ipa_sha256 {sha256(ipa.read_bytes()).hexdigest()}',
        f'exe_sha256 {sha256(executable.read_bytes()).hexdigest()}',
        'install: unzip EncoreLoaderProbe.ipa and copy Payload/EncoreLoaderProbe.app into /Applications, or install the IPA with TrollStore/AppSync, then uicache.',
        'RootHide: put _TrollStoreLite beside the app if your installer does not create it.',
        'result: Documents/EncoreLoaderProbe.plist and Documents/EncoreLoaderProbe.json',
    ]
    (WORK / 'probe-info.txt').write_text('\n'.join(info) + '\n')
    print('\n'.join(info))


if __name__ == '__main__':
    main()
