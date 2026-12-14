# Usage: DASH_TOKEN=<token> dashboard-server.py PORT DIR [HOST...]. Serves only DIR/index.html and DIR/version.json on 127.0.0.1, with the token and a matching Host
# (127.0.0.1:PORT, localhost:PORT or a given HOST, any case). Requests that came through Tailscale Funnel (public internet) get 403.
# The token comes from the environment, never argv (/proc/<pid>/cmdline is world-readable).
import os, re, sys, hmac, urllib.parse
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
port, root, tok = int(sys.argv[1]), sys.argv[2], os.environ.pop('DASH_TOKEN')
hosts = {h.lower() for h in ['127.0.0.1:%d' % port, 'localhost:%d' % port] + sys.argv[3:]}
class H(SimpleHTTPRequestHandler):
    def __init__(s, *a, **k): super().__init__(*a, directory=root, **k)
    def list_directory(s, p): s.send_error(404)
    def end_headers(s):
        for h, v in (('Cache-Control', 'no-store'), ('Referrer-Policy', 'no-referrer'), ('X-Content-Type-Options', 'nosniff')): s.send_header(h, v)
        super().end_headers()
    def log_message(s, f, *a):  # access log without the ?k= value
        m = re.sub(r'[\x00-\x1f\x7f-\x9f]', lambda c: '\\x%02x' % ord(c[0]), f % a)  # escape first: no control char can end the redaction
        sys.stderr.write('%s - - [%s] %s\n' % (s.address_string(), s.log_date_time_string(), re.sub(r'k=[^&\s"]*', 'k=***', m)))
    def do_HEAD(s): s.send_error(405)
    def do_GET(s):
        u = urllib.parse.urlsplit(s.path)
        k = urllib.parse.parse_qs(u.query).get('k', [''])[0]
        if s.headers.get('Host', '').lower() not in hosts or 'Tailscale-Funnel-Request' in s.headers or not hmac.compare_digest(k.encode(), tok.encode()):
            return s.send_error(403)
        if u.path not in ('/', '/index.html', '/version.json'): return s.send_error(404)  # exact whitelist: no traversal
        s.path = u.path
        super().do_GET()
ThreadingHTTPServer(('127.0.0.1', port), H).serve_forever()
