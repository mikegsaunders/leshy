import json
import os
import socket
import struct
import sys
import time

path, what = sys.argv[1:3]
server = socket.socket(socket.AF_UNIX)
server.connect(path)


def tell(message):
    body = json.dumps(message).encode()
    server.sendall(struct.pack(">BI", 0, len(body)) + body)


def size(cols, rows):
    return {"cols": cols, "rows": rows, "cell_width": 9, "cell_height": 19}


if what == "create":
    env = [["PATH", "/usr/bin:/bin"], ["PS1", "$ "], ["TERM", "xterm-256color"], ["HOME", sys.argv[3]]]
    launch = {"shell": ["/bin/bash", "--norc"], "scrollback": 10000, "cwd": sys.argv[3], "env": env, "run": None}
    tell({"create": {"launch": launch, "size": size(100, 30), "who": ""}})
    typed = b"X=there; echo is-$X\r"
    server.sendall(struct.pack(">BI", 1, len(typed)) + typed)
    time.sleep(0.6)
    tell("detach")
elif what == "renew":
    about = os.stat(sys.argv[3])
    build = f"{about.st_size}-{about.st_mtime_ns}"
    tell({"renew": {"path": sys.argv[3], "version": 6, "build": build}})
    print(server.recv(200))
    while server.recv(65536):
        pass
else:
    tell({"attach": {"session": int(sys.argv[3]), "who": ""}})
    tell({"resize": size(120, 35)})
    while server.recv(65536):
        pass
