"""Keep the reader connection responsive while KDE processes actions."""
import json
import os
import queue
import socket
import subprocess
import sys
import threading
import time
from pathlib import Path

import dbus

# The service uses Python -I. Only add the installed client directory.
sys.path.insert(0, str(Path(__file__).resolve().parent))
from shortcuts import CONFIG, DEFAULTS, buttons_for, read_config, validate

KMIX = {'volume+': 'increase_volume', 'volume-': 'decrease_volume', 'Mute': 'mute'}
BUTTONS = list(DEFAULTS)
LABELS = {'PlayPause': 'Play/Pause'}


def describe(action):
    if action is None:
        return dict(label="", icon="")
    if isinstance(action, dict):
        return dict(label=action["label"], icon=action["kind"])
    if isinstance(action, list) and action:
        return dict(label=Path(action[0]).name[:26], icon='Command')
    return dict(label=LABELS.get(action, action), icon=action)


class Overlay:
    """Keep Qt in a separate process so painting never delays input checks."""
    def __init__(self):
        self.process = None
        self.start()

    def start(self):
        self.process = subprocess.Popen(
            [sys.executable, '-I', str(Path(__file__).with_name('overlay.py'))],
            stdin=subprocess.PIPE, bufsize=0)
        os.set_blocking(self.process.stdin.fileno(), False)

    def send(self, mode, **fields):
        if self.process.poll() is not None:
            self.start()
        data = (json.dumps(dict(mode=mode, **fields))+'\n').encode()
        try:
            self.process.stdin.write(data)
        except BrokenPipeError:
            pass


def player(bus):
    fallback = None
    for name in bus.list_names():
        if not name.startswith('org.mpris.MediaPlayer2.'):
            continue
        obj = bus.get_object(name, '/org/mpris/MediaPlayer2', introspect=False)
        interface = 'org.mpris.MediaPlayer2.Player'
        try:
            status = dbus.Interface(obj, 'org.freedesktop.DBus.Properties').Get(
                interface, 'PlaybackStatus', timeout=.3)
        except dbus.DBusException:
            continue
        fallback = dbus.Interface(obj, interface)
        if status == 'Playing':
            break
    return fallback


def brightness(bus):
    obj = bus.get_object('org.kde.Solid.PowerManagement',
                         '/org/kde/Solid/PowerManagement/Actions/BrightnessControl',
                         introspect=False)
    return dbus.Interface(obj, 'org.kde.Solid.PowerManagement.Actions.BrightnessControl')


def act(bus, event, config, count=1):
    # The dashboard can create a buttons-only file before installation.
    defaults = {'circle': 'Camera', 'v': 'Mute', 'caret': ['konsole']}
    action = config.get(event, defaults.get(event, event))
    if isinstance(action, dict):
        error = validate(action)
        if error:
            raise ValueError(error)
        kind = action['kind']
        if kind in ('App', 'Folder', 'Web'):
            target = action['target']
            if kind != 'App':
                command = ['gio', 'open', target]
            elif target.endswith('.desktop'):
                command = ['gio', 'launch', target]
            else:
                command = [target, *action.get('args', [])]
            subprocess.Popen(command, start_new_session=True)
            return
        action = kind
    if isinstance(action, list) and action:
        subprocess.Popen(action, start_new_session=True)
    elif action == 'Camera':
        subprocess.Popen([sys.executable, '-I', str(Path(__file__).with_name('camera.py'))],
                         start_new_session=True)
    elif action in KMIX:
        # KDE handles the configured volume step, limit and display in one call.
        obj = bus.get_object('org.kde.kglobalaccel', '/component/kmix', introspect=False)
        dbus.Interface(obj, 'org.kde.kglobalaccel.Component').invokeShortcut(
            KMIX[action], timeout=.3)
    elif action in ('brightness+', 'brightness-'):
        screen = brightness(bus)
        maximum = int(screen.brightnessMax(timeout=.3))
        delta = round(maximum*.04) * count * (1 if action.endswith('+') else -1)
        screen.setBrightness(dbus.Int32(max(int(screen.knownSafeBrightnessMin(timeout=.3)),
                                            maximum//20,
                                            min(maximum, int(screen.brightness(timeout=.3))+delta))),
                             timeout=.3)
    elif action in ('Previous','PlayPause','Next','seek+','seek-'):
        media = player(bus)
        if media is not None:
            if action.startswith('seek'):
                media.Seek(dbus.Int64(count * (5000000 if action == 'seek+' else -5000000)), timeout=.4)
            else:
                getattr(media, action)(timeout=.4)


def unlocked(bus, uid):
    def prop(path, kind, key):
        obj = bus.get_object('org.freedesktop.login1', path, introspect=False)
        return dbus.Interface(obj, 'org.freedesktop.DBus.Properties').Get(
            'org.freedesktop.login1.'+kind, key, timeout=.09)
    path = prop('/org/freedesktop/login1/seat/seat0', 'Seat', 'ActiveSession')[1]
    return (path != '/' and prop(path, 'Session', 'User')[0] == uid
            and not prop(path, 'Session', 'LockedHint'))


class Controls:
    def __init__(self, bus, ui):
        self.bus = bus
        self.ui = ui
        self.config = {}
        self.buttons = []
        self.previewing = False

    def handle(self, event, count=1):
        if event in ('on', 'on-strip'):
            try:
                self.config = read_config(CONFIG)
            except (OSError, ValueError) as exc:
                self.config = {}
                print(exc, file=sys.stderr, flush=True)
            self.previewing = False
            if event == 'on-strip':
                self.buttons = buttons_for(self.config)
                self.ui.send('clear')
            else:
                # Older readers only send a tap after lift; show the four
                # existing bindings on Alt so their labels remain accurate.
                self.buttons = [self.config.get('tap'+str(i), default) for i, default in
                                enumerate(('Previous', 'PlayPause', 'Next', 'Mute'))]
                self.ui.send('strip', buttons=list(map(describe, self.buttons)))
            return
        if event in ('off', 'cancel', 'clear'):
            self.previewing = False
            self.ui.send('clear' if event == 'clear' else 'hide')
            return
        if event.startswith('hover'):
            fields = {} if self.previewing else {'buttons': list(map(describe, self.buttons))}
            self.ui.send('strip', index=int(event[-1]), **fields)
            self.previewing = True
            return
        if event.startswith(('pick', 'tap')):
            self.previewing = False
            action = self.buttons[int(event[-1])]
            self.ui.send('clear')
            if action is None:
                return
            act(self.bus, event, {**self.config, event: action})
            self.ui.send('chip', choice=describe(action))
            return
        act(self.bus, event, self.config, count)


def actions(bus, pending, allowed, ui):
    controls = Controls(bus, ui)
    item = None
    while True:
        stamp, event = item or pending.get()
        item = None
        if event not in ('off', 'clear', 'cancel', 'on', 'on-strip') and (
                not allowed.is_set() or time.monotonic() - stamp > .5):
            continue
        # Combine adjacent slider steps that arrived during a slow D-Bus call.
        count = 1
        if event in ('brightness+', 'brightness-', 'seek+', 'seek-'):
            while True:
                try:
                    following = pending.get_nowait()
                except queue.Empty:
                    break
                if following[1] != event:
                    item = following
                    break
                count += 1
        try:
            controls.handle(event, count)
        except Exception as exc:
            print(exc, file=sys.stderr, flush=True)


def serve(sock, stream, login, bus, ui=None):
    pending = queue.SimpleQueue()
    allowed = threading.Event()
    strip = False
    threading.Thread(target=actions, args=(bus, pending, allowed, ui), daemon=True).start()
    for line in stream:
        event = line.strip()
        if event == 'strip-ready':
            strip = True
        elif event == 'check':
            try:
                ok = unlocked(login, os.getuid())
            except dbus.DBusException as exc:
                print(exc, file=sys.stderr, flush=True)
                ok = False
            if ok:
                allowed.set()
            else:
                allowed.clear()
                pending.put((time.monotonic(), 'clear'))
            sock.sendall(b'1' if ok else b'0')
        elif allowed.is_set():
            if event == 'on' and strip:
                event = 'on-strip'
            pending.put((time.monotonic(), event))


if __name__ == '__main__':
    login = dbus.SystemBus()
    bus = dbus.SessionBus()
    with socket.socket(socket.AF_UNIX) as sock:
        sock.connect('/run/zincwolf.sock')
        stream = sock.makefile()
        if stream.readline().strip() != 'ready':
            raise RuntimeError('Touchpad reader failed to initialize. Check zincwolf@ service logs.')
        if 'NOTIFY_SOCKET' in os.environ:
            with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as notify:
                notify.sendto(b'READY=1', os.environ['NOTIFY_SOCKET'].replace('@', chr(0), 1))
        serve(sock, stream, login, bus, Overlay())
