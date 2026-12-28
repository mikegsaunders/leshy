import http.server
import os
import re
import socket
import subprocess
import sys
import tempfile
import threading
import time

here = os.path.dirname(os.path.abspath(__file__))
source = open(f"{here}/../browse.blood").read()
script, wall = (re.search(name + r': str = r#"(.*?)"#', source, re.S).group(1) for name in ("PAGE_SCRIPT", "WALL_SCRIPT"))
place = tempfile.mkdtemp()


class Page(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"yes")

    def log_message(self, *_):
        pass


def serve(address):
    server = http.server.ThreadingHTTPServer((address, 0), Page)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server.server_port


class Newer(http.server.ThreadingHTTPServer):
    address_family = socket.AF_INET6


def own_address():
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
        probe.connect(("192.0.2.1", 9))
        return probe.getsockname()[0]


shared, private, near = serve("127.0.0.1"), serve("127.0.0.1"), serve("0.0.0.0")
newer = Newer(("::1", 0), Page)
threading.Thread(target=newer.serve_forever, daemon=True).start()
me = own_address()
os.makedirs(f"{place}/bin")
with open(f"{place}/bin/ladybird", "w") as f:
    f.write(f"""#!/bin/bash
said() {{ curl -s -m 3 "$1" || echo no; }}
control=$((20000 + $$ % 20000))
python3 -m http.server $control --bind 127.0.0.1 > /dev/null 2>&1 &
server=$!
{{ echo "shared $(said localhost:{shared})"; echo "first $(curl -s -o /dev/null -w %{{exitcode}} [::1]:{shared})"; echo "newer $(said [::1]:{newer.server_port})"; echo "private $(said 127.0.0.1:{private})"; echo "near $(said {me}:{near})"
ip route del unreachable 192.168.0.0/16 2> /dev/null && echo "undone yes" || echo "undone no"
echo "web $(curl -s -m 8 -o /dev/null https://example.org && echo yes || echo no)"
echo "user $(id -u)"; echo "control $control"; }} > "$OUT.part"
mv "$OUT.part" "$OUT"
sleep 30 & sleeper=$!; trap "kill $sleeper $server" TERM HUP; wait $sleeper
""")
os.chmod(f"{place}/bin/ladybird", 0o755)


def visit(name, kept, port="", host=""):
    folder, out = f"{place}/run/{name}", f"{place}/{name}"
    env = {**os.environ, "PATH": f"{place}/bin:{os.environ['PATH']}", "OUT": out}
    began = time.time()
    page = subprocess.Popen(["sh", "-c", script, "page", folder, "{}", "1", "http://x/", host, wall, kept, port], env=env, stdin=subprocess.DEVNULL, start_new_session=True)
    while not os.path.exists(out) and time.time() - began < 25:
        time.sleep(0.05)
    found = dict(line.split(" ", 1) for line in open(out).read().splitlines())
    inside = open(f"{folder}/wall").read().strip()
    control = int(found["control"])
    with socket.socket() as knock:
        found["outsider"] = "yes" if knock.connect_ex(("127.0.0.1", control)) == 0 else "no"
    bridge = ["nsenter", "-t", inside, "-U", "-n", "--preserve-credentials", "curl", "-s", "-m", "3", "-o", "/dev/null", f"127.0.0.1:{control}"]
    found["leshy"] = "yes" if subprocess.run(bridge).returncode == 0 else "no"
    browser = int(open(f"{folder}/pid").read())
    page.terminate()
    page.wait(5)
    time.sleep(0.3)
    found["left"] = "yes" if os.path.exists(folder) or os.path.exists(f"/proc/{browser}") or os.path.exists(f"/proc/{inside}") else "no"
    return found


CASES = {
    "own page": (("own", ""), dict(shared="yes", private="yes", near="yes", newer="yes")),
    "a page from another machine": (("far", "kept", str(shared)), dict(shared="yes", private="no", newer="no", near="no")),
    "a site another machine names": (("site", "kept", "", "example.org"), dict(shared="no", private="no", newer="no", near="no")),
    "a private address it names openly": (("open", "kept", "", me), dict(shared="no", private="no", newer="no", near="yes")),
}
failed = 0
for name, (how, wanted) in CASES.items():
    wanted = {**wanted, "web": "yes", "first": "7", "user": str(os.getuid()), "undone": "no", "outsider": "no", "leshy": "yes", "left": "no"}
    try:
        found = visit(*how)
        wrong = {key: found.get(key) for key in wanted if found.get(key) != wanted[key]}
    except Exception as problem:
        wrong = repr(problem)
    failed += bool(wrong)
    print(f"{'not ok' if wrong else 'ok'} {name} {wrong or ''}")
subprocess.run(["rm", "-rf", place])
sys.exit(1 if failed else 0)
