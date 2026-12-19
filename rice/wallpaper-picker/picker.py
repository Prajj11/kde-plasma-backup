#!/usr/bin/python3
from concurrent.futures import ThreadPoolExecutor
import configparser
import fcntl
from dataclasses import dataclass
import json
import hashlib
import os
from pathlib import Path
import subprocess
import random
import sys
import uuid

from gi.repository import Gio, GLib
from PIL import Image, ImageOps

HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config"))
QUICKPAPER = Path(__file__).resolve().parent / "quickpaper"


def quickpaper_settings():
    """Read the upstream config with the Plasma-specific preferences layered over it."""
    settings = json.loads((QUICKPAPER / "config.json").read_text())
    settings.update(json.loads((QUICKPAPER / "local.json").read_text()))
    return settings


def configured_path(key):
    return Path(os.path.expandvars(quickpaper_settings()[key])).expanduser().resolve()


LIBRARY = configured_path("wallpaper_path")
PLAYLIST = CONFIG / "rice-static-wallpapers/playlist.json"
THUMBNAILS = configured_path("cache_path")
STILL_POSTERS = HOME / ".local/share/rice-static-posters"
PLUGIN = "org.kde.image"
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".avif", ".bmp", ".jxl", ".gif"}
SERVICE = "org.kde.plasmashell"
RUNNER = "local.rice.WallpaperPicker"
RUNNER_PATH = "/WallpaperPicker"


def appearance():
    # Use the downloaded upstream config and layer the local Plasma preferences over it.
    settings = quickpaper_settings()
    keys = (
        "card_width", "card_height", "slant", "card_radius", "neighbor_width",
        "spacing", "visible_neighbors", "neighbor_opacity", "overlay_opacity",
        "scroll_duration", "fast_jump", "fill_duration", "unfill_duration",
        "pulse_duration", "loading_width", "loading_height",
    )
    return {key: settings[key] for key in keys}



def current():
    connection = Gio.bus_get_sync(Gio.BusType.SESSION)
    response = connection.call_sync(
        SERVICE, "/PlasmaShell", "org.kde.PlasmaShell", "wallpaper",
        GLib.Variant("(u)", (0,)), GLib.VariantType.new("(a{sv})"),
        Gio.DBusCallFlags.NONE, 5000, None,
    )
    settings, = response.unpack()
    if settings.get("wallpaperPlugin") != PLUGIN:
        raise ValueError("Activate Plasma's Image wallpaper first.")
    image = settings.get("Image", "")
    if not image:
        return ""
    path = Gio.File.new_for_commandline_arg(image).get_path()
    return Path(path).resolve().as_uri() if path else ""


@dataclass(frozen=True)
class Entry:
    id: str
    title: str
    preview: Path
    still: bool = True


def cache_key(source):
    stat = source.stat()
    return hashlib.sha256(f"{source}:{stat.st_mtime_ns}:{stat.st_size}".encode()).hexdigest()


def still_image(source):
    if source.suffix.lower() != ".gif":
        return source
    # Keep the original animation untouched and give Plasma a single still frame.
    STILL_POSTERS.mkdir(parents=True, exist_ok=True)
    target = STILL_POSTERS / f"{cache_key(source)}.png"
    if not target.is_file():
        with Image.open(source) as image:
            image.seek(0)
            image.convert("RGB").save(target, "PNG")
    return target


def playlist_paths():
    library = LIBRARY.resolve()
    sources = {}
    for image in LIBRARY.rglob("*"):
        if image.suffix.lower() not in IMAGE_EXTENSIONS or not image.is_file():
            continue
        path = image.resolve()
        if path.is_relative_to(library):
            sources[path.relative_to(library).as_posix()] = path

    # Store the shuffled order once. Keep it stable across searches and reopenings.
    PLAYLIST.parent.mkdir(parents=True, exist_ok=True)
    with PLAYLIST.with_suffix(".lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        try:
            saved = json.loads(PLAYLIST.read_text())
            old = saved["order"] if saved.get("library") == str(library) else []
        except (OSError, ValueError, KeyError, TypeError):
            old = []
        order = list(dict.fromkeys(name for name in old if name in sources))
        added = list(set(sources) - set(order))
        if added:
            # Reshuffle the playlist when new images are added.
            order.extend(added)
            random.SystemRandom().shuffle(order)
        if order != old or not PLAYLIST.exists():
            temporary = PLAYLIST.with_suffix(".tmp")
            temporary.write_text(json.dumps({"library": str(library), "order": order}, indent=2) + "\n")
            temporary.replace(PLAYLIST)
    return [sources[name] for name in order]


def entries():
    result = []
    for source in playlist_paths():
        path = still_image(source)
        result.append(Entry(path.as_uri(), source.stem, path))
    return result


def thumbnail_path(source):
    return THUMBNAILS / f"{cache_key(source)}.jpg"


def generate_thumbnail(source, target):
    # Decode one source at a time per worker. The finished JPEG is at most 720×405.
    target.parent.mkdir(parents=True, exist_ok=True)
    temporary = target.with_suffix(f".{os.getpid()}.{uuid.uuid4().hex}.tmp")
    try:
        with Image.open(source) as image:
            image.draft("RGB", (720, 405))
            image = ImageOps.exif_transpose(image)
            image.thumbnail((720, 405), Image.Resampling.LANCZOS, reducing_gap=2.0)
            image.convert("RGB").save(temporary, format="JPEG", quality=85)
        temporary.replace(target)
        return target.absolute().as_uri()
    except (OSError, ValueError):
        temporary.unlink(missing_ok=True)
        return ""


def cache_collection():
    items = entries()
    completed = 0
    failed = []
    for item in items:
        target = thumbnail_path(item.preview)
        if target.is_file() or generate_thumbnail(item.preview, target):
            completed += 1
        else:
            failed.append(item.title)
        if completed % 50 == 0 and completed:
            print(f"{completed}/{len(items)} thumbnails ready", flush=True)
    print(f"{completed}/{len(items)} thumbnails ready; {len(failed)} failed", flush=True)
    if failed:
        print("Failed:", failed, flush=True)
    return not failed



def select(wid, restore_ids=()):
    if wid not in restore_ids and not any(entry.id == wid for entry in entries()):
        raise ValueError("Wallpaper is not in the static collection.")
    if current() == wid:
        return
    path = Gio.File.new_for_uri(wid).get_path()
    if not path or not Path(path).is_file():
        raise ValueError("Wallpaper file is missing.")
    subprocess.run(["plasma-apply-wallpaperimage", path], check=True, timeout=8)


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
<method name="Random"><arg type="s" direction="out"/></method>
<signal name="ToggleRequested"/>
<signal name="ThumbnailReady"><arg type="s"/><arg type="s"/></signal>
<signal name="TransitionFinished"><arg type="s"/></signal>
<method name="TransitionComplete"><arg type="s" direction="in"/></method>
<method name="Begin"><arg type="s" direction="out"/></method>
<method name="RestoreTheme"><arg type="s" direction="in"/><arg type="s" direction="out"/></method>
<method name="List"><arg type="s" direction="out"/></method>
<method name="Current"><arg type="s" direction="out"/></method>
<method name="Warm"><arg type="s" direction="in"/><arg type="s" direction="out"/></method>
<method name="Select"><arg type="s" direction="in"/><arg type="s" direction="out"/></method>
</interface></node>
"""
    connection = Gio.bus_get_sync(Gio.BusType.SESSION)
    interface = Gio.DBusNodeInfo.new_for_xml(xml).interfaces[0]

    sessions = {}
    settle_source = 0
    thumbnail_pool = ThreadPoolExecutor(max_workers=1)
    thumbnail_jobs = {}
    collection = {}

    def signal(name, args=None):
        connection.emit_signal(None, RUNNER_PATH, RUNNER, name, args)

    def publish_thumbnail(wid, key, future):
        if thumbnail_jobs.get(key) is future:
            del thumbnail_jobs[key]
        if not future.cancelled():
            uri = future.result()
            if uri:
                signal("ThumbnailReady", GLib.Variant("(ss)", (wid, uri)))
        return GLib.SOURCE_REMOVE

    def preview_uri(entry):
        target = thumbnail_path(entry.preview)
        return target.absolute().as_uri() if target.is_file() else entry.preview.as_uri()

    def warm(ids):
        # Only outstanding cards near the current selection need work.
        requested = {}
        for wid in ids[:40]:
            entry = collection.get(wid)
            if entry is not None:
                target = thumbnail_path(entry.preview)
                if not target.is_file():
                    requested[target] = entry
        for target, job in list(thumbnail_jobs.items()):
            if target not in requested and job.cancel():
                del thumbnail_jobs[target]
        for target, entry in requested.items():
            if target in thumbnail_jobs:
                continue
            job = thumbnail_pool.submit(generate_thumbnail, entry.preview, target)
            thumbnail_jobs[target] = job
            job.add_done_callback(
                lambda future, wid=entry.id, key=target: GLib.idle_add(publish_thumbnail, wid, key, future)
            )

    def dispatch(_connection, _sender, _path, _interface, method, params, reply):
        nonlocal settle_source
        try:
            if method == "Toggle":
                signal("ToggleRequested")
                reply.return_value(None)
                return
            if method == "TransitionComplete":
                uri, = params.unpack()
                path = Gio.File.new_for_commandline_arg(uri).get_path()
                if path:
                    signal("TransitionFinished", GLib.Variant("(s)", (Path(path).resolve().as_uri(),)))
                reply.return_value(None)
                return
            if settle_source and method not in ("List", "Current", "Warm"):
                GLib.source_remove(settle_source)
                settle_source = 0
            if method in ("List", "Begin"):
                items = entries()
                collection.clear()
                collection.update((entry.id, entry) for entry in items)
                payload = {
                    "current": current(),
                    "appearance": appearance(),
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
            elif method == "Warm":
                wanted, = params.unpack()
                warm(json.loads(wanted))
                payload = {"ready": True}
            elif method == "Random":
                current_id = current()
                candidates = [entry.id for entry in entries() if entry.id != current_id]
                if not candidates:
                    raise ValueError("Add at least two wallpapers to choose a different random image.")
                choice = random.SystemRandom().choice(candidates)
                select(choice)
                payload = {"requested": choice}
            elif method == "Current":
                payload = {"current": current()}
            elif method == "RestoreTheme":
                token, = params.unpack()
                saved = sessions.get(token)
                if not saved or current() != saved[0]:
                    raise ValueError("Wallpaper changed before theme restoration")
                restore_palette(saved[1])
                # Plasma may sample the restored image again after the crossfade.
                # Reconcile briefly, stopping as soon as another selection starts.
                remaining = 8
                def settle():
                    nonlocal remaining, settle_source
                    try:
                        if current() == saved[0]:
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
                select(wid, (session[0] for session in sessions.values()))
                payload = {"requested": wid}
        except (OSError, ValueError, GLib.Error, StopIteration, subprocess.SubprocessError) as error:
            payload = {"error": str(error) or "Wallpaper is no longer in the collection."}
        reply.return_value(GLib.Variant("(s)", (json.dumps(payload),)))

    connection.register_object(RUNNER_PATH, interface, dispatch, None, None)
    Gio.bus_own_name_on_connection(connection, RUNNER, Gio.BusNameOwnerFlags.NONE, None, None)
    GLib.MainLoop().run()


if __name__ == "__main__":
    if len(sys.argv) == 2 and sys.argv[1] == "--cache-thumbnails":
        sys.exit(0 if cache_collection() else 1)
    elif len(sys.argv) == 3 and sys.argv[1] == "--select":
        select(sys.argv[2])
    else:
        serve()
