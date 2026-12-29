#!/usr/bin/env python3
"""Runs `cabal update` and downloads of packages against small repositories of our own, and compares
what cabal prints, asks for and leaves behind with what the original did, which is kept in `update.json`.

    update.py [--again] [--shown N] [NAME..]

The programs are those in places.py: out/cabal unless the environment names another.
"""
import difflib, hashlib, json, os, re, shutil, subprocess, sys, tempfile, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import places
from places import ANSWERS, CABAL, GHC, OURS
from repository import Key, Repository, Server, canonical, facts, packed_archive, packed_package

DAY = 86400
START = 1600000000

def under_its_name(text):
    """What the original says under its own name. nix runs it under a longer one, so that its lines break elsewhere."""
    out, lines = [], text.split("\n")
    while lines:
        line = lines.pop(0)
        if line.startswith("Error: .cabal-wrapped: "):
            words = line.split(" ")
            # The next line belongs to this one if there was no room for its first word.
            while lines and lines[0] and len(line) + len(lines[0].split(" ")[0]) + 2 > 79:
                line = lines.pop(0)
                words += line.split(" ")
            words[1], line = "cabal:", ""
            for w in words:
                if line and len(line) + len(w) + 2 > 79:
                    out.append(line)
                    line = w
                else: line += " " * bool(line) + w
        out.append(line)
    return "\n".join(out)

class World:
    """A home directory, a repository with three packages, and its server."""

    def __init__(self, program):
        self.program, self.server, self.steps, self.changes, self.addresses = program, Server(), [], 0, set()
        self.home, self.language, self.more = tempfile.mkdtemp(prefix="fhc-", dir="/tmp"), None, {}
        self.repo = r = Repository()
        self.cache = self.home + "/cache/test.repo"
        os.makedirs(self.home + "/empty")
        self.config()
        r.package("foo", "1.0", START)
        r.package("foo", "1.1", START + DAY)
        r.package("bar-baz", "0.2.0.1", START + 2 * DAY)

    def config(self, keys=None, threshold=2, secure="True", more=""):
        keys = [k.id for k in self.repo.keys["root"]] if keys is None else keys
        with open(self.home + "/config", "w") as f:
            f.write("repository test.repo\n  url: %s\n  secure: %s\n  root-keys: %s\n  key-threshold: %d\n%sremote-repo-cache: %s/cache\n" % (self.server.url, secure, " ".join(keys), threshold, more, self.home))

    def grow(self):
        """Adds packages, so that there is something new."""
        r = self.repo
        n = r.version
        r.package("foo", "2.%d" % n, START + 10 * n * DAY)
        r.add("foo/1.0/foo.cabal", "name: foo\nversion: 1.0\n-- revised\n", START + 10 * n * DAY + 60)
        for i in range(300): r.package("many", "%d.%d" % (n, i), START + 10 * n * DAY + 100 + i, archive=False)
        return r.write()

    def update(self, *args, first=()): self.run([*first, "update", *args], "empty")

    def plan(self, *args):
        """Plans a package that needs `lib` from the repository."""
        d = self.home + "/user"
        if not os.path.exists(d):
            os.makedirs(d)
            open(d + "/user.cabal", "w").write("cabal-version: 2.4\nname: user\nversion: 1\nlibrary\n  build-depends: lib\n  default-language: Haskell2010\n")
        self.run(["build", "--dry-run", *args], "user")

    def fetch(self, *args, **rules):
        """Downloads five packages. RULES says what the server does to some of them. Nothing of earlier downloads is left."""
        d = self.home + "/fetching"
        if not os.path.exists(d):
            for name, needs in (("one", ""), ("two", ""), ("three", "one, two"), ("four", ""), ("five", "four")):
                self.repo.package(name, "1.0", START + 5 * DAY, "library\n  build-depends: %s\n  default-language: Haskell2010\n" % needs)
            self.repo.write()
            self.update()
            os.makedirs(d)
            open(d + "/fetching.cabal", "w").write("cabal-version: 2.4\nname: fetching\nversion: 1\nlibrary\n  build-depends: three, five\n  default-language: Haskell2010\n")
        for name in ("one", "two", "three", "four", "five"): shutil.rmtree(self.file(name), ignore_errors=True)
        self.server.rules = {"package/%s-1.0.tar.gz" % n: r for n, r in rules.items()}
        self.run(["build", "--only-download", *args], "fetching")

    def put(self, path, text):
        """Writes a file of the project `p`. URL/ stands for the server."""
        path = self.home + "/p/" + path
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, "w").write(text.replace("URL/", self.server.url))

    def serve(self, **files):
        for n, t in files.items(): self.repo.files[n + ".config"] = t.replace("URL/", self.server.url).encode()

    def build(self, *args, project=None, **how):
        """Plans the project `p`, after a change of its project file. A comment makes that file new, so that it is read."""
        if project is not None:
            self.changes += 1
            self.put("cabal.project", project + "\n-- %d\n" % self.changes)
            self.addresses |= {a for a in open(self.home + "/p/cabal.project").read().split() if "://" in a}
        self.run(["build", *args], "p", **how)

    def host(self): return self.server.url.split("/")[2]

    def left(self):
        """The files in the project's directory for what comes from the network, and the plan."""
        d = self.home + "/p/dist-newstyle/"
        out = {"src/" + n.replace("fhc-" + self.home[9:], "HOME"): "there" for n in (os.listdir(d + "src") if os.path.isdir(d + "src") else [])}
        if os.path.exists(d + "cache/plan.json"):
            text = open(d + "cache/plan.json").read().replace(self.home, "").replace(self.host(), "localhost")
            out["plan.json"] = hashlib.sha256(text.encode()).hexdigest()[:16]
        return out

    def run(self, args, where, silent=False):
        """Runs the program and notes what came of it, unless `silent`."""
        s = self.server
        s.files, s.requests = dict(self.repo.files), []
        env = {"HOME": self.home, "PATH": "/usr/bin:/bin:" + os.path.dirname(GHC), "CABAL_CONFIG": self.home + "/config", **self.more}
        # Linux may lack this language. Without one, programs print a question mark there for a letter such as é.
        if self.language or sys.platform != "darwin": env["LANG"] = self.language if sys.platform == "darwin" else "C.UTF-8"
        t = time.time()
        p = subprocess.run([self.program, *args], cwd=self.home + "/" + where, env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace")
        step = {"args": " ".join(args), "out": places.without_ticker(p.stdout), "err": places.without_ticker(p.stderr), "code": p.returncode, "requests": s.requests, "files": {}, "ms": round((time.time() - t) * 1000)}
        for d, _, files in os.walk(self.home + "/cache"):
            for n in files:
                path = os.path.join(d, n)
                data = open(path, "rb").read()
                step["files"][os.path.relpath(path, self.home + "/cache")] = "as served" if data == s.files.get(n) else "there" if self.home.encode() in data else hashlib.sha256(data).hexdigest()[:16]
        if where == "p": step["files"].update(self.left())
        if silent: return
        if os.listdir(self.home + "/empty"): step["files"]["(current directory)"] = str(sorted(os.listdir(self.home + "/empty")))
        # Our cabal downloads several packages at once.
        if args[0] == "build": s.requests.sort()
        text = json.dumps(step).replace(self.home, "@HOME@").replace(self.host(), "localhost:PORT")
        # The names of archives have a hash of the address.
        for a in self.addresses: text = text.replace(hashlib.sha256(a.encode()).hexdigest(), "HASH")
        step = json.loads(text)
        # What DNS says depends on the network. The reason can be on a line of its own.
        step["err"] = re.sub(r"[^\n]*_mirrors lookup[^\n]*\n(\([^\n]*\)\n)?|[^\n]*No mirrors found[^\n]*\n", "", step["err"])
        # Where in its source a Haskell program gave up.
        step["err"] = re.sub(r"\nCallStack \(from HasCallStack\):(\n  .*)*", "", step["err"])
        step["err"] = under_its_name(step["err"])
        # How long curl tried.
        step["err"] = re.sub(r"after \d+ ms", "after N ms", step["err"])
        self.steps.append(step)

    def cache_gone(self): shutil.rmtree(self.home + "/cache", ignore_errors=True)

    def file(self, name): return self.cache + "/" + name

    def damage(self, name, change, seen=False):
        """Changes a file, without making it look newer unless `seen`."""
        path = self.file(name)
        when = os.stat(path)
        data = open(path, "rb").read()
        open(path, "wb").write(change(data))
        if not seen: os.utime(path, ns=(when.st_atime_ns, when.st_mtime_ns))
        return data

# ---- What is tried ----

def news(w):
    w.repo.write()
    w.update()
    w.update()
    w.grow()
    w.update()
    w.update("test.repo,2020-09-14T00:00:00Z")
    w.grow()
    w.update("test.repo,HEAD")
    w.update("-v0")

def arguments(w):
    w.repo.write()
    for args in [["other"], ["test.repo,yesterday"], ["test.repo", "a", "b,HEAD"], ["test.repo,@1600000000"], ["test.repo,1970-01-01T00:00:01Z"], [""], ["test.repo", "test.repo,x"]]: w.update(*args)

def nothing_configured(w):
    open(w.home + "/config", "w").write("remote-repo-cache: %s/cache\n" % w.home)
    w.update()
    w.update("test.repo")

def first_keys(w):
    w.repo.write()
    keys = [k.id for k in w.repo.keys["root"]]
    w.config(keys[:1])
    w.update()
    w.config(["00" * 32] + keys[1:])
    w.update()
    w.cache_gone()
    w.config([], 0)
    w.update()

def wrong_once(w):
    w.repo.write()
    w.update()
    for name in ["timestamp.json", "snapshot.json", "01-index.tar.gz"]:
        for rule in ["corrupt", "short", "long", "404", "<html>no</html>", "{\"signed\":{},\"signatures\":[]}"]:
            w.grow()
            w.server.rules = {name: [rule, ""]}
            w.update()
            w.server.rules = {}
            w.update()

def wrong_always(w):
    w.repo.write()
    for name in ["root.json", "timestamp.json", "snapshot.json", "mirrors.json", "01-index.tar.gz"]:
        for rule in ["corrupt", "short", "long", "404", "", "[1, 2", "\"text\"", "{\"signatures\":3,\"signed\":{\"_type\":\"Other\"}}"]:
            w.server.rules = {name: [rule]}
            w.update()
            if name == "root.json" or rule == "": w.cache_gone()

def bad_json(w):
    w.repo.write()
    for text in ["<html>", " x", "[", "{", "[1", "[1 ", "[123456789012345", "[-", "[-0", "[0", "[01]", "[1,", "[1,2 ", "[1,2, ", "{\"a\"", "{\"a\" 1}", "{\"a\":", "{\"a\":1", "{\"a\":\"b\"", "{\"a\":\"b\" x", "{\"a\":[] ",
                 "{\"a\":1,", "{\"a\":1,\"b\":2", "{\"a\":1,\"b\":2 ,", "{x}", "{ ", "\"a", "\"a\\n\"", "\"", "nul", "\n\n [\t]x", "null", "true ", "{\"keys\":{}}"]:
        w.server.rules = {"root.json": [text]}
        w.update()
        w.cache_gone()

def signatures(w):
    r = w.repo.write()
    w.update()
    w.grow()
    for change in [lambda: r.timestamp(signers=[Key("nobody")]), lambda: r.timestamp(signers=r.keys["snapshot"]), lambda: r.timestamp(signers=[]), lambda: r.timestamp(version=1),
                   lambda: r.timestamp(signers=r.keys["timestamp"] * 2), lambda: r.timestamp(kind="Snapshot"), lambda: r.timestamp(signers=r.keys["timestamp"] + r.keys["root"])]:
        change()
        w.update()

def new_keys(w):
    r = w.repo.write()
    w.update()
    old = r.keys["root"]
    # The old keys and the new ones sign a new file of keys.
    r.keys["root"], r.root_version, r.root_signers = [Key("new %d" % i) for i in range(3)], 2, old[:2] + [Key("new 0")]
    r.files["root.json"] = b""
    w.grow()
    w.update()
    r.root_signers = old[:1] + r.keys["root"]
    w.grow()
    w.update()
    # Other keys for the rest.
    r.keys["root"], r.root_signers, r.root_version = old, old, 3
    r.keys["timestamp"], r.keys["snapshot"] = [Key("t")], [Key("s")]
    w.grow()
    w.update()
    w.update()

def unsigned_new_keys(w):
    r = w.repo.write()
    w.update()
    r.keys["root"], r.root_version = [Key("new %d" % i) for i in range(3)], 2
    r.root_signers = r.keys["root"]
    w.grow()
    w.update()

def mirrors(w):
    r = w.repo
    r.mirrors = [w.server.url + "one/", w.server.url + "two"]
    r.write()
    w.update()
    w.grow()
    for n in list(r.files): r.files["two/" + n] = r.files[n]
    w.server.rules = {n: ["404"] for n in ["timestamp.json", "one/timestamp.json"]}
    w.update()
    r.mirrors = [w.server.url + "three/"]
    w.server.rules = {}
    w.grow()
    w.update()

def no_ranges(w):
    w.server.ranges = False
    w.repo.write()
    w.update()
    w.grow()
    w.update()

def damaged_files(w):
    w.repo.write()
    w.update()
    for name, change in [("01-index.tar", lambda d: b"x" + d[1:]), ("01-index.tar", lambda d: d + b"y"), ("01-index.tar", lambda d: d[:-1024]), ("01-index.tar", lambda d: b""),
                         ("01-index.tar.gz", lambda d: d[:100] + b"zzz" + d[103:]), ("01-index.tar.gz", lambda d: d + bytes(90000)), ("01-index.tar.gz", lambda d: d + bytes(900000)), ("01-index.tar.gz", lambda d: b""),
                         ("01-index.tar.idx", lambda d: b"zz"), ("01-index.cache", lambda d: b"zz" + d), ("01-index.cache", lambda d: d[:-9]),
                         ("snapshot.json", lambda d: d[:-3]), ("root.json", lambda d: d[:-3])]:
        w.grow()
        good = w.damage(name, change)
        w.update()
        if name.endswith("json"): open(w.file(name), "wb").write(good)
    for name in ["01-index.tar", "01-index.tar.gz", "01-index.tar.idx", "01-index.cache", "01-index.timestamp", "mirrors.json", "snapshot.json", "timestamp.json", "root.json"]:
        w.grow()
        if os.path.exists(w.file(name)): os.remove(w.file(name))
        w.update()

def another_index(w):
    w.repo.write()
    w.update()
    w.repo.entries = []
    w.repo.package("other", "3", START + 50 * DAY)
    w.repo.write()
    w.update()

def too_old(w):
    w.repo.expires = "2020-01-01T00:00:00Z"
    w.repo.write()
    w.update()
    w.grow()
    w.update(first=["--ignore-expiry"])
    w.repo.expires = None
    w.grow()
    w.update(first=["--ignore-expiry"])

def reading(w):
    """What a plan makes of the files."""
    w.repo.package("lib", "1.0", START + 5 * DAY, "library\n  default-language: Haskell2010\n")
    w.repo.package("lib", "1.0.0.0.1", START + 6 * DAY, "library\n  default-language: Haskell2010\n")
    w.repo.add("foo/preferred-versions", "foo >= 1.1 && < 3\nfoo:sub <2\n", START + 7 * DAY)
    w.plan()
    w.repo.write()
    w.update()
    w.plan()
    # Where something is wrong before the end of the file, the original can't write a new one: it still
    # has the old one open. So this only takes away from the end.
    for n in [0, 3, 10, 20, 26, 40, -1, -5, -12, -20, -30, -40, -50, -65, -70, -80, -90, -100, -110, -120, -130, -140]:
        w.damage("01-index.cache", lambda d: d[:n], seen=True)
        w.plan()
    good = w.damage("01-index.timestamp", lambda d: b"zz", seen=True)
    w.plan()
    open(w.file("01-index.timestamp"), "wb").write(good)
    for name in ["01-index.cache", "01-index.tar"]:
        os.rename(w.file(name), w.file(name) + ".gone")
        w.plan()
        os.rename(w.file(name) + ".gone", w.file(name))
    w.damage("01-index.cache", lambda d: b"zz", seen=True)
    os.remove(w.file("01-index.tar"))
    w.plan()

def odd_entries(w):
    r = w.repo
    r.add("foo/preferred-versions", "foo >= 1.1 && < 3 || ==5.*\n-- foo > 7\nnonsense here\nbar\nbar-baz ^>= 1.2.3 || (> 4)\n", START + 3 * DAY)
    r.add("foo/preferred-versions", "foo:sub <2\nfoo:{foo,sub,other} ==1.0\nfoo == {1.0, 1.1}\nfoo ^>= {1.2}\nfoo -any\nfoo -none\n", START + 4 * DAY)
    r.add("bar-baz/preferred-versions", "", START + 5 * DAY)
    r.add("1-2/preferred-versions", "foo <1\n", START + 5 * DAY)
    for v in ["1.2.3.4.5", "65534", "65535.1", "70000.1.2.3", "1.65535", "20201231", "0"]: r.package("long", v, START + 6 * DAY)
    r.package("long", "x", START + 7 * DAY)
    r.package("la-long-", "1", START + 7 * DAY)
    r.package("a" * 30 + "-" + "b" * 30, "1.0", START + 8 * DAY)
    r.add("readme", "text", START + 9 * DAY)
    r.add("a/b/c/d.cabal", "text", START + 9 * DAY)
    r.add("foo/3.0/other.cabal", "text", START + 9 * DAY)
    r.add("foo/3.0/foo.txt", "text", 0)
    r.write()
    w.update()
    w.grow()
    w.update()

def old_index_first(w):
    r = w.repo.write()
    r.snapshot({"<repo>/" + n: facts(r.files[n]) for n in ["root.json", "mirrors.json", "01-index.tar.gz"]})
    w.update()
    r.snapshot({"<repo>/" + n: facts(r.files[n]) for n in ["root.json", "mirrors.json"]})
    w.update()

def downloads(w):
    w.fetch()
    w.run(["build", "--only-download"], "fetching")
    w.fetch("-v0")
    w.fetch("-j1")
    w.fetch("--offline")
    for rule in ["404", "corrupt", "short", "long", "slow", "<html>no</html>"]:
        w.fetch(four=[rule])
        w.fetch(one=[rule, ""], four=[rule, rule, ""])
    w.fetch(one=["404"], two=["corrupt"], five=["short"])
    w.fetch("--keep-going", one=["404"], two=["corrupt"], five=["short"])

def downloads_from_mirrors(w):
    w.repo.mirrors = [w.server.url + "one/"]
    w.fetch()
    for n in list(w.repo.files): w.repo.files["one/" + n] = w.repo.files[n]
    for rule in ["404", "corrupt", "short", "long"]: w.fetch(four=[rule], one=[rule, ""])
    w.server.ranges = False
    w.fetch(four=["404"])

def other_curls(w):
    """Downloads with a `curl` that doesn't know `--parallel`, and with one that mixes a progress meter into what it was asked to print. Nothing answers under the mirror's address."""
    w.repo.mirrors = [w.server.url + "nowhere/"]
    os.makedirs(w.home + "/tools")
    w.more = {"PATH": w.home + "/tools:/usr/bin:/bin:" + os.path.dirname(GHC)}
    parallel = "case \" $* \" in *\" --parallel \"*) %s ;; esac\nexec /usr/bin/curl \"$@\"\n"
    for how in ["echo 'curl: option --parallel: is unknown' >&2; exit 2",
                "/usr/bin/curl \"$@\" 2>&1 > /dev/null | sed 's/^/100 --  1359k     0    89    32  --:--:-- --:--:-- --:--:-- 2692k      /' >&2; exit 0"]:
        with open(w.home + "/tools/curl", "w") as f: f.write("#!/bin/sh\n" + parallel % how)
        os.chmod(w.home + "/tools/curl", 0o755)
        w.fetch()
        w.fetch("--keep-going", four=["404"])

def unsigned(w):
    """A repository without signatures."""
    lib = "library\n  default-language: Haskell2010\n"
    w.config(secure="False")
    w.plan()
    w.repo.package("lib", "1.0", START + 5 * DAY, lib)
    w.repo.write()
    w.update()
    w.update()
    w.config([], 0, "False")
    w.server.etags = True
    for _ in range(2): w.update()
    w.plan()
    w.repo.package("lib", "1.1", START + 6 * DAY, lib)
    w.repo.write()
    w.update("test.repo,2020-09-14T00:00:00Z")
    w.plan("--index-state=2020-09-14T00:00:00Z")
    w.repo.add("lib/1.1/lib.cabal", "cabal-version: 2.4\nname: lib\nversion: 1.1\nx-revision: 1\n" + lib + "  buildable: False\n", START + 7 * DAY)
    w.repo.add("lib/preferred-versions", "lib <1.1\n", START + 7 * DAY)
    w.repo.write()
    w.update()
    w.plan()
    for rule in ["404", "<html>no</html>", "short", "long", "corrupt"]:
        w.server.rules = {"00-index.tar.gz": [rule]}
        w.update()
        w.plan()
        w.server.rules = {}
        w.update()
    for name in ["00-index.tar.gz", "00-index.tar.gz.etag", "00-index.tar", "00-index.cache"]:
        if os.path.exists(w.file(name)): os.remove(w.file(name))
        # Without the archive, but with its list, the original goes on with its last plan; ours can't.
        if name != "00-index.tar": w.plan()
        w.update()
    w.server.etags = False
    w.update()

def unsigned_downloads(w):
    w.config([], 0, "False")
    w.fetch()
    w.run(["build", "--only-download"], "fetching")
    w.fetch("-v0")
    w.fetch("--offline")
    w.server.etags = True
    for rule in ["404", "corrupt", "short", "long", "<html>no</html>"]:
        w.fetch(four=[rule])
        w.run(["build", "--only-download"], "fetching")
        w.fetch(one=[rule, ""], four=[rule, rule, ""])
    w.fetch("--keep-going", one=["404"], two=["corrupt"], five=["short"])

LIBRARY = "library\n  default-language: Haskell2010\n"

def imports(w):
    """Project files that are imported from addresses."""
    w.config([], 0, "False")
    w.repo.write()
    w.update()
    w.put("p.cabal", "cabal-version: 2.4\nname: p\nversion: 1\n" + LIBRARY)
    plan = lambda text=None, *args: w.build("--dry-run", *args, project=text)
    w.serve(a="optimization: False\nunknown-thing: 1\n", b="package p\n  ghc-options: -Wall\n")
    for text in ["packages: .\nimport: URL/a.config", None, "packages: .\nimport: URL/a.config\noptimization: 2\nimport: URL/b.config"]: plan(text)
    plan(None, "-v1")
    # The copy is used until something else changes.
    w.serve(a="optimization: 2\n")
    plan()
    plan("packages: .\nimport: URL/a.config")
    w.server.etags = True
    for _ in range(3): plan("packages: .\nimport: URL/a.config")
    shutil.rmtree(w.home + "/p/dist-newstyle")
    plan("packages: .\nimport: URL/a.config\nimport: URL/a.config\nimport: URL/b.config")
    # What can't be had comes before what is wrong.
    plan("packages: .\nimport: URL/no.config")
    plan()
    for text in ["optimization: maybe\nimport: URL/no.config", "optimization: maybe\nimport: no.config", "import: sub/no.config", "import: a.config\nimport: URL/a.config", "import: http:/x/y", "optimization: maybe\nimport: URL/b.config",
                 "if os(nothing) || nonsense(x)\n  import: URL/no.config", "if os(nothing) || nonsense(x)\n  import: URL/b.config\nelif nonsense\n  tests: maybe\nelse\n  import: URL/a.config"]: plan("packages: .\n" + text)
    w.put("a.config", "with-compiler: ghc\n")
    plan("packages: .\nif impl(ghc)\n  import: a.config")
    plan("packages: .\nif impl(ghc)\n  import: a.config\ntests: maybe")
    # Files that import others.
    for a, b in [("import: b.config\n", ""), ("import: URL/c.config?x=1&y=/z\n", ""), ("import: URL/b.config\n", "import: URL/a.config\n"), ("tests: maybe\nimport: URL/b.config\n", "import: URL/b.config\nimport: URL/no.config\n"), ("import: URL/b.config\n", "tests: maybe\n"), ("import: URL/b.config\n", "package\n}\n")]:
        w.serve(a=a, b=b)
        plan("packages: .\nimport: URL/a.config")
    w.serve(a="if impl(ghc)\n  import: URL/b.config\nelse\n  import: URL/c.config\n", b="optimization: 2\nconstraints: base ==1\n", c="nonsense: 1\n")
    plan("packages: .\nimport: URL/a.config", "--offline")
    w.put("p.cabal", "cabal-version: 2.4\nname: p\nversion: 1\n" + LIBRARY + "  build-depends: base\n")
    plan()
    w.put("here.config", "optimization: 2\n")
    for text in ["import: file://%s/p/here.config" % w.home, "import: file:%s/p/here.config" % w.home, "import: file://%s/p/no.config" % w.home, "import: URL/a.config#other"]: plan("packages: .\n" + text)
    # Scripts ask each time.
    w.put("cabal.project", "packages: .\n")
    w.put("s.hs", "{- cabal:\nbuild-depends: base\n-}\n{- project:\nimport: URL/d.config\n-}\nmain :: IO ()\nmain = pure ()\n")
    w.serve(d="optimization: 2\nother: 1\n")
    for _ in range(2): w.build("--dry-run", "s.hs")
    w.serve(d="optimization: maybe\n")
    w.build("--dry-run", "s.hs")

def addresses(w):
    """Packages whose archives have addresses."""
    w.config([], 0, "False")
    files = w.repo.files
    w.repo.write()
    w.update()
    w.server.etags = True
    files["dir/lib-1.0.tar.gz"] = packed_package("lib", "1.0", LIBRARY + "  exposed-modules: M\n  build-depends: base\n", M="module M where\n")
    files["a-very-long-name-1.0.tar.gz?x=1/2"] = packed_package("a-very-long-name", "1.0", "")
    files["tool-1.0.tar.gz"] = packed_package("tool", "1.0", "executable tool\n  main-is: Main.hs\n  default-language: Haskell2010\n  build-depends: base\n", Main="main :: IO ()\nmain = pure ()\n")
    files["bad.tar.gz"], files["none.tar.gz"], files["wrong.tar.gz"] = b"no archive", packed_archive([]), packed_package("wrong", "1.0", "library\n  nonsense {\n")
    w.put("p.cabal", "cabal-version: 2.4\nname: p\nversion: 1\n" + LIBRARY + "  build-depends: lib\n")
    w.build("--dry-run", project="packages: . URL/dir/lib-1.0.tar.gz URL/a-very-long-name-1.0.tar.gz?x=1/2")
    # The original asks once more now, ours doesn't.
    w.build("--dry-run", silent=True)
    w.build("--dry-run")
    w.build("--dry-run", "all", project="packages: . URL/dir/lib-1.0.tar.gz URL/a-very-long-name-1.0.tar.gz?x=1/2 URL/tool-1.0.tar.gz")
    w.build("--dry-run", silent=True)
    w.build("--offline")
    w.build("--only-download")
    w.build("-v0")
    w.build()
    w.build("tool", "--dry-run")
    w.build("a-very-long-name")
    for n in os.listdir(w.home + "/p/dist-newstyle/src"):
        if n.startswith("lib"): os.utime(w.home + "/p/dist-newstyle/src/" + n, (1, 1))
        elif n.startswith("tool") and n.endswith(".gz"): os.remove(w.home + "/p/dist-newstyle/src/" + n)
    w.build()
    open(w.home + "/p/x-1.0.tar.gz", "wb").write(packed_package("x", "1.0", LIBRARY))
    for a in ["URL/no.tar.gz", "URL/bad.tar.gz", "URL/none.tar.gz", "URL/wrong.tar.gz", "http:///x.tar.gz", "http://:80/x.tar.gz", "ftp://localhost/x.tar.gz", "ftp:///x.tar.gz", "x:y.tar.gz", "file:///nothere/x.tar.gz", "file://localhost%s/p/x-1.0.tar.gz" % w.home,
              "file://%s/p/x-1.0.tar.gz" % w.home, "file://%s/p/x-1.0.tar.gz?a" % w.home, "file://%s/p" % w.home, "URL/dir/lib-1.0.tar.gz#sha256=00", "HTTP://localhost/x.tar.gz"]:
        w.build("--dry-run", "all", project="packages: " + a)
        w.build("--dry-run", "all", project="packages: .\noptional-packages: " + a)
    for words in [["URL/tool-1.0.tar.gz"], ["URL/tool-1.0.tar.gz", "nosuch"], ["x:y"], ["foo-1.0", "URL/tool-1.0.tar.gz"], ["URL/no.tar.gz"], ["--lib", "URL/dir/lib-1.0.tar.gz"], ["foo"], ["foo:x"]]:
        w.run(["install", "--dry-run", "--installdir=" + w.home + "/bin", *[x.replace("URL/", w.server.url) for x in words]], "empty")

TRIED = [imports, addresses, downloads, downloads_from_mirrors, other_curls, unsigned, unsigned_downloads, news, arguments, nothing_configured, first_keys, wrong_once, wrong_always, bad_json, signatures, new_keys, unsigned_new_keys, mirrors, no_ranges, damaged_files, another_index, too_old, reading, odd_entries, old_index_first]

def play(what, program, world):
    w = world(program)
    try: what(w)
    finally:
        w.server.http.shutdown()
        shutil.rmtree(w.home)
    return w.steps

def differences(want, got):
    out = []
    for part in ("args", "out", "err", "code"):
        a, b = str(want[part]), str(got[part])
        if a != b: out += [part + ":"] + list(difflib.unified_diff(a.split("\n"), b.split("\n"), "cabal", "ours", lineterm="", n=1))[2:]
    # Ours has asked for all archives by the time the first one turns out to be wrong.
    asked = [r for r in got["requests"] if want["code"] == 0 or r in want["requests"]] if want["args"].startswith("build") else got["requests"]
    if want["requests"] != asked: out += ["requests:"] + list(difflib.unified_diff(want["requests"], got["requests"], "cabal", "ours", lineterm="", n=1))[2:]
    a, b = want["files"], got["files"]
    return out + ["%s file: %s" % ("missing" if p not in b else "extra" if p not in a else "different", p) for p in sorted(set(a) | set(b)) if a.get(p) != b.get(p)]

def main(tried=TRIED, world=World, title="update"):
    args = sys.argv[1:]
    shown = int(args.pop(args.index("--shown") + 1)) if "--shown" in args else 10
    names = [a for a in args if not a.startswith("--")]
    os.makedirs(ANSWERS, exist_ok=True)
    kept = "%s/%s.json" % (ANSWERS, title)
    answers = json.load(open(kept)) if os.path.exists(kept) else {}
    good = total = theirs = ours = 0
    for what in tried:
        name = what.__name__
        if names and name not in names: continue
        if "--again" in args or name not in answers:
            answers[name] = play(what, CABAL, world)
            json.dump(answers, open(kept, "w"), indent=0, sort_keys=True)
        got = play(what, OURS, world)
        for i, (a, b) in enumerate(zip(answers[name], got)):
            d = differences(a, b)
            total += 1
            theirs, ours = theirs + a["ms"], ours + b["ms"]
            if d: print("-- %s, step %d: %s\n%s" % (name, i + 1, a["args"], "\n".join("   " + x for x in d[:shown])))
            else: good += 1
    print("%s: %d of %d steps the same; cabal %.1f s, ours %.1f s" % (title, good, total, theirs / 1000, ours / 1000))
    sys.exit(0 if good == total else 1)

if __name__ == "__main__": main()
