"""Check Foundation provider routing for an iOS 15.6 host."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))
import ios15_foundation


def stub(path, install_name, symbols):
    path.write_text("--- !tapi-tbd\ntbd-version: 4\ntargets: [ arm64-ios ]\ninstall-name: '%s'\nexports:\n"
                    "  - targets: [ arm64-ios ]\n    symbols: [ %s ]\n...\n"
                    % (install_name, ', '.join("'%s'" % s for s in symbols)))


class FoundationRoutingTests(unittest.TestCase):
    def test_routes_only_moved_symbols(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            old, new, work = root / 'old', root / 'new', root / 'work'
            old.mkdir()
            new.mkdir()
            stub(old / 'Foundation.tbd', '/System/Library/Frameworks/Foundation.framework/Foundation',
                 ['_old', '_moved'])
            stub(old / 'libswiftFoundation.dylib.tbd', '/usr/lib/swift/libswiftFoundation.dylib',
                 ['_moved', '_swiftonly'])
            stub(old / 'libobjc.A.dylib.tbd', '/usr/lib/libobjc.A.dylib', ['_objc_retain'])
            stub(old / 'CoreData.tbd', '/System/Library/Frameworks/CoreData.framework/CoreData',
                 ['_cd_old'])
            stub(old / 'libswiftCoreData.dylib.tbd', '/usr/lib/swift/libswiftCoreData.dylib',
                 ['_cd_old', '_cd_moved'])
            stub(old / 'libswiftCoreFoundation.dylib.tbd', '/usr/lib/swift/libswiftCoreFoundation.dylib',
                 ['_cf_old'])
            stub(old / 'libswiftCoreGraphics.dylib.tbd', '/usr/lib/swift/libswiftCoreGraphics.dylib',
                 ['_cg_old', '_cg_moved'])
            stub(new / 'Foundation.tbd', '/System/Library/Frameworks/Foundation.framework/Foundation',
                 ['_old', '_moved', '_newonly', '_objc_retain', '_objc_release_x1'])
            stub(new / 'CoreData.tbd', '/System/Library/Frameworks/CoreData.framework/CoreData',
                 ['_cd_old', '_cd_moved', '_objc_retain'])
            result = ios15_foundation.prepare_link_stubs(work, old, new)
            self.assertEqual(result['routed'], {'_swiftonly'})
            self.assertEqual(result['routed_coredata'], {'_cd_moved'})
            self.assertEqual(result['moved_coregraphics'], {'_cg_old', '_cg_moved'})
            foundation = (result['frameworks'] / 'Foundation.framework/Foundation.tbd').read_text()
            self.assertIn("'_moved'", foundation)
            self.assertIn("'_newonly'", foundation)
            self.assertNotIn("'_swiftonly'", foundation)
            self.assertNotIn("'_objc_retain'", foundation)
            self.assertNotIn("'_objc_release_x1'", foundation)
            coredata = (result['frameworks'] / 'CoreData.framework/CoreData.tbd').read_text()
            self.assertIn("'_cd_old'", coredata)
            self.assertNotIn("'_cd_moved'", coredata)
            self.assertNotIn("'_objc_retain'", coredata)
            overlay = result['overlay'].read_text()
            self.assertIn("'_swiftonly'", overlay)
            self.assertNotIn("'_moved'", overlay)
            self.assertIn("arm64-macos", foundation)
            self.assertIn('/usr/lib/swift/libswiftFoundation.dylib', overlay)
            self.assertIn('/usr/lib/swift/libswiftCoreData.dylib',
                          (result['coredata_overlay']).read_text())
            self.assertIn('/usr/lib/libicucore.A.dylib', (result['libraries'][-1]).read_text())
            icu = [p for p in result['libraries'] if p.name == 'libicucore.A.dylib.tbd'][0].read_text()
            self.assertIn("'_uloc_addLikelySubtags'", icu)
            self.assertIn("'_uloc_minimizeSubtags'", icu)
            self.assertIn("'_uloc_toLanguageTag'", icu)


if __name__ == '__main__':
    unittest.main()
