/*
    SPDX-FileCopyrightText: 2013 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2014 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2014 Kai Uwe Broulik <kde@privat.broulik.de>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.plasma.wallpapers.image as Wallpaper
import org.kde.plasma.workspace.dbus as DBus

QQC2.StackView {
    id: view

    required property int fillMode
    required property string configColor
    required property bool blur
    property alias source: mediaProxy.source
    required property size sourceSize
    required property /*WallpaperItem*/ QtObject wallpaperInterface // weaker type to support mock object in autotests

    readonly property alias mediaProxy: mediaProxy
    readonly property url modelImage: mediaProxy.modelImage
    property bool forceImageAnimation: false
    readonly property int wallpaperTransitionDuration: 3000

    /**
     * Stores pending image here to avoid the default image overriding the true image.
     *
     * @see BUG 456189
     */
    property Item pendingImage

    property bool doesSkipAnimation: true

    property Component staticImageComponent
    property Component animatedImageComponent
    property Component dayNightComponent

    onFillModeChanged: Qt.callLater(loadImage);
    onModelImageChanged: Qt.callLater(loadImage);
    onConfigColorChanged: Qt.callLater(loadImage);
    onBlurChanged: Qt.callLater(loadImage);

    function createBackgroundComponent() {
        switch (mediaProxy.backgroundType) {
        case Wallpaper.BackgroundType.Image:
        case Wallpaper.BackgroundType.VectorImage:
        // Fallback to image, better than getting stuck on startup.
        case Wallpaper.BackgroundType.Unknown: {
            if (!staticImageComponent) {
                staticImageComponent = Qt.createComponent("mediacomponent/StaticImageComponent.qml");
            }
            return staticImageComponent;
        }
        case Wallpaper.BackgroundType.AnimatedImage: {
            if (!animatedImageComponent) {
                animatedImageComponent = Qt.createComponent("mediacomponent/AnimatedImageComponent.qml");
            }
            return animatedImageComponent;
        }
        case Wallpaper.BackgroundType.DayNight: {
            if (!dayNightComponent) {
                dayNightComponent = Qt.createComponent("mediacomponent/DayNightComponent.qml");
            }
            return dayNightComponent;
        }
        }
    }

    function loadImageImmediately() {
        // A new file must complete its entrance instead of being replaced by
        // an immediate second load when the media proxy updates the dimensions.
        if (view.busy && view.currentItem
            && String(view.currentItem.source) === String(mediaProxy.modelImage))
            return;
        loadImage(view.currentItem && String(view.currentItem.source) === String(mediaProxy.modelImage));
    }

    function loadImage(skipAnimation) {
        if (pendingImage) {
            pendingImage.statusChanged.disconnect(replaceWhenLoaded);
            pendingImage.destroy();
            pendingImage = null;
        }

        if (mediaProxy.providerType == Wallpaper.Provider.Unknown) {
            console.error("The backend got an unknown wallpaper provider type. The wallpaper will now fall back to the default. Please check your wallpaper configuration!");
            wallpaperInterface.loading = false;
            mediaProxy.useSingleImageDefaults();
            return;
        }

        doesSkipAnimation = !view.currentItem
            || view.currentItem.sourceSize.width !== view.sourceSize.width
            || view.currentItem.sourceSize.height !== view.sourceSize.height
            || !!skipAnimation;
        const baseImage = createBackgroundComponent();
        const properties = {
            // Use mediaProxy instead of view because colorSchemeChanged needs immediately update the wallpaper
            "source": mediaProxy.modelImage,
            "fillMode": view.fillMode,
            "sourceSize": view.sourceSize,
            "color": view.configColor,
            "blur": view.blur,
            "parent": view,
            "implicitWidth": view.width,
            "implicitHeight": view.height,
            "visible": false,
        };
        // Only pass forceImageAnimation for AnimatedImageComponent
        if (mediaProxy.backgroundType === Wallpaper.BackgroundType.AnimatedImage) {
            properties.forceImageAnimation = view.forceImageAnimation;
        }
        pendingImage = baseImage.createObject(view, properties);

        if (!pendingImage) {
            console.warn(baseImage.errorString());
            wallpaperInterface.loading = false;
            return;
        }

        pendingImage.statusChanged.connect(replaceWhenLoaded);
        replaceWhenLoaded();
    }

    function replaceWhenLoaded() {
        if (pendingImage.status === Image.Loading) {
            return;
        }

        pendingImage.statusChanged.disconnect(replaceWhenLoaded);
        const animatedReveal = !view.doesSkipAnimation;
        const revealedSource = String(pendingImage.source);
        if (animatedReveal) {
            pendingImage.revealPattern = Math.floor(Math.random() * 6);
            console.info("Rice static wallpaper reveal:", pendingImage.revealPattern, revealedSource);
        }
        // BUG 454908: Update accent color
        pendingImage.QQC2.StackView.onActivated.connect(() => {
            if (Qt.colorEqual(mediaProxy.customColor, "transparent") && Qt.colorEqual(wallpaperInterface.accentColor, "transparent")) {
                wallpaperInterface.accentColorChanged();
            } else {
                wallpaperInterface.accentColor = mediaProxy.customColor;
            }
            if (animatedReveal && pickerService.registered) {
                DBus.SessionBus.asyncCall({
                    service: "local.rice.WallpaperPicker",
                    path: "/WallpaperPicker",
                    iface: "local.rice.WallpaperPicker",
                    member: "TransitionComplete",
                    arguments: [revealedSource],
                    signature: "(s)"
                });
            }
        });

        // onRemoved only fires when all transitions end. If a user switches wallpaper quickly this adds up
        // Given it's such a heavy item, try to cleanup as early as possible
        pendingImage.QQC2.StackView.onDeactivated.connect(pendingImage.destroy);
        pendingImage.QQC2.StackView.onRemoved.connect(pendingImage.destroy);
        // view.replace can send pendingImage.status from Ready to Loading, as TransientImage will reload every time it gets resized
        const imageStatus = pendingImage.status;
        view.replace(pendingImage, {}, QQC2.StackView.Transition);

        wallpaperInterface.loading = false;

        if (imageStatus === Image.Error) {
            mediaProxy.useSingleImageDefaults();
        }

        pendingImage = null;
    }

    replaceEnter: Transition {
        enabled: !view.doesSkipAnimation
        NumberAnimation {
            id: revealAnimator
            property: "revealProgress"
            from: 0
            to: 1
            duration: view.wallpaperTransitionDuration
            easing.type: Easing.InOutCubic
        }
    }

    // Retain the outgoing native image until the shader has uncovered the next.
    replaceExit: Transition {
        enabled: !view.doesSkipAnimation
        PauseAnimation { duration: revealAnimator.duration + 120 }
    }

    DBus.DBusServiceWatcher {
        id: pickerService
        busType: DBus.BusType.Session
        watchedService: "local.rice.WallpaperPicker"
    }

    Component.onCompleted: console.info("Rice static wallpaper transition renderer loaded")

    Wallpaper.MediaProxy {
        id: mediaProxy

        targetSize: view.sourceSize

        onActualSizeChanged: Qt.callLater(view.loadImageImmediately);
        onColorSchemeChanged: view.loadImageImmediately();
        onSourceFileUpdated: view.loadImageImmediately()
    }
}
