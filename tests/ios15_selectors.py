"""Check SDK availability filtering with a small, platform-independent header."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))
import gen_newer_selectors
import gen_uikit_selectors


class SelectorTests(unittest.TestCase):
    def test_ios16_boundary(self):
        with tempfile.TemporaryDirectory() as tmp:
            header = Path(tmp) / 'Test.h'
            header.write_text('''@interface UIViewController : UIResponder
- (void)oldMethod API_AVAILABLE(ios(15.6));
- (void)setNeedsUpdateOfSupportedInterfaceOrientations API_AVAILABLE(ios(16.0));
@property(nonatomic) BOOL enabled API_AVAILABLE(ios(16.1));
@end
''')
            expected = {'setNeedsUpdateOfSupportedInterfaceOrientations', 'enabled', 'setEnabled:'}
            self.assertEqual(set(gen_newer_selectors.selectors(header)), expected)
            rows = []
            gen_uikit_selectors.parse_header(header, set(), set(), rows)
            self.assertEqual({row[1] for row in rows}, expected)


if __name__ == '__main__':
    unittest.main()
