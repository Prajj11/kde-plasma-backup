import QtQuick
import QtQml.Models
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.workspace.dbus as DBus
import org.kde.kirigami as Kirigami

Item {
    id: root
    visible: false
    property bool launcherMode: false
    property var strawberryPlayer: null
    readonly property var player: strawberryPlayer?.playbackStatus === Mpris.PlaybackStatus.Playing
                                 ? strawberryPlayer : (media.currentPlayer ?? strawberryPlayer)
    readonly property bool playing: player?.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property string track: player?.track ?? ""
    readonly property string artist: player?.artist ?? ""
    readonly property string rawArt: String(player?.artUrl ?? "")
    property string strawberryCover: ""
    readonly property string albumArt: player === strawberryPlayer && rawArt.startsWith("file:///tmp/strawberry-cover-")
                                       ? strawberryCover : rawArt

    onRawArtChanged: {
        strawberryCover = ""
        if (!strawberryPlayer || player !== strawberryPlayer || !rawArt.startsWith("file:///tmp/strawberry-cover-"))
            return
        const requested = rawArt
        const reply = DBus.SessionBus.asyncCall({
            service: "local.rice.StrawberryCover",
            path: "/Cover",
            iface: "local.rice.StrawberryCover",
            member: "GetCover",
            arguments: [requested],
            signature: "(s)"
        })
        function finish() {
            if (rawArt === requested && !reply.isError)
                strawberryCover = String(reply.value ?? "")
        }
        if (reply.isFinished)
            finish()
        else
            reply.finished.connect(finish)
    }

    Mpris.Mpris2Model { id: media }

    Instantiator {
        model: root.launcherMode ? null : media
        delegate: QtObject {
            required property var container
            readonly property bool isStrawberry:
                container?.identity?.toLowerCase() === "strawberry"
            onIsStrawberryChanged: {
                if (isStrawberry)
                    root.strawberryPlayer = container
            }
        }
        onObjectAdded: (_, object) => {
            if (object.isStrawberry)
                root.strawberryPlayer = object.container
        }
        onObjectRemoved: (_, object) => {
            if (root.strawberryPlayer === object.container)
                root.strawberryPlayer = null
        }
    }


    Image {
        id: sample
        asynchronous: true
        sourceSize: Qt.size(80,80)
        source: root.playing && !root.launcherMode ? root.albumArt : ""
    }
    Kirigami.ImageColors {
        id: palette
        source: sample.status === Image.Ready ? sample.source : ""
        fallbackHighlight: "#53e5d4"
    }
    readonly property color teal: "#53e5d4"
    readonly property color hue: palette.highlight
    property color accent: playing && sample.status === Image.Ready && palette.palette.length
        ? Qt.hsla(Math.max(0,hue.hslHue),Math.min(0.58,hue.hslSaturation),0.73,1) : teal
    Behavior on accent { ColorAnimation { duration: 480 } }
}
