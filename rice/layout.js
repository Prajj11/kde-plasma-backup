const left = panelById(86);
const tray = left?.widgetById(91);
const clock = left?.widgetById(107);
const quickSettingsType = "com.github.luciotorelli.quicksettings";
const clockMediaType = "local.rice.clockmedia";

if (!left || !tray || !clock || panels().length !== 1
        || !knownWidgetTypes.includes(quickSettingsType)
        || !knownWidgetTypes.includes(clockMediaType)) {
    throw new Error("The original panel or the required widgets could not be found.");
}

function place(panel, alignment) {
    panel.location = "top";
    panel.alignment = alignment;
    panel.height = 40;
    panel.lengthMode = "fit";
    panel.floating = true;
    panel.floatingApplets = false;
    panel.opacity = "translucent";
    panel.hiding = "none";
}

const center = new Panel;
center.screen = left.screen;
place(center, "center");
const clockMedia = center.addWidget(clockMediaType);
if (!clockMedia) {
    center.remove();
    throw new Error("Could not add Clock and Media.");
}

const right = new Panel;
right.screen = left.screen;
place(right, "right");
const quickSettings = right.addWidget(quickSettingsType);
if (!quickSettings) {
    right.remove();
    center.remove();
    throw new Error("Could not add Quick Settings.");
}
quickSettings.currentConfigGroup = ["General"];
quickSettings.writeConfig("showVpn", false);
quickSettings.writeConfig("showFan", false);
quickSettings.writeConfig("showAwake", false);
quickSettings.writeConfig("showAirplane", false);
quickSettings.writeConfig("showMonitorContrast", false);
quickSettings.writeConfig("panelShowBatteryIcon", false);
quickSettings.writeConfig("panelShowPercentage", false);

right.addWidget(tray);
left.widgetById(108)?.remove();
left.widgetById(90)?.remove();
clock.remove();
place(left, "left");

const pager = left.widgetById(88);
pager.currentConfigGroup = ["General"];
pager.writeConfig("displayedText", 0);

print(JSON.stringify({left: left.id, center: center.id, right: right.id,
    clockMedia: clockMedia.id, quickSettings: quickSettings.id}));
