# Usage: DASH_TOKEN=<token> dashboard-server.py PORT DIR [HOST...]. Serves only DIR/index.html and DIR/version.json on 127.0.0.1, with the token and a matching Host
# (127.0.0.1:PORT, localhost:PORT or a given HOST, any case; a default port may be omitted: 80 for the local http names, 443 for the given https ones). Requests that came through Tailscale Funnel (public internet) get 403.
# The token comes from the environment, never argv (/proc/<pid>/cmdline is world-readable).
import os, re, sys, hmac, urllib.parse
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
port, root, tok = int(sys.argv[1]), sys.argv[2], os.environ.pop('DASH_TOKEN')
def norm(h): return re.sub(r':0*(?=[0-9])', ':', h.lower())
hosts = set()
for names, dflt in ((['127.0.0.1:%d' % port, 'localhost:%d' % port], ':80'), (sys.argv[3:], ':443')):
    for h in map(norm, names):
        if ':' not in h: h += dflt
        hosts |= {h, h.removesuffix(dflt)}  # browsers omit the scheme's default port from Host
ROUTES = ('/', '/index.html', '/version.json')
class H(SimpleHTTPRequestHandler):
    def __init__(s, *a, **k): super().__init__(*a, directory=root, **k)
    def list_directory(s, p): s.send_error(404)
    def end_headers(s):
        for h, v in (('Cache-Control', 'no-store'), ('Referrer-Policy', 'no-referrer'), ('X-Content-Type-Options', 'nosniff')): s.send_header(h, v)
        super().end_headers()
    def log_message(s, f, *a): pass  # stdlib messages quote the request line, which may hold the key in any encoding
    def log_request(s, code='-', size='-'):  # nothing request-derived is logged except whitelisted values
        p = getattr(s, 'path', '').split('?', 1)[0]
        sys.stderr.write('%s - - [%s] "%s %s" %s\n' % (s.address_string(), s.log_date_time_string(), 'GET' if s.command == 'GET' else '-', p if p in ROUTES else '-', int(code)))
    def do_HEAD(s): s.send_error(405)
    def do_GET(s):
        try: u = urllib.parse.urlsplit(s.path)
        except ValueError: return s.send_error(400)
        k = urllib.parse.parse_qs(u.query).get('k', [''])[0]
        if norm(s.headers.get('Host', '')) not in hosts or 'Tailscale-Funnel-Request' in s.headers or not hmac.compare_digest(k.encode(), tok.encode()):
            return s.send_error(403)
        if u.path not in ROUTES: return s.send_error(404)  # exact whitelist: no traversal
        s.path = u.path
        super().do_GET()
class S(ThreadingHTTPServer):
    def handle_error(s, *a): sys.stderr.write('request handling failed\n')  # exception text may hold the key
S(('127.0.0.1', port), H).serve_forever()
