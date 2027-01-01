# The dry-dock galley: one line of JSON, no dependencies beyond the stdlib.
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import platform


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        body = json.dumps({
            "ship": "dry-dock",
            "container": platform.node(),
            "python": platform.python_version(),
        }).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    HTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
