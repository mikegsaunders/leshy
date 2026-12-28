import json
import os
import sys
import termios
import tty

home = os.environ["HOME"]
name = f"talk-{os.getpid()}"
os.makedirs(f"{home}/.claude/sessions", exist_ok=True)
os.makedirs(f"{home}/.claude/projects/-work", exist_ok=True)
with open(f"{home}/.claude/sessions/{os.getpid()}.json", "w") as f:
    json.dump({"sessionId": name}, f)
transcript = open(f"{home}/.claude/projects/-work/{name}.jsonl", "a")
before = termios.tcgetattr(0)
tty.setraw(0)
rule = "─" * 40
typed = ""


def write(text):
    sys.stdout.write(text)
    sys.stdout.flush()


def tell(kind, text):
    content = text if kind == "user" else [{"type": "text", "text": text}]
    transcript.write(json.dumps({"type": kind, "message": {"content": content}}) + "\n")
    transcript.flush()


def draw():
    shown = typed or "\x1b[2mrun the tests\x1b[m"
    write(f"\x1b[2J\x1b[H● Ready.\r\n{rule}\r\n❯\u00a0{shown}\r\n{rule}\r\n  auto mode\x1b[3;{3 + len(typed)}H")


write("\x1b[?2004h")
draw()
while True:
    got = os.read(0, 100_000).decode()
    if "\x03" in got:
        break
    if got == "\r":
        tell("user", typed)
        write("\x1b]9;4;3\x07")
        tell("assistant", f"I did it.\n\n**You said {typed}?**")
        typed = ""
        draw()
        write("\x1b]9;4;0\x07")
        continue
    typed += got.replace("\x1b[200~", "").replace("\x1b[201~", "")
    draw()
termios.tcsetattr(0, termios.TCSANOW, before)
write("\x1b[2J\x1b[H")
