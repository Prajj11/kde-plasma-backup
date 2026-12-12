import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell

Window {
    id: peek
    SystemPalette { id: systemColors; colorGroup: SystemPalette.Active }
    property bool shown: false
    property int railWidth
    property int anchorY
    property string label
    property string detail
    property var icon
    property real reveal: shown ? 1 : 0

    width: railWidth + 226
    height: screen ? screen.height : 1200
    color: "transparent"
    visible: shown || reveal > 0
    flags: Qt.FramelessWindowHint | Qt.Tool | Qt.WindowTransparentForInput
    LayerShell.Window.anchors: LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorTop
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.scope: "rice-rail-peek"
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    Behavior on reveal {
        NumberAnimation { duration: 220; easing.type: peek.shown ? Easing.OutCubic : Easing.InCubic }
    }

    Rectangle {
        x: peek.railWidth
        y: Math.max(0, Math.min(peek.height - height, peek.anchorY - height / 2))
        width: Math.round(226 * peek.reveal)
        height: 62
        topRightRadius: 15
        bottomRightRadius: 15
        color: systemColors.window
        clip: true

        Row {
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            opacity: Math.max(0, (peek.reveal - 0.35) / 0.65)

            Kirigami.Icon {
                anchors.verticalCenter: parent.verticalCenter
                width: 21
                height: 21
                source: peek.icon
                fallback: "video-display-symbolic"
            }

            Column {
                spacing: 3
                Text {
                    width: 169
                    elide: Text.ElideRight
                    text: peek.label
                    color: systemColors.windowText
                    font.pixelSize: 14
                    font.bold: true
                }
                Text {
                    width: 169
                    elide: Text.ElideRight
                    text: peek.detail
                    color: systemColors.windowText
                    font.pixelSize: 12
                }
            }
        }
    }
}
