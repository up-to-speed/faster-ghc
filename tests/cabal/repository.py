"""Makes small signed package repositories, and serves them on this computer.

A Repository writes the files that Hackage has: `root.json`, `timestamp.json`, `snapshot.json`,
`mirrors.json`, `01-index.tar.gz` and `package/NAME-VERSION.tar.gz`. Keys are made from names, so the
files are the same every time.
"""
import base64, gzip, hashlib, http.server, io, json, os, re, select, socket, ssl, subprocess, tarfile, threading, time, zlib

# ---- Signatures: Ed25519 (RFC 8032) ----

P = 2 ** 255 - 19
L = 2 ** 252 + 27742317777372353535851937790883648493
D = -121665 * pow(121666, P - 2, P) % P
ROOT = pow(2, (P - 1) // 4, P)

def add(a, b):
    m, n = (a[1] - a[0]) * (b[1] - b[0]) % P, (a[1] + a[0]) * (b[1] + b[0]) % P
    c, d = 2 * a[3] * b[3] * D % P, 2 * a[2] * b[2] % P
    e, f, g, h = n - m, d - c, d + c, n + m
    return e * f % P, g * h % P, f * g % P, e * h % P

def times(n, a):
    out = (0, 1, 1, 0)
    while n:
        if n & 1: out = add(out, a)
        a, n = add(a, a), n >> 1
    return out

def base():
    y = 4 * pow(5, P - 2, P) % P
    xx = (y * y - 1) * pow(D * y * y + 1, P - 2, P) % P
    x = pow(xx, (P + 3) // 8, P)
    if (x * x - xx) % P: x = x * ROOT % P
    if x & 1: x = P - x
    return x, y, 1, x * y % P

BASE = base()

def packed(a):
    z = pow(a[2], P - 2, P)
    return ((a[1] * z % P) | ((a[0] * z % P & 1) << 255)).to_bytes(32, "little")

def number(*parts): return int.from_bytes(hashlib.sha512(b"".join(parts)).digest(), "little")

class Key:
    def __init__(self, name):
        h = hashlib.sha512(name.encode()).digest()
        h = hashlib.sha512(h[:32]).digest()
        self.n = int.from_bytes(h[:32], "little") & ((1 << 254) - 8) | (1 << 254)
        self.prefix = h[32:]
        self.public = packed(times(self.n, BASE))
        self.described = {"keytype": "ed25519", "keyval": {"public": base64.b64encode(self.public).decode()}}
        self.id = hashlib.sha256(canonical(self.described)).hexdigest()

    def sign(self, text):
        r = number(self.prefix, text) % L
        start = packed(times(r, BASE))
        return start + ((r + number(start, self.public, text) * self.n) % L).to_bytes(32, "little")

def canonical(x): return json.dumps(x, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()

# ---- Repositories ----

ROLES = ["mirrors", "root", "snapshot", "targets", "timestamp"]

class Repository:
    """Its files are in `files`, by path, once `write` was called."""

    def __init__(self):
        self.files, self.entries, self.version = {}, [], 1
        self.keys = {r: [Key("%s %d" % (r, i)) for i in range(3 if r == "root" else 1)] for r in ROLES}
        self.threshold = {r: 2 if r == "root" else 1 for r in ROLES}
        self.root_version, self.root_signers = 1, self.keys["root"]
        self.mirrors, self.expires = [], "2100-01-01T00:00:00Z"

    def add(self, path, text, when):
        """Adds a file to the index."""
        self.entries.append((path, text.encode(), when))

    def package(self, name, version, when, cabal="", archive=True):
        """Adds a package, with an archive that has nothing but its .cabal file."""
        text = "cabal-version: 1.10\nname: %s\nversion: %s\nbuild-type: Simple\n%s" % (name, version, cabal)
        data = b""
        if archive:
            data = packed_archive([("%s-%s/%s.cabal" % (name, version, name), text.encode(), when)])
            self.files["package/%s-%s.tar.gz" % (name, version)] = data
        self.add("%s/%s/%s.cabal" % (name, version, name), text, when)
        target = {"<repo>/package/%s-%s.tar.gz" % (name, version): facts(data)}
        self.add("%s/%s/package.json" % (name, version), canonical({"signatures": [], "signed": {"_type": "Targets", "expires": None, "targets": target, "version": 0}}).decode(), when)

    def signed(self, body, signers): return canonical({"signatures": [{"keyid": k.id, "method": "ed25519", "sig": base64.b64encode(k.sign(canonical(body))).decode()} for k in signers], "signed": body})

    def write(self):
        """Makes the index and the signed files."""
        f = self.files
        tar = plain_archive(self.entries)
        f["01-index.tar.gz"] = append_friendly_gzip(tar)
        # The list for those who don't check signatures.
        f["00-index.tar.gz"] = gzip.compress(tar, mtime=0)
        keys = {k.id: k.described for r in ROLES for k in self.keys[r]}
        roles = {r: {"keyids": [k.id for k in self.keys[r]], "threshold": self.threshold[r]} for r in ROLES}
        f["root.json"] = self.signed({"_type": "Root", "expires": self.expires, "keys": keys, "roles": roles, "version": self.root_version}, self.root_signers)
        f["mirrors.json"] = self.signed({"_type": "Mirrorlist", "expires": self.expires, "mirrors": [{"urlbase": m} for m in self.mirrors], "version": 1}, self.keys["mirrors"])
        meta = {"<repo>/" + n: facts(f[n]) for n in ["root.json", "mirrors.json", "01-index.tar.gz"]}
        meta["<repo>/01-index.tar"] = facts(tar)
        self.snapshot(meta)
        self.version += 1
        return self

    def snapshot(self, meta):
        f = self.files
        f["snapshot.json"] = self.signed({"_type": "Snapshot", "expires": self.expires, "meta": meta, "version": self.version}, self.keys["snapshot"])
        self.timestamp()

    def timestamp(self, version=None, signers=None, kind="Timestamp"):
        about = {"<repo>/snapshot.json": facts(self.files["snapshot.json"])}
        self.files["timestamp.json"] = self.signed({"_type": kind, "expires": self.expires, "meta": about, "version": version or self.version}, signers or self.keys["timestamp"])

def facts(data): return {"hashes": {"md5": hashlib.md5(data).hexdigest(), "sha256": hashlib.sha256(data).hexdigest()}, "length": len(data)}

def plain_archive(entries):
    out = io.BytesIO()
    for path, data, when in entries:
        t = tarfile.TarInfo(path)
        t.size, t.mtime, t.mode, t.uname, t.gname = len(data), when, 0o644, "Hackage", "Hackage"
        out.write(t.tobuf(tarfile.USTAR_FORMAT) + data + bytes(-len(data) % 512))
    out.write(bytes(1024))
    return out.getvalue()

def packed_archive(entries): return gzip.compress(plain_archive(entries), mtime=0)

def packed_package(name, version, rest, **files):
    """The archive of a package. REST is its .cabal file after the first three lines."""
    top = "%s-%s/" % (name, version)
    files = {name + ".cabal": "cabal-version: 2.4\nname: %s\nversion: %s\n%s" % (name, version, rest), **{n + ".hs": t for n, t in files.items()}}
    return packed_archive([(top + n, t.encode(), 1600000000) for n, t in files.items()])

def append_friendly_gzip(data):
    """Compressed so that what is added at the end changes nothing before it."""
    c = zlib.compressobj(6, zlib.DEFLATED, 31)
    parts = [c.compress(data[i:i + 8192]) + c.flush(zlib.Z_SYNC_FLUSH) for i in range(0, max(len(data) - 1024, 0) // 8192 * 8192, 8192)]
    return b"".join(parts) + c.compress(data[max(len(data) - 1024, 0) // 8192 * 8192:]) + c.flush()

# ---- The server ----

class Server:
    """Serves the files in `files`, by path, and notes what is asked for in `requests`.

    `rules` maps a path to what is done to its answers, one after the other; the last one stays.
    With `etags`, answers name the version of a file, and those who have it are told so. cabal asks with
    the path of its note about the version instead of the note (a bug), so this server looks there."""

    def __init__(self):
        self.files, self.rules, self.requests, self.ranges, self.etags = {}, {}, [], True, False
        self.lock = threading.Lock()
        outer = self

        class Handler(http.server.BaseHTTPRequestHandler):
            protocol_version = "HTTP/1.1"
            def log_message(self, *_): pass
            def do_GET(self): outer.answer(self)

        class Quiet(http.server.ThreadingHTTPServer):
            request_queue_size = 128
            # Those who ask may go away before they have read the answer.
            def handle_error(self, *_): pass

        self.kind, self.handler = Quiet, Handler
        self.http = Quiet(("127.0.0.1", 0), Handler)
        self.port = self.http.server_address[1]
        self.url = "http://localhost:%d/" % self.port
        threading.Thread(target=self.http.serve_forever, daemon=True).start()

    def encrypt(self, name, folder):
        """Serves the same with TLS too, as the computer NAME. Returns the port, and the file with the certificate."""
        about, key, certificate = [folder + "/" + n for n in ("request", "key.pem", "certificate.pem")]
        open(about, "w").write("[req]\ndistinguished_name=who\nx509_extensions=more\nprompt=no\n[who]\nCN=%s\n[more]\nsubjectAltName=DNS:%s\n" % (name, name))
        subprocess.run(["/usr/bin/openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2", "-config", about, "-keyout", key, "-out", certificate], check=True, capture_output=True)
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(certificate, key)
        server = self.kind(("127.0.0.1", 0), self.handler)
        server.socket = context.wrap_socket(server.socket, server_side=True, do_handshake_on_connect=False)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        return server.server_address[1], certificate

    def answer(self, h):
        path = h.path.lstrip("/")
        known = h.headers["If-None-Match"]
        if known and known.endswith(".etag") and os.path.exists(known): h.headers.replace_header("If-None-Match", open(known).read())
        heads = ["%s: %s" % (k, h.headers[k]) for k in ["User-Agent", "Cache-Control", "Range", "If-None-Match", "Authorization"] if h.headers[k]]
        with self.lock:
            self.requests.append(" ".join([path] + heads))
            todo = self.rules.get(path, [""])
            rule = todo.pop(0) if len(todo) > 1 else todo[0]
        data = self.files.get(path)
        code, more = 200, {}
        if data is None or rule == "404": code, data = 404, b"not found\n"
        elif rule == "corrupt": data = data[:-1] + bytes([data[-1] ^ 1])
        elif rule == "short": data = data[:-1]
        elif rule == "long": data += b"x"
        elif rule == "slow": time.sleep(1)
        elif rule: data = rule.encode()
        r = re.fullmatch(r"bytes=([0-9]+)-([0-9]+)", h.headers["Range"] or "")
        if r and code == 200 and self.ranges:
            a, b = int(r[1]), min(int(r[2]) + 1, len(data))
            code, more, data = 206, {"Content-Range": "bytes %d-%d/%d" % (a, b - 1, len(data))}, data[a:b]
        if self.etags and code == 200:
            # The same whatever port the server has.
            tag = '"%s"' % hashlib.md5(data.replace(b"localhost:%d" % self.port, b"localhost")).hexdigest()
            more["ETag"] = tag
            if h.headers["If-None-Match"] == tag: code, data = 304, b""
        h.send_response(code)
        for k, v in more.items(): h.send_header(k, v)
        h.send_header("Content-Length", str(len(data)))
        h.end_headers()
        try: h.wfile.write(data)
        except OSError: pass

class Proxy:
    """Passes requests on to a server, whatever computer they name. It passes either only `https`, for which it gets the server's encrypted PORT, or else only `http`.
    `seen` has the methods of all requests."""

    def __init__(self, server, port=None):
        self.seen = []
        outer = self

        class Handler(http.server.BaseHTTPRequestHandler):
            def log_message(self, *_): pass
            def refuse(self, why):
                self.send_response(405, why)
                self.send_header("Content-Length", "0")
                self.end_headers()
            def do_GET(self):
                outer.seen.append("GET")
                if port: return self.refuse("CONNECT required")
                self.path = "/" + self.path.split("/", 3)[3]
                server.answer(self)
            def do_CONNECT(self):
                outer.seen.append("CONNECT")
                if not port: return self.refuse("no CONNECT")
                self.send_response(200, "Connection established")
                self.end_headers()
                with socket.create_connection(("127.0.0.1", port)) as far:
                    both = {self.connection: far, far: self.connection}
                    while True:
                        for s in select.select(list(both), [], [], 30)[0] or [None]:
                            data = s.recv(65536) if s else b""
                            if not data: return
                            both[s].sendall(data)

        self.http = server.kind(("127.0.0.1", 0), Handler)
        self.url = "http://127.0.0.1:%d" % self.http.server_address[1]
        threading.Thread(target=self.http.serve_forever, daemon=True).start()
