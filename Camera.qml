import QtQuick
import QtMultimedia

Window {
    id: viewer
    required property bool previewEnabled
    title: "AltGlide Camera"
    color: "#0c1019"
    width: 800
    height: 546
    minimumWidth: 410
    minimumHeight: 320
    visible: true

    MediaDevices { id: devices }
    CaptureSession {
        camera: Camera {
            id: lens
            cameraDevice: devices.defaultVideoInput
            active: viewer.previewEnabled && viewer.visible &&
                    viewer.visibility !== Window.Minimized && devices.videoInputs.length > 0
            onErrorOccurred: (error, message) => viewer.report(message)
        }
        videoOutput: viewfinder
        imageCapture: ImageCapture {
            id: still
            onImageSaved: (id, filename) => viewer.report("Saved to " + filename)
            onErrorOccurred: (id, error, message) => viewer.report(message)
        }
    }
    VideoOutput {
        id: viewfinder
        anchors.fill: parent
        anchors.bottomMargin: 96
        fillMode: VideoOutput.PreserveAspectFit
    }
    Text {
        anchors.centerIn: viewfinder
        width: parent.width - 50
        horizontalAlignment: Text.AlignHCenter
        color: "#e9f1fa"
        font.pixelSize: 17
        wrapMode: Text.Wrap
        visible: !lens.active || lens.error !== Camera.NoError
        text: !viewer.previewEnabled ? "Preview disabled" :
              !devices.videoInputs.length ? "No camera detected" :
              lens.errorString || "Starting camera…"
    }
    function report(message) {
        status.text = message
        reset.restart()
    }
    Timer { id: reset; interval: 4000; onTriggered: status.text = "" }
    Text {
        id: status
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: viewfinder.bottom
        anchors.bottomMargin: 18
        color: "white"
        style: Text.Outline
        styleColor: "#161921"
        width: parent.width - 36
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideMiddle
        textFormat: Text.PlainText
        font.pixelSize: 16
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width; height: 96
        color: "#1b202e"
        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: 20; spacing: 9
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 9; height: 9; radius: 5
                color: lens.active ? "#50e8bc" : "#828da5"
            }
            Text {
                color: "white"; font.pixelSize: 15
                text: lens.active ? "Camera on" : "Camera off"
            }
        }
        Rectangle {
            id: shutter
            anchors.centerIn: parent
            width: 68; height: 68; radius: 34
            color: "transparent"
            border.color: "#f5f9ff"
            border.width: 3
            enabled: viewer.previewEnabled && lens.active && still.readyForCapture
            opacity: enabled ? 1 : 0.4
            Accessible.role: Accessible.Button
            Accessible.name: "Take photo"
            Accessible.onPressAction: if (enabled) still.captureToFile()
            Rectangle {
                anchors.centerIn: parent
                width: mouse.pressed ? 48 : 54; height: width; radius: width / 2
                color: mouse.containsMouse ? "#70caff" : "white"
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: still.captureToFile()
            }
        }
        Text {
            anchors.right: parent.right; anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            text: "Esc to close"; color: "#c0c9db"; font.pixelSize: 14
        }
    }
    Shortcut { sequence: "Esc"; onActivated: viewer.close() }
}
