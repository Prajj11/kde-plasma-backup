"use strict";

registerShortcut("RiceToggleWallpaperCarousel", "Toggle Wallpaper Carousel", "Meta+Alt+W", () => {
    callDBus("local.rice.WallpaperPicker", "/WallpaperPicker",
             "local.rice.WallpaperPicker", "Toggle");
});

registerShortcut("RiceRandomWallpaper", "Choose Random Wallpaper", "Meta+R", () => {
    callDBus("local.rice.WallpaperPicker", "/WallpaperPicker",
             "local.rice.WallpaperPicker", "Random");
});
