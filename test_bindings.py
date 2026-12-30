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

    def test_independent_up_gesture(self):
        for original in ('', 'abc', 'abc\n', '-- hl.gesture()\n'):
            horizontal = bindings.edit(original)
            both = bindings.edit(horizontal, float_up=True)
            self.assertEqual(bindings.edit(both, float_up=True), both)
            self.assertEqual(bindings.edit(both, remove=True, float_up=True), horizontal)
            up = bindings.edit(original, float_up=True)
            self.assertEqual(bindings.edit(bindings.edit(up), remove=True), up)
            self.assertEqual(bindings.edit(up, remove=True, float_up=True), original)
        for override in ('hl.gesture({})', bindings.FLOAT_START, bindings.FLOAT_END,
                         bindings.FLOAT_LUA.replace('toggle','enable')):
            with self.assertRaises(ValueError):
                bindings.edit(override, float_up=True)

    def test_conflicts(self):
        for original in ('hl.gesture({})', bindings.START, bindings.END,
                         bindings.END + bindings.START, bindings.LUA * 2):
            with self.assertRaises(ValueError):
                bindings.edit(original)


class BindingsFileTest(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.config = self.home / '.config/hypr/input.lua'
        self.config.parent.mkdir(parents=True)
        self.original = b'-- personal settings\r\n'
        self.updated = self.original + bindings.LUA.encode()
        self.config.write_bytes(self.original)
        self.config.chmod(0o640)
        self.enterContext(patch.object(Path, 'home', return_value=self.home))
        self.enterContext(patch('bindings.subprocess.run'))
        self.enterContext(patch('time.sleep'))
        self.enterContext(patch('sys.argv', ['bindings.py']))
        self.errors = self.enterContext(patch('bindings.subprocess.check_output', return_value=''))

    def test_float_setup_and_removal(self):
        self.config.write_bytes(self.updated)
        with patch('sys.argv', ['bindings.py', '--float-up']):
            bindings.main()
        self.assertEqual(self.config.read_bytes(), self.updated + bindings.FLOAT_LUA.encode())
        with patch('sys.argv', ['bindings.py', '--float-up', '--remove']):
            bindings.main()
        self.assertEqual(self.config.read_bytes(), self.updated)
        with patch('sys.argv', ['bindings.py', '--float-up']):
            bindings.main()
        with patch('sys.argv', ['bindings.py', '--remove']):
            bindings.main()
        self.assertEqual(self.config.read_bytes(), self.original)

    def test_install_and_rollback(self):
        self.errors.side_effect = ['', 'unexpected error', '', '', '', '', '']
        with self.assertRaises(RuntimeError):
            bindings.main()
        self.assertEqual(self.config.read_bytes(), self.original)
        bindings.main()
        self.assertEqual(self.config.read_bytes(), self.updated)
        backups = list(self.home.glob('.local/state/omarchy/backups/*/input.lua'))
        self.assertEqual(len(backups), 2)
        self.assertTrue(all(b.read_bytes() == self.original for b in backups))
        with patch('sys.argv', ['bindings.py', '--remove']):
            bindings.main()
        self.assertEqual(self.config.read_bytes(), self.original)

    def test_install_replaces_symlink_target_atomically(self):
        target = self.home / 'settings.lua'
        self.config.rename(target)
        self.config.symlink_to(target)
        with target.open('rb') as old:
            bindings.main()
            self.assertEqual(old.read(), self.original)
        self.assertTrue(self.config.is_symlink())
        self.assertEqual(target.read_bytes(), self.updated)
        self.assertEqual(target.stat().st_mode & 0o777, 0o640)

    def test_failed_sync_leaves_current_file_intact(self):
        for rollback in (False, True):
            with self.subTest(rollback=rollback):
                self.config.write_bytes(self.original)
                self.errors.side_effect = ['', 'invalid config']
                sync = [None, OSError('disk full')] if rollback else [OSError('disk full')]
                with patch('bindings.os.fsync', side_effect=sync), self.assertRaises(OSError):
                    bindings.main()
                self.assertEqual(self.config.read_bytes(), self.updated if rollback else self.original)
                self.assertEqual(list(self.config.parent.iterdir()), [self.config])

    def test_failed_removal_keeps_bindings(self):
        self.config.write_bytes(self.updated)
        with patch('sys.argv', ['bindings.py', '--remove']), \
             patch('bindings.os.replace', side_effect=OSError), self.assertRaises(OSError):
            bindings.main()
        self.assertEqual(self.config.read_bytes(), self.updated)
        self.assertEqual(list(self.config.parent.iterdir()), [self.config])
        self.errors.assert_called_once()

    def test_setup_skips_user_edits_during_staging(self):
        def change_settings(fd):
            self.config.write_bytes(b'-- changed by user')

        with patch('bindings.os.fsync', side_effect=change_settings), self.assertRaises(ValueError):
            bindings.main()
        self.assertEqual(self.config.read_bytes(), b'-- changed by user')
        self.assertEqual(list(self.config.parent.iterdir()), [self.config])
        self.errors.assert_called_once()

    def test_rollback_skips_user_edits(self):
        def validate(*args, **kwargs):
            if self.config.read_bytes() == self.updated:
                self.config.write_bytes(b'-- changed by user')
                return 'invalid config'
            return ''

        self.errors.side_effect = validate
        with self.assertRaises(RuntimeError):
            bindings.main()
        self.assertEqual(self.config.read_bytes(), b'-- changed by user')
        self.assertEqual(list(self.config.parent.iterdir()), [self.config])


if __name__ == '__main__':
    unittest.main()
