import QtQuick
import QtMultimedia
import org.kde.plasma.plasmoid
import "Catalog.js" as Catalog

WallpaperItem {
    id: root
    readonly property var theme: Catalog.find(configuration.Theme)

    Rectangle {
        anchors.fill: parent
        color: "#11191b"
    }

    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl(root.theme.still)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: !video.visible
    }

    VideoOutput {
        id: video
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
        visible: player.source.toString() !== "" && player.hasVideo
                 && player.playbackState === MediaPlayer.PlayingState
                 && player.error === MediaPlayer.NoError
    }

    MediaPlayer {
        id: player
        source: root.theme.video ? Qt.resolvedUrl(root.theme.video) : ""
        videoOutput: video
        autoPlay: true
        loops: MediaPlayer.Infinite
    }

    Rectangle {
        anchors.fill: parent
        color: "#40000000"
    }
}
