"""Check the Lite input manifest and host comparison without an Apple SDK."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))
import build_baseline
import build_local_compat as base


class BaselineTests(unittest.TestCase):
    def test_mobile_sources(self):
        work = base.ROOT / 'build/mobile'
        objects = base.link_objects(work, True)
        self.assertFalse(any(base.LOCAL in path.parents for path in objects))
        self.assertEqual(base.missing_mobile_inputs(), [])
        compiled = {Path(name + '.o') for name in (*build_baseline.DESKTOP, *build_baseline.CATALYST)}
        compiled.update(path.relative_to(build_baseline.SOURCE).with_suffix('.o')
                        for path in build_baseline.SOURCE.rglob('*.s'))
        linked = [path.relative_to(work / 'base') for path in objects if work / 'base' in path.parents]
        self.assertCountEqual(linked, compiled)

    def test_host_imports(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            (folder / 'UIKit.tbd').write_text('symbols: [ _present ]')
            listing = '''(undefined) external _present (from UIKit)
(undefined) external _absent (from UIKit)
(undefined) weak external _optional (from UIKit)
(undefined) external _unchecked (from Other)'''
            self.assertEqual(base.absent_imports(listing, folder), ['_absent (UIKit)'])

    def test_versioned_provider_imports(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            (folder / 'libicucore.A.dylib.tbd').write_text(
                "install-name: '/usr/lib/libicucore.A.dylib'\nsymbols: [ _present ]")
            listing = '''(undefined) external _present (from libicucore)
(undefined) external _absent (from libicucore)'''
            self.assertEqual(base.absent_imports(listing, folder), ['_absent (libicucore)'])
            self.assertEqual(base.provider_declaration(folder, 'libicucore').name, 'libicucore.A.dylib.tbd')

    def test_duplicate_provider_declarations_union(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            (folder / 'libobjc.dylib.tbd').write_text("install-name: '/usr/lib/libobjc.dylib'\nsymbols: [ _a ]")
            (folder / 'libobjc.A.dylib.tbd').write_text("install-name: '/usr/lib/libobjc.A.dylib'\nsymbols: [ _b ]")
            listing = '(undefined) external _a (from libobjc)\n(undefined) external _b (from libobjc)\n(undefined) external _c (from libobjc)'
            self.assertEqual(base.absent_imports(listing, folder), ['_c (libobjc)'])


if __name__ == '__main__':
    unittest.main()
