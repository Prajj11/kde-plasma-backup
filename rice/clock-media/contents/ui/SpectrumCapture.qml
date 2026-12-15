import QtQuick
import com.github.luisbocanegra.audiovisualizer.process as AudioProcess

Item {
    id: spectrumCapture
    property bool active: false
    property bool playbackOnly: false
    readonly property int bandCount: 40
    property var spectrum: []

    onActiveChanged: if (!active) spectrum = []

    Loader {
        active: spectrumCapture.active
        sourceComponent: Item {
            id: capture
            readonly property string toolPath: decodeURIComponent(Qt.resolvedUrl("../tools/cava-output.py").toString().replace(/^file:\/\//, ""))
            property string monitor: ""

            AudioProcess.Process {
                id: route
                command: spectrumCapture.playbackOnly ? [capture.toolPath, "--playback-only"] : [capture.toolPath]
                onStdoutChanged: capture.monitor = stdout
                Component.onDestruction: route.stop()
            }

            Timer {
                id: routeDebounce
                interval: 150
                onTriggered: route.restart()
            }

            AudioProcess.Process {
                id: playbackEvents
                command: ["env", "LC_ALL=C", "pactl", "subscribe"]
                onStdoutChanged: {
                    if (/\bon (sink-input|sink|server)\b/.test(stdout))
                        routeDebounce.restart()
                }
                Component.onDestruction: playbackEvents.stop()
            }

            onMonitorChanged: {
                cava.stop()
                if (capture.monitor === "idle") {
                    spectrumCapture.spectrum = []
                } else {
                    if (cava.command[1] === capture.monitor)
                        cava.restart()
                    else
                        cava.command = [capture.toolPath, capture.monitor]
                }
            }

            AudioProcess.Process {
                id: cava

                onStdoutChanged: {
                    const values = stdout.replace(/;$/, "").split(";").map(Number)
                    if (values.length === spectrumCapture.bandCount && values.every(Number.isFinite))
                        spectrumCapture.spectrum = values
                }

                onStderrChanged: if (stderr) console.warn("CAVA spectrum: " + stderr.trim())
                Component.onDestruction: cava.stop()
            }
        }
    }
}
