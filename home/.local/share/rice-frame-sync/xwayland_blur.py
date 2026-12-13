"""Register standard XWayland app windows with KWin's native Blur effect."""
import re
import subprocess

from gi.repository import Gio, GLib

BLUR_REGION = "_KDE_NET_WM_BLUR_BEHIND_REGION"
WINDOW_TYPES = "_NET_WM_WINDOW_TYPE"
NORMAL_WINDOW = "_NET_WM_WINDOW_TYPE_NORMAL"


def xprop(*args):
    return subprocess.check_output(
        ["xprop", *args], text=True, timeout=2, stderr=subprocess.DEVNULL
    )


def request_blur(window):
    properties = xprop("-id", window, "WM_CLASS", WINDOW_TYPES, "WM_TRANSIENT_FOR", BLUR_REGION)
    window_type = next(line for line in properties.splitlines() if line.startswith(WINDOW_TYPES))
    # EWMH treats a window without an explicit type or transient parent as normal.
    has_default_type = "not found." in window_type and "WM_TRANSIENT_FOR:  not found." in properties
    if (NORMAL_WINDOW not in window_type and not has_default_type) or "xwaylandvideobridge" in properties.lower():
        return
    if any(line.startswith(f"{BLUR_REGION}(") for line in properties.splitlines()):
        return
    # KWin treats a single cardinal as a request to blur the full content area.
    xprop("-id", window, "-f", BLUR_REGION, "32c", "-set", BLUR_REGION, "0")


def watch():
    try:
        process = Gio.Subprocess.new(
            ["xprop", "-spy", "-root", "_NET_CLIENT_LIST"],
            Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE,
        )
    except GLib.Error:
        return False

    stream = Gio.DataInputStream.new(process.get_stdout_pipe())
    known = set()

    def read_windows(source, result):
        nonlocal known
        try:
            line, _ = source.read_line_finish_utf8(result)
            if line is None:
                return
            windows = set(re.findall(r"0x[0-9a-fA-F]+", line))
            for window in windows - known:
                try:
                    request_blur(window)
                except subprocess.CalledProcessError:
                    # A client can close between the root-window event and this query.
                    pass
                except (OSError, subprocess.TimeoutExpired) as error:
                    print(f"Could not update XWayland blur: {error}", flush=True)
            known = windows
            source.read_line_async(GLib.PRIORITY_DEFAULT, None, read_windows)
        except GLib.Error as error:
            print(f"XWayland blur watcher stopped: {error.message}", flush=True)

    stream.read_line_async(GLib.PRIORITY_DEFAULT, None, read_windows)
    return False
