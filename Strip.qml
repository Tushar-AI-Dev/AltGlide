import QtQuick
import org.kde.layershell 1.0 as Shell

Window {
    id: hud
    title: "AltGlide"
    width: 700
    height: 150
    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput
    Shell.Window.scope: "altglide-strip"
    Shell.Window.layer: Shell.Window.LayerOverlay
    Shell.Window.anchors: Shell.Window.AnchorBottom
    Shell.Window.keyboardInteractivity: Shell.Window.KeyboardInteractivityNone
    Shell.Window.activateOnShow: false
    Shell.Window.wantsToBeOnActiveScreen: true
    Shell.Window.exclusionZone: 0

    property var buttons: []
    property int active: -1
    property string mode: ""
    property var choice: ({label: "", icon: ""})
    property bool open: false

    function present(raw: string) {
        const msg = JSON.parse(raw)
        timeout.stop()
        if (msg.mode === "hide" || msg.mode === "clear") {
            if (msg.mode === "hide" && mode === "chip") {
                timeout.restart()
                return
            }
            open = false
            if (msg.mode === "clear") visible = false
            return
        }
        if (msg.buttons) buttons = msg.buttons
        if (msg.choice) choice = msg.choice
        active = msg.index ?? -1
        mode = msg.mode
        visible = true
        open = true
        if (mode === "chip") timeout.restart()
    }
    Timer { id: timeout; interval: 800; onTriggered: hud.open = false }

    // Paths use a common 24 x 24 grid. Keep glyphs legible over bright video.
    readonly property var paths: ({
        App: '<rect x="2" y="3" width="20" height="18" rx="3"/><path d="M2 9h20M6 6h.1M9 6h.1"/>',
        Folder: '<path d="M2 7V5a2 2 0 0 1 2-2h6l3 4h7a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2ZM2 9h20"/>',
        Web: '<circle cx="12" cy="12" r="10"/><ellipse cx="12" cy="12" rx="4.5" ry="10"/><path d="M2 12h20"/>',
        PlayPause: '<path fill="white" stroke-width="1.6" d="M2.5 5.5 12 12 2.5 18.5Z"/><path stroke-width="3" d="M15 5.5v13M21 5.5v13"/>',
        Mute: '<path fill="white" stroke-width="1.5" d="M2 9h4l5-4v14l-5-4H2Z"/><path d="m16 9.5 5 5m0-5-5 5"/>',
        Previous: '<path d="M4 5v14"/><path fill="white" d="M19 5 8 12l11 7Z"/>',
        Next: '<path d="M20 5v14"/><path fill="white" d="M5 5l11 7-11 7Z"/>',
        Command: '<rect x="2" y="4" width="20" height="16" rx="3"/><path d="m6 9 3 3-3 3m6 0h5"/>'
    })
    component Glyph: Image {
        required property string icon
        width: 20; height: 20
        sourceSize: Qt.size(48,48)
        smooth: true
        mipmap: true
        source: "data:image/svg+xml;charset=utf-8," + encodeURIComponent(
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="48" height="48" stroke="white" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" fill="none">' +
            (hud.paths[icon] || hud.paths.Command) + '</svg>')
    }
    component Caption: Text {
        font.family: "Noto Sans"
        font.pixelSize: 13
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
        color: "#ffffff"
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    Item {
        id: surface
        anchors.horizontalCenter: parent.horizontalCenter
        y: 80 - height/2 + (1-opacity)*9
        width: hud.mode === "chip" ? label.implicitWidth + 70 : hud.buttons.length * 126 + 10
        height: hud.mode === "chip" ? 52 : 80
        property real corner: hud.mode === "chip" ? 26 : 21
        opacity: hud.open ? 1 : 0
        scale: .975 + .025 * opacity
        Behavior on opacity {
            NumberAnimation { duration: hud.open ? 95 : 125; easing.type: Easing.OutCubic }
        }
        onOpacityChanged: if (opacity === 0 && !hud.open) hud.visible = false

        Repeater {
            model: 10
            Rectangle {
                required property int index
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 5
                width: parent.width + index * 3
                height: parent.height + index * 3
                radius: surface.corner + index*1.5
                color: Qt.rgba(0,0,.04,.047-index*.0045)
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: surface.corner
            gradient: Gradient {
                GradientStop { position: 0; color: "#ef2c303e" }
                GradientStop { position: 1; color: "#ed1b1e29" }
            }
            border.color: "#40ffffff"
            border.width: 1
        }
        Row {
            visible: hud.mode === "strip"
            anchors.centerIn: parent
            spacing: 4
            Repeater {
                model: hud.buttons
                Rectangle {
                    id: tile
                    required property int index
                    required property var modelData
                    width: 122
                    height: 66
                    radius: 15
                    readonly property bool assigned: modelData.icon !== ""
                    color: assigned ? "#15ffffff" : "#04ffffff"
                    border.color: "#09ffffff"
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        opacity: tile.assigned && hud.active === tile.index ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 72 } }
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#23a9ff" }
                            GradientStop { position: 1; color: "#0878ef" }
                        }
                        border.color: "#57d7ff"
                    }
                    Column {
                        visible: tile.assigned
                        anchors.centerIn: parent
                        spacing: 4
                        Glyph { icon: tile.modelData.icon; anchors.horizontalCenter: parent.horizontalCenter }
                        Caption { width: 116; text: tile.modelData.label }
                    }
                }
            }
        }
        Row {
            visible: hud.mode === "chip"
            anchors.verticalCenter: parent.verticalCenter
            x: 9
            spacing: 9
            Rectangle {
                width: 34; height: 34; radius: 17
                color: "#158fff"
                Glyph { icon: hud.choice.icon; anchors.centerIn: parent; width: 18; height: 18 }
            }
            Caption {
                id: label
                text: hud.choice.label
                font.pixelSize: 15
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
