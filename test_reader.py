import ctypes
import struct
import threading
import unittest
from unittest.mock import patch, call, Mock

import client
import sensor


def report(*events):
    return b''.join(sensor.EVENT.pack(0,0,*event) for event in (*events, (0,0,0)))


def finger(x, y):
    return report((3,0,x),(3,1,y),(1,330,1))


LIFT = report((1,330,0))


class Reader(unittest.TestCase):
    def test_kernel_filter(self):
        masks = {}
        def ioctl(fd, command, raw):
            kind, size, ptr = struct.unpack('@IIQ', raw)
            masks[kind] = int.from_bytes(ctypes.string_at(ptr, size), 'little')
        with patch('sensor.fcntl.ioctl', side_effect=ioctl):
            sensor.alt_events(3)
        self.assertEqual(masks, {1: (1<<56) | (1<<100), 4: 0})

    def test_either_alt(self):
        for code in (56, 100, 97, 29):
            with patch('sensor.fcntl.ioctl', return_value=(1<<code).to_bytes(96, 'little')):
                self.assertEqual(sensor.down(3, sensor.LEFT_ALT, sensor.RIGHT_ALT), code in (56,100))

    def test_quick_gestures_and_handoff(self):
        kb, pad = 3, 5
        # Alt down, quick vertical swipe, second Alt down, first Alt up,
        # quick tap in one read, final release.
        ready = [[kb],[pad],[kb],[kb],[pad,kb],[0]]
        keyboard = iter([0,1<<56,1<<56,(1<<56)|(1<<100),1<<100,0])
        def ioctl(fd, request, arg):
            if request == 0x80604518:
                return (next(keyboard) if fd == kb else 0).to_bytes(96,'little')
        with (patch('sensor.axis', side_effect=lambda fd,n:[0,0,1000]),
              patch('sensor.fcntl.ioctl', side_effect=ioctl) as calls,
              patch('sensor.select.select', side_effect=[(v,[],[]) for v in ready]),
              patch('sensor.drain'),
              patch('sensor.os.read', side_effect=[finger(960,60)+report((3,1,155))+LIFT,
                                                   finger(350,80)+LIFT]),
              patch('sensor.permitted', return_value=True),
              patch('builtins.print') as output):
            sensor.listen(1000, kb, pad)
            # Never use EVIOCGRAB, even briefly during a quick Alt handoff.
            self.assertFalse(any(c.args[1] == 0x40044590 for c in calls.call_args_list))
            self.assertEqual([c.args[0] for c in output.call_args_list],
                             ['ready','strip-ready','on','hover4','cancel','volume-',
                              'volume-','hover1','pick1','off'])

    def test_missed_alt_release_during_touch(self):
        # Even with continuous pad activity and a lost key-up notification,
        # the next session check should abandon the pending selection.
        with (patch('sensor.alt_events'), patch('sensor.drain'),
              patch('sensor.Touchpad') as device,
              patch('sensor.down',side_effect=[True,True,False]),
              patch('sensor.permitted',return_value=True),
              patch('sensor.time.monotonic',side_effect=[0,0,0,.3,.3]),
              patch('sensor.select.select',side_effect=[([5],[],[]),([0],[],[])]),
              patch('sensor.fcntl.ioctl') as ioctl, patch('builtins.print') as output):
            device.return_value.stroke = sensor.Stroke(.5,.1)
            device.return_value.read.return_value = []
            sensor.listen(1000,3,5)
            ioctl.assert_not_called()
            self.assertIsNone(device.return_value.stroke)
            self.assertEqual(output.call_args_list[-1],call('off',flush=True))

    def test_corner_direction(self):
        for x, name in [(.05,'brightness'),(.97,'volume')]:
            self.assertEqual(sensor.Stroke(x,.95).move(x,.91), (name+'+',))
            self.assertEqual(sensor.Stroke(x,.05).move(x,.09), ('cancel',name+'-'))
        self.assertEqual(sensor.Stroke(.93,.95).move(.85,.94), ('seek-',))

    def test_session_check_during_slow_action(self):
        worker_started, release, finished = threading.Event(), threading.Event(), threading.Event()
        def slow(*args):
            worker_started.set()
            release.wait(2)
            finished.set()
        def lines():
            yield 'check'
            yield 'volume-'
            self.assertTrue(worker_started.wait(1))
            yield 'check'
            self.assertFalse(finished.is_set())
        sock = Mock()
        with patch('client.act', side_effect=slow), patch('client.unlocked',side_effect=[True,False]):
            try:
                client.serve(sock,lines(),None,None,Mock())
                self.assertEqual(sock.sendall.call_args_list,[call(b'1'),call(b'0')])
            finally:
                release.set()
                finished.wait(1)
