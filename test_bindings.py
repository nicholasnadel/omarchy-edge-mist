"""Test with an isolated home and simulated Hyprland responses."""
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import bindings


class BindingsTest(unittest.TestCase):
    def test_round_trip(self):
        for original in ('', 'abc', 'abc\n', 'abc\n\n', '-- hl.gesture()\n'):
            result = bindings.edit(original)
            self.assertEqual(bindings.edit(result), result)
            self.assertEqual(bindings.edit(result, remove=True), original)

    def test_conflicts(self):
        for original in ('hl.gesture({})', bindings.START, bindings.END,
                         bindings.END + bindings.START, bindings.LUA * 2):
            with self.assertRaises(ValueError):
                bindings.edit(original)

    def test_install_and_rollback(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(Path, 'home', return_value=Path(temp)), \
             patch('bindings.subprocess.run'), patch('time.sleep'), \
             patch('bindings.subprocess.check_output') as errors:
            config = Path(temp) / '.config/hypr/input.lua'
            config.parent.mkdir(parents=True)
            original = '-- personal settings\n'
            config.write_text(original)
            errors.side_effect = ['', 'unexpected error', '', '', '', '', '']
            with patch('sys.argv', ['bindings.py']):
                with self.assertRaises(RuntimeError):
                    bindings.main()
                self.assertEqual(config.read_text(), original)
                bindings.main()
                self.assertEqual(config.read_text(), original + bindings.LUA)
                backups = list(Path(temp).glob('.local/state/omarchy/backups/*/input.lua'))
                self.assertEqual(len(backups), 2)
                self.assertTrue(all(b.read_text() == original for b in backups))
            with patch('sys.argv', ['bindings.py', '--remove']):
                bindings.main()
                self.assertEqual(config.read_text(), original)


if __name__ == '__main__':
    unittest.main()
