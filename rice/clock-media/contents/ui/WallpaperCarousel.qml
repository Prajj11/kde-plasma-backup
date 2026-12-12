import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus

ColumnLayout {
    id: carousel
    required property var applet
    required property string filterText
    signal applied

    property string category: "All"
    property var entries: []
    property string currentId: ""
    property int currentIndex: 0
    property string status: i18n("Loading wallpapers…")
    property string applyingId: ""
    property int checks: 0
    readonly property var filtered: entries.filter(entry =>
        (category === "All" || entry.still === (category === "Still"))
        && entry.title.toLowerCase().includes(filterText.toLowerCase()))
    readonly property var selected: filtered[currentIndex]

    onFilteredChanged: {
        const index = filtered.findIndex(entry => entry.id === currentId)
        currentIndex = Math.max(0, index)
    }

    function request(member, args, callback) {
        const reply = DBus.SessionBus.asyncCall({
            service: "local.rice.WallpaperPicker",
            path: "/WallpaperPicker",
            iface: "local.rice.WallpaperPicker",
            member: member,
            arguments: args,
            signature: args.length ? "(s)" : "()"
        })
        function finish() {
            if (reply.isError) {
                callback({ error: i18n("Wallpaper playlist is unavailable") })
                return
            }
            try {
                callback(JSON.parse(String(reply.value)))
            } catch (_) {
                callback({ error: i18n("Could not read the wallpaper playlist") })
            }
        }
        if (reply.isFinished)
            finish()
        else
            reply.finished.connect(finish)
    }

    function reload() {
        request("List", [], result => {
            status = result.error || ""
            if (!result.error) {
                const highlighted = selected?.id
                currentId = result.current
                entries = result.entries
                const index = filtered.findIndex(entry => entry.id === highlighted)
                if (index >= 0)
                    currentIndex = index
            }
        })
    }

    function move(step) {
        if (filtered.length)
            currentIndex = (currentIndex + step + filtered.length) % filtered.length
    }

    function apply() {
        if (!selected || applyingId)
            return
        applyingId = selected.id
        status = i18n("Applying…")
        checks = 0
        request("Select", [applyingId], result => {
            if (result.error) {
                status = result.error
                applyingId = ""
            } else {
                verify.start()
            }
        })
    }

    Timer {
        id: verify
        interval: 180
        repeat: true
        onTriggered: {
            carousel.checks++
            const reply = DBus.SessionBus.asyncCall({
                service: "org.kde.plasmashell", path: "/WallpaperEngine",
                iface: "com.github.captsilver.WallpaperEngine",
                member: "CurrentWorkshopId", arguments: [], signature: "()"
            })
            function finish() {
                if (carousel.applyingId && String(reply.value) === carousel.applyingId) {
                    verify.stop()
                    carousel.applyingId = ""
                    carousel.applied()
                } else if (carousel.checks >= 22) {
                    verify.stop()
                    carousel.applyingId = ""
                    carousel.status = i18n("Wallpaper did not load")
                }
            }
            if (reply.isFinished)
                finish()
            else
                reply.finished.connect(finish)
        }
    }

    Component.onCompleted: reload()

    RowLayout {
        Layout.fillWidth: true
        LabelText { text: i18n("Desktop wallpaper"); font.bold: true }
        Item { Layout.fillWidth: true }
        Repeater {
            model: ["All", "Still", "Animated"]
            Controls.Button {
                required property string modelData
                text: modelData
                checked: carousel.category === modelData
                focusPolicy: Qt.NoFocus
                onClicked: carousel.category = modelData
                background: Rectangle {
                    radius: 10
                    color: parent.checked ? carousel.applet.accentOn(carousel.applet.cardBg, 0.30)
                                          : carousel.applet.cardBg
                    border.color: parent.checked ? carousel.applet.accentBright : "transparent"
                }
                contentItem: LabelText { text: parent.text; horizontalAlignment: Text.AlignHCenter }
            }
        }
        Controls.ToolButton {
            text: "↻"
            focusPolicy: Qt.NoFocus
            Accessible.name: i18n("Refresh wallpapers")
            onClicked: carousel.reload()
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        WheelHandler {
            property real accumulated: 0
            onWheel: event => {
                const delta = event.angleDelta.x || event.angleDelta.y
                accumulated += delta
                if (Math.abs(accumulated) >= 100) {
                    carousel.move(accumulated > 0 ? -1 : 1)
                    accumulated = 0
                }
                event.accepted = true
            }
        }
        Row {
            id: cardRow
            readonly property var offsets: carousel.filtered.length >= 5 ? [-2, -1, 0, 1, 2]
                : carousel.filtered.length >= 3 ? [-1, 0, 1]
                : carousel.filtered.length === 2 ? [0, 1]
                : carousel.filtered.length === 1 ? [0] : []
            anchors.centerIn: parent
            width: parent.width
            spacing: 8
            Repeater {
                model: cardRow.offsets
                Controls.AbstractButton {
                    id: card
                    required property int modelData
                    readonly property var entry: carousel.filtered[
                        (carousel.currentIndex + modelData + carousel.filtered.length) % carousel.filtered.length]
                    width: Math.min(modelData === 0 ? 270 : 210,
                                    (cardRow.width - cardRow.spacing * (cardRow.offsets.length - 1))
                                    * (modelData === 0 ? 1.35 : 1) / (cardRow.offsets.length + 0.35))
                    height: modelData === 0 ? 170 : 138
                    anchors.verticalCenter: parent.verticalCenter
                    focusPolicy: Qt.NoFocus
                    Accessible.name: entry?.title || ""
                    onClicked: modelData === 0 ? carousel.apply() : carousel.move(modelData)
                    background: Rectangle {
                        radius: 12
                        color: carousel.applet.cardBg
                        border.width: 1
                        border.color: card.modelData === 0 || card.hovered
                                      ? carousel.applet.accentBright : carousel.applet.borderSubtle
                    }
                    contentItem: ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 4
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: carousel.applet.surface
                            clip: true
                            Image {
                                id: thumbnail
                                anchors.fill: parent
                                source: card.entry?.preview || ""
                                asynchronous: true
                                fillMode: Image.PreserveAspectCrop
                                sourceSize.width: 340
                                sourceSize.height: 200
                            }
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                width: 28
                                height: 28
                                source: "preferences-desktop-wallpaper"
                                visible: thumbnail.status !== Image.Ready
                            }
                        }
                        LabelText {
                            Layout.fillWidth: true
                            text: card.entry?.title || ""
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }
        LabelText {
            anchors.centerIn: parent
            visible: !carousel.filtered.length
            text: carousel.status || i18n("No matching wallpapers")
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Controls.ToolButton {
            text: "‹"
            Accessible.name: i18n("Previous wallpaper")
            focusPolicy: Qt.NoFocus
            onClicked: carousel.move(-1)
        }
        LabelText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: carousel.status || (carousel.filtered.length
                  ? i18n("%1 / %2  ·  Enter to apply", carousel.currentIndex + 1, carousel.filtered.length) : "")
        }
        Controls.ToolButton {
            text: "›"
            Accessible.name: i18n("Next wallpaper")
            focusPolicy: Qt.NoFocus
            onClicked: carousel.move(1)
        }
    }

    component LabelText: Controls.Label {
        color: carousel.applet.text
    }
}
