import json
from pathlib import Path
import subprocess

from gi.repository import Gio, GLib

from xwayland_blur import watch as watch_xwayland_blur

INTERFACE = "local.rice.Frame"
PATH = "/Frame"
SCHEMA = Gio.DBusNodeInfo.new_for_xml("""
<node><interface name="local.rice.Frame">
  <method name="SetPopup"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
  <method name="SetDock"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
  <method name="Temperatures"><arg type="s" direction="out"/></method>
  <method name="Appearance"><arg type="s" direction="out"/></method>
  <method name="SetTint"><arg type="s" direction="in"/></method>
  <method name="SetRailMode"><arg type="s" direction="in"/></method>
  <method name="SetBlur"><arg type="s" direction="in"/></method>
  <method name="ToggleBlur"><arg type="s" direction="out"/></method>
  <method name="SetBlurState"><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="out"/></method>
  <method name="SetHud"><arg type="s" direction="in"/></method>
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


def effect_loaded(name):
    return effects("isEffectLoaded", name) == "true"


def set_effect(name, enabled):
    if enabled == effect_loaded(name):
        return
    if enabled:
        if effects("loadEffect", name) != "true":
            raise ValueError(f"KWin could not enable the {name} effect.")
    else:
        effects("unloadEffect", name)


def blur_strength():
    saved = int(read_setting("kwinrc", "Effect-blur", "BlurStrength", 15))
    return min(15, max(1, saved))


def set_background_transparency(enabled):
    rules = "kwinrulesrc"
    group = "rice-app-translucency"
    if read_setting(rules, group, "opacityactiverule", "") != "2":
        return
    changed = False
    for key, default in (("opacityactive", 96), ("opacityinactive", 94)):
        current = read_setting(rules, group, key, 100)
        if enabled:
            target = read_setting("rice-appearancerc", "Glass", key, default)
        else:
            if current != "100":
                write_setting("rice-appearancerc", "Glass", key, current)
            target = "100"
        if current != target:
            write_setting(rules, group, key, target)
            changed = True
    if changed:
        command("qdbus-qt6", "org.kde.KWin", "/KWin", "org.kde.KWin.reconfigure")


def set_blur(strength):
    if strength:
        write_setting("kwinrc", "Effect-blur", "BlurStrength", strength)
    set_effect("blur", bool(strength))
    write_setting("kwinrc", "Plugins", "blurEnabled", "true" if strength else "false")
    if strength:
        effects("reconfigureEffect", "blur")
    if effect_loaded("blur") != bool(strength):
        raise ValueError("KWin did not apply the requested blur state.")


def temperatures():
    sensor_priorities = {"cpu": ("k10temp", ("Tdie", "Tctl")), "gpu": ("amdgpu", ("edge",))}
    readings = {}
    for device in Path("/sys/class/hwmon").glob("hwmon*"):
        try:
            chip = (device / "name").read_text().strip()
            for component, (name, labels) in sensor_priorities.items():
                if chip != name or component in readings:
                    continue
                channels = {label.read_text().strip(): label.with_name(label.name.replace("_label", "_input"))
                            for label in device.glob("temp*_label")}
                channel = next((channels[label] for label in labels if label in channels),
                               device / "temp1_input")
                reading = int(channel.read_text()) / 1000
                if reading > 0:
                    readings[component] = reading
        except (OSError, ValueError):
            # A GPU may be asleep or a sensor may have gone away.
            continue
    return readings


def handle_method(connection, sender, path, interface, method, parameters, invocation):
    if method in ("SetDock", "SetPopup"):
        set_geometry(connection, method, parameters, invocation)
        return

    try:
        if method == "Temperatures":
            invocation.return_value(GLib.Variant("(s)", (json.dumps(temperatures()),)))
            return

        if method == "Appearance":
            appearance = {
                "tint": int(read_setting("rice-appearancerc", "Glass", "Tint", 24)),
                "rail": panel_script("print(rail.opacity);"),
                "blur": blur_strength() if effect_loaded("blur") else 0,
                "savedBlur": blur_strength(),
                "hud": read_setting("rice-appearancerc", "Glass", "Hud", "false") == "true",
            }
            invocation.return_value(GLib.Variant("(s)", (json.dumps(appearance),)))
            return

        if method == "ToggleBlur":
            strength = 0 if effect_loaded("blur") else blur_strength()
            set_blur(strength)
            set_background_transparency(bool(strength))
            invocation.return_value(GLib.Variant("(s)", (str(strength),)))
            return

        if method == "SetBlurState":
            enabled, level = parameters.unpack()
            strength = int(level)
            if enabled not in ("true", "false") or not 1 <= strength <= 15:
                raise ValueError("Invalid blur state.")
            if enabled == "false":
                write_setting("kwinrc", "Effect-blur", "BlurStrength", strength)
            applied = strength if enabled == "true" else 0
            set_blur(applied)
            set_background_transparency(bool(applied))
            invocation.return_value(GLib.Variant("(s)", (str(applied),)))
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
            set_blur(value)
        elif method == "SetHud" and value in ("true", "false"):
            set_effect("rice-performance", value == "true")
            write_setting("kwinrc", "Plugins", "rice-performanceEnabled", value)
            write_setting("rice-appearancerc", "Glass", "Hud", value)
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
