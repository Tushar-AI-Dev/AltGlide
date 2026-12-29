"""A persistent, click-through KDE layer surface. Only receives UI messages."""
import json
import os
from pathlib import Path
import sys

from PyQt6.QtCore import QSocketNotifier, QTimer, QUrl
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
from PyQt6.QtQuick import QQuickWindow


def main():
    os.environ['QT_WAYLAND_SHELL_INTEGRATION'] = 'layer-shell'
    app = QGuiApplication(['altglide-strip'])
    app.setApplicationDisplayName('AltGlide')
    app.setQuitOnLastWindowClosed(False)
    engine = QQmlApplicationEngine()
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name('Strip.qml'))))
    if not engine.rootObjects():
        return 1
    window = engine.rootObjects()[0]
    if '--preview' in sys.argv:
        from importlib.util import module_from_spec, spec_from_file_location
        spec = spec_from_file_location('client', Path(__file__).with_name('client.py'))
        client = module_from_spec(spec)
        spec.loader.exec_module(client)
        try:
            items = client.buttons_for(client.read_config(client.CONFIG))
        except (OSError, ValueError):
            items = client.BUTTONS
        buttons = list(map(client.describe, items))
        index = next((i for i, item in enumerate(items) if item), -1)
        window.present(json.dumps(dict(mode='strip', buttons=buttons, index=index)))
        def chip():
            if '--save' in sys.argv:
                window.grabWindow().save('strip-preview.png')
            if index >= 0:
                window.present(json.dumps(dict(mode='chip',choice=buttons[index])))
        def finish():
            if '--save' in sys.argv:
                window.grabWindow().save('chip-preview.png')
            app.quit()
        QTimer.singleShot(1200, chip)
        QTimer.singleShot(1750, finish)
    else:
        buffer = bytearray()
        def incoming():
            data = os.read(0, 8192)
            if not data:
                app.quit()
                return
            buffer.extend(data)
            while b'\n' in buffer:
                line, _, rest = buffer.partition(b'\n')
                buffer[:] = rest
                window.present(line.decode())
        notifier = QSocketNotifier(0, QSocketNotifier.Type.Read)
        notifier.activated.connect(incoming)
    return app.exec()


if __name__ == '__main__':
    sys.exit(main())
