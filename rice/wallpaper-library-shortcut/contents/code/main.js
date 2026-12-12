"use strict";

registerShortcut("RiceOpenWallpaperLibrary", "Open Wallpaper Library", "Meta+Shift+B", () => {
    const existing = workspace.windowList().find(window =>
        String(window.resourceClass) === "kcmshell6" && window.caption === "Wallpaper");
    if (existing) {
        workspace.activeWindow = existing;
        return;
    }
    callDBus("org.freedesktop.systemd1", "/org/freedesktop/systemd1",
        "org.freedesktop.systemd1.Manager", "StartUnit", "rice-wallpaper-library.service", "replace");
});
