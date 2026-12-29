import dbus, os, subprocess, sys, threading

reading, writing = os.pipe()
taken = []


def drain():
    with os.fdopen(reading, "rb") as pipe:
        taken.append(pipe.read())


helper = threading.Thread(target=drain)
helper.start()
kwin = dbus.SessionBus().get_object("org.kde.KWin", "/org/kde/KWin/ScreenShot2")
about = kwin.CaptureWorkspace(dbus.Dictionary({}, signature="sv"), dbus.types.UnixFd(writing), dbus_interface="org.kde.KWin.ScreenShot2")
os.close(writing)
helper.join()
order = "rgba" if int(about["format"]) in (16, 17, 18) else "bgra"
size = f"{int(about['stride']) // 4}x{int(about['height'])}"
subprocess.run(["magick", "-size", size, "-depth", "8", f"{order}:-", "-alpha", "off", sys.argv[1]], input=taken[0], check=True)
