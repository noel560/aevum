# Serves /big.bin (size from argv[2] MB) slowly (argv[3] MB/s) on 127.0.0.1:argv[1].
import sys, time, http.server
port, size, rate = int(sys.argv[1]), int(sys.argv[2]) << 20, float(sys.argv[3]) * (1 << 20)
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.send_header("Content-Type", "application/octet-stream")
        self.send_header("Content-Length", str(size))
        self.end_headers()
        chunk = b"\0" * 65536
        sent = 0
        try:
            while sent < size:
                self.wfile.write(chunk[: min(65536, size - sent)])
                sent += 65536
                time.sleep(65536 / rate)
        except (BrokenPipeError, ConnectionResetError):
            pass
    def do_HEAD(self):
        self.send_response(200)
        self.send_header("Content-Type", "application/octet-stream")
        self.send_header("Content-Length", str(size))
        self.end_headers()
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", port), H).serve_forever()
