"""Apply KDE's wallpaper palette to the Miku Konsole profile and its open tabs."""
import configparser
import os
import stat
import re
import subprocess
from pathlib import Path

from gi.repository import Gio, GLib

from icon_palette import update_icons

GLOBALS = Path.home() / ".config/kdeglobals"
KONSOLE = Path.home() / ".local/share/konsole"
SCHEME = "MikuWallpaper"
TERMINAL_COLORS = Path.home() / ".local/share/rice-wallpaper-palette/konsole.osc"


def config():
    return configparser.ConfigParser(interpolation=None, strict=False)


def rgb(section, key, default):
    try:
        values = tuple(int(x) for x in section.get(key, "").split(",")[:3])
        if len(values) == 3 and all(0 <= channel <= 255 for channel in values):
            return values
    except ValueError:
        pass
    return default


def mix(first, second, weight):
    return tuple(round(a * (1 - weight) + b * weight) for a, b in zip(first, second))


def luminance(color):
    def linear(channel):
        value = channel / 255
        return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4
    return sum(coefficient * linear(channel) for coefficient, channel
               in zip((0.2126, 0.7152, 0.0722), color))


def readable(color, background, ratio):
    background_luma = luminance(background)
    target = (255, 255, 255) if background_luma < 0.18 else (0, 0, 0)
    for step in range(21):
        adjusted = mix(color, target, step / 20)
        low, high = sorted((background_luma, luminance(adjusted)))
        if (high + 0.05) / (low + 0.05) >= ratio:
            return adjusted
    return target


def update_scheme():
    kde = config()
    kde.read(GLOBALS)
    view = kde["Colors:View"]
    general = kde["General"]
    accent = rgb(general, "AccentColor", rgb(view, "DecorationFocus", (99, 210, 222)))
    background = mix(rgb(view, "BackgroundNormal", (14, 22, 26)), accent, 0.14)
    foreground = readable(rgb(view, "ForegroundNormal", (224, 235, 238)), background, 7)
    base = [
        mix(background, foreground, 0.25),
        rgb(view, "ForegroundNegative", (228, 105, 125)),
        rgb(view, "ForegroundPositive", (115, 206, 171)),
        rgb(view, "ForegroundNeutral", (224, 181, 115)),
        mix((115, 157, 230), accent, 0.18),
        mix((212, 137, 197), accent, 0.2),
        accent,
        foreground,
    ]

    sections = {
        "Background": background,
        "BackgroundFaint": mix(background, foreground, 0.035),
        "BackgroundIntense": mix(background, foreground, 0.07),
        "Foreground": foreground,
        "ForegroundFaint": readable(mix(foreground, background, 0.23), background, 4.5),
        "ForegroundIntense": foreground,
    }
    for index, color in enumerate(base):
        ratio = 2.3 if index == 0 else 4.5
        normal = readable(color, background, ratio)
        name = f"Color{index}"
        sections[name] = normal
        sections[f"{name}Faint"] = readable(mix(normal, background, 0.16), background, ratio)
        sections[f"{name}Intense"] = readable(mix(normal, foreground, 0.2), background, ratio)

    # Carry the owner's existing blur and translucency over to the generated palette.
    template = config()
    template.read(KONSOLE / "MikuDeepTeal.colorscheme")
    settings = template["General"]
    header = (
        "[General]\nDescription=Miku Wallpaper\n"
        f"Blur={settings.get('blur', 'true')}\nOpacity={settings.get('opacity', '0.84')}\nWallpaper=\n"
    )
    data = header + "".join(
        f"\n[{name}]\nColor={','.join(map(str, value))}\n" for name, value in sections.items()
    )
    path = KONSOLE / f"{SCHEME}.colorscheme"
    cursor = readable(accent, background, 4.5)
    # The default text, background and cursor, plus all 16 ANSI colors.
    default_colors = "".join(
        f"\x1b]{number};#{bytes(color).hex()}\x1b\\"
        for number, color in ((10, foreground), (11, background), (12, cursor))
    )
    ansi_colors = "".join(
        f"\x1b]4;{index};#{bytes(sections[f'Color{index % 8}' + ('Intense' if index >= 8 else '')]).hex()}\x1b\\"
        for index in range(16)
    )
    output = (default_colors + ansi_colors).encode("ascii")
    changed = replace_if_different(path, data.encode("utf-8"))
    changed = replace_if_different(TERMINAL_COLORS, output) or changed
    if changed:
        print(f"Konsole palette updated: background {background}, accent {accent}", flush=True)
    return output if changed else None


def replace_if_different(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists() and path.read_bytes() == data:
        return False
    temporary = path.with_suffix(".tmp")
    temporary.write_bytes(data)
    temporary.replace(path)
    return True


def dbus_call(*args):
    return subprocess.check_output(["qdbus-qt6", *args], text=True, timeout=3).strip()


def write_terminal_colors(pid, output):
    if not pid.isdecimal() or int(pid) <= 1:
        return
    proc = Path("/proc") / pid
    if proc.stat().st_uid != os.getuid():
        return
    fields = (proc / "stat").read_text().rsplit(")", 1)[1].split()
    tty_device = int(fields[4])
    if tty_device <= 0:
        return
    for stream in ("1", "2", "0"):
        target = os.readlink(proc / "fd" / stream)
        if not re.fullmatch(r"/dev/pts/\d+", target):
            continue
        fd = os.open(target, os.O_WRONLY | os.O_NOCTTY | os.O_NOFOLLOW | os.O_NONBLOCK)
        try:
            tty = os.fstat(fd)
            if stat.S_ISCHR(tty.st_mode) and tty.st_uid == os.getuid() and tty.st_rdev == tty_device:
                # Write color escape sequences to terminal output, never shell input.
                os.write(fd, output)
                return
        finally:
            os.close(fd)


def update_open_tabs(output):
    for service in dbus_call().splitlines():
        service = service.strip()
        if not re.fullmatch(r"org\.kde\.konsole(?:-\d+)?", service):
            continue
        try:
            paths = dbus_call(service).splitlines()
        except subprocess.SubprocessError:
            continue
        for path in paths:
            if not re.fullmatch(r"/Sessions/\d+", path):
                continue
            try:
                profile = dbus_call(service, path, "org.kde.konsole.Session.profile")
                if profile in ("Miku", "Miku Palette Refresh"):
                    pid = dbus_call(service, path, "org.kde.konsole.Session.processId")
                    write_terminal_colors(pid, output)
            except (OSError, subprocess.SubprocessError, ValueError, IndexError):
                # The user may close a tab while the palette is being applied.
                continue


class KonsolePalette:
    def __init__(self):
        self.pending = 0
        self.monitor = Gio.File.new_for_path(str(GLOBALS.parent)).monitor_directory(
            Gio.FileMonitorFlags.WATCH_MOVES, None)
        self.monitor.connect("changed", self.config_changed)
        self.sync()

    def config_changed(self, monitor, file, other_file, event):
        if file.get_basename() != GLOBALS.name and (
                other_file is None or other_file.get_basename() != GLOBALS.name):
            return
        if self.pending:
            GLib.source_remove(self.pending)
        self.pending = GLib.timeout_add(380, self.sync)

    def sync(self):
        self.pending = 0
        try:
            output = update_scheme()
            if output:
                update_open_tabs(output)
        except (OSError, KeyError, configparser.Error, subprocess.SubprocessError) as error:
            print(f"Konsole palette: {error}", flush=True)
        try:
            kde = config()
            kde.read(GLOBALS)
            accent = rgb(kde["General"], "AccentColor", rgb(kde["Colors:View"], "DecorationFocus", (99, 210, 222)))
            update_icons(kde, accent)
        except (OSError, KeyError, ValueError, configparser.Error, GLib.Error, subprocess.SubprocessError) as error:
            print(f"Icon palette: {error}", flush=True)
        return False


if __name__ == "__main__":
    # This watcher also works with Plasma's native static Image plugin.
    palette = KonsolePalette()
    GLib.MainLoop().run()
