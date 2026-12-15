import QtQuick

Item {
    id: effect
    anchors.fill: parent
    z: 10000
    visible: animation.running
    property var outline: ({})
    property real phase: 0
    property int mode: 1
    readonly property bool traced: !!outline.points?.length
    function play(data) {
        animation.stop()
        outline = data
        animation.start()
    }
    NumberAnimation {
        id: animation
        target: effect
        property: "phase"
        from: 0
        to: 1
        duration: effect.traced ? 620 : 370
    }
    Rectangle {
        anchors.fill: parent
        color: "#06171e"
        opacity: effect.traced ? 0.76 * Math.min(1,(1-effect.phase)*2.6) : 0
    }
    Rectangle {
        visible: !effect.traced
        width: parent.width
        y: parent.height * effect.phase
        height: parent.height - y
        color: "#95061920"
        Rectangle { width: parent.width; height: 2; color: "#68f5e3" }
        Rectangle {
            width: parent.width; height: 60; y: -height
            gradient: Gradient {
                GradientStop { position: 0; color: "#0068f5e3" }
                GradientStop { position: 1; color: "#4868f5e3" }
            }
        }
    }
    Canvas {
        id: ink
        anchors.fill: parent
        visible: effect.traced
        opacity: Math.min(1,(1-effect.phase)*3)
        Connections { target: effect; function onPhaseChanged() { if (effect.traced) ink.requestPaint() } }
        onPaint: {
            const data = effect.outline
            const ctx = getContext("2d")
            ctx.clearRect(0,0,width,height)
            if (!data.points) return
            const scale = effect.mode === 0 ? Math.min(width/data.ratio,height) : Math.max(width/data.ratio,height)
            const w = effect.mode === 2 ? width : scale*data.ratio
            const h = effect.mode === 2 ? height : scale
            const p = data.points
            const stop = Math.min(1,effect.phase*1.7)*p.length
            ctx.beginPath()
            for (let i=0;i<=Math.ceil(stop);++i) {
                const a=p[Math.max(0,i-1)], b=p[i%p.length], t=Math.min(1,stop-i+1)
                const x=(width-w)/2+(a[0]+(b[0]-a[0])*t)*w/320
                const y=(height-h)/2+(a[1]+(b[1]-a[1])*t)*h/320
                if (i===0) ctx.moveTo(x,y)
                else ctx.lineTo(x,y)
            }
            ctx.lineJoin="round"
            ctx.lineCap="round"
            ctx.strokeStyle="#4430ffe2"
            ctx.lineWidth=8
            ctx.stroke()
            ctx.strokeStyle="#73ffec"
            ctx.lineWidth=2.4
            ctx.stroke()
        }
    }
}
