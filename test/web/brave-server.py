# test/web/brave-server.py - stands in for Brave's search service, for the tests
#
# This file is part of Dot.
#
# Dot is free software; you are free to copy and/or modify it under the
# terms of the GNU General Public License (GPL) as published by the Free
# Software Foundation - version 3 or, at your option, any later version.
#
# Dot is distributed in the hope that it will be useful, but without any
# warranty; without even the implied warranty of merchantability or
# fitness for a particular purpose. See the file COPYING for further
# details.

# Pages read are local files, so no network is needed; without Chromium
import http.server
import json
import urllib.parse


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        asked = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
        if self.headers.get("X-Subscription-Token") != "good-key":
            status, answer = 422, {"type": "ErrorResponse",
                                   "error": {"status": 422, "detail": "The key is invalid"}}
        else:
            page = int(asked["offset"][0])
            status, answer = 200, {
                "query": {"more_results_available": page == 0},
                "web": {"results": [
                    {"title": "Salad &amp; <strong>leaves</strong> %d" % page,
                     "url": "https://example.org/salad",
                     "description": "Asked for " + asked["q"][0]},
                    {"title": "Nasty", "url": "file:///etc/passwd", "description": None}]}}
        body = json.dumps(answer).encode()
        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


http.server.HTTPServer(("127.0.0.1", 8767), Handler).serve_forever()
