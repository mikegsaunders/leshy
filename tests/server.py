import base64
import json
import os
import re
import random
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import time

LESHY = os.path.abspath(sys.argv[1])
place = tempfile.mkdtemp(prefix="leshy-server-")
home = f"{place}/home"
os.makedirs(f"{home}/work")
os.mkdir(f"{place}/run", 0o700)
env = {
    "PATH": "/usr/bin:/bin", "HOME": home, "XDG_RUNTIME_DIR": f"{place}/run", "SHELL": "/bin/sh", "PS1": "$ ", "LANG": "C.UTF-8",
}
path = f"{place}/run/leshy/6.sock"
notes = f"{home}/.local/state/leshy/sessions.json"
SIZE = {"cols": 80, "rows": 24, "cell_width": 9, "cell_height": 19}


class Window:
    def __init__(self, first):
        self.socket = socket.socket(socket.AF_UNIX)
        self.socket.settimeout(8)
        self.socket.connect(path)
        self.seen = b""
        self.tell(first)

    def send(self, kind, body):
        self.socket.sendall(struct.pack(">BI", kind, len(body)) + body)

    def tell(self, message):
        self.send(0, json.dumps(message).encode())

    def type(self, text):
        self.send(1, text.encode())

    def take(self, length):
        body = b""
        while len(body) < length:
            more = self.socket.recv(min(1 << 20, length - len(body)))
            if not more:
                raise EOFError
            body += more
        return body

    def next(self):
        kind, length = struct.unpack(">BI", self.take(5))
        body = self.take(length)
        if kind == 0:
            return kind, json.loads(body)
        self.seen += body
        return kind, body

    def until(self, wanted):
        while True:
            kind, body = self.next()
            if kind == 0:
                name = body if isinstance(body, str) else next(iter(body))
                if name == wanted:
                    return body if isinstance(body, str) else body[wanted]

    def sees(self, text):
        while text.encode() not in self.seen:
            self.next()

    def screen(self):
        while True:
            kind, body = self.next()
            if kind == 2:
                return body.decode()

    def close(self):
        self.socket.close()


def launch(**more):
    given = {"PATH": "/usr/bin:/bin", "PS1": "$ ", "HOME": home, "SHELL": "/bin/sh"}
    return {
        "shell": ["/bin/sh"], "scrollback": 5000, "cwd": f"{home}/work", "env": [list(pair) for pair in given.items()], "run": None, **more,
    }


def create(**more):
    window = Window({"create": {"launch": launch(**more), "size": SIZE, "who": ""}})
    return window, window.until("opened")["session"]


def follow(session, who=""):
    return Window({"follow": {"session": session, "who": who}})


def ask(message, wanted):
    window = Window(message)
    answer = window.until(wanted)
    window.close()
    return answer


def sessions():
    return {about["session"]: about for about in ask("list", "sessions")}


def soon(what, true, patience=8):
    until = time.time() + patience
    while time.time() < until:
        if true():
            return
        time.sleep(0.02)
    raise AssertionError(f"not in time: {what}")


def start(program=None):
    subprocess.Popen([program or LESHY, "server"], env=env, stdin=subprocess.DEVNULL, stderr=open(f"{place}/log", "a"))
    soon("the server answers", answers)


def answers():
    try:
        Window("list").close()
        return True
    except OSError:
        return False


def pid():
    for one in os.listdir("/proc"):
        try:
            words = open(f"/proc/{one}/cmdline").read().split("\0")
            if len(words) > 1 and words[1] == "server" and f"HOME={home}" in open(f"/proc/{one}/environ").read():
                return int(one)
        except (OSError, UnicodeDecodeError):
            pass
    return None


def inside(session, *words):
    return subprocess.run(
        [LESHY, *words], env={**env, "LESHY_SOCKET": path, "LESHY_SESSION": str(session)}, cwd=f"{home}/work",
        capture_output=True, text=True, timeout=20,
    )


def asking(session, *words):
    return subprocess.Popen(
        [LESHY, *words], env={**env, "LESHY_SOCKET": path, "LESHY_SESSION": str(session)}, cwd=f"{home}/work",
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
    )


def a_shell_outlives_its_window():
    window, session = create()
    window.type("X=still; echo it-is-$X\r")
    window.sees("it-is-still")
    window.close()
    soon("the window is gone", lambda: not sessions()[session]["open"])
    again = follow(session)
    assert "it-is-still" in again.screen()
    again.type("echo and-$X\r")
    again.sees("and-still")
    again.type("exit 3\r")
    assert again.until("exited") == 3
    soon("it is forgotten", lambda: session not in sessions())


def it_knows_where_it_is():
    window, session = create()
    window.type("echo [$LESHY_SESSION] [$LESHY_SOCKET] [$TERM_PROGRAM]; tty; stty size\r")
    window.sees(f"[{session}] [{path}] [leshy]")
    window.sees("24 80")
    window.tell({"resize": {**SIZE, "cols": 100}})
    window.until("resized")
    window.type("stty size\r")
    window.sees("24 100")
    asks = "import fcntl,termios,struct; print(struct.unpack('HHHH', fcntl.ioctl(0, termios.TIOCGWINSZ, bytes(8))))"
    window.type(f'python3 -c "{asks}"\r')
    window.sees("(24, 100, 900, 456)")
    window.type("cd /tmp; sleep 5\r")
    while True:
        running = window.until("foreground")
        if running == {"argv": ["sleep", "5"], "folder": "/tmp"}:
            break
    window.type("\x03exit\r")


def questions_are_answered_once():
    window, session = create()
    other = follow(session)
    other.screen()
    window.type("stty -echo -icanon min 1 time 5; printf '\\033[c'; dd bs=64 count=1 2>/dev/null | od -c | head -3; stty sane\r")
    window.sees("033   [   ?")
    window.type("exit\r")


def a_full_screen_program_is_put_back():
    window, session = create()
    window.type("echo under-$((40+2)); printf '\\033[?1049h\\033[HEDITOR\\033[?1h'; sleep 0.5; printf '\\033[?1049l'; echo after\r")
    window.sees("EDITOR\x1b[?1h")
    again = follow(session)
    screen = again.screen()
    assert screen.index("under-42") < screen.index("\x1b[?1049h") < screen.rindex("EDITOR"), screen
    again.sees("after")
    window.type("exit\r")


def closing_can_be_undone():
    window, session = create()
    window.type("Y=kept\r")
    window.tell("close")
    window.tell("detach")
    soon("it is closing", lambda: sessions()[session]["closing"])
    back = Window("reopen")
    assert back.until("opened")["session"] == session
    back.type("echo was-$Y\r")
    back.sees("was-kept")
    assert not sessions()[session]["closing"]
    back.type("exit\r")
    back.until("exited")
    nothing = Window("reopen")
    assert nothing.until("refused") == "nothing to bring back"


def a_command_is_put_in_front():
    window, session = create()
    asked = asking(session, "prepare", "echo out-$((2*21)); exit 4", "--why", "to  see", "--from", "a test")
    offer = window.until("ask")
    assert offer["request"] == {"command": "echo out-$((2*21)); exit 4", "why": "to see", "from": "a test", "cwd": f"{home}/work"}
    assert sessions()[session]["standing"]["wants"] and sessions()[session]["standing"]["command"] == offer["request"]["command"]
    waiting = inside(session, "prepare", "--result")
    assert waiting.returncode == 75 and "not answered yet" in waiting.stdout
    twice = asking(session, "prepare", "echo out-$((2*21)); exit 4", "--why", "again")
    time.sleep(0.2)
    window.tell({"run": {"ask": offer["id"], "size": SIZE}})
    running = window.until("ask")
    child = follow(running["running"])
    child.until("exited")
    assert b"out-42" in child.seen
    for one in (asked, twice):
        out, _ = one.communicate(timeout=10)
        assert one.returncode == 4 and "out-42" in out and "ran, exit 4" in out, out
    assert window.until("over") == {"ask": offer["id"], "problem": None}
    result = inside(session, "prepare", "--result")
    assert result.returncode == 4 and "out-42" in result.stdout
    refused = asking(session, "prepare", "true", "--why", "no")
    window.tell({"dismiss": {"ask": window.until("ask")["id"]}})
    assert refused.communicate(timeout=10)[0] == "dismissed\n" and refused.returncode == 130
    hidden = inside(session, "prepare", "one\ntwo", "--why", "x")
    assert hidden.returncode == 1 and "one line of visible text" in hidden.stderr
    window.type("exit\r")


def something_runs_beside():
    window, session = create()
    assert inside(session, "beside", "--read").returncode == 1
    opened = inside(session, "beside", "echo beside-$((6*7)); sleep 30")
    assert opened.stdout == "running beside this session\n", opened
    side = window.until("beside")
    while side is None:
        side = window.until("beside")
    follow(side["session"]).sees("beside-42")
    size = ask({"paint": {"session": session, "text": "painted-43"}}, "resized")
    assert size["cols"] > 0, size
    follow(side["session"]).sees("painted-43")
    Window({"paint": {"session": side["session"], "text": "x"}}).until("refused")
    read = inside(session, "beside", "--read").stdout
    assert "beside-42" in read and "still running" in read, read
    assert side["session"] not in sessions()
    inside(session, "beside", "echo done; exit 6")
    soon("it has ended", lambda: "ended, exit 6" in inside(session, "beside", "--read").stdout)
    assert inside(session, "beside", "--close").stdout == "closed\n"
    while window.until("beside") is not None:
        pass
    window.type("exit\r")


def a_link_goes_to_the_window():
    window, session = create()
    assert inside(session, "open", "https://example.org/a").returncode == 0
    assert window.until("visit") == ["open", "https://example.org/a"]
    window.close()
    soon("it has gone", lambda: not sessions()[session]["open"])
    assert inside(session, "open", "https://example.org/a").returncode == 1
    Window({"end": {"session": session}}).until("done")
    assert session not in sessions()


def work_that_ends_wants_you():
    window, session = create()
    window.type("printf '\\033]9;4;3\\007'; sleep 0.4; printf '\\033]9;4;0\\007'; cat\r")
    soon("it works", lambda: sessions()[session]["standing"]["working"])
    soon("it wants you", lambda: sessions()[session]["standing"]["wants"])
    window.type("\r")
    soon("it is settled", lambda: not sessions()[session]["standing"]["wants"])
    window.type("\x03exit\r")


def a_slow_window_catches_up():
    window, session = create()
    slow = follow(session)
    window.type("head -c 60000000 /dev/zero | tr '\\0' x; echo; echo the-very-$((1+1))-end\r")
    window.sees("the-very-2-end")
    slow.sees("the-very-2-end")
    window.type("exit\r")


def a_picture_is_read_from_a_file():
    window, session = create()
    open(f"{home}/work/dot", "wb").write(b"\xff\x00\x00\xff")
    window.type("stty -echo -icanon min 1 time 5; printf '\\033_Gi=7,a=q,f=32,s=1,v=1,t=f;%s\\033\\\\' $(printf %s $PWD/dot | base64 -w0); dd bs=64 count=1 2>/dev/null | od -c | head -3; stty sane\r")
    window.sees("O   K")
    window.type("exit\r")


def a_picture_cannot_be_used_to_reach_further():
    before = pid()
    with open(f"{home}/work/huge", "wb") as f:
        f.truncate(1 << 42)
    os.makedirs("/tmp/tty-graphics-protocol-test", exist_ok=True)
    kept = "/tmp/tty-graphics-protocol-test/kept.rgba"
    with open(kept, "wb") as f:
        f.write(b"\xff\x00\x00\xff")
    asks = [(f"{home}/work/huge", "t=f,S=4"), (f"{home}/work/huge", "t=f,S=4,O=99"), (f"{home}/work/huge", "t=f"), ("/tmp/../proc/self/environ", "t=f"), (kept, "t=t")]
    script = "".join(f"\x1b_Gi=9,a=T,f=32,s=1,v=1,{how};{base64.b64encode(path.encode()).decode()}\x1b\\" for path, how in asks)
    with open(f"{home}/work/asks", "w") as f:
        f.write(script)
    hidden, session = create(shell=["/bin/sh", "-c", "sleep 1; cat asks; echo still-$((40+2)); exec sleep 30"])
    hidden.close()
    time.sleep(2.5)
    follow(session).sees("still-42")
    assert os.path.exists(kept)
    os.unlink(kept)
    os.rmdir("/tmp/tty-graphics-protocol-test")
    with open(f"/proc/{before}/status") as f:
        peak = next(int(line.split()[1]) for line in f if line.startswith("VmHWM"))
    assert pid() == before and peak < 1_000_000, peak


def sessions_come_back_after_a_restart():
    window, session = create()
    window.type(f"cd {home}/work; mkdir -p deeper; cd deeper\r")
    soon("it is noted", lambda: "deeper" in open(notes).read())
    assert os.stat(notes).st_mode & 0o777 == 0o600
    os.kill(pid(), signal.SIGKILL)
    soon("it has died", lambda: pid() is None)
    start()
    assert session in sessions()
    back = follow(session)
    back.type("pwd\r")
    back.sees(f"{home}/work/deeper")
    back.type("exit\r")
    back.until("exited")


def an_agent_is_offered_again():
    os.makedirs(f"{home}/.claude/sessions", exist_ok=True)
    with open(f"{home}/work/claude", "w") as f:
        f.write('echo "{\\"sessionId\\":\\"abc-123\\"}" > $HOME/.claude/sessions/$$.json; printf "\\033]2;fixing it\\007"; sleep 60; :\n')
    window, session = create()
    window.type("sh ./claude\r")
    soon("it is an agent", lambda: sessions()[session]["standing"]["agent"] == "claude")
    soon("it has a name", lambda: sessions()[session]["standing"]["name"] == "fixing it")
    soon("its conversation is noted", lambda: "abc-123" in open(notes).read())
    os.kill(pid(), signal.SIGKILL)
    soon("it has died", lambda: pid() is None)
    start()
    back = follow(session)
    back.sees("claude --resume abc-123")
    assert "abc-123" in open(notes).read()
    back.type("\x15exit\r")
    back.until("exited")


def it_rests():
    window, session = create()
    time.sleep(1)
    used = lambda: sum(int(n) for n in open(f"/proc/{pid()}/stat").read().rsplit(")", 1)[1].split()[11:13])
    before = used()
    time.sleep(5)
    memory = [line for line in open(f"/proc/{pid()}/status") if "VmRSS" in line or "RssAnon" in line]
    print("   ", (used() - before) / 5, "% of a core,", " ".join(" ".join(line.split()) for line in memory))
    assert used() - before < 10
    window.type("exit\r")


def nonsense_does_no_harm():
    window, session = create()
    before = pid()
    big = 4_294_967_295
    for message in [
        "hm", {}, {"create": 1}, {"follow": {}}, {"follow": {"session": 0}}, {"prepare": {"session": session}}, {"beside": {"session": session, "wish": 4}},
        {"beside": {"session": session, "wish": {"open": {}}}}, {"beside": {"session": session, "wish": {"open": {"command": "true", "cwd": "/nowhere"}}}},
        {"result": {"session": 9, "command": None}}, {"visit": {"session": 9, "argv": []}}, {"renew": {"path": "/nowhere", "version": 6, "build": "x"}},
        {"create": {"launch": launch(shell=["/nowhere"]), "size": SIZE, "who": ""}}, {"create": {"launch": launch(cwd="/nowhere"), "size": SIZE, "who": ""}},
    ]:
        one = Window(message)
        one.next()
        one.close()
    for kind, body in [(0, b"{"), (0, b"\xff\xfe"), (1, b"typed too soon"), (9, b""), (0, b"")]:
        one = socket.socket(socket.AF_UNIX)
        one.connect(path)
        one.sendall(struct.pack(">BI", kind, len(body)) + body)
        one.close()
    raw = socket.socket(socket.AF_UNIX)
    raw.connect(path)
    raw.sendall(b"\x00\xff\xff\xff\xff")
    raw.close()
    other = follow(session)
    for size in [(0, 0, 0, 0), (1, 1, 1, 1), (65535, 1, big, big), (1, 65535, big, 1), (80, 24, 9, 19)]:
        window.tell({"resize": dict(zip(SIZE, size))})
    for message in ["hm", {"run": {"ask": 1}}, {"dismiss": {"ask": 1}}, {"resize": {"cols": -1}}, {"beside": {"wish": "close"}}, {"prepare": {}}]:
        window.tell(message)
    for seed in range(int(os.environ.get("SEEDS", 3))):
        letters = random.Random(seed)
        codes = [b"\x1b[", b"\x1b]", b"\x1bP", b"\x1b_G", b"\x1b", b";", b"?", b"h", b"l", b"m", b"H", b"\x07", b"\x1b\\", b"99999999999", b"1049", "漢é🙂".encode()]
        with open(f"{home}/work/noise", "wb") as f:
            f.write(b"".join(letters.choice(codes) if letters.random() < 0.5 else letters.randbytes(3) for _ in range(300_000)))
        noisy, number = create(shell=["/bin/sh", "-c", "stty -echo; cat noise; printf '\\033c\\033[?1049l'; echo fine-$((3*3)); exec sleep 60"])
        noisy.sees("fine-9")
        follow(number).screen()
        Window({"end": {"session": number}}).until("done")
        assert pid() == before, seed
    window.type("exit\r")
    window.until("exited")
    assert pid() == before


def a_page_is_laid_out():
    with open(f"{home}/work/plan.md", "w") as f:
        f.write("# Plan\n\n- one **two**\n")
    read = subprocess.run([LESHY, "read", f"{home}/work/plan.md"], env=env, capture_output=True, text=True, timeout=10)
    assert read.stdout == "Plan\n────\n\n• one two\n", read
    missing = subprocess.run([LESHY, "read", "/nowhere.md"], env=env, capture_output=True, text=True, timeout=10)
    assert missing.returncode == 1 and "could not open /nowhere.md" in missing.stderr
    window, session = create(run=f"{LESHY} read --stay plan.md")
    window.sees("Plan")
    with open(f"{home}/work/plan.md", "a") as f:
        f.write("- three\n")
    window.sees("three")
    Window({"end": {"session": session}}).until("done")


def many_at_once():
    windows = [create() for _ in range(24)]
    for window, _ in windows:
        window.type("seq 20000; echo end-$((5*5))\r")
    for window, _ in windows:
        window.sees("end-25")
    for window, _ in windows:
        window.type("exit\r")
    for window, _ in windows:
        window.until("exited")


def a_new_version_takes_the_shells_over():
    window, session = create()
    window.type("Z=carried; echo before-$Z; seq 100\r")
    window.sees("before-carried")
    window.sees("100")
    asked = asking(session, "prepare", "echo quick", "--why", "to see")
    offer = window.until("ask")
    window.tell({"run": {"ask": offer["id"], "size": SIZE}})
    asked.wait(timeout=5)
    before = pid()
    other = f"{place}/leshy-next"
    subprocess.run(["cp", LESHY, other], check=True)
    program = {"path": other, "version": 6, "build": "another"}
    assert Window({"renew": program}).next() == (0, "done"), "it moved while someone was looking"
    window.tell("detach")
    soon("nobody is looking", lambda: not sessions()[session]["open"])
    moving = Window({"renew": program})
    assert moving.next() == (0, "moving")
    assert moving.socket.recv(1) == b""
    soon("the new one answers", answers)
    assert pid() == before and os.readlink(f"/proc/{before}/exe") == other
    again = follow(session)
    assert "before-carried" in again.screen()
    again.type("echo after-$Z; exit 5\r")
    again.sees("after-carried")
    assert again.until("exited") == 5


def it_can_be_reached_over_ssh():
    through = subprocess.Popen([LESHY, "pipe"], env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    assert through.stdout.readline() == b"\x01leshy 6\n"
    body = b'"list"'
    through.stdin.write(struct.pack(">BI", 0, len(body)) + body)
    through.stdin.flush()
    kind, length = struct.unpack(">BI", through.stdout.read(5))
    assert kind == 0 and "sessions" in json.loads(through.stdout.read(length))
    through.stdin.close()
    through.wait(timeout=5)


class Phone:
    def __init__(self):
        self.program = subprocess.Popen([LESHY, "phone"], env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        os.set_blocking(self.program.stdout.fileno(), False)
        self.rest = b""
        self.heard = []
        self.number = 0

    def tell(self, message):
        self.program.stdin.write(json.dumps(message).encode() + b"\n")
        self.program.stdin.flush()

    def listen(self):
        self.rest += self.program.stdout.read() or b""
        *lines, self.rest = self.rest.split(b"\n")
        self.heard += [json.loads(line) for line in lines if line]

    def until(self, what, wanted, patience=8):
        def look():
            self.listen()
            for at, line in enumerate(self.heard):
                if wanted(line):
                    self.found = line
                    del self.heard[: at + 1]
                    return True
            return False
        try:
            soon(what, look, patience)
        except AssertionError:
            raise AssertionError(f"{what}: {self.heard[-3:]}") from None
        return self.found

    def ask(self, kind, **more):
        self.number += 1
        self.tell({kind: {**more, "number": self.number}})
        return self.until(f"{kind} is answered", lambda line: line.get("sent") == self.number, 12)

    def agent(self, session, wanted):
        def look(line):
            return any(one["id"] == str(session) and wanted(one) for one in line.get("agents", []))
        line = self.until("the agent is listed", look)
        return next(one for one in line["agents"] if one["id"] == str(session))

    def shows(self, text):
        lines = {}

        def look(line):
            if "screen" not in line:
                return False
            if line["whole"]:
                lines.clear()
            lines.update({int(at): "".join(run[1] for run in runs) for at, runs in line["lines"].items()})
            return any(text in each for each in lines.values())
        return self.until(f"{text} is on the screen", look)

    def close(self):
        self.program.stdin.close()
        assert self.program.wait(timeout=5) == 0


def pretend_claude():
    os.makedirs(f"{home}/bin", exist_ok=True)
    with open(f"{home}/bin/claude", "w") as f:
        f.write("#!/usr/bin/python3\n" + open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "claude.py")).read())
    os.chmod(f"{home}/bin/claude", 0o755)
    with open(f"{home}/.profile", "w") as f:
        f.write("PATH=$HOME/bin:$PATH\n")


def an_agent_is_answered_from_the_phone():
    pretend_claude()
    window, session = create()
    window.type("$HOME/bin/claude\r")
    phone = Phone()
    agent = phone.agent(session, lambda one: one["ready"])
    assert agent["suggests"] == "run the tests" and agent["state"] == "quiet", agent
    phone.tell({"open": str(session)})
    assert phone.until("the talk", lambda line: "talk" in line)["talk"] == []
    assert phone.until("the box", lambda line: "box" in line)["box"] is None
    answer = phone.ask("reply", to=str(session), text=" yes\x1b[A\nplease ")
    assert answer == {"sent": 1, "problem": None, "began": None}, answer
    assert phone.agent(session, lambda one: one["state"] == "wants")["said"] == "please?"
    turns = phone.until("the answer", lambda line: len(line.get("talk", [])) == 2)["talk"]
    assert turns[0] == {"mine": True, "text": "yes[A\nplease"} and not turns[1]["mine"], turns
    window.type("half a thought")
    phone.agent(session, lambda one: not one["ready"])
    assert phone.ask("reply", to=str(session), text="no")["problem"] == "Something is already typed there."
    assert phone.ask("reply", to="99", text="no")["problem"] == "That agent has gone."
    assert phone.ask("end", to=str(session))["problem"] is None
    window.until("exited")
    phone.close()


def a_command_is_answered_from_the_phone():
    window, session = create()
    line = "printf 'Password: '; stty -echo; read a; stty echo; printf '\\nsure? '; read b; echo got-$a-$b; exit 3"
    asked = asking(session, "prepare", line, "--why", "to see", "--from", "a test")
    phone = Phone()
    assert phone.agent(session, lambda one: one["command"])["state"] == "wants"
    phone.tell({"open": str(session)})
    box = phone.until("the box", lambda heard: heard.get("box"))["box"]
    assert (box["command"], box["why"], box["from"], box["folder"], box["running"]) == (line, "to see", "a test", "~/work", False), box
    to = {"to": str(session), "ask": box["ask"]}
    typed = {"type": {"text": "secret", "secret": True}}
    assert phone.ask("act", act=typed, **to)["problem"] == "It isn't running yet."
    assert phone.ask("act", act="run", **{**to, "ask": "1"})["problem"] == "That command is over."
    assert phone.ask("act", act="run", **to)["problem"] is None
    phone.until("a password is wanted", lambda heard: heard.get("box") and heard["box"]["secret"])
    assert phone.ask("act", act={"type": {"text": "x", "secret": False}}, **to)["problem"] == "It has moved on. Nothing was typed."
    assert phone.ask("act", act=typed, **to)["problem"] is None
    shown = phone.until("a question is asked", lambda heard: heard.get("box") and "sure?" in heard["box"]["shows"] and heard["box"]["asks"])["box"]
    assert not shown["secret"] and "secret" not in shown["shows"], shown
    assert phone.ask("act", act=typed, **to)["problem"] == "It has moved on. Nothing was typed."
    assert phone.ask("act", act={"type": {"text": "yes", "secret": False}}, **to)["problem"] is None
    out, _ = asked.communicate(timeout=10)
    assert asked.returncode == 3 and "got-secret-yes" in out, out
    phone.until("the box goes", lambda heard: "box" in heard and heard["box"] is None)
    again = asking(session, "prepare", "true", "--why", "no")
    box = phone.until("another", lambda heard: heard.get("box"))["box"]
    assert phone.ask("act", to=str(session), ask=box["ask"], act="dismiss")["problem"] is None
    assert again.wait(timeout=5) == 130
    asking(session, "prepare", "sleep 60", "--why", "to stop it")
    box = phone.until("a third", lambda heard: heard.get("box"))["box"]
    to = {"to": str(session), "ask": box["ask"]}
    assert phone.ask("act", act="run", **to)["problem"] is None
    phone.until("it runs", lambda heard: heard.get("box") and heard["box"]["running"])
    assert phone.ask("act", act="stop", **to)["problem"] is None
    phone.until("it stops", lambda heard: "box" in heard and heard["box"] is None)
    phone.close()


def a_shell_is_used_from_the_phone():
    phone = Phone()
    shell = phone.ask("shell", cols=50, rows=12)["began"]
    phone.until("it is listed", lambda line: any(one["id"] == shell for one in line.get("shells", [])))
    phone.tell({"watch": {"to": shell, "cols": 40, "rows": 10, "back": 0}})
    phone.tell({"keys": {"to": shell, "text": "stty size; echo \x1b[Aa$((6*7))", "paste": True}})
    phone.tell({"keys": {"to": shell, "text": "\r", "paste": False}})
    phone.shows("a42")
    phone.tell({"keys": {"to": shell, "text": "clear; stty size\r", "paste": False}})
    phone.shows("10 40")
    phone.tell({"keys": {"to": shell, "text": "seq 100; vi\x7f\x7fexit\r", "paste": False}})
    assert "ended" in phone.until("it ends", lambda line: line.get("problem"))["problem"]
    for line in [b"hm\n", b"{}\n", b"[]\n", b'{"open":4}\n', b'{"reply":7}\n', b'{"act":{}}\n', b'{"watch":{"to":"x","cols":-4}}\n', b"\xff\xfe\n"]:
        phone.program.stdin.write(line)
    phone.tell({"watch": {"to": shell, "cols": 0, "rows": 65535, "back": 2**63}})
    assert phone.ask("end", to="nobody")["problem"] == "That agent has gone."
    phone.close()


def a_project_is_started_from_the_phone():
    pretend_claude()
    phone = Phone()
    began = phone.ask("begin", name="blog", prompt="make a blog")
    assert began["problem"] is None and began["began"], began
    assert os.path.isdir(f"{home}/dev/blog")
    said = phone.agent(began["began"], lambda one: one["state"] == "wants")
    assert said["said"] == "You said make a blog?", said
    assert "already a blog" in phone.ask("begin", name="blog", prompt="again")["problem"]
    assert "letters" in phone.ask("begin", name="../x", prompt="again")["problem"]
    phone.tell({"rest": True})
    time.sleep(1.5)
    phone.listen()
    phone.heard.clear()
    phone.ask("end", to=began["began"])
    phone.close()


def a_flood_arrives_whole():
    import hashlib
    import threading
    flood = b"".join(b"%07d and the rest of a line\r\n" % n for n in range(400_000))
    with open(f"{home}/flood", "wb") as f:
        f.write(flood)
    other, _ = create()
    other.type("cat > /dev/null\r")
    slowest = []
    over = threading.Event()

    def type_meanwhile():
        while not over.is_set():
            began = time.time()
            other.type("x")
            while b"x" not in other.next()[1:][0]:
                pass
            slowest.append(time.time() - began)
            time.sleep(0.01)

    typing = threading.Thread(target=type_meanwhile)
    for ending in ["exit 7", "exec true", "kill -9 $$"]:
        window, _ = create()
        window.sees("$ ")
        window.seen = b""
        lines, screens = {"exit 7": 100_000}.get(ending, 400_000), 0
        window.type(f"stty raw -echo; printf 'be''gin'; head -n {lines} ../flood; {ending}\r")
        if not typing.is_alive() and not over.is_set():
            typing.start()
        while True:
            kind, body = window.next()
            if kind == 2:
                screens += 1
                window.seen = body
            elif kind == 0 and "exited" in body:
                break
        if lines == 100_000:
            assert screens == 0, "a short one was cut short"
            assert window.seen.split(b"begin", 1)[1].startswith(b"".join(flood.splitlines(True)[:lines]))
            continue
        assert 0 < screens < 60, screens
        numbers = [int(n) for n in re.findall(rb"(\d{7}) and the rest of a line", window.seen)]
        assert numbers == list(range(numbers[0], lines)), (ending, numbers[0], numbers[-1], len(numbers))
        assert len(numbers) >= 5000, (ending, len(numbers))
    over.set()
    typing.join(timeout=5)
    slowest.sort()
    print(f"typing elsewhere meanwhile: middle {slowest[len(slowest) // 2] * 1000:.1f} ms, slowest {slowest[-1] * 1000:.1f} ms")
    assert slowest[-1] < 0.25, slowest[-5:]


def an_endless_flood_can_be_stopped():
    window, _ = create()
    window.sees("$ ")
    window.type("yes 'on and on and on'\r")
    began, sent = time.time(), 0
    while time.time() - began < 1:
        sent += len(window.next()[1])
    window.seen = b""
    window.type("\x03")
    pressed = time.time()
    window.type("echo sto''pped\r")
    window.sees("stopped")
    took = time.time() - pressed
    print(f"{sent / 1e6:.0f} MB sent in a second, stopped in {took * 1000:.0f} ms")
    assert sent < 40_000_000 and took < 1
    window.type("exit\r")


def nothing_is_left_when_it_stops():
    window, session = create()
    window.type("sleep 77 & sleep 78\r")
    soon("it runs", lambda: "sleep 78" in subprocess.run([LESHY, "ls"], env=env, capture_output=True, text=True).stdout)
    assert subprocess.run([LESHY, "stop"], env=env).returncode == 0
    soon("the server has gone", lambda: pid() is None)
    soon("so has its shell", lambda: subprocess.run(["pgrep", "-f", "^sleep 78$"], capture_output=True).returncode == 1)
    assert not os.path.exists(path) and open(notes).read() == "[]"


failed = 0
start()
CASES = [
    a_shell_outlives_its_window, it_knows_where_it_is, questions_are_answered_once, a_full_screen_program_is_put_back,
    closing_can_be_undone, a_command_is_put_in_front, something_runs_beside, a_link_goes_to_the_window, work_that_ends_wants_you,
    a_slow_window_catches_up, a_picture_is_read_from_a_file, a_picture_cannot_be_used_to_reach_further, sessions_come_back_after_a_restart, an_agent_is_offered_again,
    it_rests, a_page_is_laid_out, many_at_once, nonsense_does_no_harm, a_new_version_takes_the_shells_over,
    it_can_be_reached_over_ssh, an_agent_is_answered_from_the_phone, a_command_is_answered_from_the_phone,
    a_shell_is_used_from_the_phone, a_project_is_started_from_the_phone, a_flood_arrives_whole, an_endless_flood_can_be_stopped, nothing_is_left_when_it_stops,
]
for case in CASES:
    if len(sys.argv) > 2 and sys.argv[2] not in case.__name__:
        continue
    name = case.__name__.replace("_", " ")
    began = time.time()
    try:
        case()
        print(f"ok {name} ({time.time() - began:.1f}s)")
    except Exception as e:
        failed += 1
        import traceback; traceback.print_exc()
        print(open(f"{place}/log").read()[-800:])
        print(f"not ok {name}: {type(e).__name__} {str(e)[:600]}")
        if pid() is None:
            start()
left = pid()
if left:
    os.kill(left, signal.SIGTERM)
subprocess.run(["rm", "-rf", place])
sys.exit(1 if failed else 0)
