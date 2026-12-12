"""Choose a KDE color scheme when Wallpaper Engine changes wallpaper."""
from functools import lru_cache
from pathlib import Path
import os
import json
import struct
import subprocess

from gi.repository import Gio, GLib
from PIL import Image

from konsole_palette import KonsolePalette

SERVICE = "org.kde.plasmashell"
INTERFACE = "com.github.captsilver.WallpaperEngine"
PATH = "/WallpaperEngine"
HOME = Path.home()
GROUP = ["--group", "Containments", "--group", "1", "--group", "Wallpaper",
         "--group", "com.github.captsilver.wallpaperEngineKde", "--group", "General"]


def setting(key, *, global_config=False):
    config = ["--file", "kdeglobals", "--group", "General"] if global_config else [
        "--file", "plasma-org.kde.plasma.desktop-appletsrc", *GROUP]
    return subprocess.check_output(["kreadconfig6", *config, "--key", key],
                                   text=True, timeout=3).strip()


def local_id(path):
    h = 0x811c9dc5
    for (unit,) in struct.iter_unpack("<H", str(path).encode("utf-16-le")):
        signed = h ^ unit
        if signed >= 2**31:
            signed -= 2**32
        h = int(float(signed) * 0x01000193) & 0xffffffff
    return f"video:{h:016x}"


def wallpaper_file(wid):
    if wid.startswith("video:"):
        thumb = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "wescene-renderer" / "video-thumbs" / (wid[6:] + ".jpg")
        if thumb.is_file():
            return thumb
        folder = setting("VideoFolderPath")
        if not folder:
            return None
        return next((p for p in Path(folder).expanduser().iterdir()
                     if p.is_file() and local_id(p) == wid), None)
    if not wid.isdecimal():
        return None
    library = Path(setting("SteamLibraryPath").replace("$HOME", str(HOME))).expanduser()
    folder = library / "steamapps" / "workshop" / "content" / "431960" / wid
    project = json.loads((folder / "project.json").read_text(encoding="utf-8-sig"))
    preview = next((p for p in folder.glob("preview.*") if p.is_file()), None)
    if preview:
        return preview
    if str(project.get("type", "")).lower() == "video" and project.get("file"):
        return folder / project["file"]
    return None


@lru_cache(maxsize=128)
def brightness(path, modified):
    try:
        with Image.open(path) as image:
            return sum(image.convert("L").resize((32, 20)).getdata()) / 640
    except OSError:
        # Average spaced frames so opening fades and quick flashes carry less weight.
        duration = float(subprocess.check_output([
            "ffprobe", "-v", "error", "-show_entries", "format=duration",
            "-of", "default=nw=1:nk=1", str(path)], text=True, timeout=4))
        frames = []
        for portion in (0.18, 0.43, 0.71):
            frame = subprocess.check_output([
                "ffmpeg", "-nostdin", "-v", "error", "-ss", str(duration * portion),
                "-threads", "2", "-i", str(path), "-map", "0:v:0", "-vf", "scale=32:20,format=gray",
                "-frames:v", "1", "-f", "rawvideo", "-"], timeout=6)
            if len(frame) == 640:
                frames.append(sum(frame) / 640)
        if not frames:
            raise ValueError("no sample frames")
        return sorted(frames)[len(frames) // 2]


konsole_palette = KonsolePalette()

bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
last = None
pending = 0


def refresh():
    global last
    try:
        wid, = bus.call_sync(SERVICE, PATH, INTERFACE, "CurrentWorkshopId", None,
                              GLib.VariantType.new("(s)"), Gio.DBusCallFlags.NONE, 1500, None).unpack()
        if not wid or wid == last:
            return True
        path = wallpaper_file(wid)
        level = brightness(path, path.stat().st_mtime_ns) if path else None
        if level is not None:
            mode = "Light" if level >= 144 else "Dark"
            scheme = f"RiceAdaptive{mode}"
            if setting("ColorScheme", global_config=True) != scheme:
                subprocess.run(["plasma-apply-colorscheme", scheme], timeout=10, check=True,
                               env={**os.environ, "QT_QPA_PLATFORM": "offscreen"})
            print(f"{wid}: brightness {level:.0f}, {mode}", flush=True)
        last = wid
    except GLib.Error:
        # Plasma can be between sessions or restarting.
        pass
    except (OSError, subprocess.SubprocessError, ValueError) as error:
        print(f"{wid}: {error}", flush=True)
        # Retry on the next poll when session startup or the helper fails.
    return True


def run_scheduled():
    global pending
    pending = 0
    refresh()
    return False


def changed(*_):
    global pending
    if pending:
        GLib.source_remove(pending)
    pending = GLib.timeout_add(1500, run_scheduled)


bus.signal_subscribe(SERVICE, INTERFACE, "WallpaperChanged", PATH, None, Gio.DBusSignalFlags.NONE, changed)
GLib.timeout_add_seconds(10, refresh)
changed()
GLib.MainLoop().run()
