from gi.repository import Gio, GLib

INTERFACE = "local.rice.Frame"
PATH = "/Frame"
SCHEMA = Gio.DBusNodeInfo.new_for_xml("""
<node><interface name="local.rice.Frame">
  <method name="SetPopup"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
  <signal name="PopupChanged"><arg type="i"/><arg type="i"/></signal>
</interface></node>
""")


def set_popup(connection, sender, path, interface, method, parameters, invocation):
    connection.emit_signal(None, PATH, INTERFACE, "PopupChanged", parameters)
    invocation.return_value(None)


def register(connection, name):
    connection.register_object(PATH, SCHEMA.interfaces[0], set_popup, None, None)


Gio.bus_own_name(Gio.BusType.SESSION, INTERFACE, Gio.BusNameOwnerFlags.NONE, register, None, None)
GLib.MainLoop().run()
