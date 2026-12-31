import dbus, dbus.service, os, sys
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

DBusGMainLoop(set_as_default=True)
bus, loop = dbus.SessionBus(), GLib.MainLoop()
name = dbus.service.BusName("org.leshy.Test", bus)


class Ear(dbus.service.Object):
    @dbus.service.method("org.leshy.Test", in_signature="s")
    def Told(self, said):
        print(said)
        loop.quit()


ear = Ear(bus, "/")
scripts = dbus.Interface(bus.get_object("org.kde.KWin", "/Scripting"), "org.kde.kwin.Scripting")
called = f"where-{os.getpid()}"
number = scripts.loadScript(sys.argv[1], called, signature="ss")
bus.get_object("org.kde.KWin", f"/Scripting/Script{number}").run(dbus_interface="org.kde.kwin.Script")
GLib.timeout_add(1500, loop.quit)
loop.run()
scripts.unloadScript(called)
