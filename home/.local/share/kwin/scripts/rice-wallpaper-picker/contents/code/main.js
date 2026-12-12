"use strict";

workspace.windowAdded.connect(window => {
    if (window.caption !== "Wallpaper Picker") {
        return;
    }
    const area = workspace.clientArea(KWin.PlacementArea, window);
    const geometry = window.frameGeometry;
    window.noBorder = true;
    window.frameGeometry = {
        x: Math.round(area.x + (area.width - geometry.width) / 2),
        y: Math.round(area.y + area.height - geometry.height - 82),
        width: geometry.width,
        height: geometry.height
    };
    workspace.activeWindow = window;
});
