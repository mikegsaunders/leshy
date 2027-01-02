import sys

import gi

gi.require_version("Gdk", "3.0")
gi.require_version("Gtk", "3.0")
from gi.repository import Gdk, Gio, GLib, Gtk

TOLD = "told"
NOTICES = """<node><interface name="org.freedesktop.Notifications">
<method name="Notify"><arg type="s" direction="in"/><arg type="u" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/>
<arg type="s" direction="in"/><arg type="as" direction="in"/><arg type="a{sv}" direction="in"/><arg type="i" direction="in"/><arg type="u" direction="out"/></method>
<method name="CloseNotification"><arg type="u" direction="in"/></method></interface></node>"""


def tell(line):
    with open(TOLD, "a") as told:
        told.write(line + "\n")


def called(_bus, _from, _path, _interface, method, words, answer):
    if method == "Notify":
        _name, replaces, _icon, title, text, *_ = words.unpack()
        tell(f"notice {replaces} {title}: {text}")
        answer.return_value(GLib.Variant("(u)", (7,)))
    else:
        tell(f"closed {words.unpack()[0]}")
        answer.return_value(None)


def clicked(_widget, _event):
    chosen = Gtk.Clipboard.get(Gdk.SELECTION_PRIMARY)
    chosen.request_text(lambda _from, text: (tell(f"chosen {text}"), chosen.set_text("from elsewhere", -1)))
    return False


Gio.bus_own_name(
    Gio.BusType.SESSION, "org.freedesktop.Notifications", Gio.BusNameOwnerFlags.NONE,
    lambda bus, _name: bus.register_object("/org/freedesktop/Notifications", Gio.DBusNodeInfo.new_for_xml(NOTICES).interfaces[0], called, None, None),
)
Gio.bus_get_sync(Gio.BusType.SESSION).signal_subscribe(
    None, "com.canonical.Unity.LauncherEntry", "Update", None, None, Gio.DBusSignalFlags.NONE,
    lambda _bus, _from, _path, _interface, _signal, words: tell("badge {} {urgent}".format(words[0], **words[1])),
)
window = Gtk.Window(title="peer")
window.set_default_size(120, 120)
window.set_decorated(False)
box = Gtk.EventBox()
box.drag_source_set(Gdk.ModifierType.BUTTON1_MASK, [], Gdk.DragAction.COPY)
box.drag_source_add_uri_targets()
box.connect("drag-data-get", lambda _w, _c, data, _i, _t: data.set_uris([sys.argv[1]]))
box.connect("button-release-event", clicked)
window.add(box)
window.show_all()
GLib.timeout_add(200, lambda: tell("ready"))
Gtk.main()
