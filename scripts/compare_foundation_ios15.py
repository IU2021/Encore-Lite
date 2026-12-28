#!/usr/bin/env python3
"""Classify Foundation imports missing on iOS 15.6 by where iOS 15/16 provide them."""
import argparse
from collections import Counter
from pathlib import Path
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SYMBOL = re.compile(r"[\w$.]+")


def read_symbols(path):
    text = path.read_text()
    return set(SYMBOL.findall(text))


def load_folder(folder):
    result = {}
    for path in sorted(folder.glob('*.tbd')):
        result[path.stem] = read_symbols(path)
    return result


def demangle(names):
    tool = shutil.which('xcrun')
    if not tool:
        return dict(zip(names, names))
    proc = subprocess.run(['xcrun', 'swift-demangle', '--compact'], input='\n'.join(names) + '\n',
                          text=True, capture_output=True)
    if proc.returncode:
        return dict(zip(names, names))
    out = proc.stdout.splitlines()
    return dict(zip(names, out))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--imports', type=Path, default=ROOT / 'build/ios15/19G71/compat/ios15-imports.txt')
    parser.add_argument('--ios15', type=Path, default=ROOT / 'build/ios15/19G71/tbds')
    parser.add_argument('--ios16', type=Path, default=ROOT / 'build/sdk131/ios16_tbds')
    parser.add_argument('--out', type=Path, default=ROOT / 'build/ios15/19G71/compat/ios15-foundation-report.txt')
    args = parser.parse_args()

    missing = [line.split()[0] for line in args.imports.read_text().splitlines()
               if line.strip().endswith('(Foundation)')]
    old = load_folder(args.ios15)
    new = load_folder(args.ios16)
    old_overlay = old.get('libswiftFoundation.dylib', set()) | old.get('libswiftFoundation', set())
    old_foundation = old.get('Foundation', set())
    new_foundation = new.get('Foundation', set())
    new_overlay = new.get('libswiftFoundation.dylib', set()) | new.get('libswiftFoundation', set())
    print(f'ios15 libraries: {len(old)}, ios16 libraries: {len(new)}')
    print('ios15 Foundation symbols:', len(old_foundation), 'libswiftFoundation:', len(old_overlay))
    print('ios16 Foundation symbols:', len(new_foundation), 'libswiftFoundation:', len(new_overlay))

    # Index all older exports once for fallback search.
    others = {}
    for lib, symbols in old.items():
        if lib in ('Foundation', 'libswiftFoundation', 'libswiftFoundation.dylib'):
            continue
        others[lib] = symbols

    categories = {}
    details = []
    for symbol in missing:
        location = None
        if symbol in old_overlay:
            location = 'ios15:libswiftFoundation'
        else:
            for lib, symbols in others.items():
                if symbol in symbols:
                    location = 'ios15:' + lib
                    break
        if not location:
            present16 = []
            if symbol in new_foundation:
                present16.append('Foundation')
            if symbol in new_overlay:
                present16.append('libswiftFoundation')
            location = 'ios16:' + '+'.join(present16) if present16 else 'newer-than-ios16'
        categories[location] = categories.get(location, 0) + 1
        details.append((location, symbol))
    dem = demangle([s for _, s in details])
    counts = Counter(loc for loc, _ in details)
    lines = [f'{sum(counts.values())} Foundation imports',
             *[f'{k} {v}' for k, v in counts.most_common()], '']
    lines += [f'{loc}\t{dem[sym]}\t{sym}' for loc, sym in details]
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text('\n'.join(lines) + '\n')
    print('\n'.join(lines[:len(counts) + 2]))


if __name__ == '__main__':
    main()
