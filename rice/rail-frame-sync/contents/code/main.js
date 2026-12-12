"use strict";

const popups = new Set();

function publish() {
    const window = Array.from(popups).pop();
    const geometry = window?.frameGeometry;
    callDBus("local.rice.Frame", "/Frame", "local.rice.Frame", "SetPopup",
        geometry ? Math.round(geometry.y) : 0,
        geometry ? Math.round(geometry.height) : 0);
}

function watchDock(window) {
    if (!window.dock || !String(window.resourceClass).includes("plasmashell"))
        return;

    let wasDock = false;
    function update(hidden) {
        const bounds = window.frameGeometry;
        const screen = window.output?.geometry;
        const isBottomDock = screen && bounds.width > 120 && bounds.width < screen.width * 0.8
            && bounds.height > 20 && bounds.height < 100
            && Math.abs(bounds.y + bounds.height - screen.y - screen.height) < 28;
        if (isBottomDock) {
            callDBus("local.rice.Frame", "/Frame", "local.rice.Frame", "SetDock",
                Math.round(bounds.x - screen.x), hidden ? 0 : Math.round(bounds.width));
        } else if (wasDock) {
            callDBus("local.rice.Frame", "/Frame", "local.rice.Frame", "SetDock", 0, 0);
        }
        wasDock = isBottomDock;
    }

    window.frameGeometryChanged.connect(() => update(window.hidden));
    window.hiddenChanged.connect(() => update(window.hidden));
    update(window.hidden);
}

for (const window of workspace.windowList())
    watchDock(window);

workspace.windowAdded.connect(window => {
    watchDock(window);
    const geometry = window.frameGeometry;
    if (!window.appletPopup || !String(window.resourceClass).includes("plasmashell")
        || geometry.x < 40 || geometry.x > 65 || geometry.width <= 120) {
        return;
    }
    popups.add(window);
    window.frameGeometryChanged.connect(publish);
    publish();
});

workspace.windowRemoved.connect(window => {
    if (popups.delete(window))
        publish();
});
