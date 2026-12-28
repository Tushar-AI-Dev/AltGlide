"""Linux evdev reader. Only gesture names cross the local socket."""
import array
import ctypes
import fcntl
import math
import os
import select
import struct
import sys
import time

PAD = '/dev/input/by-path/pci-0000:00:15.0-platform-i2c_designware.0-event-mouse'
KEYBOARD = '/dev/input/by-path/platform-i8042-serio-0-event-kbd'
LEFT_ALT, RIGHT_ALT = 56, 100
EVENT = struct.Struct('@llHHi')
EV_SYN, EV_KEY, EV_ABS, EV_MSC = 0, 1, 3, 4
SYN_REPORT, SYN_DROPPED = 0, 3
EVIOCSMASK = 0x40104593
TOUCH = 330


def alt_events(fd):
    # Per-fd kernel filters. Never read an unfiltered keyboard stream.
    for kind, codes in ((EV_KEY, (LEFT_ALT, RIGHT_ALT)), (EV_MSC, ())):
        mask = array.array('B', bytes(96))
        for code in codes:
            mask[code // 8] |= 1 << (code % 8)
        data = struct.pack('@IIQ', kind, len(mask), mask.buffer_info()[0])
        fcntl.ioctl(fd, EVIOCSMASK, data)


def down(fd, *codes):
    bits = fcntl.ioctl(fd, 0x80604518, bytes(96))
    return any(bits[code // 8] & (1 << (code % 8)) for code in codes)


def axis(fd, number):
    info = array.array('i', [0] * 6)
    fcntl.ioctl(fd, 0x80184540 + number, info)
    return info[:3]


def shape(points):
    a, b = points[0], points[-1]
    xs, ys = zip(*points)
    w, h = max(xs) - min(xs), max(ys) - min(ys)
    if min(w, h) < .22:
        return
    if math.dist(a, b) < .16:
        twice_area = sum(x*v - y*u for (x,y),(u,v) in zip(points, points[1:] + [a]))
        if abs(twice_area) > .95*w*h:
            return 'circle'
    if abs(a[0]-b[0]) > .8*w and abs(a[1]-b[1]) < .35*h:
        for direction, tip in [('v', max(points, key=lambda p:p[1])),
                               ('caret', min(points, key=lambda p:p[1]))]:
            if abs(tip[0] - (a[0]+b[0])/2) < .24*w and abs(tip[1]-a[1]) > .65*h:
                return direction


class Stroke:
    def __init__(self, x, y):
        self.side = 'brightness' if x < .18 else 'volume' if x > .82 else None
        self.zone = 'top' if y < .16 else 'seek' if y > .84 else self.side or 'center'
        self.points = [(x,y)]
        self.anchor = x if self.zone == 'seek' else y
        self.moved = False
        self.slot = min(4, int(x*5)) if self.zone == 'top' else None

    def preview(self):
        return 'hover'+str(self.slot) if self.slot is not None else 'cancel'

    def move(self, x, y):
        x0, y0 = self.points[0]
        # Vertical swipes starting in a corner still belong to the side.
        prefix = ()
        if self.side and not self.moved and self.zone in ('top', 'seek'):
            if abs(y-y0) >= .025 and abs(y-y0) > abs(x-x0):
                if self.zone == 'top':
                    prefix = ('cancel',)
                self.zone, self.anchor = self.side, y0
        if self.zone == 'top':
            self.moved |= abs(x-x0) > .04
            # A small dead band prevents jitters at button boundaries. Slide
            # down to cancel, or return to the strip to resume selection.
            old = self.slot
            if y > .22:
                self.slot = None
            elif old is None or not old*.2-.009 <= x <= (old+1)*.2+.009:
                self.slot = min(4, int(x*5))
            if old != self.slot:
                return (self.preview(),)
        elif self.zone == 'center':
            if math.dist((x,y), self.points[-1]) > .01:
                self.points.append((x,y))
        else:
            seek = self.zone == 'seek'
            delta = x-self.anchor if seek else self.anchor-y
            step = .09 if seek else .045
            threshold = step if self.moved else (.06 if seek else .025)
            if abs(delta) >= threshold:
                self.moved = True
                steps = 1 + int((abs(delta)-threshold)/step)
                advance = math.copysign(threshold+(steps-1)*step, delta)
                self.anchor += advance if seek else -advance
                return prefix + (self.zone + ('+' if delta > 0 else '-'),) * steps
        return prefix

    def finish(self):
        if self.zone == 'top' and self.slot is not None:
            return 'pick' + str(self.slot)
        if self.zone == 'center':
            return shape(self.points)


class Touchpad:
    def __init__(self, fd):
        self.fd = fd
        self.reset()

    def reset(self):
        self.axes = [axis(self.fd, n) for n in (0, 1)]
        self.touch = down(self.fd, TOUCH)
        self.stroke = Stroke(*self.position()) if self.touch else None

    def position(self):
        return tuple(min(1., max(0., (v-lo)/(hi-lo))) for v,lo,hi in self.axes)

    def read(self):
        # Process every completed hardware report, including taps that start
        # and end while the reader waits for a session check.
        data = os.read(self.fd, EVENT.size*256)
        if not data:
            raise EOFError('Touchpad disconnected')
        for _, _, kind, code, value in EVENT.iter_unpack(data):
            if kind == EV_ABS and code in (0, 1):
                self.axes[code][0] = value
            elif kind == EV_KEY and code == TOUCH:
                self.touch = bool(value)
            elif kind == EV_SYN and code == SYN_DROPPED:
                drain(self.fd)
                self.reset()
                self.stroke = None
                yield 'cancel'
                return
            elif kind == EV_SYN and code == SYN_REPORT:
                if self.touch:
                    if self.stroke is None:
                        self.stroke = Stroke(*self.position())
                        if self.stroke.slot is not None:
                            yield self.stroke.preview()
                    else:
                        yield from self.stroke.move(*self.position())
                elif self.stroke:
                    action = self.stroke.finish()
                    self.stroke = None
                    if action:
                        yield action


def drain(fd):
    try:
        while os.read(fd, EVENT.size*256):
            pass
    except BlockingIOError:
        return
    raise EOFError('Device disconnected')


def permitted(uid):
    owner = ctypes.c_uint()
    if systemd.sd_seat_get_active(b'seat0', None, ctypes.byref(owner)) < 0 or owner.value != uid:
        return False
    print('check', flush=True)
    if not select.select([0], [], [], .35)[0]:
        raise TimeoutError('Session check timed out')
    return os.read(0, 1) == b'1'


def listen(uid, kb, pad):
    try:
        alt_events(kb)
        filtered = True
    except OSError as exc:
        print('Using Alt state polling:', exc, file=sys.stderr, flush=True)
        filtered = False
    pressing = down(kb, LEFT_ALT, RIGHT_ALT)
    device = Touchpad(pad)
    print('ready', flush=True)
    print('strip-ready', flush=True)
    held = False
    check_at = 0
    while True:
        if pressing and time.monotonic() >= check_at:
            if not held:
                drain(pad)
                device.reset()
            allowed = permitted(uid)
            check_at = time.monotonic() + .25
            pressing = allowed and down(kb, LEFT_ALT, RIGHT_ALT)
            if pressing and not held:
                # Read alongside KDE so it always receives touch and button releases.
                held = True
                print('on', flush=True)
                if device.stroke and device.stroke.slot is not None:
                    print(device.stroke.preview(), flush=True)

        if held and not pressing:
            device.stroke = None
            held = False
            print('off', flush=True)
        watch = [0]
        timeout = max(0, check_at-time.monotonic()) if pressing else None
        if filtered:
            watch.append(kb)
        else:
            timeout = .005
        if held:
            watch.append(pad)
        ready = select.select(watch, [], [], timeout)[0]
        if 0 in ready:
            return
        if pad in ready:
            for action in device.read():
                print(action, flush=True)
        if kb in ready:
            drain(kb)
        if kb in ready or not filtered or not ready:
            pressing = down(kb, LEFT_ALT, RIGHT_ALT)
            if not pressing:
                check_at = 0


def run(uid):
    global systemd
    systemd = ctypes.CDLL('libsystemd.so.0')
    with open(KEYBOARD, 'rb', buffering=0) as keyboard, open(PAD, 'rb', buffering=0) as touchpad:
        kb, pad = keyboard.fileno(), touchpad.fileno()
        os.set_blocking(kb, False)
        os.set_blocking(pad, False)
        listen(uid, kb, pad)


if __name__ == '__main__':
    run(int(sys.argv[1]))
