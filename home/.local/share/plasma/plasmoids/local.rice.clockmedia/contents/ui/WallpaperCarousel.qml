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

    spacing: 10
    property var entries: []
    property string currentId: ""
    property string openingId: ""
    property string sessionToken: ""
    property bool restoring: false
    property int currentIndex: 0
    property string status: i18n("Loading wallpapers…")
    property string applyingId: ""
    property bool loading: false
    property int checks: 0
    readonly property var filtered: entries.filter(entry =>
        !entry.still && entry.title.toLowerCase().includes(filterText.toLowerCase()))
    readonly property var selected: filtered[currentIndex]

    function displayTitle(title) {
        return title.replace(/\s+\(\d+,\s*(?:light|smooth)\)$/, "")
    }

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
        if (loading)
            return
        loading = true
        request(sessionToken ? "List" : "Begin", [], result => {
            loading = false
            status = result.error || ""
            if (!result.error) {
                const highlighted = selected?.id
                if (result.session) {
                    openingId = result.current
                    sessionToken = result.session
                }
                currentId = result.current
                entries = result.entries
                const index = filtered.findIndex(entry => entry.id === highlighted)
                if (index >= 0)
                    currentIndex = index
            }
        })
    }

    // A new highlight supersedes any preview that has not been sent yet.
    property string pendingId: ""
    property bool closeAfterSelection: false

    onFilterTextChanged: {
        if (closeAfterSelection)
            return
        pendingId = ""
        settle.stop()
    }

    function move(step) {
        if (!filtered.length || closeAfterSelection)
            return
        currentIndex = (currentIndex + step + filtered.length) % filtered.length
        pendingId = selected.id
        status = ""
        settle.restart()
    }

    function apply() {
        if (!selected || closeAfterSelection)
            return
        restoring = false
        finishWith(selected.id)
    }

    function cancel() {
        if (closeAfterSelection)
            return
        if (!openingId) {
            applied()
            return
        }
        restoring = true
        finishWith(openingId)
    }

    function finishClose() {
        if (!restoring) {
            applied()
            return
        }
        request("RestoreTheme", [sessionToken], result => {
            if (result.error) {
                status = result.error
                closeAfterSelection = false
                restoring = false
            } else {
                applied()
            }
        })
    }

    function finishWith(target) {
        settle.stop()
        closeAfterSelection = true
        pendingId = target
        sendPending()
    }

    function sendPending() {
        if (applyingId || !pendingId || settle.running)
            return
        const target = pendingId
        pendingId = ""
        if (target === currentId) {
            if (closeAfterSelection)
                finishClose()
            return
        }
        applyingId = target
        checks = 0
        request("Select", [target], result => {
            if (result.error)
                finishSelection(result.error)
            else
                verify.start()
        })
    }

    function finishSelection(error) {
        const target = applyingId
        applyingId = ""
        if (error) {
            status = error
            currentId = ""
            if (!pendingId)
                closeAfterSelection = false
        } else {
            currentId = target
            status = ""
        }
        if (pendingId)
            sendPending()
        else if (closeAfterSelection)
            finishClose()
    }

    Timer {
        id: settle
        interval: 350
        onTriggered: carousel.sendPending()
    }

    Timer {
        id: verify
        interval: 160
        onTriggered: {
            const reply = DBus.SessionBus.asyncCall({
                service: "org.kde.plasmashell", path: "/WallpaperEngine",
                iface: "com.github.captsilver.WallpaperEngine",
                member: "CurrentWorkshopId", arguments: [], signature: "()"
            })
            function finish() {
                if (!reply.isError && String(reply.value) === carousel.applyingId)
                    carousel.finishSelection("")
                else if (++carousel.checks >= 24)
                    carousel.finishSelection(i18n("Wallpaper did not load"))
                else
                    verify.restart()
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
        spacing: 10
        Rectangle {
            Layout.preferredWidth: 34
            Layout.preferredHeight: 34
            radius: 10
            color: carousel.applet.accentOn(carousel.applet.cardBg, 0.18)

            Kirigami.Icon {
                anchors.centerIn: parent
                width: 18
                height: 18
                source: "preferences-desktop-wallpaper"
                color: carousel.applet.accentBright
                isMask: true
            }
        }
        LabelText {
            text: i18n("Desktop wallpaper")
            font.pixelSize: 16
            font.bold: true
        }
        Item { Layout.fillWidth: true }
        IconButton {
            iconSource: "view-refresh-symbolic"
            label: i18n("Refresh wallpapers")
            enabled: !carousel.loading && !carousel.applyingId
            onClicked: carousel.reload()
        }
    }

    Item {
        id: previewArea
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        WheelHandler {
            property real accumulated: 0
            onWheel: event => {
                const delta = event.angleDelta.x || event.angleDelta.y || event.pixelDelta.x || event.pixelDelta.y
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
            readonly property var offsets: carousel.filtered.length >= 5 && previewArea.width >= 670 ? [-2, -1, 0, 1, 2]
                : carousel.filtered.length >= 3 && previewArea.width >= 370 ? [-1, 0, 1]
                : carousel.filtered.length === 2 ? [0, 1]
                : carousel.filtered.length ? [0] : []
            anchors.centerIn: parent
            spacing: 10
            Repeater {
                model: cardRow.offsets
                Controls.AbstractButton {
                    id: card
                    required property int modelData
                    readonly property var entry: carousel.filtered[
                        (carousel.currentIndex + modelData + carousel.filtered.length) % carousel.filtered.length]
                    readonly property bool highlighted: modelData === 0
                    readonly property bool activeWallpaper: !!entry && entry.id === carousel.currentId
                    readonly property string title: carousel.displayTitle(entry?.title || "")
                    width: Math.min(highlighted ? 272 : 210,
                                    (previewArea.width - cardRow.spacing * (cardRow.offsets.length - 1))
                                    * (highlighted ? 1.38 : 1) / (cardRow.offsets.length + 0.38))
                    height: Math.min(previewArea.height, highlighted ? 176 : 144)
                    padding: 6
                    anchors.verticalCenter: parent.verticalCenter
                    focusPolicy: Qt.NoFocus
                    hoverEnabled: true
                    enabled: !carousel.closeAfterSelection
                    Accessible.name: activeWallpaper ? i18n("Current wallpaper: %1", title) : title
                    onClicked: highlighted ? carousel.apply() : carousel.move(modelData)
                    background: Rectangle {
                        radius: 13
                        color: card.highlighted || card.hovered
                               ? carousel.applet.accentOn(carousel.applet.cardBg, card.highlighted ? 0.16 : 0.08)
                               : carousel.applet.cardBg
                        border.width: card.highlighted ? 1.5 : 1
                        border.color: card.highlighted ? carousel.applet.accentBright
                                      : carousel.applet.borderSubtle
                    }
                    contentItem: ColumnLayout {
                        spacing: 6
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
                            Layout.preferredHeight: 20
                            text: card.title
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            color: card.highlighted ? carousel.applet.text : carousel.applet.mutedText
                            font.pixelSize: 12
                            font.bold: card.highlighted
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

    Item {
        id: footer
        Layout.fillWidth: true
        Layout.preferredHeight: 32

        RowLayout {
            id: navigation
            anchors.centerIn: parent
            spacing: 10
            visible: carousel.filtered.length > 0

            IconButton {
                iconSource: "go-previous-symbolic"
                label: i18n("Previous wallpaper")
                enabled: carousel.filtered.length > 1 && !carousel.closeAfterSelection
                onClicked: carousel.move(-1)
            }
            LabelText {
                Layout.preferredWidth: 76
                horizontalAlignment: Text.AlignHCenter
                color: carousel.applet.mutedText
                text: i18n("%1 / %2", carousel.currentIndex + 1, carousel.filtered.length)
            }
            IconButton {
                iconSource: "go-next-symbolic"
                label: i18n("Next wallpaper")
                enabled: carousel.filtered.length > 1 && !carousel.closeAfterSelection
                onClicked: carousel.move(1)
            }
        }
        LabelText {
            anchors.left: parent.left
            anchors.right: navigation.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            visible: navigation.visible && footer.width >= 350
            color: carousel.applet.mutedText
            elide: Text.ElideRight
            text: carousel.status || (carousel.selected?.id === carousel.currentId
                  ? i18n("Enter to keep · Esc to restore") : i18n("Previewing…"))
        }
    }

    component IconButton: Controls.AbstractButton {
        id: action
        required property string iconSource
        required property string label
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        Accessible.name: label
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        opacity: enabled ? 1 : 0.45
        Controls.ToolTip.visible: hovered
        Controls.ToolTip.text: label
        Controls.ToolTip.delay: 500

        background: Rectangle {
            radius: 9
            color: action.hovered ? carousel.applet.accentOn(carousel.applet.cardBg, 0.22)
                                  : carousel.applet.cardBg
            border.color: carousel.applet.borderSubtle
        }
        contentItem: Item {
            Kirigami.Icon {
                anchors.centerIn: parent
                width: 16
                height: 16
                source: action.iconSource
                color: carousel.applet.text
                isMask: true
            }
        }
    }

    component LabelText: Controls.Label {
        color: carousel.applet.text
    }
}
