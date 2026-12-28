import os
import sys
import termios
import tty

RULE = "─" * 100
SCREEN = [
    "❯ please tell me how to install it", "", "● Run the tests first:", "",
    "  cargo test --all-targets", "",
    "  Then install it with \x1b[34msudo dnf install ./thing.rpm\x1b[0m.", "",
    RULE, "❯ ", RULE, "  ~/dev/blog  auto mode",
]
before = termios.tcgetattr(0)
tty.setraw(0)
sys.stdout.write("\x1b[?1049h\x1b[?1003h\x1b[?1006h\x1b[2J\x1b[H" + "\r\n".join(SCREEN) + "\x1b[10;3H")
sys.stdout.flush()
open(sys.argv[1] + ".ready", "w").close()
typed = b""
while not typed.endswith(b"q"):
    typed += os.read(0, 1000)
termios.tcsetattr(0, termios.TCSANOW, before)
sys.stdout.write("\x1b[?1003l\x1b[?1006l\x1b[?1049l")
sys.stdout.flush()
open(sys.argv[1], "wb").write(typed)
