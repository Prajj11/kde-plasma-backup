import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus
import "QuickPaperSearch.js" as QuickPaperSearch

FocusScope {
    id: carousel
    required property string initialFilter
    required property bool liveBackground
    signal applied(string revealId)
    readonly property string filterText: search.text.trim()
    readonly property color teal: "#70fbe5"
    property var thumbnailUpdates: ({})
    property bool warmingThumbnails: false
    property var entries: []
    property var appearance: ({})
    readonly property real overlayOpacity: appearance.overlay_opacity ?? 0.82
    readonly property int fastJump: appearance.fast_jump ?? 5
    property string currentId: ""
    property string sessionToken: ""
    property int currentIndex: 0
    property string status: i18n("Loading wallpapers…")
    property string applyingId: ""
    property bool loading: false
    property int checks: 0
    property bool applyingWallpaper: false
    property bool wallpaperApplied: false
    property bool dismissAfterApply: false
    property string finishedRevealId: ""
    property real currentDim: applyingWallpaper ? Math.min(overlayOpacity, 0.48) : overlayOpacity
    Behavior on currentDim {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }
    readonly property var filtered: QuickPaperSearch.filterEntries(entries, filterText)
    readonly property var selected: filtered[currentIndex]
    readonly property var displayed: entries.find(entry => entry.id === currentId) ?? selected
    property bool filterOnLoad: initialFilter.trim().length > 0

    function focusSearch() {
        search.forceActiveFocus()
    }

    function thumbnail(entry) {
        return entry ? String(thumbnailUpdates[entry.id] || entry.preview) : ""
    }

    function warmThumbnails(ids) {
        const missing = ids.filter(id => !thumbnailUpdates[id])
        if (!missing.length && !warmingThumbnails)
            return
        warmingThumbnails = missing.length > 0
        request("Warm", [JSON.stringify(missing)], () => {})
    }

    function displayTitle(title) {
        return title.replace(/\s+\(\d+,\s*(?:light|smooth)\)$/, "")
    }

    DBus.SignalWatcher {
        service: "local.rice.WallpaperPicker"
        path: "/WallpaperPicker"
        iface: "local.rice.WallpaperPicker"
        function dbusThumbnailReady(wallpaperId, uri) {
            carousel.thumbnailUpdates = Object.assign({}, carousel.thumbnailUpdates, {[String(wallpaperId)]: String(uri)})
        }
        function dbusTransitionFinished(wallpaperId) {
            const id = String(wallpaperId)
            if (!carousel.applyingWallpaper || id !== (carousel.applyingId || carousel.currentId))
                return
            carousel.finishedRevealId = id
            if (!carousel.applyingId)
                carousel.finishApplied()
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
                if (result.session)
                    sessionToken = result.session
                currentId = result.current
                appearance = result.appearance || ({})
                entries = result.entries
                const index = filtered.findIndex(entry => entry.id === (highlighted || currentId))
                currentIndex = filterOnLoad ? 0 : Math.max(0, index)
                if (filterOnLoad && filterText && filtered.length)
                    selectIndex(0)
                filterOnLoad = false
            }
        })
    }

    // Upstream quickPaper highlights thumbnails while browsing and commits
    // the actual wallpaper on Enter. This also avoids decoding many wallpapers
    // concurrently while the user moves quickly through the cards.
    onFilterTextChanged: {
        if (!entries.length || applyingWallpaper)
            return
        const index = filtered.findIndex(entry => entry.id === currentId)
        currentIndex = filterText ? 0 : Math.max(0, index)
        status = ""
    }

    function selectIndex(index) {
        if (!filtered.length || applyingWallpaper)
            return
        const count = filtered.length
        currentIndex = ((index % count) + count) % count
        status = ""
        wallpaperApplied = false
    }

    function move(step) {
        selectIndex(currentIndex + step)
    }

    function apply() {
        if (!selected || applyingWallpaper)
            return
        status = ""
        if (selected.id === currentId) {
            wallpaperApplied = true
            completedTimer.restart()
            return
        }
        completedTimer.stop()
        wallpaperApplied = false
        finishedRevealId = ""
        applyingWallpaper = true
        applyingId = selected.id
        checks = 0
        request("Select", [applyingId], result => {
            if (result.error)
                finishSelection(result.error)
            else
                verify.start()
        })
    }

    function cancel() {
        if (applyingWallpaper) {
            dismissAfterApply = true
            return
        }
        warmThumbnails([])
        applied("")
    }

    function finishSelection(error) {
        const target = applyingId
        applyingId = ""
        if (error) {
            status = error
            applyingWallpaper = false
            if (dismissAfterApply)
                cancel()
            return
        }
        currentId = target
        // Normally the native renderer reports its completed reveal. The
        // timeout also allows use with the stock Plasma plugin or a failed shader.
        if (finishedRevealId === target)
            finishApplied()
        else
            finishTransition.restart()
    }

    Timer {
        id: verify
        interval: 160
        onTriggered: {
            carousel.request("Current", [], result => {
                if (!result.error && result.current === carousel.applyingId)
                    carousel.finishSelection("")
                else if (++carousel.checks >= 36)
                    carousel.finishSelection(i18n("Wallpaper did not load"))
                else
                    verify.restart()
            })
        }
    }

    function finishApplied() {
        finishTransition.stop()
        applyingWallpaper = false
        wallpaperApplied = true
        completedTimer.restart()
        if (dismissAfterApply)
            cancel()
    }

    Timer {
        id: finishTransition
        interval: 8000
        onTriggered: carousel.finishApplied()
    }

    Timer {
        id: completedTimer
        interval: (carousel.appearance.unfill_duration ?? 500) + 400
        onTriggered: carousel.wallpaperApplied = false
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
            GradientStop { position: 0; color: Qt.rgba(3/255, 9/255, 14/255, Math.max(0, carousel.currentDim - 0.03)) }
            GradientStop { position: 0.42; color: Qt.rgba(3/255, 9/255, 14/255, carousel.currentDim) }
            GradientStop { position: 1; color: Qt.rgba(3/255, 8/255, 13/255, Math.min(1, carousel.currentDim + 0.06)) }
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
        height: Math.min(carousel.appearance.card_height ?? 275, parent.height * 0.34, parent.width * 0.44)
        y: Math.round(parent.height * 0.43 - height / 2 + 10 * (1 - carousel.opacity))
        clip: true
        readonly property int slideDuration: carousel.appearance.scroll_duration ?? 285
        readonly property real slant: height * (carousel.appearance.slant ?? 0.20)
        readonly property real activeWidth: Math.min(carousel.appearance.card_width ?? 500, parent.width * 0.56)
        readonly property real neighborWidth: Math.min(carousel.appearance.neighbor_width ?? 90, parent.width * 0.13)
        readonly property real stride: neighborWidth + (carousel.appearance.spacing ?? 5)
        readonly property real neighborOpacity: carousel.appearance.neighbor_opacity ?? 0.65
        readonly property int visibleNeighbors: Math.min(carousel.appearance.visible_neighbors ?? 15, Math.ceil((width - activeWidth) / (2 * stride)) + 2)

        // Keep a small ring of visible cards. A collection can contain hundreds
        // of images, but the scene only needs the current card and its neighbors.
        ListModel { id: visibleSlots }
        property bool resetSlots: false

        function scheduleSlots(reset) {
            resetSlots = resetSlots || reset
            Qt.callLater(refreshSlots)
        }

        function refreshSlots() {
            const count = carousel.filtered.length
            const wanted = new Set()
            if (count > 0) {
                for (let offset = -visibleNeighbors; offset <= visibleNeighbors; offset++) {
                    const index = ((carousel.currentIndex + offset) % count + count) % count
                    wanted.add(index)
                }
            }
            if (resetSlots) {
                visibleSlots.clear()
                resetSlots = false
            }
            const existing = new Set()
            for (let row = visibleSlots.count - 1; row >= 0; row--) {
                const index = visibleSlots.get(row).wallpaperIndex
                if (!wanted.has(index))
                    visibleSlots.remove(row)
                else
                    existing.add(index)
            }
            for (const index of wanted) {
                if (!existing.has(index))
                    visibleSlots.append({wallpaperIndex: index})
            }
            const ids = Array.from(wanted).map(index => carousel.filtered[index])
                .filter(entry => entry.preview === entry.id)
                .map(entry => entry.id)
            carousel.warmThumbnails(ids)
        }

        Component.onCompleted: scheduleSlots(true)
        onVisibleNeighborsChanged: scheduleSlots(false)
        Connections {
            target: carousel
            function onFilteredChanged() { strip.scheduleSlots(true) }
            function onCurrentIndexChanged() { strip.scheduleSlots(false) }
        }

        Repeater {
            model: visibleSlots

            Loader {
                id: slot
                required property int wallpaperIndex
                readonly property var entry: carousel.filtered[wallpaperIndex]
                readonly property int distance: {
                    const delta = wallpaperIndex - carousel.currentIndex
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

                active: !!entry && Math.abs(distance) <= strip.visibleNeighbors
                height: strip.height
                width: strip.neighborWidth + (strip.activeWidth - strip.neighborWidth) * emphasis + strip.slant
                // Keep position dependent on the animated width without restarting the slide.
                x: (strip.width - width) / 2 + centerOffset
                opacity: strip.neighborOpacity + (1 - strip.neighborOpacity) * emphasis
                z: selected ? 2 : 1

                Behavior on centerOffset {
                    NumberAnimation { duration: strip.slideDuration; easing.type: Easing.OutCubic }
                }
                Behavior on emphasis {
                    NumberAnimation { duration: strip.slideDuration; easing.type: Easing.OutCubic }
                }

                sourceComponent: WallpaperCard {
                    thumbnail: carousel.thumbnail(slot.entry)
                    emphasis: slot.emphasis
                    imageWidth: strip.activeWidth + strip.slant
                    slant: strip.slant
                    cornerRadius: carousel.appearance.card_radius ?? 18
                    accent: carousel.teal
                    Accessible.name: carousel.displayTitle(slot.entry?.title || "")
                    Accessible.role: Accessible.Button
                    Accessible.onPressAction: carousel.selectIndex(slot.wallpaperIndex)
                    onChosen: {
                        carousel.selectIndex(slot.wallpaperIndex)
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
                                                     : carousel.entries.length ? i18n("No matching wallpapers") : i18n("Add images to Wallpapers-main"))
        color: "#effafa"
        textFormat: Text.PlainText
        font.pixelSize: 17
        font.weight: Font.DemiBold
        elide: Text.ElideRight
    }

    QuickPaperApplyProgress {
        id: applyProgress
        anchors.top: wallpaperTitle.bottom
        anchors.topMargin: 4
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 44, carousel.appearance.loading_width ?? 300)
        height: 27
        applying: carousel.applyingWallpaper
        completed: carousel.wallpaperApplied
        accent: carousel.teal
        fillDuration: carousel.appearance.fill_duration ?? 3000
        unfillDuration: carousel.appearance.unfill_duration ?? 500
        pulseDuration: carousel.appearance.pulse_duration ?? 2000
        barHeight: carousel.appearance.loading_height ?? 5
    }

    Rectangle {
        id: searchFrame
        anchors.top: applyProgress.bottom
        anchors.topMargin: 9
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
            readOnly: carousel.applyingWallpaper
            onAccepted: carousel.apply()
            Keys.onPressed: event => {
                const step = event.modifiers & Qt.ShiftModifier ? carousel.fastJump : 1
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
                    carousel.move(-carousel.fastJump)
                    break
                case Qt.Key_PageDown:
                    carousel.move(carousel.fastJump)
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
        text: i18n("← →  Browse    ·    Shift + ← →  Jump    ·    Enter  Apply    ·    Esc  Close")
        color: "#b3c7cb"
        font.pixelSize: 11
        width: Math.min(parent.width - 22, implicitWidth)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
    }
}
