"""AltGlide's single-window camera, launched only by the Camera action."""
from pathlib import Path
import sys

from PyQt6.QtCore import QStandardPaths, QTimer, QUrl
from PyQt6.QtGui import QGuiApplication, QIcon
from PyQt6.QtNetwork import QLocalServer, QLocalSocket
from PyQt6.QtQml import QQmlApplicationEngine
from PyQt6.QtQuick import QQuickWindow


def main():
    check = '--check' in sys.argv
    app = QGuiApplication(['altglide-camera'])
    app.setApplicationDisplayName('AltGlide Camera')
    app.setWindowIcon(QIcon.fromTheme('camera-photo'))
    server = QLocalServer()
    if not check:
        runtime = QStandardPaths.writableLocation(QStandardPaths.StandardLocation.RuntimeLocation)
        name = str(Path(runtime)/'zincwolf-camera.sock')
        peer = QLocalSocket()
        peer.connectToServer(name)
        if peer.waitForConnected(300):
            return 0
        if peer.error() == QLocalSocket.LocalSocketError.ConnectionRefusedError:
            QLocalServer.removeServer(name)
        server.setSocketOptions(QLocalServer.SocketOption.UserAccessOption)
        if not server.listen(name):
            raise RuntimeError(server.errorString())

    engine = QQmlApplicationEngine()
    engine.setInitialProperties({'previewEnabled': not check})
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name('Camera.qml'))))
    if not engine.rootObjects():
        return 1
    window = engine.rootObjects()[0]

    def show_again():
        while server.hasPendingConnections():
            server.nextPendingConnection().deleteLater()
        if window.visibility() == QQuickWindow.Visibility.Minimized:
            window.showNormal()
        window.raise_()
        window.requestActivate()

    server.newConnection.connect(show_again)
    if check:
        QTimer.singleShot(250, app.quit)
    return app.exec()


if __name__ == '__main__':
    sys.exit(main())
