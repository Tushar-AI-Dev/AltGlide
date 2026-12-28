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
        act.assert_called_once_with(None, 'pick1', {'pick1':'ChatGPT'})
        self.ui.send.assert_called_with('chip',choice={'icon':'ChatGPT','label':'ChatGPT'})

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

    @patch('client.subprocess.run')
    def test_launchers(self, run):
        self.controls.handle('on-strip')
        self.controls.handle('hover1')
        run.assert_not_called()
        self.controls.handle('pick1')
        run.assert_called_once_with(['gio', 'launch', '/usr/share/applications/chatgpt.desktop'],
                                    check=True, timeout=2)
        with patch('client.Path.is_dir', return_value=True):
            self.controls.handle('pick2')
            run.assert_called_with(['gio', 'open', '/mnt/shared/AIML/AIML/pdf'],
                                   check=True, timeout=2)
            self.controls.config['bookDirectory'] = '/tmp/Books'
            self.controls.handle('pick2')
            run.assert_called_with(['gio', 'open', '/tmp/Books'], check=True, timeout=2)
        self.ui.send.assert_called_with('chip', choice={'icon':'Book','label':'Book'})
