// Rounded parallelogram masking adapted from quickPaper's shell.qml.
// Copyright (c) 2026 CheikhNaro. MIT license in LICENSE.quickPaper.
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

Item {
    id: card
    required property url thumbnail
    required property real emphasis
    required property real imageWidth
    required property real slant
    required property real cornerRadius
    required property color accent
    signal chosen

    readonly property real roundness: Math.min(cornerRadius, (width - slant) / 3, height / 3)
    readonly property real dx: roundness * slant / Math.hypot(slant, height)
    readonly property real dy: roundness * height / Math.hypot(slant, height)
    readonly property real edgeLeft: (imageWidth - width) / 2
    readonly property real edgeRight: edgeLeft + width

    component RoundedCard: ShapePath {
        startX: card.edgeLeft + card.slant - card.dx
        startY: card.dy
        PathQuad { x: card.edgeLeft + card.slant + card.roundness; y: 0; controlX: card.edgeLeft + card.slant; controlY: 0 }
        PathLine { x: card.edgeRight - card.roundness; y: 0 }
        PathQuad { x: card.edgeRight - card.dx; y: card.dy; controlX: card.edgeRight; controlY: 0 }
        PathLine { x: card.edgeRight - card.slant + card.dx; y: card.height - card.dy }
        PathQuad { x: card.edgeRight - card.slant - card.roundness; y: card.height; controlX: card.edgeRight - card.slant; controlY: card.height }
        PathLine { x: card.edgeLeft + card.roundness; y: card.height }
        PathQuad { x: card.edgeLeft + card.dx; y: card.height - card.dy; controlX: card.edgeLeft; controlY: card.height }
        PathLine { x: card.edgeLeft + card.slant - card.dx; y: card.dy }
    }

    Image {
        id: artwork
        width: card.imageWidth
        height: card.height
        anchors.centerIn: parent
        source: card.thumbnail
        sourceSize.width: 720
        sourceSize.height: 405
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        retainWhileLoading: true
        visible: false
    }

    Shape {
        anchors.fill: artwork
        preferredRendererType: Shape.CurveRenderer
        RoundedCard {
            fillColor: "#10232b"
            strokeWidth: -1
        }
    }

    Shape {
        id: mask
        anchors.fill: artwork
        layer.enabled: true
        visible: false
        preferredRendererType: Shape.CurveRenderer
        RoundedCard {
            fillColor: "white"
            strokeWidth: -1
        }
    }

    MultiEffect {
        anchors.fill: artwork
        source: artwork
        maskSource: mask
        maskEnabled: true
        autoPaddingEnabled: false
    }

    Shape {
        anchors.fill: artwork
        preferredRendererType: Shape.CurveRenderer
        RoundedCard {
            fillColor: Qt.rgba(0.012, 0.043, 0.075, 0.22 * (1 - card.emphasis))
            strokeColor: Qt.alpha(card.accent, 0.24 * card.emphasis)
            strokeWidth: 6
        }
        RoundedCard {
            fillColor: "transparent"
            strokeColor: Qt.tint("#51273841", Qt.alpha(card.accent, card.emphasis))
            strokeWidth: 1 + 0.6 * card.emphasis
        }
    }

    containmentMask: QtObject {
        function contains(point: point): bool {
            if (point.y < 0 || point.y > card.height)
                return false
            const inset = card.slant * (1 - point.y / card.height)
            return point.x >= inset && point.x <= card.width - card.slant + inset
        }
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onTapped: card.chosen()
    }
}
