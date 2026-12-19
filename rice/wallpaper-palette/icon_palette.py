"""Recolor the Papirus Rice folder icons using Plasma's current accent."""
import colorsys
import json
import re
import subprocess
from pathlib import Path

from gi.repository import Gio, GLib

ICONS = Path.home() / ".local/share/icons"
TEMPLATE = ICONS / "Papirus-Rice-Teal"
ADAPTIVE = ("Papirus-Rice-Adaptive-A", "Papirus-Rice-Adaptive-B")


def shades(accent):
    hue, lightness, saturation = colorsys.rgb_to_hls(*(channel / 255 for channel in accent))
    # Keep the folders recognizable and readable on both dark and light desktops.
    saturation = min(0.86, max(0.28, saturation))
    lightness = min(0.64, max(0.43, lightness))
    def color(light):
        rgb = colorsys.hls_to_rgb(hue, light, saturation)
        return "#" + bytes(round(channel * 255) for channel in rgb).hex()
    return {
        "#16a085": color(lightness),
        "#12806a": color(lightness * 0.80),
        "#08382e": color(lightness * 0.34),
    }


def atomic_write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(data)
    temporary.replace(path)


def update_icons(kde, accent):
    active = kde.get("Icons", "Theme", fallback="")
    if active not in (TEMPLATE.name, *ADAPTIVE) or not TEMPLATE.is_dir():
        return

    colors = shades(accent)
    marker_data = json.dumps(colors, sort_keys=True)
    marker = ICONS / active / ".rice-palette.json"
    if active in ADAPTIVE and marker.is_file() and marker.read_text() == marker_data:
        return

    # Stage the next palette in the inactive icon theme. Switching theme names
    # makes Qt and KDE invalidate their cached pixmaps without restarting apps.
    name = ADAPTIVE[1] if active == ADAPTIVE[0] else ADAPTIVE[0]
    target = ICONS / name
    pattern = re.compile("|".join(map(re.escape, colors)), re.IGNORECASE)
    for source in TEMPLATE.rglob("*.svg"):
        if not source.is_file():
            continue
        data = pattern.sub(lambda match: colors[match.group().lower()], source.read_text())
        atomic_write(target / source.relative_to(TEMPLATE), data)

    index = (TEMPLATE / "index.theme").read_text()
    index = re.sub(r"^Name=.*$", f"Name=Papirus Rice Adaptive {name[-1]}", index, flags=re.MULTILINE)
    index = re.sub(r"^Comment=.*$", "Wallpaper-accent folders with Papirus application icons", index, flags=re.MULTILINE)
    atomic_write(target / "index.theme", index)
    atomic_write(target / ".rice-palette.json", marker_data)
    subprocess.run(["kwriteconfig6", "--file", "kdeglobals", "--group", "Icons", "--key", "Theme", name],
                   check=True, timeout=3)
    connection = Gio.bus_get_sync(Gio.BusType.SESSION)
    connection.emit_signal(None, "/KIconLoader", "org.kde.KIconLoader", "iconChanged", GLib.Variant("(i)", (0,)))
    connection.flush_sync(None)
    print(f"Papirus folder palette updated: {colors['#16a085']}", flush=True)
