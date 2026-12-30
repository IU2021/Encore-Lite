#!/usr/bin/env python3
"""Build the fixture-scoped rootless test package from this tree, without the iOS 16/17 reference inputs.

Requires a Mac with Xcode command line tools, ldid, and the iOS 15.4.1 library from scripts/build_mobile.py --ios15.
This is only a device test aid, not a release package; bump TEST_REVISION for each rebuild installed on a device.
"""
import hashlib
import os
import platform
import shutil
import urllib.request
import subprocess
import sys
from pathlib import Path

import sys as _sys, traceback as _tb
def _hook(t, v, tb):
    print('::error::' + ''.join(_tb.format_exception(t, v, tb))[-1800:].replace(chr(10), ' | '), flush=True)
    _sys.__excepthook__(t, v, tb)
_sys.excepthook = _hook
print('::warning::stage start ' + __file__, flush=True)

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/ios15-test'
LIBRARY = ROOT / 'build/ios15/19E258/compat/EncoreApps16.dylib'
TWEAKS = 'Library/MobileSubstrate/DynamicLibraries/'
TEST_REVISION = 13


def base_version():
    for line in (ROOT / 'tweak/package/control').read_text().splitlines():
        if line.startswith('Version: '):
            return line.removeprefix('Version: ').strip()
    raise SystemExit('no Version in tweak/package/control')


def main():
    if not shutil.which('xcrun'):
        raise SystemExit('xcrun not found in PATH')
    if not shutil.which('ldid'):
        # Intel macOS runners have no Homebrew ldid bottle; fetch the Procursus build.
        arch = 'arm64' if platform.machine() == 'arm64' else 'x86_64'
        bindir = ROOT / 'build/tools'; bindir.mkdir(parents=True, exist_ok=True)
        target = bindir / 'ldid'
        url = 'https://github.com/ProcursusTeam/ldid/releases/download/v2.1.5-procursus7/ldid_macosx_' + arch
        print('fetching ldid', url, flush=True)
        urllib.request.urlretrieve(url, target)
        target.chmod(0o755)
        os.environ['PATH'] = str(bindir) + os.pathsep + os.environ['PATH']
    if not LIBRARY.is_file():
        raise SystemExit('missing %s: run scripts/build_mobile.py --ios15 first' % LIBRARY)
    sys.path.insert(0, str(ROOT / 'tweak'))
    import build

    build.OUT = OUT
    patcher = build.device(build.PATCHER, 'ios15-test/encore-patch', '-std=c++17', '-DENCORE_JAILBREAK=1',
                           entitlements=ROOT / 'tweak/patcher/entitlements.plist', minimum=0x0f0401)
    launch = build.device([ROOT / 'tweak/launch/EncoreLaunch.m'], 'ios15-test/EncoreLaunch.dylib', '-dynamiclib',
                          '-install_name', '/var/jb/' + TWEAKS + 'EncoreLaunch.dylib',
                          architectures=('arm64', 'arm64e'), minimum=0x0f0401)
    # Control panel app, retargeted to iOS 15.4 (official build_app.sh targets iOS 16 macabi).
    app_src = ROOT / 'tweak/app'
    panel = build.device([app_src / n for n in ('EncoreLite.m', 'DecryptDay.m', 'Install.m')],
                         'ios15-test/EncoreLite', '-framework', 'UIKit', '-framework', 'CoreGraphics',
                         '-framework', 'UserNotifications', '-framework', 'WebKit',
                         entitlements=app_src / 'entitlements.plist', minimum=0x0f0401)
    for binary in (patcher, launch, panel):
        imports = subprocess.check_output(['nm', '-u', str(binary)], text=True)
        bad = sorted({line.split()[-1] for line in imports.splitlines() if any(
            name in line for name in ('_objc_retain_x', '_objc_release_x', '_objc_claimAutoreleasedReturnValue'))})
        if bad:
            raise SystemExit('%s imports libobjc symbols missing from iOS 15.4.1: %s' % (binary.name, ', '.join(bad)))
    root = 'var/jb/'
    files = {
        root + 'usr/bin/encore-patch': (patcher.read_bytes(), 0o755),
        root + TWEAKS + 'EncoreLaunch.dylib': (launch.read_bytes(), 0o755),
        root + TWEAKS + 'EncoreLaunch.plist': ((ROOT / 'tweak/launch/EncoreLaunch.plist').read_bytes(), 0o644),
        root + 'Library/LaunchDaemons/dev.encore.patch.plist': (build.job(
            'dev.encore.patch', ['/var/jb/usr/bin/encore-patch', 'auto'],
            WatchPaths=['/var/containers/Bundle/Application', '/private/var/tmp/encore-choices'],
            StartInterval=1800, ProcessType='Interactive', EnablePressuredExit=False,
            StandardOutPath='/var/jb/var/log/encore-patch.log', StandardErrorPath='/var/jb/var/log/encore-patch.log',
            EnvironmentVariables={'PATH': '/var/jb/usr/bin:/var/jb/bin:/var/jb/usr/sbin:/var/jb/sbin:/usr/bin:/bin:/usr/sbin:/sbin'}), 0o644),
        root + 'usr/share/doc/encore-lite/LICENSE': ((ROOT / 'LICENSE').read_bytes(), 0o644),
    }
    files.update({root + name: (source.read_bytes(), 0o755) for name, source in build.ios15.programs(True).items()})
    files.update({root + name: (source.read_bytes(), 0o644) for name, source in build.ios15.texts(True).items()})
    app = root + 'Applications/EncoreLite.app/'
    files[app + 'EncoreLite'] = (panel.read_bytes(), 0o755)
    files[app + 'Info.plist'] = ((app_src / 'Info.plist').read_bytes().replace(
        b'<string>16.0</string>', b'<string>15.4</string>'), 0o644)
    for icon in ('AppIcon60x60@2x', 'AppIcon60x60@3x', 'mark@2x', 'mark@3x'):
        files[app + icon + '.png'] = ((app_src / 'icons' / (icon + '.png')).read_bytes(), 0o644)
    for lang in ('en', 'zh-Hans'):
        files[app + lang + '.lproj/Localizable.strings'] = (
            (app_src / (lang + '.lproj') / 'Localizable.strings').read_bytes(), 0o644)
    version = '%s-ios15test%d' % (base_version(), TEST_REVISION)
    fill = lambda name: (ROOT / 'tweak/package' / name).read_text().replace('@ARCHITECTURE@', 'iphoneos-arm64').replace(
        '@ROOT@', '/var/jb').replace('@FIRMWARE@', '15.4.1').replace('@SYSTEMS@', 'iOS 15.4.1').replace('@DARWIN@', '21.4.*').replace(
        '@STATE@', '/var/root/Library/encore-lite').encode()
    size = sum(len(data) for data, _ in files.values()) // 1024
    control = (
        'Package: dev.px86.encore-lite\nName: Encore Lite\nVersion: %s\nArchitecture: iphoneos-arm64\n'
        'Section: Tweaks\nMaintainer: DokuroMitsukai\nAuthor: DokuroMitsukai\n'
        'Depends: firmware (>= 15.4.1), firmware (<< 15.5), ldid, launchctl\n'
        'Conflicts: dev.px86.encore-lite-fixture\n'
        'Description: Minimal rootless test package for iOS 15.4.1 fixture and exact trial validation.\n'
        ' Only compatible with the fixture and compiled trial builds; not a release build.\n'
        'Installed-Size: %d\n' % (version, size))
    meta = {
        'control': (control.encode(), 0o644),
        'md5sums': (''.join('%s  %s\n' % (hashlib.md5(data).hexdigest(), name)
                            for name, (data, _) in sorted(files.items())).encode(), 0o644),
        'preinst': (fill('preinst'), 0o755),
        'postinst': (fill('postinst').replace(
            b'# Put the Encore Lite control app on the Home Screen (not supported on iOS 15.6 yet).\nif [ "$reset" = 1 ]; then',
            b'# Put the Encore Lite control app on the Home Screen.\nif true; then'), 0o755),
        'prerm': (fill('prerm'), 0o755),
        'postrm': (fill('postrm'), 0o755),
    }
    deb = b'!<arch>\n'
    for name, data in (('debian-binary', b'2.0\n'), ('control.tar.xz', build.archive(meta)), ('data.tar.xz', build.archive(files))):
        deb += ('%-16s%-12d%-6d%-6d%-8s%-10d`\n' % (name, build.TIME, 0, 0, '100644', len(data))).encode() + data + b'\n' * (len(data) % 2)
    out = OUT / ('dev.px86.encore-lite_%s_iphoneos-arm64.deb' % version)
    out.write_bytes(deb)
    print(out)
    print('sha256', hashlib.sha256(deb).hexdigest())


if __name__ == '__main__':
    main()
