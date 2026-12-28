import http.server
import sys
import threading

FORM = b"""<!doctype html><title>Form</title><meta name="color-scheme" content="light dark">
<form onsubmit="event.preventDefault();out.textContent='sent '+name.value">
<label>Full name <input id="name"></label><button>Send it</button></form>
<p id="out">nothing sent</p><a href="/next">Next page</a>"""
NEXT = b"<title>Next</title><h1>The next page</h1>"

FRAMED = """<title>Framed</title><h1>The page itself</h1><iframe src="/next"></iframe>
<iframe src="http://localhost:{0}/frame"></iframe><img src="http://127.0.0.1:{0}/image">"""


class Site(http.server.BaseHTTPRequestHandler):
    seen = ".seen"

    def do_GET(self):
        with open(sys.argv[1] + self.seen, "a") as seen:
            seen.write(self.path + "\n")
        self.send_response(200)
        self.send_header("content-type", "text/html")
        self.end_headers()
        self.wfile.write(self.page())

    def page(self):
        if self.path == "/framed":
            return FRAMED.format(private.server_port).encode()
        return NEXT if self.path == "/next" else FORM

    def log_message(self, *_):
        pass


class Private(Site):
    seen = ".private"

    def page(self):
        return b"<h1>private</h1>"


private = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Private)
threading.Thread(target=private.serve_forever, daemon=True).start()
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Site)
with open(sys.argv[1], "w") as port:
    port.write(str(server.server_port))
server.serve_forever()
