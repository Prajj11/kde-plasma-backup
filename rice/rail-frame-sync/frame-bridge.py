from gi.repository import Gio, GLib

INTERFACE = "local.rice.Frame"
PATH = "/Frame"
SCHEMA = Gio.DBusNodeInfo.new_for_xml("""
<node><interface name="local.rice.Frame">
  <method name="SetPopup"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
  <method name="SetDock"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
  <property name="Dock" type="s" access="read"/>
  <property name="Popup" type="s" access="read"/>
</interface></node>
""")


state = {"Popup": "0 0", "Dock": "0 0"}


def get_state(connection, sender, path, interface, name):
    return GLib.Variant("s", state[name])


def set_geometry(connection, sender, path, interface, method, parameters, invocation):
    name = "Dock" if method == "SetDock" else "Popup"
    position, extent = parameters.unpack()
    value = f"{position} {extent}"
    if state[name] != value:
        state[name] = value
        update = GLib.Variant("(sa{sv}as)", (INTERFACE, {name: GLib.Variant("s", value)}, []))
        connection.emit_signal(None, PATH, "org.freedesktop.DBus.Properties", "PropertiesChanged", update)
    invocation.return_value(None)


def register(connection, name):
    connection.register_object(PATH, SCHEMA.interfaces[0], set_geometry, get_state, None)


Gio.bus_own_name(Gio.BusType.SESSION, INTERFACE, Gio.BusNameOwnerFlags.NONE, register, None, None)
GLib.MainLoop().run()
