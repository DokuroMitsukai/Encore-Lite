"""Route Foundation imports to the library that provides them on iOS 15.6.

The modern SDK links Swift Foundation APIs into Foundation.framework; iOS 15.6 keeps the
older Swift overlay in /usr/lib/swift/libswiftFoundation.dylib.  Build a Foundation stub
from the newer exports minus the moved symbols, and a libswiftFoundation stub with them.
"""
from pathlib import Path
import re

FOUNDATION = '/System/Library/Frameworks/Foundation.framework/Foundation'
OVERLAY = '/usr/lib/swift/libswiftFoundation.dylib'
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


def prepare_link_stubs(work, ios15_tbds, ios16_tbds):
    """Return the -F directory and the overlay stub to link for an iOS 15.6 host."""
    ios15, ios16, work = (Path(p) for p in (ios15_tbds, ios16_tbds, work))
    old_foundation = read_symbols(ios15 / 'Foundation.tbd')
    overlay_file = ios15 / 'libswiftFoundation.dylib.tbd'
    if not overlay_file.is_file():
        raise FileNotFoundError(overlay_file)
    old_overlay = read_symbols(overlay_file)
    new_foundation = read_symbols(ios16 / 'Foundation.tbd')
    routed = old_overlay - old_foundation
    if not routed:
        raise ValueError('No Foundation symbols found in the iOS 15.6 Swift overlay')
    # iOS 16's Foundation declaration includes re-exports from libobjc and other
    # libraries; keep those bound to their iOS 15.6 providers.
    other = set()
    for path in ios15.glob('*.tbd'):
        if path.name not in ('Foundation.tbd', 'libswiftFoundation.dylib.tbd'):
            other |= read_symbols(path)
    # libobjc is not in the generated declaration folder, yet iOS 16's
    # Foundation export list also lists its runtime entry points.
    runtime = {name for name in new_foundation if name.startswith('_objc_')}
    link = work / 'ios15-link'
    write_stub(link / 'Foundation.framework/Foundation.tbd', FOUNDATION,
               old_foundation | (new_foundation - routed - other - runtime))
    overlay = link / 'libswiftFoundation.dylib.tbd'
    write_stub(overlay, OVERLAY, routed)
    icu = link / 'libicucore.A.dylib.tbd'
    write_stub(icu, ICU, ICU_SYMBOLS)
    return {'frameworks': link, 'overlay': overlay, 'icu': icu,
            'libraries': [overlay, icu], 'routed': routed}
