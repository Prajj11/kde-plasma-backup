import json
import subprocess

from gi.repository import Gio, GLib

from xwayland_blur import watch as watch_xwayland_blur

INTERFACE = "local.rice.Frame"
PATH = "/Frame"
SCHEMA = Gio.DBusNodeInfo.new_for_xml("""
<node><interface name="local.rice.Frame">
  <method name="SetPopup"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
  <method name="SetDock"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
  <method name="Appearance"><arg type="s" direction="out"/></method>
  <method name="SetTint"><arg type="s" direction="in"/></method>
  <method name="SetRailMode"><arg type="s" direction="in"/></method>
  <method name="SetBlur"><arg type="s" direction="in"/></method>
  <signal name="TintChanged"><arg type="i"/></signal>
  <property name="Dock" type="s" access="read"/>
  <property name="Popup" type="s" access="read"/>
</interface></node>
""")


state = {"Popup": "0 0", "Dock": "0 0"}


def get_state(connection, sender, path, interface, name):
    return GLib.Variant("s", state[name])


def set_geometry(connection, method, parameters, invocation):
    name = "Dock" if method == "SetDock" else "Popup"
    position, extent = parameters.unpack()
    value = f"{position} {extent}"
    if state[name] != value:
        state[name] = value
        update = GLib.Variant("(sa{sv}as)", (INTERFACE, {name: GLib.Variant("s", value)}, []))
        connection.emit_signal(None, PATH, "org.freedesktop.DBus.Properties", "PropertiesChanged", update)
    invocation.return_value(None)


def command(*args):
    return subprocess.check_output(args, text=True, timeout=4).strip()


def read_setting(file, group, key, default):
    return command("kreadconfig6", "--file", file, "--group", group,
                   "--key", key, "--default", str(default))


def write_setting(file, group, key, value):
    command("kwriteconfig6", "--file", file, "--group", group,
            "--key", key, str(value))


def panel_script(script):
    return command("qdbus-qt6", "org.kde.plasmashell", "/PlasmaShell",
                   "org.kde.PlasmaShell.evaluateScript",
                   'var rail = panels().find(p => p.location === "left");'
                   'if (!rail) throw "No left panel found";' + script)


def effects(method, effect):
    return command("qdbus-qt6", "org.kde.KWin", "/Effects",
                   f"org.kde.kwin.Effects.{method}", effect)


def handle_method(connection, sender, path, interface, method, parameters, invocation):
    if method in ("SetDock", "SetPopup"):
        set_geometry(connection, method, parameters, invocation)
        return

    try:
        if method == "Appearance":
            appearance = {
                "tint": int(read_setting("rice-appearancerc", "Glass", "Tint", 24)),
                "rail": panel_script("print(rail.opacity);"),
                "blur": int(read_setting("kwinrc", "Effect-blur", "BlurStrength", 15))
                if effects("isEffectLoaded", "blur") == "true" else 0,
            }
            invocation.return_value(GLib.Variant("(s)", (json.dumps(appearance),)))
            return

        value, = parameters.unpack()
        if method in ("SetTint", "SetBlur"):
            value = int(value)
        if method == "SetTint" and 0 <= value <= 100:
            write_setting("rice-appearancerc", "Glass", "Tint", value)
            connection.emit_signal(None, PATH, INTERFACE, "TintChanged", GLib.Variant("(i)", (value,)))
        elif method == "SetRailMode" and value in ("translucent", "adaptive", "opaque"):
            panel_script(f"rail.opacity = {json.dumps(value)};")
        elif method == "SetBlur" and 0 <= value <= 15:
            if value:
                write_setting("kwinrc", "Effect-blur", "BlurStrength", value)
            write_setting("kwinrc", "Plugins", "blurEnabled", "true" if value else "false")
            loaded = effects("isEffectLoaded", "blur") == "true"
            if value and not loaded:
                if effects("loadEffect", "blur") != "true":
                    raise ValueError("KWin could not enable Blur.")
            elif value:
                effects("reconfigureEffect", "blur")
            elif loaded:
                effects("unloadEffect", "blur")
        else:
            raise ValueError("Invalid appearance setting.")
        invocation.return_value(None)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        invocation.return_dbus_error("local.rice.Frame.AppearanceError", str(error))


def register(connection, name):
    connection.register_object(PATH, SCHEMA.interfaces[0], handle_method, get_state, None)


Gio.bus_own_name(Gio.BusType.SESSION, INTERFACE, Gio.BusNameOwnerFlags.NONE, register, None, None)
GLib.idle_add(watch_xwayland_blur)
GLib.MainLoop().run()
