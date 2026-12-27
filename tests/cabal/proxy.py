#!/usr/bin/env python3
"""Fetches indexes, archives, project files and git repositories through proxies: one that passes only https, as some networks have it, and one that passes only http.
The original can't use the first. So nothing is recorded here: through each proxy our cabal has to do and say the same as without one.

    proxy.py [--shown N] [NAME..]
"""
import json, os, re, shutil, subprocess, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from places import OURS
from repository import Proxy, packed_package
from update import LIBRARY, World, differences

NAME = "repo.example"

class Behind(World):
    """A world whose server is called NAME, which only the proxy can find. PASSES says what that lets through."""

    def __init__(self, passes):
        super().__init__(OURS)
        port, certificate = self.server.encrypt(NAME, self.home)
        self.proxy = Proxy(self.server, port if passes == "https" else None)
        self.server.url = "http://%s/" % NAME
        self.config()
        self.more = {"http_proxy": self.proxy.url, "CURL_CA_BUNDLE": certificate, "GIT_SSL_CAINFO": certificate}
        if passes != "http alone": self.more["https_proxy"] = self.proxy.url

def index(w):
    w.repo.write()
    w.update()
    w.update()
    w.grow()
    w.update()

def archives(w):
    w.repo.write()
    w.fetch()
    w.run(["get", "foo-1.0", "--destdir", w.home + "/got"], "empty")
    w.server.rules = {"package/bar-baz-0.2.0.1.tar.gz": ["404"]}
    w.run(["get", "bar-baz"], "empty")

def project(w):
    w.config([], 0, "False")
    w.repo.write()
    w.update()
    w.repo.files["lib-1.0.tar.gz"] = packed_package("lib", "1.0", LIBRARY)
    w.serve(more="constraints: foo < 2\n")
    w.put("p.cabal", "cabal-version: 2.4\nname: p\nversion: 1\n" + LIBRARY + "  build-depends: lib, foo\n")
    w.build("--dry-run", project="import: URL/more.config\npackages: . URL/lib-1.0.tar.gz")
    w.build("--dry-run", project="packages: . URL/none.tar.gz")

def git(w):
    """A server that only gives files is enough for git."""
    w.repo.write()
    w.update()
    d = w.home + "/lib"
    os.makedirs(d)
    open(d + "/lib.cabal", "w").write("cabal-version: 2.4\nname: lib\nversion: 1.0\n" + LIBRARY)
    env = {"HOME": w.home, "PATH": "/usr/bin:/bin", "GIT_CONFIG_NOSYSTEM": "1", **{"GIT_%s_%s" % (who, what): x for who in ("AUTHOR", "COMMITTER") for what, x in (("NAME", "a"), ("EMAIL", "a@example.org"), ("DATE", "1600000000 +0000"))}}
    for args in (["init", "-q", "-b", "main"], ["add", "."], ["commit", "-q", "-m", "x"], ["update-server-info"]): subprocess.run(["git", *args], cwd=d, env=env, check=True)
    commit = subprocess.run(["git", "rev-parse", "HEAD"], cwd=d, env=env, check=True, capture_output=True, text=True).stdout.strip()
    for top, _, files in os.walk(d + "/.git"):
        for n in files: w.repo.files["lib.git/" + os.path.relpath(os.path.join(top, n), d + "/.git")] = open(os.path.join(top, n), "rb").read()
    w.repo.files["lib.git/info/refs?service=git-upload-pack"] = w.repo.files["lib.git/info/refs"]
    w.build("--dry-run", project="packages:\nsource-repository-package\n  type: git\n  location: URL/lib.git\n  tag: " + commit)

def main():
    args = sys.argv[1:]
    shown = int(args.pop(args.index("--shown") + 1)) if "--shown" in args else 10
    names = [a for a in args if not a.startswith("--")]
    good = total = 0
    for what in (index, archives, project, git):
        if names and what.__name__ not in names: continue
        steps = []
        for make in (lambda: World(OURS), lambda: Behind("https"), lambda: Behind("http"), lambda: Behind("http alone")):
            w = make()
            try: what(w)
            finally:
                w.server.http.shutdown()
                shutil.rmtree(w.home)
            # git's own questions aren't compared.
            for s in w.steps: s["requests"] = [r for r in s["requests"] if not r.startswith("lib.git/")]
            # The names of copies have a hash of the address.
            if what is git: w.steps = json.loads(re.sub("lib-[0-9a-f]{64}", "lib-HASH", json.dumps(w.steps)))
            steps.append((w.steps, getattr(w, "proxy", None)))
        for (got, proxy), kind in zip(steps[1:], ("https", "http", "http alone")):
            for i, (a, b) in enumerate(zip(steps[0][0], got)):
                # What is said about a failure names the address that was asked.
                if kind == "https": b["err"] = b["err"].replace("https://", "http://")
                d = differences(a, b)
                total += 1
                good += not d
                if d: print("-- %s, a proxy for %s, step %d: %s\n%s" % (what.__name__, kind, i + 1, a["args"], "\n".join("   " + x for x in d[:shown])))
            # What the proxy refuses once, isn't worth another question for each file. A file that isn't there is asked for once more.
            seen = {m: proxy.seen.count(m) for m in ("CONNECT", "GET")}
            total += 1
            if not {"https": seen["GET"], "http alone": seen["CONNECT"]}.get(kind, 0) or what in (archives, project) and kind == "https": good += 1
            else: print("-- %s, a proxy for %s: asked in vain, %s" % (what.__name__, kind, seen))
    print("proxy: %d of %d steps the same as without a proxy" % (good, total))
    sys.exit(0 if good == total else 1)

if __name__ == "__main__": main()
