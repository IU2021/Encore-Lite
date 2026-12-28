"""Route imports to the library that provides them on iOS 15.6.

Modern SDKs fold Swift overlays into frameworks; iOS 15.6 keeps some in
/usr/lib/swift/libswift*.dylib.  Build framework stubs without the moved
symbols and overlay stubs with them.
"""
from pathlib import Path
import re

FOUNDATION = '/System/Library/Frameworks/Foundation.framework/Foundation'
OVERLAY = '/usr/lib/swift/libswiftFoundation.dylib'
COREDATA = '/System/Library/Frameworks/CoreData.framework/CoreData'
COREDATA_OVERLAY = '/usr/lib/swift/libswiftCoreData.dylib'
CORE_FOUNDATION_OVERLAY = '/usr/lib/swift/libswiftCoreFoundation.dylib'
CORE_GRAPHICS_OVERLAY = '/usr/lib/swift/libswiftCoreGraphics.dylib'
ICU = '/usr/lib/libicucore.A.dylib'
ICU_SYMBOLS = {'_uloc_addLikelySubtags', '_uloc_minimizeSubtags', '_uloc_toLanguageTag'}


def read_symbols(path):
    names = set()
    for block in re.findall(r'symbols:\s*\[(.*?)\]', Path(path).read_text(), re.S):
        names.update(re.findall(r"'([^']+)'", block))
    return names


def write_stub(path, install_name, symbols):
    path.parent.mkdir(parents=True, exist_ok=True)
    entries = ', '.join("'%s'" % name for name in sorted(symbols))
    path.write_text("--- !tapi-tbd\ntbd-version: 4\ntargets: [ arm64-macos ]\n"
                    "install-name: '%s'\nexports:\n"
                    "  - targets: [ arm64-macos ]\n    symbols: [ %s ]\n...\n"
                    % (install_name, entries))


def _route_framework(ios15, ios16, link, framework, overlay_file, overlay_path,
                     exclude, libraries):
    old_framework = read_symbols(ios15 / (framework + '.tbd'))
    old_overlay = read_symbols(ios15 / overlay_file)
    new_framework = read_symbols(ios16 / (framework + '.tbd'))
    routed = old_overlay - old_framework
    other = set()
    for path in ios15.glob('*.tbd'):
        if path.name not in exclude:
            other |= read_symbols(path)
    # iOS 16's framework declaration includes libobjc and other re-exports.
    runtime = {name for name in new_framework if name.startswith('_objc_')}
    write_stub(link / (framework + '.framework') / (framework + '.tbd'),
               f'/System/Library/Frameworks/{framework}.framework/{framework}',
               old_framework | (new_framework - routed - other - runtime))
    overlay = link / overlay_file
    write_stub(overlay, overlay_path, routed)
    libraries.append(overlay)
    return routed


def prepare_link_stubs(work, ios15_tbds, ios16_tbds):
    """Return the -F directory and extra link library stubs for an iOS 15.6 host."""
    ios15, ios16, work = (Path(p) for p in (ios15_tbds, ios16_tbds, work))
    link = work / 'ios15-link'
    libraries = []
    routed = _route_framework(
        ios15, ios16, link, 'Foundation', 'libswiftFoundation.dylib.tbd', OVERLAY,
        {'Foundation.tbd', 'libswiftFoundation.dylib.tbd'}, libraries)
    if not routed:
        raise ValueError('No Foundation symbols found in the iOS 15.6 Swift overlay')
    routed_coredata = _route_framework(
        ios15, ios16, link, 'CoreData', 'libswiftCoreData.dylib.tbd', COREDATA_OVERLAY,
        {'CoreData.tbd', 'libswiftCoreData.dylib.tbd'}, libraries)
    # CGFloat moved from libswiftCoreGraphics into libswiftCoreFoundation.
    old_cf = read_symbols(ios15 / 'libswiftCoreFoundation.dylib.tbd') \
        if (ios15 / 'libswiftCoreFoundation.dylib.tbd').is_file() else set()
    old_cg = read_symbols(ios15 / 'libswiftCoreGraphics.dylib.tbd') \
        if (ios15 / 'libswiftCoreGraphics.dylib.tbd').is_file() else set()
    moved_cg = old_cg - old_cf
    if old_cf:
        core_foundation = link / 'libswiftCoreFoundation.dylib.tbd'
        write_stub(core_foundation, CORE_FOUNDATION_OVERLAY, old_cf)
        libraries.append(core_foundation)
    icu = link / 'libicucore.A.dylib.tbd'
    write_stub(icu, ICU, ICU_SYMBOLS)
    libraries.append(icu)
    return {'frameworks': link, 'overlay': link / 'libswiftFoundation.dylib.tbd',
            'coredata_overlay': link / 'libswiftCoreData.dylib.tbd',
            'routed': routed, 'routed_coredata': routed_coredata,
            'moved_coregraphics': moved_cg, 'libraries': libraries}
