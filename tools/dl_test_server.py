# Stage YX.2: fault-injecting local HTTP server for testing the downloaders (Range, redirects, cut connections, bad files).
# usage: python3 tools/dl_test_server.py PORT   (writes good.sha / good.size next to where it is run)
import http.server, socketserver, zipfile, io, os, sys, hashlib, time, threading, random
random.seed(7)
def make_apk(n_mb, seed):
    r = random.Random(seed)
    b = io.BytesIO()
    with zipfile.ZipFile(b, 'w', zipfile.ZIP_STORED) as z:
        z.writestr('AndroidManifest.xml', b'manifest' * 100)
        z.writestr('classes.dex', bytes(r.getrandbits(8) for _ in range(1000)) * (n_mb * 1048576 // 1000))
    return b.getvalue()
GOOD = make_apk(6, 1)
OTHER = make_apk(6, 2)
GARB = b'<html>not an apk</html>' * 1000
NOMAN = io.BytesIO()
with zipfile.ZipFile(NOMAN, 'w') as z: z.writestr('hello.txt', 'hi' * 5000)
NOMAN = NOMAN.getvalue()
CORRUPT = bytearray(GOOD); CORRUPT[3_000_000] ^= 0xFF; CORRUPT = bytes(CORRUPT)
open('good.sha', 'w').write(hashlib.sha256(GOOD).hexdigest())
open('good.size', 'w').write(str(len(GOOD)))
hits = {}
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def log_message(self, *a): pass
    def send_body(self, data, etag='"v1"', drop_after=None, ignore_range=False, throttle=0, lie_len=None):
        rng = self.headers.get('Range'); ifr = self.headers.get('If-Range')
        start = 0; code = 200
        if rng and not ignore_range and (ifr is None or ifr == etag):
            start = int(rng.split('=')[1].split('-')[0]); code = 206
            if start >= len(data):
                self.send_response(416); self.send_header('Content-Range', 'bytes */%d' % len(data)); self.send_header('Content-Length', '0'); self.end_headers(); return
        body = data[start:]
        self.send_response(code)
        self.send_header('ETag', etag)
        self.send_header('Content-Type', 'application/vnd.android.package-archive')
        self.send_header('Content-Length', str(lie_len if lie_len is not None else len(body)))
        if code == 206: self.send_header('Content-Range', 'bytes %d-%d/%d' % (start, len(data) - 1, len(data)))
        self.end_headers()
        sent = 0
        step = 65536
        try:
            while sent < len(body):
                if drop_after is not None and sent >= drop_after:
                    self.connection.shutdown(2); self.close_connection = True; return
                chunk = body[sent:sent + step]
                self.wfile.write(chunk); sent += len(chunk)
                if throttle: time.sleep(throttle)
        except Exception: pass
        self.close_connection = True
    def do_GET(self):
        p = self.path.split('?')[0]
        hits[p] = hits.get(p, 0) + 1
        n = hits[p]
        if p == '/good.apk': self.send_body(GOOD)
        elif p == '/drop-once.apk': self.send_body(GOOD, drop_after=int(len(GOOD) * 0.4) if n == 1 else None)
        elif p == '/drop-always.apk': self.send_body(GOOD, drop_after=1_500_000)
        elif p == '/ignore-range.apk': self.send_body(GOOD, drop_after=int(len(GOOD) * 0.5) if n == 1 else None, ignore_range=True)
        elif p == '/changing.apk':
            self.send_body(GOOD if n == 1 else OTHER, etag='"a"' if n == 1 else '"b"', drop_after=int(len(GOOD) * 0.5) if n == 1 else None)
        elif p == '/redirect': self.send_response(302); self.send_header('Location', '/good.apk'); self.send_header('Content-Length', '0'); self.end_headers()
        elif p == '/loop': self.send_response(302); self.send_header('Location', '/loop'); self.send_header('Content-Length', '0'); self.end_headers()
        elif p == '/to-insecure': self.send_response(302); self.send_header('Location', 'http://example.com/x.apk'); self.send_header('Content-Length', '0'); self.end_headers()
        elif p == '/404': self.send_response(404); self.send_header('Content-Length', '0'); self.end_headers()
        elif p == '/503-twice':
            if n <= 2: self.send_response(503); self.send_header('Content-Length', '0'); self.end_headers()
            else: self.send_body(GOOD)
        elif p == '/garbage.bin': self.send_body(GARB)
        elif p == '/nomanifest.apk': self.send_body(NOMAN)
        elif p == '/corrupt.apk': self.send_body(CORRUPT)
        elif p == '/truncated.apk': self.send_body(GOOD, drop_after=2_000_000)
        elif p == '/stuck.apk': self.send_body(GOOD, drop_after=1_000_000 if n == 1 else 0)
        elif p == '/slow.apk': self.send_body(GOOD, throttle=0.02)
        else: self.send_response(404); self.send_header('Content-Length', '0'); self.end_headers()
    def do_HEAD(self): self.do_GET()
class S(socketserver.ThreadingMixIn, http.server.HTTPServer): daemon_threads = True; allow_reuse_address = True
port = int(sys.argv[1])
print('serving', port, flush=True)
S(('127.0.0.1', port), H).serve_forever()
