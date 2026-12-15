import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    implicitWidth: 540
    implicitHeight: 88
    Layout.minimumWidth: 250
    Layout.minimumHeight: 36
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    fullRepresentation: Item {
        id: display
        property bool hasAudio: false
        property var levels: []
        AlbumSignal { id: music }
        readonly property color accent: Qt.tint(music.accent, "#66ffffff")

        Timer {
            id: silence
            interval: 850
            onTriggered: display.hasAudio = false
        }

        SpectrumCapture {
            id: capture
            active: display.visible
            playbackOnly: true

            onSpectrumChanged: {
                if (spectrum.some(level => level > 1)) {
                    display.hasAudio = true
                    silence.restart()
                }
                if (display.hasAudio) {
                    const previous = display.levels
                    display.levels = Array.from({length: bandCount}, (_, index) => {
                        const next = Math.sqrt(Math.min(1, (spectrum[index] ?? 0) / 100))
                        return Math.max(next, (previous[index] ?? 0) * 0.72)
                    })
                    bars.requestPaint()
                }
            }
        }

        Canvas {
            id: bars
            anchors.fill: parent
            opacity: display.hasAudio ? 1 : 0

            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Connections { target: display; function onAccentChanged() { bars.requestPaint() } }

            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                const step = width / capture.bandCount
                const barWidth = Math.min(6, step * 0.52)
                const baseline = height - 10
                ctx.lineCap = "round"
                ctx.lineJoin = "round"
                for (let index = 0; index < capture.bandCount; index++) {
                    const level = display.levels[index] ?? 0
                    const x = (index + 0.5) * step
                    ctx.beginPath()
                    ctx.moveTo(x, baseline)
                    ctx.lineTo(x, baseline - 2 - level * Math.max(0, height - 22))
                    ctx.lineWidth = barWidth + 2
                    ctx.strokeStyle = "#a60b1318"
                    ctx.stroke()
                    ctx.lineWidth = barWidth
                    ctx.strokeStyle = display.accent
                    ctx.globalAlpha = 0.64 + level * 0.36
                    ctx.stroke()
                    ctx.globalAlpha = 1
                }
            }
        }
    }
}
