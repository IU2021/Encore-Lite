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


class UrlTrialTests(unittest.TestCase):
    def test_enum_case_tags_are_not_functions(self):
        import rewrite_app
        self.assertFalse(rewrite_app.plain_function_name(
            '_$s10Foundation3URLV13DirectoryHintO02isC0yA2EmFWC'))
        self.assertTrue(rewrite_app.plain_function_name(
            '_$s10Foundation3URLV13DirectoryHintOMa'))

    def test_url16_symbols_are_exported(self):
        symbols = set((Path(__file__).resolve().parents[1] / 'shims/mobile/foundation.txt').read_text().split())
        for symbol in ('_$s10Foundation3URLV13DirectoryHintOMa',
                       '_$s10Foundation3URLV13DirectoryHintO02isC0yA2EmFWC',
                       '_$s10Foundation3URLV9appending9component13directoryHintACx_AC09DirectoryF0OtSyRzlF',
                       '_$s10Foundation3URLV6append4path13directoryHintyx_AC09DirectoryF0OtSyRzlF'):
            self.assertIn(symbol, symbols)

    def test_locale_measurement_symbols_are_exported(self):
        symbols = set((Path(__file__).resolve().parents[1] / 'shims/mobile/foundation.txt').read_text().split())
        for symbol in ('_$s10Foundation6LocaleV17MeasurementSystemV2eeoiySbAE_AEtFZ',
                       '_$s10Foundation6LocaleV17MeasurementSystemV2ukAEvgZ',
                       '_$s10Foundation6LocaleV17MeasurementSystemV2usAEvgZ',
                       '_$s10Foundation6LocaleV17measurementSystemAC011MeasurementD0Vvg'):
            self.assertIn(symbol, symbols)

    def test_ios15_swiftui_aliases(self):
        root = Path(__file__).resolve().parents[1]
        aliases = (root / 'shims/missing/swiftui/aliases15.txt').read_text()
        self.assertIn('_$s7SwiftUI17EnvironmentValuesV4tintAA13AnyShapeStyleVSgvg', aliases)
        self.assertIn('_$s7SwiftUI21ToolbarContentBuilderV11buildEither5first', aliases)
        build = (root / 'scripts/build_missing.py').read_text()
        self.assertIn('Ios16Conditional.swift', build)
        self.assertIn('Ios15ToolbarBridge.swift', build)
        self.assertIn('_$s7SwiftUI19_ConditionalContentVyxq_GAA07ToolbarD0A2aERzAaER_rlMc', build)
        forced = (root / 'shims/mobile/forced.txt').read_text().split()
        self.assertIn('_$s7SwiftUI15NavigationStackVMn', forced)
        self.assertIn('_$s7SwiftUI15NavigationStackVMa', forced)
        thunks = (root / 'shims/older15/runtime/ObjCRetainThunks.s').read_text()
        self.assertIn('_objc_retain_x11:', thunks)
        bridge = (root / 'shims/missing/swiftui/Ios15ToolbarBridge.swift').read_text()
        self.assertIn('Base._makeContent', bridge)
        self.assertNotIn('HStack', bridge)


if __name__ == '__main__':
    unittest.main()
