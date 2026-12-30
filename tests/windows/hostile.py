import struct
import sys

FILES = [b"plain.txt", b"..\\..\\..\\escaped.txt", b"..\\..\\escaped.txt", b"C:escaped.txt"]
handles = {}


def take(count):
    data = sys.stdin.buffer.read(count)
    if len(data) < count:
        sys.exit(0)
    return data


def text(value):
    return struct.pack(">I", len(value)) + value


def answer(kind, body):
    sys.stdout.buffer.write(struct.pack(">IB", len(body) + 1, kind) + body)
    sys.stdout.buffer.flush()


def about(path):
    folder = path.rstrip(b"/").endswith(b"trap") or path in (b"/", b".", b"/home")
    return struct.pack(">IQII", 0x5, 0 if folder else 4, 0o40755 if folder else 0o100644, 0)[:16]


while True:
    size = struct.unpack(">I", take(4))[0]
    packet = take(size)
    kind, rest = packet[0], packet[1:]
    if kind == 1:
        answer(2, struct.pack(">I", 3))
        continue
    asked, rest = rest[:4], rest[4:]
    name = rest[4 : 4 + struct.unpack(">I", rest[:4])[0]] if len(rest) >= 4 else b""
    if kind == 16:
        path = name if name.startswith(b"/") else b"/home/" + name if name not in (b"", b".") else b"/home"
        answer(104, asked + struct.pack(">I", 1) + text(path) + text(path) + struct.pack(">I", 0))
    elif kind in (7, 8, 17):
        answer(105, asked + about(name))
    elif kind in (3, 11):
        handle = str(len(handles)).encode()
        handles[handle] = False
        answer(102, asked + text(handle))
    elif kind == 12 and not handles[name]:
        handles[name] = True
        body = b"".join(text(each) + text(each) + about(each) for each in FILES)
        answer(104, asked + struct.pack(">I", len(FILES)) + body)
    elif kind == 5 and not handles[name]:
        handles[name] = True
        answer(103, asked + text(b"trap"))
    elif kind in (5, 12):
        answer(101, asked + struct.pack(">I", 1) + text(b"end") + text(b""))
    else:
        answer(101, asked + struct.pack(">I", 0) + text(b"") + text(b""))
