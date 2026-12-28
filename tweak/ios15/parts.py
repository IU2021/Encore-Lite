"""The experimental iOS 15.4.1 half for rootless (built with the 19E258 reference inputs): the Lite library and its rewriter tables."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'build/ios15/19E258'
LIBRARY = BUILD / 'compat/EncoreApps16.dylib'
SYSTEM = '15.4'


def programs(embeds, _side_by_side=None):
    if not embeds:
        return {}
    if not LIBRARY.is_file():
        raise FileNotFoundError(f'build the iOS 15.4.1 library first: {LIBRARY}')
    return {f'usr/lib/encore-lite/{SYSTEM}/EncoreApps16.dylib': LIBRARY}


def texts(embeds, _data=None):
    if not embeds:
        return {}
    out = BUILD / 'data'
    out.mkdir(parents=True, exist_ok=True)
    catalog = out / 'catalog.tsv'
    override = BUILD / 'compat/catalog.tsv'
    catalog.write_bytes(override.read_bytes() if override.is_file() else b'')
    forced = out / 'forced.txt'
    forced.write_bytes((ROOT / 'shims/mobile/forced.txt').read_bytes())
    split = out / 'split-overlays.txt'
    split.write_bytes(b''.join((ROOT / p).read_bytes() for p in (
        'shims/swift-darwin/errno.txt', 'shims/swift-darwin/stdio.txt', 'shims/swift-signal/reexports.txt')))
    return {f'usr/share/encore-lite/{SYSTEM}/{p.name}': p for p in (catalog, forced, split)}
