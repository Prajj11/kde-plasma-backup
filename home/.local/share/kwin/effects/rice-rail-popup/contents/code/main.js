"use strict";

function isLeftRailPopup(window) {
    const bounds = window.geometry;
    return window.appletPopup
        && String(window.windowClass).includes("plasmashell")
        && bounds.x >= 40 && bounds.x <= 65
        && bounds.width > 120;
}

function reveal(window, opening) {
    if (!isLeftRailPopup(window) || effects.hasActiveFullScreenEffect
        || !window.visible || (!opening && window.skipsCloseAnimation)) {
        return;
    }

    const role = opening ? Effect.WindowAddedGrabRole : Effect.WindowClosedGrabRole;
    effect.grab(window, role, true);

    const narrow = { value1: 0.015, value2: 1 };
    const full = { value1: 1, value2: 1 };
    animate({
        window: window,
        type: Effect.Clip,
        sourceAnchor: Effect.Left,
        targetAnchor: Effect.Left,
        from: opening ? narrow : full,
        to: opening ? full : narrow,
        duration: animationTime(opening ? 285 : 205),
        curve: opening ? QEasingCurve.OutCubic : QEasingCurve.InCubic
    });
}

effects.windowAdded.connect(window => reveal(window, true));
effects.windowClosed.connect(window => reveal(window, false));
