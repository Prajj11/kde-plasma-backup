import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Effects
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.private.volume as Volume

Item {
    id: tab
    required property var app
    property bool active: false

    implicitWidth: 660
    implicitHeight: 248

    Volume.VolumeMonitor {
        id: volMonitor
        target: tab.active && tab.app.playing ? Volume.PreferredDevice.sink : null
    }

    property real phase: 0
    property real smoothLevel: 0

    Timer {
        interval: 48
        running: tab.active && tab.app.playing
        repeat: true
        onTriggered: {
            tab.phase += 0.22
            const raw = volMonitor.available ? Math.min(1, Number(volMonitor.volume || 0) * 1.6) : 0.45
            tab.smoothLevel = tab.smoothLevel * 0.6 + Math.max(0.18, raw) * 0.4
            visualizer.requestPaint()
        }
    }

    onActiveChanged: if (active) visualizer.requestPaint()

    RowLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 20

        // Left: Circular Album Art + Radial Audio Visualizer Ring
        Item {
            Layout.preferredWidth: 196
            Layout.preferredHeight: 196
            Layout.alignment: Qt.AlignVCenter

            Canvas {
                id: visualizer
                anchors.fill: parent
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    const cx = width / 2
                    const cy = height / 2
                    const innerR = 64
                    const bars = 40
                    const playing = tab.app.playing
                    const level = playing ? tab.smoothLevel : 0.06

                    for (let i = 0; i < bars; i++) {
                        const angle = (i / bars) * Math.PI * 2 - Math.PI / 2
                        const wave = playing
                            ? (0.45 + 0.55 * Math.abs(Math.sin(tab.phase + i * 0.45) * Math.cos(tab.phase * 0.65 - i * 0.22)))
                            : 0.12
                        const barLen = 4 + wave * level * 26
                        const x1 = cx + Math.cos(angle) * innerR
                        const y1 = cy + Math.sin(angle) * innerR
                        const x2 = cx + Math.cos(angle) * (innerR + barLen)
                        const y2 = cy + Math.sin(angle) * (innerR + barLen)

                        ctx.beginPath()
                        ctx.moveTo(x1, y1)
                        ctx.lineTo(x2, y2)
                        ctx.lineWidth = 3.2
                        ctx.lineCap = "round"
                        ctx.strokeStyle = (i % 5 === 0) ? "#f389ad" : tab.app.accentBright
                        ctx.globalAlpha = playing ? (0.55 + 0.45 * wave) : 0.28
                        ctx.stroke()
                    }
                    ctx.globalAlpha = 1.0
                }
            }

            // Circular Album Art inside the visualizer
            Item {
                anchors.centerIn: parent
                width: 116
                height: 116

                Rectangle {
                    id: coverMask
                    anchors.fill: parent
                    radius: 58
                    visible: false
                    layer.enabled: true
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 58
                    color: tab.app.borderSubtle
                    visible: bigCover.status !== Image.Ready

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 44
                        height: 44
                        source: "audio-x-generic-symbolic"
                        color: tab.app.accentBright
                        isMask: true
                    }
                }

                Image {
                    id: bigCover
                    anchors.fill: parent
                    source: tab.app.albumArt
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                }

                MultiEffect {
                    anchors.fill: parent
                    source: bigCover
                    maskEnabled: true
                    maskSource: coverMask
                    visible: bigCover.status === Image.Ready
                    rotation: tab.app.playing ? (tab.phase * 8) % 360 : 0
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 58
                    color: "transparent"
                    border.color: tab.app.accentBright
                    border.width: 2
                }
            }
        }

        // Center: Track Details + Large Controls + Seekbar + Player Badge
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            Item { Layout.fillHeight: true }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: tab.app.track || i18n("Nothing playing")
                color: tab.app.text
                font.pixelSize: 16
                font.bold: true
                elide: Text.ElideRight
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: tab.app.artist || i18n("Choose a track in Strawberry")
                color: tab.app.accentBright
                font.pixelSize: 12
                elide: Text.ElideRight
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                visible: (tab.app.player?.album ?? "").length > 0
                text: tab.app.player?.album ?? ""
                color: tab.app.mutedText
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            // Playback controls
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 8
                spacing: 14

                Controls.AbstractButton {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    enabled: tab.app.player?.canGoPrevious ?? false
                    onClicked: tab.app.player?.Previous()

                    background: Rectangle {
                        radius: 18
                        color: parent.hovered ? tab.app.borderSubtle : tab.app.cardBg
                    }
                    contentItem: Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        source: "media-skip-backward-symbolic"
                        color: tab.app.text
                        isMask: true
                    }
                }

                Controls.AbstractButton {
                    Layout.preferredWidth: 46
                    Layout.preferredHeight: 46
                    enabled: tab.app.playing ? (tab.app.player?.canPause ?? false) : (tab.app.player?.canPlay ?? false)
                    onClicked: tab.app.player?.PlayPause()

                    background: Rectangle {
                        radius: 23
                        color: parent.hovered ? Qt.lighter(tab.app.accentBright, 1.14) : tab.app.accentBright
                    }
                    contentItem: Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 22
                        height: 22
                        source: tab.app.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                        color: tab.app.accentText
                        isMask: true
                    }
                }

                Controls.AbstractButton {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    enabled: tab.app.player?.canGoNext ?? false
                    onClicked: tab.app.player?.Next()

                    background: Rectangle {
                        radius: 18
                        color: parent.hovered ? tab.app.borderSubtle : tab.app.cardBg
                    }
                    contentItem: Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        source: "media-skip-forward-symbolic"
                        color: tab.app.text
                        isMask: true
                    }
                }
            }

            // Seekbar + timestamps
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 6
                visible: (tab.app.player?.length ?? 0) > 0
                spacing: 8

                PlasmaComponents.Label {
                    text: tab.app.timecode(tab.app.player?.position ?? 0)
                    color: tab.app.mutedText
                    font.pixelSize: 11
                }

                PlasmaComponents.Slider {
                    Layout.fillWidth: true
                    enabled: tab.app.player?.canSeek ?? false
                    from: 0
                    to: Math.max(1, tab.app.player?.length ?? 0)
                    value: Math.max(0, tab.app.player?.position ?? 0)
                    onMoved: if (tab.app.player) tab.app.player.position = Math.round(value)
                }

                PlasmaComponents.Label {
                    text: tab.app.timecode(tab.app.player?.length ?? 0)
                    color: tab.app.mutedText
                    font.pixelSize: 11
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 8

                PlasmaComponents.Label {
                    visible: !!tab.app.player?.identity && !tab.app.strawberryPlayer
                    text: tab.app.player?.identity ?? ""
                    color: tab.app.mutedText
                    font.pixelSize: 11
                }

                PlasmaComponents.Button {
                    text: tab.app.strawberryPlayer ? i18n("Strawberry") : i18n("Open Strawberry")
                    icon.name: "org.strawberrymusicplayer.strawberry"
                    onClicked: tab.app.openStrawberry()
                }
            }

            Item { Layout.fillHeight: true }
        }

        // Right: Animated Miku Music Mascot Card
        Rectangle {
            Layout.preferredWidth: 126
            Layout.preferredHeight: 168
            Layout.alignment: Qt.AlignVCenter
            radius: 18
            color: tab.app.cardBg
            border.color: tab.app.borderSubtle
            border.width: 1

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    width: 82
                    height: 82

                    Image {
                        id: mascot
                        anchors.centerIn: parent
                        width: 74
                        height: 74
                        source: Qt.resolvedUrl("miku-rail.svg")
                        sourceSize.width: width * 2
                        sourceSize.height: height * 2
                        fillMode: Image.PreserveAspectFit
                        transformOrigin: Item.Center

                        SequentialAnimation on rotation {
                            running: tab.active && tab.app.playing
                            loops: Animation.Infinite
                            NumberAnimation { duration: 480; to: -7; easing.type: Easing.InOutSine }
                            NumberAnimation { duration: 480; to: 7; easing.type: Easing.InOutSine }
                        }
                    }

                    PlasmaComponents.Label {
                        visible: tab.app.playing
                        text: "♪"
                        color: tab.app.pinkAccent
                        font.pixelSize: 16
                        font.bold: true
                        x: 62
                        y: 4
                        SequentialAnimation on y {
                            running: tab.active && tab.app.playing
                            loops: Animation.Infinite
                            NumberAnimation { duration: 700; from: 14; to: -4; easing.type: Easing.OutQuad }
                        }
                        SequentialAnimation on opacity {
                            running: tab.active && tab.app.playing
                            loops: Animation.Infinite
                            NumberAnimation { duration: 350; from: 0.2; to: 1.0 }
                            NumberAnimation { duration: 350; from: 1.0; to: 0.0 }
                        }
                    }
                }

                PlasmaComponents.Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: tab.app.playing ? i18n("Playing") : i18n("Paused")
                    color: tab.app.playing ? tab.app.accentBright : tab.app.mutedText
                    font.pixelSize: 11
                    font.bold: true
                }
            }
        }
    }
}
