#!/usr/bin/python3
from concurrent.futures import ThreadPoolExecutor
import configparser
from dataclasses import dataclass
import json
import hashlib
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
    result = []
    for item in playlist["items"]:
        wid = item["workshop_id"]
        if wid in local:
            video = local[wid]
            cached = CACHE / "wescene-renderer/video-thumbs" / (wid[6:] + ".jpg")
            if video.stem.casefold().startswith("qylock - "):
                continue
            preview = cached if cached.is_file() else None
            result.append(Entry(wid, video.stem, preview, video, False))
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


def prepare(items):
    cache = CACHE / "rice-outlines"
    cache.mkdir(parents=True, exist_ok=True)
    paths = {}
    jobs = []
    for item in items:
        source = item.preview if item.still else item.video
        if not source or not source.is_file():
            continue
        key = hashlib.sha256(f"{source}:{source.stat().st_mtime_ns}".encode()).hexdigest()
        dest = cache / (key + ".json")
        paths[item.id] = dest
        if not dest.exists():
            jobs.append((str(source), str(dest)))
    python = HOME / ".local/share/rice-silhouette/env/bin/python"
    if jobs and python.exists():
        worker = subprocess.Popen(["nice", "-n", "14", python, Path(__file__).with_name("cache.py")],
                                  stdin=subprocess.PIPE, text=True)
        worker.stdin.write(json.dumps(jobs))
        worker.stdin.close()
    return paths


def thumbnail_source(entry):
    if entry.preview and entry.preview.is_file():
        return entry.preview
    return entry.video if entry.video and entry.video.is_file() else None


def generate_thumbnail(source, target):
    temporary = target.with_suffix(".tmp.jpg")
    try:
        subprocess.run(["nice", "-n", "12", "ffmpeg", "-nostdin", "-loglevel", "error",
                        "-y", "-threads", "1", "-filter_threads", "1", "-i", source,
                        "-frames:v", "1", "-vf", "scale=720:405:force_original_aspect_ratio=decrease",
                        "-threads", "1", temporary], check=True, timeout=14)
        temporary.replace(target)
        return target.absolute().as_uri()
    except (OSError, subprocess.SubprocessError):
        temporary.unlink(missing_ok=True)
        return ""



def select(wid):
    _, playlist = active()
    index = next((i for i, item in enumerate(playlist["items"]) if item["workshop_id"] == wid), -1)
    if index < 0 and not any(e.still and e.id == wid for e in entries()):
        raise ValueError("Unknown still")
    if engine("CurrentWorkshopId") == wid and int(engine("CurrentItemIndex")) == index:
        return
    request = json.dumps({"id": wid, "playlist": playlist["id"], "index": index,
                          "count": len(playlist["items"]), "nonce": uuid.uuid4().hex})
    deliver(request)


def deliver(request):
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
<method name="Toggle"/>
<signal name="ToggleRequested"/>
<signal name="ThumbnailReady"><arg type="s"/><arg type="s"/></signal>
<method name="Begin"><arg type="s" direction="out"/></method>
<method name="RestoreTheme"><arg type="s" direction="in"/><arg type="s" direction="out"/></method>
<method name="List"><arg type="s" direction="out"/></method>
<method name="Reveal"><arg type="s" direction="in"/><arg type="s" direction="out"/></method>
<method name="Select"><arg type="s" direction="in"/><arg type="s" direction="out"/></method>
</interface></node>
"""
    connection = Gio.bus_get_sync(Gio.BusType.SESSION)
    interface = Gio.DBusNodeInfo.new_for_xml(xml).interfaces[0]

    paths = {}
    sessions = {}
    settle_source = 0
    thumbnail_dir = CACHE / "rice-carousel"
    thumbnail_dir.mkdir(parents=True, exist_ok=True)
    thumbnail_pool = ThreadPoolExecutor(max_workers=2)
    queued = set()

    def signal(name, args=None):
        connection.emit_signal(None, RUNNER_PATH, RUNNER, name, args)

    def publish_thumbnail(wid, key, future):
        queued.discard(key)
        uri = future.result()
        if uri:
            signal("ThumbnailReady", GLib.Variant("(ss)", (wid, uri)))
        return GLib.SOURCE_REMOVE

    def preview_uri(entry):
        source = thumbnail_source(entry)
        if not source:
            return ""
        if source == entry.preview and source.suffix.lower() not in {".gif", ".webp", ".apng"}:
            return source.absolute().as_uri()
        key = hashlib.sha256(f"{source}:{source.stat().st_mtime_ns}".encode()).hexdigest()
        target = thumbnail_dir / f"{key}.jpg"
        if target.is_file():
            return target.absolute().as_uri()
        if key not in queued:
            queued.add(key)
            work = thumbnail_pool.submit(generate_thumbnail, source, target)
            work.add_done_callback(lambda future: GLib.idle_add(publish_thumbnail, entry.id, key, future))
        return source.absolute().as_uri() if source == entry.preview else ""

    def dispatch(_connection, _sender, _path, _interface, method, params, reply):
        nonlocal settle_source, paths
        try:
            if method == "Toggle":
                signal("ToggleRequested")
                reply.return_value(None)
                return
            if settle_source and method != "List":
                GLib.source_remove(settle_source)
                settle_source = 0
            if method in ("List", "Begin"):
                items = entries()
                paths = prepare(items)
                payload = {
                    "current": engine("CurrentWorkshopId"),
                    "entries": [
                        {"id": e.id, "title": e.title, "still": e.still,
                         "preview": preview_uri(e)}
                        for e in items
                    ],
                }
                if method == "Begin":
                    token = uuid.uuid4().hex
                    if len(sessions) >= 8:
                        sessions.pop(next(iter(sessions)))
                    sessions[token] = (payload["current"], desktop_palette())
                    payload["session"] = token
            elif method == "Reveal":
                wid, = params.unpack()
                path = paths.get(wid)
                trace = json.loads(path.read_text()) if path and path.exists() else {}
                deliver(json.dumps(dict(id=wid, reveal=trace, nonce=uuid.uuid4().hex)))
                payload = {"trace": bool(trace)}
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
