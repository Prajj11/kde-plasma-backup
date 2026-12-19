/*
    SPDX-FileCopyrightText: 2013 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2014 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2014 Kai Uwe Broulik <kde@privat.broulik.de>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls

Rectangle {
    id: backgroundColor

    color: "black"
    z: -2

    property bool blur: false
    // The temporary layer is used only during the StackView image transition.
    property real revealProgress: 1
    property int revealPattern: 0
    required property url source
    property int fillMode
    required property size sourceSize

    /**
     * This defines the item that will be blurred and used in the background
     */
    property var blurSource
    readonly property bool blurEnabled: backgroundColor.blur
        && (backgroundColor.fillMode === Image.PreserveAspectFit || backgroundColor.fillMode === Image.Pad)

    layer.enabled: StackView.status !== StackView.Active && StackView.status !== StackView.Deactivating
    layer.effect: ShaderEffect {
        property var source
        property real progress: backgroundColor.revealProgress
        property real aspect: backgroundColor.width / Math.max(1, backgroundColor.height)
        property int pattern: backgroundColor.revealPattern
        fragmentShader: Qt.resolvedUrl("../shaders/reveal.frag.qsb")
    }

    Loader {
        anchors.fill: parent
        active: backgroundColor.blurEnabled
        visible: active
        z: 0
        source: "BlurComponent.qml"
    }
}
