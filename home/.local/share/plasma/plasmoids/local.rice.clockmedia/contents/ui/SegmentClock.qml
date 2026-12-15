import QtQuick

Canvas {
    id: face
    required property string value
    required property color ink
    implicitHeight: 22
    implicitWidth: 14 * value.length - 8
    onValueChanged: requestPaint()
    onInkChanged: requestPaint()
    onPaint: {
        const c = getContext("2d")
        c.clearRect(0,0,width,height)
        c.strokeStyle = ink
        c.lineWidth = 1.9
        c.lineCap = "round"
        const masks = [63,6,91,79,102,109,125,7,127,111]
        const strokes = [[3,1,9,1],[11,3,11,9],[11,13,11,19],[3,21,9,21],
                         [1,13,1,19],[1,3,1,9],[3,11,9,11]]
        let x = 0
        for (const digit of value) {
            if (digit === ":") {
                c.globalAlpha = 1
                c.fillStyle = ink
                c.fillRect(x+1,6,2,2)
                c.fillRect(x+1,14,2,2)
                x += 6
                continue
            }
            strokes.forEach((s,i) => {
                c.globalAlpha = masks[Number(digit)] & (1<<i) ? 1 : 0.10
                c.beginPath()
                c.moveTo(x+s[0],s[1])
                c.lineTo(x+s[2],s[3])
                c.stroke()
            })
            x += 14
        }
    }
}
