import unittest
from unittest.mock import Mock, call, patch

import client
from sensor import Stroke


class Strip(unittest.TestCase):
    def setUp(self):
        self.ui = Mock()
        self.controls = client.Controls(None, self.ui)
        config = patch('client.CONFIG')
        config.start().read_text.return_value = '{}'
        self.addCleanup(config.stop)

    @patch('client.act')
    def test_slide_then_lift(self, act):
        finger = Stroke(.08,.05)
        self.controls.handle('on-strip')
        self.controls.handle(finger.preview())
        for x in (.3,.5,.73,.9,.33):
            for event in finger.move(x,.08):
                self.controls.handle(event)
        act.assert_not_called()
        highlights = [c.kwargs['index'] for c in self.ui.send.call_args_list
                      if c.args[0]=='strip']
        self.assertEqual(highlights,[0,1,2,3,4,1])
        self.controls.handle(finger.finish())
        act.assert_not_called()
        self.ui.send.assert_called_with('clear')

    def test_boundary_and_cancel(self):
        finger = Stroke(.39,.07)
        self.assertEqual(finger.move(.401,.07), ())
        self.assertEqual(finger.move(.42,.07), ('hover2',))
        self.assertEqual(finger.move(.42,.34), ('cancel',))
        self.assertIsNone(finger.finish())
        self.assertEqual(finger.move(.68,.08), ('hover3',))
        self.assertEqual(finger.finish(),'pick3')

    @patch('client.act')
    def test_legacy(self, act):
        self.controls.handle('on')
        self.assertEqual(len(self.ui.send.call_args.kwargs['buttons']),4)
        self.controls.handle('tap2')
        act.assert_called_with(None,'tap2',{'tap2':'Next'})

    @patch('client.subprocess.Popen')
    def test_launchers(self, launch):
        self.controls.handle('on-strip')
        for index in range(3):
            self.controls.handle(f'hover{index}')
            self.controls.handle(f'pick{index}')
            self.ui.send.assert_called_with('clear')
        launch.assert_not_called()
        for kind, dest, cmd in [('Web', 'https://example.org/', ['gio', 'open']),
                                ('Folder', '/tmp', ['gio', 'open']),
                                ('App', '/bin/true', [])]:
            self.controls.buttons[0] = dict(kind=kind, label='Example', target=dest)
            self.controls.handle('pick0')
            launch.assert_called_with(cmd + [dest], start_new_session=True)
            self.ui.send.assert_called_with('chip', choice=dict(icon=kind, label='Example'))

    @patch('client.subprocess.Popen')
    def test_preinstall_settings_keep_gestures(self, launch):
        client.act(None, 'caret', {'buttons': list(client.BUTTONS)})
        launch.assert_called_once_with(['konsole'], start_new_session=True)

    @patch('client.act')
    def test_media(self, act):
        self.controls.handle('on-strip')
        for index, action in [(3, 'PlayPause'), (4, 'Mute')]:
            event = 'pick' + str(index)
            self.controls.handle(event)
            act.assert_called_with(None, event, {event: action})
