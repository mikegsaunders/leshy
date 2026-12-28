import socket
import sys
import threading

_, here, _, there = sys.argv[1].split(":")
listener = socket.create_server(("127.0.0.1", int(here)))


def pour(source, into):
    try:
        while part := source.recv(65536):
            into.sendall(part)
        into.shutdown(socket.SHUT_WR)
    except OSError:
        pass


while True:
    near, _ = listener.accept()
    far = socket.create_connection(("localhost", int(there)))
    for ends in ((near, far), (far, near)):
        threading.Thread(target=pour, args=ends, daemon=True).start()
