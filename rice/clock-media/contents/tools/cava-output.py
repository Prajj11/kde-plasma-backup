#!/usr/bin/python3
"""Select a playback monitor for CAVA or start CAVA on a selected monitor."""

import json
import os
from pathlib import Path
import subprocess
import sys


def pactl(*arguments):
    return subprocess.check_output(["pactl", *arguments], text=True, timeout=2)


def playback_monitor(playback_only=False):
    default = pactl("get-default-sink").strip()
    sinks = json.loads(pactl("-f", "json", "list", "sinks"))
    streams = json.loads(pactl("-f", "json", "list", "sink-inputs"))
    playing_sinks = {stream["sink"] for stream in streams if not stream["corked"]}
    active = [sink for sink in sinks if sink["index"] in playing_sinks]
    if playback_only and not active:
        return "idle"
    default_sink = next((sink for sink in sinks if sink["name"] == default), None)
    if active and default_sink not in active:
        return active[0]["monitor_source"]
    return default_sink["monitor_source"] if default_sink else "auto"


def run_cava(monitor):
    home = Path.home()
    config_dir = Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config")
    config = (config_dir / "rice/cava-media.conf").read_text()
    config = config.replace("source = auto", f"source = {monitor}", 1)
    fd = os.memfd_create("rice-cava-config")
    os.write(fd, config.encode())
    os.lseek(fd, 0, os.SEEK_SET)
    os.set_inheritable(fd, True)
    binary = home / ".local/lib/rice-cava/cava"
    os.execv(binary, [str(binary), "-p", f"/proc/self/fd/{fd}"])


if __name__ == "__main__":
    playback_only = sys.argv[1:] == ["--playback-only"]
    if len(sys.argv) == 2 and not playback_only:
        run_cava(sys.argv[1])
    else:
        try:
            print(playback_monitor(playback_only))
        except (OSError, subprocess.SubprocessError, ValueError, KeyError):
            print("idle" if playback_only else "auto")
