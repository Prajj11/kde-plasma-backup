#!/usr/bin/env bash
set -euo pipefail

backup="${XDG_DATA_HOME:-$HOME/.local/share}/plasma-rice-backup.PUWCvVbD"
config="${XDG_CONFIG_HOME:-$HOME/.config}"
shell_service=plasma-plasmashell.service
runner_service=plasma-krunner.service

for file in plasma-org.kde.plasma.desktop-appletsrc plasmashellrc plasmarc kdeglobals; do
    test -f "$backup/$file"
done

# Unregister the shortcuts assigned to these two widget instances.
qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
    const clock = panelById(113)?.widgetById(114);
    const controls = panelById(115)?.widgetById(116);
    if (clock?.type === "local.rice.clockmedia") clock.globalShortcut = "";
    if (controls?.type === "com.github.luciotorelli.quicksettings") controls.globalShortcut = "";
'

systemctl --user stop "$shell_service" "$runner_service"
trap 'systemctl --user start "$shell_service" "$runner_service"' EXIT
for file in plasma-org.kde.plasma.desktop-appletsrc plasmashellrc plasmarc kdeglobals; do
    install -m 600 "$backup/$file" "$config/$file"
done

# KRunner had no user configuration before the rice. Remove only the key
# that the setup added so later KRunner preferences can survive the restore.
if [[ -f "$backup/krunnerrc" ]]; then
    install -m 600 "$backup/krunnerrc" "$config/krunnerrc"
elif [[ -f "$config/krunnerrc" ]]; then
    kwriteconfig6 --file krunnerrc --group General --key FreeFloating --delete
fi

systemctl --user start "$shell_service" "$runner_service"
trap - EXIT
printf '%s\n' 'Restored the original Plasma layout and appearance.'
