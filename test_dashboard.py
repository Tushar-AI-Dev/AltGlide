import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from shortcuts import ACTIONS, DEFAULTS, buttons_for, read_config, save_buttons, validate

try:
    from dashboard import QApplication, Dashboard
except ModuleNotFoundError as exc:
    if exc.name != 'PyQt6':
        raise
    Dashboard = None


class ConfigTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = Path(temp.name) / 'actions.json'

    def test_fresh_and_legacy(self):
        expected = [None, None, None, 'PlayPause', 'Mute']
        self.assertEqual(buttons_for({}), expected)
        self.assertEqual(buttons_for(read_config(Path(__file__).with_name('actions.json'))), expected)
        self.assertEqual(buttons_for({'buttons': ['Notes', 'ChatGPT', 'Book', 'PlayPause', 'Mute']}), expected)
        self.assertEqual(buttons_for({'buttons': [None]}), expected)

    def test_save_preserves_other_settings(self):
        before = {'circle': 'Camera', 'caret': ['my-terminal'], 'buttons': [['kate', '-n'], None, None, 'PlayPause', 'Mute']}
        self.path.write_text(json.dumps(before))
        items = buttons_for(before)
        items[1] = dict(kind='Web', label='Site', target='https://example.org/')
        items[3] = None
        save_buttons(self.path, items)
        self.assertEqual(read_config(self.path), {**before, 'buttons': items})
        self.assertEqual(buttons_for(read_config(self.path)), items)

    def test_invalid(self):
        for bad in ('https://', 'file:///etc/hosts', 'https://a:b@example.org/', 'javascript:alert(1)', 'https://a:bad'):
            self.assertTrue(validate(dict(kind='Web', label='Site', target=bad)))
        self.assertTrue(validate(dict(kind='App', label='App', target='not-absolute')))
        self.assertTrue(validate(dict(kind='Folder', label='Folder', target='/bin/true')))
        self.assertTrue(validate(dict(kind='Web', label='', target='https://example.org/')))
        self.path.write_text('{')
        with self.assertRaises(ValueError):
            save_buttons(self.path, list(DEFAULTS))
        self.assertEqual(self.path.read_text(), '{')

    def test_all_empty(self):
        save_buttons(self.path, [None]*5)
        self.assertEqual(buttons_for(read_config(self.path)), [None]*5)


@unittest.skipUnless(Dashboard, 'PyQt6 is not installed')
class DashboardTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        os.environ['QT_QPA_PLATFORM'] = 'offscreen'
        cls.app = QApplication.instance() or QApplication(['test'])

    def test_edit_reopen_clear_reset_cancel(self):
        with TemporaryDirectory() as temp, patch('dashboard.QMessageBox.warning', side_effect=AssertionError):
            path = Path(temp) / 'actions.json'
            ui = Dashboard(path)
            self.assertEqual([ui.action.itemText(i) for i in range(ui.action.count())],
                             ['Folder', 'App', 'Web', 'Mute', 'Play/Pause'])
            self.assertEqual(ui.action.currentIndex(), -1)
            self.assertFalse(ui.name.isEnabled())
            for i, target in enumerate([temp, '/bin/true', 'https://example.org/']):
                ui.group.button(i).click()
                ui.action.setCurrentIndex(i)
                ui.action.activated.emit(i)
                ui.target.setText(target)
                ui.target.textEdited.emit(target)
            ui.save()
            saved = Dashboard(path)
            self.assertEqual([x['kind'] for x in saved.items[:3]], list(ACTIONS)[:3])
            saved.reset()
            self.assertEqual(saved.items, list(DEFAULTS))
            saved.reject()
            reopened = Dashboard(path)
            self.assertEqual(reopened.items, ui.items)
            reopened.clear.click()
            reopened.save()
            self.assertIsNone(Dashboard(path).items[0])
