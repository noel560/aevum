# Serves a picture slowly, for the media card's cover color with a cover that loads late:
#   slow-image.py <port> <picture file> <delay seconds> [<bytes per second>]
# The answer starts after the delay and is then sent in small pieces (default 20 kB/s).
import sys, time, http.server
port, path, delay = int(sys.argv[1]), sys.argv[2], float(sys.argv[3])
rate = float(sys.argv[4]) if len(sys.argv) > 4 else 20000
data = open(path, "rb").read()
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        time.sleep(delay)
        self.send_response(200)
        self.send_header("Content-Type", "image/png")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        try:
            for i in range(0, len(data), 2048):
                self.wfile.write(data[i:i + 2048])
                self.wfile.flush()
                time.sleep(2048 / rate)
        except (BrokenPipeError, ConnectionResetError):
            pass
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", port), H).serve_forever()
