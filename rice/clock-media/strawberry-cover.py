#!/usr/bin/python3
"""Read Strawberry's temporary MPRIS cover from its Flatpak sandbox."""
import base64
import re
import subprocess
from urllib.parse import unquote, urlparse

from gi.repository import Gio, GLib

APP = "org.strawberrymusicplayer.strawberry"
SERVICE = "local.rice.StrawberryCover"
XML = """<node><interface name="local.rice.StrawberryCover">
<method name="GetCover"><arg type="s" direction="in"/><arg type="s" direction="out"/></method>
</interface></node>"""


def cover(url):
    parsed = urlparse(url)
    path = unquote(parsed.path)
    if (parsed.scheme != "file" or parsed.netloc
            or not re.fullmatch(r"/tmp/strawberry-cover-[\w-]+\.(jpg|jpeg|png)", path)):
        return ""
    instances = subprocess.check_output(
        ["flatpak", "ps", "--columns=instance,application"], timeout=3, text=True
    )
    for line in instances.splitlines():
        fields = line.split()
        if len(fields) == 2 and fields[1] == APP:
            image = subprocess.check_output(
                ["flatpak", "enter", fields[0], "/usr/bin/head", "-c", "4194305", path],
                timeout=4,
            )
            if 0 < len(image) <= 4194304:
                mime = "png" if path.endswith(".png") else "jpeg"
                return f"data:image/{mime};base64," + base64.b64encode(image).decode("ascii")
    return ""


def dispatch(_connection, _sender, _path, _interface, _method, params, reply):
    try:
        result = cover(params.unpack()[0])
    except (OSError, subprocess.SubprocessError):
        result = ""
    reply.return_value(GLib.Variant("(s)", (result,)))


bus = Gio.bus_get_sync(Gio.BusType.SESSION)
node = Gio.DBusNodeInfo.new_for_xml(XML)
bus.register_object("/Cover", node.interfaces[0], dispatch, None, None)
Gio.bus_own_name_on_connection(bus, SERVICE, Gio.BusNameOwnerFlags.NONE, None, None)
GLib.MainLoop().run()
