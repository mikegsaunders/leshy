import ctypes
import glob
import json
import os
import random
import signal
import statistics
import subprocess
import sys
import time

PINK = 0xFF00FF
GREEN = 0x00FF00

INSIDE = r'''
import os, sys, time, tty
kind = sys.argv[1]
home = os.environ["HOME"]


def fill(colour):
    r, g, b = colour
    lines = "".join(f"\x1b[{row};1H" + "█" * 110 for row in range(1, 31))
    return f"\x1b[38;2;{r};{g};{b}m{lines}\x1b[0m\x1b[40;1H".encode()


def done(text):
    with open(f"{home}/{kind}.part", "w") as f:
        f.write(text)
    os.rename(f"{home}/{kind}.part", f"{home}/{kind}.done")


if kind == "keys":
    tty.setraw(0)
    pictures = [fill((255, 0, 255)), fill((0, 255, 0))]
    at = 0
    os.write(1, pictures[0])
    heard = []
    open(f"{home}/keys.ready", "w").close()
    while True:
        got = os.read(0, 100)
        now = time.monotonic_ns()
        if b"q" in got:
            break
        at = 1 - at
        os.write(1, pictures[at])
        heard.append(now)
    done("\n".join(map(str, heard)))
elif kind == "print":
    tty.setraw(0)
    name = sys.argv[2]
    data = open(f"{home}/{name}", "rb").read()
    os.write(1, fill((0, 255, 0)))
    time.sleep(0.8)
    began = time.monotonic_ns()
    at = 0
    while at < len(data):
        at += os.write(1, data[at:at + 65536])
    os.write(1, fill((255, 0, 255)) + b"\x1b[c")
    seen = b""
    while not seen.endswith(b"c"):
        seen += os.read(0, 100)
    took = time.monotonic_ns() - began
    kind = name
    done(f"{took} {began}")
elif kind == "agent":
    marks = "✢✳✶✻✽✻✶✳"
    until = time.monotonic() + 8
    step = 0
    while time.monotonic() < until:
        step += 1
        rows = "".join(f"\x1b[{r};1H\x1b[2K\x1b[38;5;{(r * 7 + step) % 200 + 20}mline {r}\x1b[0m of what an agent says, step {step}" for r in range(20, 26))
        os.write(1, f"\x1b[?2026h{rows}\x1b[27;1H\x1b[2K\x1b[31m{marks[step % 8]}\x1b[0m Working… ({step}s)\x1b[?2026l".encode())
        time.sleep(1 / 30)
    done(str(step))
elif kind == "frames":
    import base64
    tty.setraw(0)
    how = sys.argv[2]
    wide, tall = 800, 800
    frames = [bytes([shade, 80, 200 - shade, 255]) * (wide * tall) for shade in (0, 60, 120, 180)]
    about = f"a=T,f=32,s={wide},v={tall},i=7,p=1,C=1"

    def in_parts(frame):
        data = base64.b64encode(frame).decode()
        parts = [data[at:at + 4096] for at in range(0, len(data), 4096)]
        return ("\x1b[H" + "".join(f"\x1b_G{about + ',' if n == 0 else ''}m={int(n < len(parts) - 1)};{part}\x1b\\" for n, part in enumerate(parts))).encode()

    coded = [in_parts(frame) for frame in frames] if how == "data" else []
    count, slow, until = 0, [], time.monotonic() + 5
    while time.monotonic() < until:
        if how == "shared":
            name = f"/tty-graphics-protocol-race-{os.getpid()}-{count}"
            with open("/dev/shm" + name, "wb") as f:
                f.write(frames[count % 4])
            whole = f"\x1b[H\x1b_G{about},t=s;{base64.b64encode(name.encode()).decode()}\x1b\\".encode()
        else:
            whole = coded[count % 4]
        began = time.monotonic_ns()
        at = 0
        while at < len(whole):
            at += os.write(1, whole[at:at + 65536])
        seen = b""
        while not seen.endswith(b"\x1b\\"):
            seen += os.read(0, 200)
        if b";OK" not in seen:
            if how == "shared" and os.path.exists("/dev/shm" + name):
                os.remove("/dev/shm" + name)
            kind = how
            done("refused " + repr(seen))
            sys.exit()
        slow.append(time.monotonic_ns() - began)
        count += 1
    kind = how
    done(f"{count / 5} {sorted(slow)[len(slow) // 2] / 1e6}")
'''


class Image(ctypes.Structure):
    _fields_ = [("head", ctypes.c_int * 4), ("data", ctypes.POINTER(ctypes.c_ubyte))]


class Screen:
    def __init__(self, display):
        self.x = ctypes.CDLL("libX11.so.6")
        self.test = ctypes.CDLL("libXtst.so.6")
        self.x.XOpenDisplay.restype = ctypes.c_void_p
        self.x.XDefaultRootWindow.restype = ctypes.c_ulong
        self.x.XGetImage.restype = ctypes.POINTER(Image)
        self.x.XGetImage.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_int, ctypes.c_uint, ctypes.c_uint, ctypes.c_ulong, ctypes.c_int]
        self.d = ctypes.c_void_p(self.x.XOpenDisplay(display.encode()))
        self.root = self.x.XDefaultRootWindow(self.d)

    def pixel(self, x=600, y=300):
        image = self.x.XGetImage(self.d, self.root, x, y, 1, 1, 0xFFFFFFFF, 2)
        if not image:
            return None
        data = image.contents.data
        value = data[0] | data[1] << 8 | data[2] << 16
        self.x.XDestroyImage(image)
        return value

    def waits_for(self, colour, patience=15):
        until = time.monotonic() + patience
        while time.monotonic() < until:
            seen = self.pixel()
            if seen is not None and all(abs((seen >> s & 255) - (colour >> s & 255)) < 24 for s in (0, 8, 16)):
                return time.monotonic_ns()
            time.sleep(0.0002)
        raise AssertionError(f"never saw {colour:06x}, but {self.pixel()}")

    def key(self, code):
        self.test.XTestFakeKeyEvent(self.d, code, 1, 0)
        self.test.XTestFakeKeyEvent(self.d, code, 0, 0)
        self.x.XFlush(self.d)


def wait_for(path, patience=30):
    until = time.monotonic() + patience
    while not os.path.exists(path):
        assert time.monotonic() < until, f"no {path}"
        time.sleep(0.01)
    return open(path).read()


def race(program, out):
    home = os.environ["HOME"]
    os.chdir(home)
    results = {}
    with open("inside.py", "w") as f:
        f.write(INSIDE)
    pink = "".join(f"\\e[{row};1H" + "█" * 110 for row in range(1, 31))
    for name in (".bashrc", ".bash_profile"):
        with open(name, "w") as f:
            f.write(f"PS1='$ '\n[ -e quiet ] || printf '\\e[38;2;255;0;255m{pink}\\e[0m\\e[40;1H'\n")
    plain = b"".join(b"%07d the quick brown fox jumps over the lazy dog and carries on to the end of it\n" % n for n in range(600_000))
    with open("plain", "wb") as f:
        f.write(plain[:50_000_000])
    with open("colour", "w") as f:
        for n in range(170_000):
            f.write(f"\x1b[1;38;5;{n % 200 + 20}m{n:06}\x1b[0m \x1b[3;38;2;{n % 255};90;120msrc/thing.rs\x1b[0m │ é 漢字 → \x1b[7mfound\x1b[27m it ✓ and \x1b[4mmore\x1b[24m\n")
    size = os.path.getsize("colour")
    read, write = os.pipe()
    display = subprocess.Popen(["Xwayland", "-displayfd", str(write), "-geometry", "1412x950", "-noreset"], pass_fds=[write], stderr=subprocess.DEVNULL)
    number = b""
    while not number.endswith(b"\n"):
        number += os.read(read, 10)
    os.environ["DISPLAY"] = f":{number.decode().strip()}"
    del os.environ["WAYLAND_DISPLAY"]
    subprocess.run(["setxkbmap", "gb"], stderr=subprocess.DEVNULL)
    screen = Screen(os.environ["DISPLAY"])

    def ours():
        found = []
        names = {program, os.path.realpath(f"/proc/{window.pid}/exe")}
        for path in glob.glob("/proc/[0-9]*/exe"):
            try:
                if os.readlink(path) in names and f"PLACE={os.environ['PLACE']}".encode() in open(path[:-3] + "environ", "rb").read().split(b"\0"):
                    found.append(int(path.split("/")[2]))
            except OSError:
                pass
        return found

    def busy():
        total = 0
        for pid in ours():
            words = open(f"/proc/{pid}/stat").read().rsplit(")", 1)[1].split()
            total += int(words[11]) + int(words[12])
        return total * 10

    def chip():
        engine = {}
        for path in [path for pid in ours() for path in glob.glob(f"/proc/{pid}/fdinfo/*")]:
            try:
                about = dict(line.split(":\t", 1) for line in open(path).read().splitlines() if ":\t" in line)
            except OSError:
                continue
            if "drm-client-id" in about:
                engine[about["drm-client-id"]] = sum(int(value.split()[0]) for key, value in about.items() if key.startswith("drm-engine-") and "capacity" not in key)
        return sum(engine.values()) / 1e6

    def memory():
        sizes = {}
        for pid in ours():
            for line in open(f"/proc/{pid}/smaps_rollup"):
                if line.startswith("Pss:"):
                    sizes["window" if pid == window.pid else "server"] = sizes.get("window" if pid == window.pid else "server", 0) + int(line.split()[1]) / 1024
        return sizes

    def launch():
        began = time.monotonic_ns()
        started = subprocess.Popen([program], stderr=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
        return started, (screen.waits_for(PINK) - began) / 1e6

    def find():
        for _ in range(50):
            seen = subprocess.run(["xdotool", "search", "--onlyvisible", "--name", "."], capture_output=True, text=True).stdout.split()
            if seen:
                return seen[-1]
            time.sleep(0.05)
        raise AssertionError("no window")

    def hide():
        nonlocal keeps
        if keeps:
            subprocess.run(["xdotool", "key", "alt+q"])
            try:
                window.wait(timeout=4)
            except subprocess.TimeoutExpired:
                keeps = False
        if not keeps:
            window.terminate()
            window.wait(timeout=10)
        time.sleep(0.5)

    def asked(part):
        return part in os.environ.get("ONLY", "open keys print agent pictures alone").split()

    def run(line):
        subprocess.run(["xdotool", "type", "--delay", "6", "--", line])
        subprocess.run(["xdotool", "key", "Return"])

    def focus():
        found = find()
        subprocess.run(["xdotool", "windowsize", found, "1300", "880"])
        subprocess.run(["xdotool", "windowmove", found, "0", "0"])
        time.sleep(0.6)
        subprocess.run(["xdotool", "windowfocus", "--sync", found])
        time.sleep(0.4)
        return found

    keeps = True
    try:
        window, results["opening, first time (ms)"] = launch()
        focus()
        time.sleep(1)
        results["memory when opened: window (MB)"] = memory().get("window")
        results["memory when opened: server (MB)"] = memory().get("server")
        if asked("open"):
            again = []
            for _ in range(3):
                hide()
                window, took = launch()
                again.append(took)
                focus()
            results["opening again (ms)"] = statistics.median(again)

        if asked("keys"):
            run("python3 inside.py keys")
            wait_for("keys.ready")
            screen.waits_for(PINK)
            time.sleep(0.3)
            pressed, shown = [], []
            want = GREEN
            before = busy()
            random.seed(4)
            code = screen.x.XKeysymToKeycode(screen.d, ord("a"))
            for _ in range(100):
                time.sleep(0.05 + random.random() * 0.05)
                pressed.append(time.monotonic_ns())
                screen.key(code)
                shown.append(screen.waits_for(want, 3))
                want = PINK if want == GREEN else GREEN
            results["processor for 100 keys (ms)"] = busy() - before
            subprocess.run(["xdotool", "key", "q"])
            heard = [int(n) for n in wait_for("keys.done").split()]
            delays = sorted((s - p) / 1e6 for s, p in zip(shown, pressed))
            results["key to program, middle (ms)"] = statistics.median((h - p) / 1e6 for h, p in zip(heard, pressed))
            results["key to screen, middle (ms)"] = statistics.median(delays)
            results["key to screen, slowest 5% (ms)"] = delays[94]

            run("clear")
            time.sleep(1.5)
            before = busy()
            time.sleep(5)
            results["idle (ms of processor a second)"] = (busy() - before) / 5

        if asked("print"):
            for name, words in (("plain", "50 MB plain"), ("colour", f"{size // 1_000_000} MB colour and symbols")):
                before = busy()
                times, seen = [], []
                for turn in range(3):
                    run(f"clear; python3 inside.py print {name}")
                    screen.waits_for(GREEN)
                    shown = screen.waits_for(PINK)
                    took, began = map(int, wait_for(f"{name}.done").split())
                    times.append(took / 1e6)
                    seen.append((shown - began) / 1e6)
                    os.remove(f"{name}.done")
                    time.sleep(0.4)
                results[f"printing {words} (ms)"] = statistics.median(times)
                results[f"until {words} is on screen (ms)"] = statistics.median(seen)
                results[f"processor for {words} (ms)"] = (busy() - before) / 3
            time.sleep(3)
            results["memory after printing: window (MB)"] = memory().get("window")
            results["memory after printing: server (MB)"] = memory().get("server")

        if asked("agent"):
            run("clear")
            time.sleep(0.5)
            before, lit = busy(), chip()
            run("python3 inside.py agent")
            wait_for("agent.done")
            results["an agent working (ms of graphics chip a second)"] = (chip() - lit) / 8
            results["an agent working (ms of processor a second)"] = (busy() - before) / 8

        if asked("pictures"):
            for how, words in (("data", "sent as data"), ("shared", "in shared memory")):
                run(f"clear; python3 inside.py frames {how}")
                before = busy()
                said = wait_for(f"{how}.done")
                subprocess.run(["import", "-window", "root", f"{out}-{how}.png"], stderr=subprocess.DEVNULL)
                if said.startswith("refused"):
                    results[f"pictures {words}, a second"] = "refused"
                    continue
                results[f"pictures {words}, a second"], results[f"each picture {words} (ms)"] = map(float, said.split())
                results[f"processor for pictures {words} (ms a second)"] = (busy() - before) / 5
        if asked("alone") and keeps:
            run("clear; sleep 2; python3 inside.py print plain")
            hide()
            before = busy()
            results["server alone, 50 MB plain (ms)"] = int(wait_for("plain.done").split()[0]) / 1e6
            results["server alone, processor for it (ms)"] = busy() - before
            window, results["opening again after that (ms)"] = launch()
    except Exception as e:
        import traceback
        traceback.print_exc()
        subprocess.run(["import", "-window", "root", f"{out}-failed.png"], stderr=subprocess.DEVNULL)
        results["failed"] = f"{type(e).__name__}: {e}"
    with open(f"{out}.json", "w") as f:
        json.dump(results, f, indent=1)
    if keeps:
        subprocess.run([program, "stop"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if window.poll() is None:
        window.kill()
    display.send_signal(signal.SIGTERM)


def compare(folder):
    runs = {}
    for path in sorted(glob.glob(f"{folder}/*.json")):
        name = os.path.basename(path).rsplit("-", 1)[0]
        runs.setdefault(name, []).append(json.load(open(path)))
    names = list(runs)
    keys = [key for key in dict.fromkeys(key for all in runs.values() for one in all for key in one)]
    print(f"{'':46}" + "".join(f"{name:>26}" for name in names))
    for key in keys:
        line = f"{key:46}"
        for name in names:
            values = [one[key] for one in runs[name] if one.get(key) is not None]
            if not values:
                line += f"{'-':>26}"
            elif isinstance(values[0], str):
                line += f"{values[0][:25]:>26}"
            else:
                line += f"{statistics.median(values):>12.1f} {'(' + ' '.join(f'{v:.0f}' for v in values) + ')':>13}"
        print(line)


if sys.argv[1] == "--compare":
    compare(sys.argv[2])
else:
    race(sys.argv[1], sys.argv[2])
