import unittest
import json
import sys
from pathlib import Path
from sensor import Stroke, shape
from unittest.mock import patch
from client import act

class Tests(unittest.TestCase):
    def test_edges(self):
        for x,name in ((.05,'brightness'),(.95,'volume')):
            s = Stroke(x,.5)
            self.assertFalse(s.move(x,.49))
            self.assertEqual(s.move(x,.4),(name+'+',)*2)
            self.assertEqual(s.move(x,.5),(name+'-',))
        s = Stroke(.5,.95)
        self.assertEqual(s.move(.7,.95),('seek+',)*2)
        self.assertEqual(s.move(.4,.95),('seek-',)*2)

    def test_taps(self):
        for i in range(5):
            s = Stroke((i+.5)/5,.05)
            self.assertEqual(s.preview(),'hover'+str(i))
            self.assertEqual(s.finish(),'pick'+str(i))
            s.move(.5,.5)
            self.assertIsNone(s.finish())

    def test_shapes(self):
        self.assertEqual(shape([(.3,.3),(.5,.7),(.7,.3)]),'v')
        self.assertEqual(shape([(.3,.7),(.5,.3),(.7,.7)]),'caret')
        self.assertEqual(shape([(.2,.5),(.5,.2),(.8,.5),(.5,.8),(.2,.5)]),'circle')
        self.assertIsNone(shape([(.3,.3),(.7,.7)]))

    def test_actions(self):
        with patch('client.player') as p:
            act(None,'seek-',{})
            p.return_value.Seek.assert_called_with(-5000000, timeout=.4)
        with patch('client.brightness') as b:
            screen = b.return_value
            screen.brightnessMax.return_value = 100
            screen.brightness.return_value = 6
            screen.knownSafeBrightnessMin.return_value = 1
            act(None,'brightness-',{})
            screen.setBrightness.assert_called_with(5, timeout=.3)

    def test_circle_opens_camera_only(self):
        root = Path(__file__).resolve().parent
        config = json.loads((root / 'actions.json').read_text())
        stroke = Stroke(.5, .28)
        for point in ((.7,.5),(.5,.72),(.3,.5),(.5,.28)):
            stroke.move(*point)
        with patch('client.subprocess.Popen') as launch, patch('client.player') as player:
            act(None, stroke.finish(), config)
            launch.assert_called_once_with([sys.executable, '-I', str(root/'camera.py')],
                                           start_new_session=True)
            player.assert_not_called()
            act(None, config['buttons'][3], config)
            player.return_value.PlayPause.assert_called_once()
            self.assertEqual(launch.call_count, 1)

    def test_right_alt(self):
        import sensor
        self.assertEqual(sensor.RIGHT_ALT, 100)
        with patch('sensor.fcntl.ioctl', return_value=bytes(12)+b'\x10'+bytes(83)):
            self.assertTrue(sensor.down(0, sensor.RIGHT_ALT))
            self.assertFalse(sensor.down(0, 97))
