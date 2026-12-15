import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus

FocusScope {
    id: carousel
    required property string initialFilter
    required property bool liveBackground
    signal applied(string revealId)
    readonly property string filterText: search.text.trim()
    readonly property color teal: "#70fbe5"
    property var thumbnailUpdates: ({})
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
    readonly property var filtered: filterEntries(filterText)
    readonly property var selected: filtered[currentIndex]
    readonly property var displayed: entries.find(entry => entry.id === currentId) ?? selected
    property bool filterOnLoad: initialFilter.trim().length > 0

    function focusSearch() {
        search.forceActiveFocus()
    }

    function thumbnail(entry) {
        return entry ? (thumbnailUpdates[entry.id] || entry.preview) : ""
    }

    function displayTitle(title) {
        return title.replace(/\s+\(\d+,\s*(?:light|smooth)\)$/, "")
    }

    function normalize(text) {
        return text.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
    }

    function matchScore(title, query) {
        const exact = title.indexOf(query)
        if (exact >= 0)
            return 1000 - Math.min(exact, 300) + (exact === 0 ? 60 : 0)
        let score = 0
        let previous = -1
        for (const character of query) {
            const next = title.indexOf(character, previous + 1)
            if (next < 0)
                return -1
            score += next === previous + 1 ? 14 : 0
            score += next === 0 || /[\s/_-]/.test(title[next - 1]) ? 22 : 0
            score -= next - previous - 1
            previous = next
        }
        return Math.max(0, score + 320)
    }

    function filterEntries(query) {
        if (!query)
            return entries
        const words = normalize(query).split(/\s+/)
        return entries.map((entry, index) => {
            const title = normalize(displayTitle(entry.title))
            const scores = words.map(word => matchScore(title, word))
            return {entry, index, score: scores.includes(-1) ? -1 : scores.reduce((a,b) => a+b, 0)}
        }).filter(result => result.score >= 0)
          .sort((a,b) => b.score - a.score || a.index - b.index)
          .map(result => result.entry)
    }

    DBus.SignalWatcher {
        service: "local.rice.WallpaperPicker"
        path: "/WallpaperPicker"
        iface: "local.rice.WallpaperPicker"
        function dbusThumbnailReady(wallpaperId, uri) {
            carousel.thumbnailUpdates = Object.assign({}, carousel.thumbnailUpdates, {[wallpaperId]: uri})
        }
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
        const highlighted = selected?.id
        request(sessionToken ? "List" : "Begin", [], result => {
            loading = false
            status = result.error || ""
            if (!result.error) {
                if (result.session) {
                    openingId = result.current
                    sessionToken = result.session
                }
                currentId = result.current
                entries = result.entries
                const index = filtered.findIndex(entry => entry.id === (highlighted || currentId))
                currentIndex = filterOnLoad ? 0 : Math.max(0, index)
                if (filterOnLoad && filterText && filtered.length)
                    selectIndex(0)
                filterOnLoad = false
            }
        })
    }

    // A new highlight supersedes any preview that has not been sent yet.
    property string pendingId: ""
    property bool closeAfterSelection: false

    onFilterTextChanged: {
        if (!entries.length || closeAfterSelection)
            return
        pendingId = ""
        settle.stop()
        const index = filtered.findIndex(entry => entry.id === currentId)
        currentIndex = filterText ? 0 : Math.max(0, index)
        if (filterText && filtered.length)
            selectIndex(0)
    }

    function selectIndex(index) {
        if (!filtered.length || closeAfterSelection)
            return
        const count = filtered.length
        currentIndex = ((index % count) + count) % count
        pendingId = selected.id
        status = ""
        settle.restart()
    }

    function move(step) {
        selectIndex(currentIndex + step)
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
            applied("")
            return
        }
        restoring = true
        finishWith(openingId)
    }

    function finishClose() {
        if (!restoring) {
            applied(currentId)
            return
        }
        request("RestoreTheme", [sessionToken], result => {
            if (result.error) {
                status = result.error
                closeAfterSelection = false
                restoring = false
            } else {
                applied("")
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

    Image {
        anchors.fill: parent
        visible: !carousel.liveBackground
        source: visible ? carousel.thumbnail(carousel.displayed) : ""
        sourceSize.width: 1600
        sourceSize.height: 1000
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        retainWhileLoading: true
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#ca03090e" }
            GradientStop { position: 0.42; color: "#d103090e" }
            GradientStop { position: 1; color: "#e103080d" }
        }
        TapHandler { onTapped: carousel.focusSearch() }
    }

    MouseArea {
        anchors.fill: parent
        z: 10
        acceptedButtons: Qt.NoButton
        property real accumulated: 0
        onWheel: event => {
            const discrete = event.angleDelta.x || event.angleDelta.y
            const delta = discrete || (event.pixelDelta.x || event.pixelDelta.y) * 4
            accumulated += delta
            if (Math.abs(accumulated) >= 90) {
                carousel.move(accumulated > 0 ? -1 : 1)
                accumulated = 0
            }
            event.accepted = true
        }
    }

    Item {
        id: strip
        width: parent.width
        height: Math.min(275, parent.height * 0.34, parent.width * 0.44)
        y: Math.round(parent.height * 0.43 - height / 2 + 10 * (1 - carousel.opacity))
        clip: true
        readonly property int slideDuration: 285
        readonly property real slant: height * 0.20
        readonly property real activeWidth: Math.min(500, parent.width * 0.56)
        readonly property real neighborWidth: Math.min(90, parent.width * 0.13)
        readonly property real stride: neighborWidth + 5
        readonly property int visibleNeighbors: Math.ceil((width - activeWidth) / (2 * stride)) + 2

        Repeater {
            model: carousel.filtered

            Loader {
                id: slot
                required property int index
                required property var modelData
                readonly property int distance: {
                    const delta = index - carousel.currentIndex
                    const count = carousel.filtered.length
                    if (Math.abs(delta) <= count / 2)
                        return delta
                    return delta - Math.sign(delta) * count
                }
                readonly property bool selected: distance === 0
                readonly property real sideOffset: distance === 0 ? 0 : Math.sign(distance)
                    * (strip.activeWidth - strip.neighborWidth) / 2

                property real centerOffset: distance * strip.stride + sideOffset
                property real emphasis: selected ? 1 : 0

                active: Math.abs(distance) <= strip.visibleNeighbors
                height: strip.height
                width: strip.neighborWidth + (strip.activeWidth - strip.neighborWidth) * emphasis + strip.slant
                // Keep position dependent on the animated width without restarting the slide.
                x: (strip.width - width) / 2 + centerOffset
                opacity: 0.65 + 0.35 * emphasis
                z: selected ? 2 : 1

                Behavior on centerOffset {
                    NumberAnimation { duration: strip.slideDuration; easing.type: Easing.OutCubic }
                }
                Behavior on emphasis {
                    NumberAnimation { duration: strip.slideDuration; easing.type: Easing.OutCubic }
                }

                sourceComponent: WallpaperCard {
                    thumbnail: carousel.thumbnail(slot.modelData)
                    emphasis: slot.emphasis
                    imageWidth: strip.activeWidth + strip.slant
                    slant: strip.slant
                    accent: carousel.teal
                    Accessible.name: carousel.displayTitle(slot.modelData.title)
                    Accessible.role: Accessible.Button
                    Accessible.onPressAction: carousel.selectIndex(slot.index)
                    onChosen: {
                        carousel.selectIndex(slot.index)
                        carousel.focusSearch()
                    }
                }
            }
        }
    }

    Text {
        id: wallpaperTitle
        anchors.top: strip.bottom
        anchors.topMargin: 15
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 40, 560)
        horizontalAlignment: Text.AlignHCenter
        text: carousel.status || (carousel.selected ? carousel.displayTitle(carousel.selected.title)
                                                     : i18n("No matching wallpapers"))
        color: "#effafa"
        textFormat: Text.PlainText
        font.pixelSize: 17
        font.weight: Font.DemiBold
        elide: Text.ElideRight
    }

    Rectangle {
        id: searchFrame
        anchors.top: wallpaperTitle.bottom
        anchors.topMargin: 14
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 42, 390)
        height: 38
        radius: height / 2
        color: "#e40d1c23"
        border.color: "#8e46877e"
        border.width: 1

        Kirigami.Icon {
            anchors.left: parent.left
            anchors.leftMargin: 13
            anchors.verticalCenter: parent.verticalCenter
            width: 15
            height: 15
            source: "system-search-symbolic"
            color: carousel.teal
            isMask: true
        }

        TextInput {
            id: search
            anchors.left: parent.left
            anchors.leftMargin: 37
            anchors.right: counter.left
            anchors.rightMargin: 11
            anchors.verticalCenter: parent.verticalCenter
            text: carousel.initialFilter
            Accessible.name: i18n("Search wallpapers")
            color: "#effafa"
            selectionColor: "#348174"
            clip: true
            font.pixelSize: 13
            selectByMouse: true
            focus: true
            enabled: !carousel.closeAfterSelection
            onAccepted: carousel.apply()
            Keys.onPressed: event => {
                const step = event.modifiers & Qt.ShiftModifier ? 5 : 1
                switch (event.key) {
                case Qt.Key_Left:
                case Qt.Key_Up:
                    carousel.move(-step)
                    break
                case Qt.Key_Right:
                case Qt.Key_Down:
                    carousel.move(step)
                    break
                case Qt.Key_PageUp:
                    carousel.move(-5)
                    break
                case Qt.Key_PageDown:
                    carousel.move(5)
                    break
                case Qt.Key_Escape:
                    carousel.cancel()
                    break
                default:
                    return
                }
                event.accepted = true
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !search.text
                text: i18n("Search wallpapers")
                color: "#a4b9bd"
                font: search.font
            }
        }

        Text {
            id: counter
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: carousel.selected ? i18n("%1 / %2", carousel.currentIndex + 1, carousel.filtered.length) : "0"
            font.pixelSize: 12
            color: "#a4ccca"
        }
    }

    Text {
        anchors.top: searchFrame.bottom
        anchors.topMargin: 10
        anchors.horizontalCenter: parent.horizontalCenter
        text: i18n("← →  Browse    ·    Shift + ← →  Jump    ·    Enter  Apply    ·    Esc  Restore")
        color: "#b3c7cb"
        font.pixelSize: 11
        width: Math.min(parent.width - 22, implicitWidth)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
    }
}
