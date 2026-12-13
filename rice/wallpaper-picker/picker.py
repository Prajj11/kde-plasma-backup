#!/usr/bin/python3
import configparser
from dataclasses import dataclass
import json
import os
from pathlib import Path
import struct
import subprocess
import sys
import uuid

from gi.repository import Gio, GLib

HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config"))
CACHE = Path(os.environ.get("XDG_CACHE_HOME", HOME / ".cache"))
PLAYLISTS = CONFIG / "wekde/playlists.json"
PLUGIN = "com.github.captsilver.wallpaperEngineKde"
SERVICE = "org.kde.plasmashell"
ENGINE = "com.github.captsilver.WallpaperEngine"
RUNNER = "local.rice.WallpaperPicker"
RUNNER_PATH = "/WallpaperPicker"


def call(path, method, *args):
    return subprocess.check_output(
        ["qdbus-qt6", SERVICE, path, method, *args], text=True, timeout=5
    ).strip()


def engine(method, *args):
    return call("/WallpaperEngine", f"{ENGINE}.{method}", *args)


def active():
    data = json.loads(PLAYLISTS.read_text())
    playlist_id = engine("CurrentPlaylistId")
    playlist = next((p for p in data["playlists"] if p["id"] == playlist_id), None)
    if not playlist:
        raise ValueError("Activate a Wallpaper Engine playlist first.")
    return data, playlist


def setting(key):
    return subprocess.check_output([
        "kreadconfig6", "--file", "plasma-org.kde.plasma.desktop-appletsrc",
        "--group", "Containments", "--group", "1", "--group", "Wallpaper",
        "--group", PLUGIN, "--group", "General", "--key", key
    ], text=True, timeout=4).strip()


def video_id(path):
    value = 0x811c9dc5
    for (unit,) in struct.iter_unpack("<H", str(path).encode("utf-16-le")):
        value ^= unit
        if value >= 2**31:
            value -= 2**32
        value = int(float(value) * 0x01000193) & 0xffffffff
    return f"video:{value:016x}"


@dataclass(frozen=True)
class Entry:
    id: str
    title: str
    preview: Path | None
    video: Path | None
    still: bool


def entries():
    _, playlist = active()
    workshop = Path(setting("SteamLibraryPath").replace("$HOME", str(HOME))).expanduser()
    workshop = workshop / "steamapps/workshop/content/431960"
    videos = Path(setting("VideoFolderPath")).expanduser()
    local = {video_id(p): p for p in videos.iterdir() if p.is_file()} if videos.is_dir() else {}
    catalog = Path(__file__).resolve().parent.parent / "qylock-backdrops/contents/ui/Catalog.js"
    backdrops = {}
    if catalog.is_file():
        rows = json.JSONDecoder().raw_decode(catalog.read_text().split("var themes = ", 1)[1])[0]
        for row in rows:
            title = row["name"].replace(" / ", " - ").replace(":", " -")
            if row["still"]:
                backdrops[f"Qylock - {title}"] = (catalog.parent / row["still"], not row["video"])
    result = []
    for item in playlist["items"]:
        wid = item["workshop_id"]
        if wid in local:
            video = local[wid]
            cached = CACHE / "wescene-renderer/video-thumbs" / (wid[6:] + ".jpg")
            preview, still = backdrops.get(video.stem, (None, False))
            if not still and cached.is_file():
                preview = cached
            result.append(Entry(wid, video.stem, preview, video, still))
        elif wid.isdecimal():
            folder = workshop / wid
            try:
                project = json.loads((folder / "project.json").read_text(encoding="utf-8-sig"))
            except (OSError, ValueError):
                continue
            preview = folder / project.get("preview", "preview.jpg")
            is_video = str(project.get("type", "")).lower() == "video"
            video = folder / project["file"] if is_video and project.get("file") else None
            result.append(Entry(wid, project.get("title") or wid, preview, video, False))
    return result


def select(wid):
    _, playlist = active()
    index = next(i for i, item in enumerate(playlist["items"]) if item["workshop_id"] == wid)
    if engine("CurrentWorkshopId") == wid and int(engine("CurrentItemIndex")) == index:
        return
    request = json.dumps({"id": wid, "playlist": playlist["id"], "index": index,
                          "count": len(playlist["items"]), "nonce": uuid.uuid4().hex})
    script = """
for (var desktop of desktops()) {
    if (desktop.wallpaperPlugin !== %s) continue;
    desktop.currentConfigGroup = ["Wallpaper", desktop.wallpaperPlugin, "General"];
    desktop.writeConfig("RiceWallpaperSelection", %s);
    desktop.reloadConfig();
}
""" % (json.dumps(PLUGIN), json.dumps(request))
    call("/PlasmaShell", "org.kde.PlasmaShell.evaluateScript", script)


def desktop_palette():
    config = configparser.ConfigParser(interpolation=None, strict=False)
    config.read(CONFIG / "kdeglobals")
    return (config.get("General", "ColorScheme", fallback=""),
            config.get("General", "AccentColor", fallback=""))


def restore_palette(saved):
    scheme, accent = saved
    current_scheme, current_accent = desktop_palette()
    if scheme and current_scheme != scheme:
        subprocess.run(["plasma-apply-colorscheme", scheme], check=True, timeout=5,
                       env={**os.environ, "QT_QPA_PLATFORM": "offscreen"})
        _, current_accent = desktop_palette()
    if accent and accent != current_accent:
        rgb = bytes(map(int, accent.split(",")[:3]))
        value = int.from_bytes(b"\xff" + rgb, "big")
        subprocess.run(["qdbus-qt6", "org.kde.kded6", "/AccentColor",
                        "org.kde.plasmashell.accentColor.setAccentColor", str(value)],
                       check=True, timeout=4)


def serve():
    xml = """
<node><interface name="local.rice.WallpaperPicker">
<method name="Begin"><arg type="s" direction="out"/></method>
<method name="RestoreTheme"><arg type="s" direction="in"/><arg type="s" direction="out"/></method>
<method name="List"><arg type="s" direction="out"/></method>
<method name="Select"><arg type="s" direction="in"/><arg type="s" direction="out"/></method>
</interface></node>
"""
    connection = Gio.bus_get_sync(Gio.BusType.SESSION)
    interface = Gio.DBusNodeInfo.new_for_xml(xml).interfaces[0]

    sessions = {}
    settle_source = 0

    def dispatch(_connection, _sender, _path, _interface, method, params, reply):
        nonlocal settle_source
        try:
            if settle_source and method != "List":
                GLib.source_remove(settle_source)
                settle_source = 0
            if method in ("List", "Begin"):
                payload = {
                    "current": engine("CurrentWorkshopId"),
                    "entries": [
                        {"id": e.id, "title": e.title, "still": e.still,
                         "preview": e.preview.absolute().as_uri()
                         if e.preview and e.preview.is_file() else ""}
                        for e in entries()
                    ],
                }
                if method == "Begin":
                    token = uuid.uuid4().hex
                    if len(sessions) >= 8:
                        sessions.pop(next(iter(sessions)))
                    sessions[token] = (payload["current"], desktop_palette())
                    payload["session"] = token
            elif method == "RestoreTheme":
                token, = params.unpack()
                saved = sessions.get(token)
                if not saved or engine("CurrentWorkshopId") != saved[0]:
                    raise ValueError("Wallpaper changed before theme restoration")
                restore_palette(saved[1])
                # Plasma may sample a later video frame after the crossfade.
                # Reconcile briefly, stopping as soon as another selection starts.
                remaining = 8
                def settle():
                    nonlocal remaining, settle_source
                    try:
                        if engine("CurrentWorkshopId") == saved[0]:
                            restore_palette(saved[1])
                            remaining -= 1
                            if remaining:
                                return True
                    except (OSError, ValueError, subprocess.SubprocessError):
                        pass
                    settle_source = 0
                    return False
                settle_source = GLib.timeout_add(400, settle)
                payload = {"restored": True}
            else:
                wid, = params.unpack()
                select(wid)
                payload = {"requested": wid}
        except (OSError, ValueError, StopIteration, subprocess.SubprocessError) as error:
            payload = {"error": str(error) or "Wallpaper is no longer in the playlist."}
        reply.return_value(GLib.Variant("(s)", (json.dumps(payload),)))

    connection.register_object(RUNNER_PATH, interface, dispatch, None, None)
    Gio.bus_own_name_on_connection(connection, RUNNER, Gio.BusNameOwnerFlags.NONE, None, None)
    GLib.MainLoop().run()


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--select":
        select(sys.argv[2])
    else:
        serve()
