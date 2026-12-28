#!/usr/bin/env python3
"""Prepare public dependencies and build the on-device EncoreApps16 library.

  build_lite.py              iOS 16 library (build/mobile/EncoreApps16.dylib)
  build_lite.py --ios15      iOS 15.6 (19G71) library (build/ios15/19G71/compat/EncoreApps16.dylib)
"""
import argparse
from pathlib import Path
import subprocess
import sys

import build_local_compat as base

SCRIPTS = Path(__file__).resolve().parent
BUILD = base.ROOT / 'build'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--cache', type=Path, default=BUILD / 'ios16-cache/dyld_shared_cache_arm64',
                        help='main iOS 16 dyld shared cache file with its subcaches alongside')
    parser.add_argument('--prepared', action='store_true', help='Use already generated declarations')
    parser.add_argument('--ios15', action='store_true', help='Build the iOS 15.6 (19G71) host library')
    args = parser.parse_args()
    if not args.prepared and not args.cache.is_file():
        parser.error(f'No iOS 16 cache at {args.cache}. Pass --cache /path/to/dyld_shared_cache_arm64')
    if not (base.OPUS / 'lib/libopus.a').is_file():
        parser.error('Install Opus with brew install opus or set ENCORE_OPUS_PREFIX to its installation prefix.')

    def run(*args):
        subprocess.run(args, check=True, cwd=base.ROOT)

    swift = BUILD / 'modern/swiftrt/swift-6.4.2'
    if not all((swift / path).is_file() for path in ('include/swift/RemoteInspection/Records.h',
                                                    'stdlib/public/LLVMSupport/SmallVector.cpp',
                                                    'lib/Demangling/Demangler.cpp')):
        run('bash', SCRIPTS / 'modern/swiftrt/fetch_sources.sh')
    if not args.prepared:
        run(sys.executable, SCRIPTS / 'build_ios16_tbds.py', '--cache', args.cache.resolve())
    run(sys.executable, SCRIPTS / 'build_mobile.py', *(['--ios15'] if args.ios15 else []))
    print(BUILD / ('ios15/19G71/compat/EncoreApps16.dylib' if args.ios15 else 'mobile/EncoreApps16.dylib'))


if __name__ == '__main__':
    main()
