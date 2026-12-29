#!/usr/bin/env python3
"""Runs the commands that look packages up without a plan (`get`, `list`, `info`, `outdated`, `gen-bounds`) with small repositories of
our own, and compares what cabal prints, asks for and leaves behind with what the original did, which is kept in `lookup.json`.

    lookup.py [--again] [--shown N] [NAME..]

The programs are those in places.py: out/cabal unless the environment names another.
"""
import gzip, os, shutil, subprocess, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import update
from places import GHC, digest
from repository import packed_archive, packed_package
from update import DAY, START, World

LIBRARY = "library\n  default-language: Haskell2010\n"

class Shelf(World):
    """The same world with more packages, and a directory `here` to work in."""

    def __init__(self, program):
        super().__init__(program)
        os.makedirs(self.home + "/here")
        r = self.repo
        r.package("foo", "2.0", START + 3 * DAY, "synopsis: The third one\n" + LIBRARY)
        r.add("foo/preferred-versions", "foo <2", START + 3 * DAY)
        r.package("Mixed-Case", "0.1", START + 3 * DAY)
        r.package("mixed-case", "0.2", START + 3 * DAY)
        r.package("mixed-Case", "0.3", START + 3 * DAY)
        r.package("revised", "1", START + 3 * DAY)
        r.add("revised/1/revised.cabal", "cabal-version: 1.10\nname: revised\nversion: 1\nx-revision: 1\nbuild-type: Simple\n", START + 4 * DAY)
        r.write()
        self.update()
        self.steps.clear()

    def run(self, args, where="here", silent=False):
        super().run(args, where, silent)
        if silent or where != "here": return
        files, top = self.steps[-1]["files"], self.home + "/here"
        for d, dirs, names in os.walk(top):
            if ".git" in dirs:
                dirs.remove(".git")
                files[os.path.relpath(d, top) + "/.git"] = subprocess.run(["git", "-C", d, "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
            for n in names:
                p = os.path.join(d, n)
                files["here/" + os.path.relpath(p, top)] = digest(open(p, "rb").read().replace(self.home.encode(), b"@HOME@")) + " %d" % os.stat(p).st_mtime * n.endswith(".hs") + " x" * os.access(p, os.X_OK)
            if not dirs and not names and d != top: files["here/" + os.path.relpath(d, top)] = "(empty)"

    def get(self, *args, clean=True):
        """Runs `get` where nothing is, unless `clean` is false."""
        if clean: self.clean()
        self.run(["get", *args])

    def clean(self):
        shutil.rmtree(self.home + "/here")
        os.makedirs(self.home + "/here")

    def write(self, path, data=b""):
        path = self.home + "/here/" + path
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, "wb").write(data if isinstance(data, bytes) else data.encode())

    def forget(self):
        """Removes the archives that were fetched."""
        for n in os.listdir(self.cache):
            if os.path.isdir(self.cache + "/" + n): shutil.rmtree(self.cache + "/" + n)

def get_packages(w):
    for words in [[], ["foo"], ["foo", "revised"], ["foo-1.0"], ["foo >= 2"], ["foo-1.0", "foo-1.1"], ["foo-1.0", "foo"], ["foo", "foo-1.0"], ["foo ==1.*"], ["foo > 5"], ["foo > 5", "bar-baz ^>= 7", "revised"], ["foo >1 && <1"], ["bar-baz-0.2.0.1"],
                  ["foo-3"], ["nosuch"], ["nosuch", "other-1.0", "foo"], ["FOO"], ["MIXED-CASE", "Foo"], ["Mixed-Case"], ["mixed-case-0.3"], ["nosuch", "FOO"], ["revised", "bar-baz", "foo-1.1"]]:
        w.get(*words)

def get_options(w):
    for args in [["-d", "sub/dir", "foo"], ["-dsub/", "foo"], ["--destdir=" + w.home + "/here/x", "foo", "revised"], ["--destdir=", "foo"], ["-d.", "foo"], ["--pristine", "revised"], ["--only-package-description", "revised", "foo"],
                 ["--package-description-only", "-d", "x/y", "revised"], ["--only-package-description", "--pristine", "revised"], ["--index-state=@1600000000", "foo"], ["--index-state=@1600000001", "foo"], ["--index-state=@1", "foo"], ["--index-state=@1600259200", "revised"],
                 ["--index-state=HEAD", "revised"], ["--index-state=2030-01-01T00:00:00Z", "foo"], ["--index-state=yesterday", "foo"], ["--index-state=test.repo HEAD,HEAD", "foo"], ["--source-repository=a b", "foo"], ["--list-options"], ["-v0", "foo"], ["-v0", "nosuch"], ["-v9", "foo"]]:
        w.get(*args)
    w.run(["unpack", "foo-1.0"])
    w.run(["unpack", "foo-1.0"])

def get_verbosely(w):
    # What the original says about its download has names of temporary files.
    w.get("revised")
    w.get("-v2", "revised")
    w.get("-v2", "revised", "--index-state=HEAD")
    w.get("-v2", "revised", "--index-state=@1600259300")
    w.get("-v2", "--only-package-description", "revised")

def in_the_way(w):
    w.get("foo")
    w.get("foo", clean=False)
    w.clean()
    os.makedirs(w.home + "/here/foo-1.1")
    w.get("foo", clean=False)
    w.clean()
    w.write("foo-1.1", "a file")
    w.get("foo", "revised", clean=False)
    w.get("revised", "-d", "foo-1.1", clean=False)
    w.get("--only-package-description", "foo", clean=False)
    w.get("--only-package-description", "foo", clean=False)
    w.clean()
    os.makedirs(w.home + "/here/foo-1.1.cabal")
    w.get("--only-package-description", "revised", "foo", clean=False)

def words(w):
    """Words that aren't names of packages."""
    archive = packed_package("own", "3", LIBRARY, Main="main = pure ()\n")
    top = "cabal-version: 1.10\nname: own\nversion: 3\n"
    def files():
        w.clean()
        w.write("own.tar.gz", archive)
        w.write("sub/foo-1.0.tar.gz", packed_package("foo", "1.0", "synopsis: Another foo\n"))
        w.write("none.tar.gz", packed_archive([("own-3/x.hs", b"", START)]))
        w.write("two.tar.gz", packed_archive([("own-3/a.cabal", top.encode(), START), ("own-3/b.cabal", top.encode(), START)]))
        w.write("deep.tar.gz", packed_archive([("./own-3/own.cabal", top.encode(), START), ("./own-3/x/y.cabal", b"", START)]))
        w.write("wrong.tar.gz", packed_archive([("own-3/own.cabal", b"cabal-version: 2.4\nlibrary {\n", START)]))
        w.write("elsewhere.tar.gz", packed_archive([("other-3/own.cabal", top.encode(), START)]))
        w.write("text.tar.gz", "just text")
        w.write("empty.tar.gz")
        w.write("plain.tar.gz", gzip.decompress(archive))
        w.write("own.zip")
        w.write("dir/own.cabal", top)
    for args in [["own.tar.gz"], ["./own.tar.gz"], ["sub/foo-1.0.tar.gz"], ["sub/foo-1.0.tar.gz", "foo"], ["sub/foo-1.0.tar.gz", "foo-1.1"], ["foo-1.1", "sub/foo-1.0.tar.gz"], ["sub/foo-1.0.tar.gz", "Foo"], ["own.tar.gz", "own"], ["own.tar.gz", "OWN"], ["own.tar.gz", "own-4"],
                 ["none.tar.gz"], ["two.tar.gz"], ["deep.tar.gz"], ["wrong.tar.gz"], ["elsewhere.tar.gz"], ["text.tar.gz"], ["empty.tar.gz"], ["plain.tar.gz"], ["own.zip"], ["dir"], ["dir/"], ["."], ["dir/own.cabal"], ["no.cabal"], ["no.tar.gz"], ["dir/no"], ["no/no"], [""], ["a b"], ["1.0"], ["foo-1.0-2"],
                 ["--only-package-description", "own.tar.gz"], ["no/no", "own.zip", "dir/no", "ftp://localhost/x", "http:///x"], ["own.zip", "dir/no", "ftp://localhost/x", "http:///x"], ["own.zip", "own.zip", "ftp://localhost/x", "http:///x"], ["ftp://localhost/x", "http:///x"], ["http:///x"], ["x:y/z"], ["no/no", "nö/nö"],
                 ["foo", "dir", "dir/own.cabal"], ["-s", "dir"], ["-s", "dir/own.cabal"], ["-s", "sub"], ["-s", "own.tar.gz"]]:
        files()
        w.get(*args, clean=False)
    w.repo.files["own.tar.gz"] = archive
    w.repo.files["bad.tar.gz"] = b"text"
    for args in [["URL/own.tar.gz"], ["URL/own.tar.gz?x=y", "foo"], ["URL/no.tar.gz"], ["URL/bad.tar.gz"], ["http://user:secret@URL/own.tar.gz"], ["-s", "URL/own.tar.gz"], ["--only-package-description", "URL/own.tar.gz"]]:
        w.get(*[a.replace("@URL/", "@" + w.server.url[7:]).replace("URL/", w.server.url) for a in args])

def source_repositories(w):
    """Packages that name the repositories of their authors."""
    git = w.home + "/origin"
    os.makedirs(git)
    env = {"HOME": w.home, "PATH": "/usr/bin:/bin", "GIT_AUTHOR_DATE": "1600000000 +0000", "GIT_COMMITTER_DATE": "1600000000 +0000", "GIT_CONFIG_NOSYSTEM": "1"}
    def run(*args): subprocess.run(["git", "-c", "user.name=T", "-c", "user.email=t@example.com", "-c", "init.defaultBranch=main", *args], cwd=git, env=env, check=True, capture_output=True)
    run("init")
    for i, name in enumerate(["first", "second", "third"]):
        open(git + "/" + name, "w").write(name)
        run("add", name)
        run("commit", "-m", name)
        if i == 0: run("tag", "v1")
        if i == 1: run("branch", "side")
    def source(kind, **fields): return "source-repository %s\n%s" % (kind, "".join("  %s: %s\n" % (k.rstrip("_"), v.replace("GIT", git)) for k, v in fields.items()))
    head, this = source("head", type="git", location="GIT"), source("this", type="git", location="GIT", tag="v1")
    r, n = w.repo, 0
    for text in [head, this, head + this, head + source("head", type="git", location="GIT", tag="v1"), source("other", type="git", location="GIT", branch="side"), source("other", type="git", location="GIT") + head, "", source("head", location="GIT"), source("head", type="git"),
                 source("head", type="darcs", location="GIT"), source("head", type="cvs", location="GIT", module="x"), source("head", type="Unheard", location="GIT"), source("head", type="git", location=git + "/none"), source("head", type="git", location="GIT", tag="nosuch"),
                 source("Other_kind", type="git", location="GIT", subdir="x"), source("head", type="mercurial", location="GIT")]:
        n += 1
        r.package("source%d" % n, "1", START + 5 * DAY, text)
    r.write()
    w.update()
    w.steps.clear()
    for i in range(1, n + 1): w.get("-s", "source%d" % i)
    for args in [["-shead", "source3"], ["-sthis", "source3"], ["-sother", "source3"], ["-sHEAD", "source3"], ["-sother_kind", "source15"], ["--source-repository=Other_kind", "source15"], ["--source-repository", "source1", "source2"], ["--source-repository", "source1", "source7"], ["-s", "source1", "-d", "x/y"],
                 ["-s", "source1", "--only-package-description"], ["-v0", "-s", "source1"], ["-v2", "-s", "source2"], ["-s", "nosuch"]]:
        w.get(*args)
    w.write("source1", "a file")
    w.get("-s", "source1", clean=False)
    w.clean()
    os.makedirs(w.home + "/here/source1")
    w.get("-s", "source1", clean=False)

def get_damaged(w):
    for rule in ["corrupt", "short", "long", "404", "", "<html>"]:
        w.forget()
        w.server.rules = {"package/foo-1.1.tar.gz": [rule]}
        w.get("foo", "revised")
    w.server.rules = {}
    # An archive that is there is taken as it is.
    w.write("x")
    w.get("foo")
    open(w.file("foo/1.1/foo-1.1.tar.gz"), "wb").write(b"text")
    w.get("foo")

def other_repositories(w):
    config = open(w.home + "/config").read()
    # No repository at all.
    open(w.home + "/config", "w").write("remote-repo-cache: %s/cache\n" % w.home)
    for words in [["foo"], [], ["nosuch"]]: w.get(*words)
    # A directory of archives.
    d = w.home + "/archives"
    os.makedirs(d)
    for name, version, rest in [("foo", "1.1", "synopsis: Local\n"), ("foo", "1.5", ""), ("lone", "0.1", LIBRARY)]: open("%s/%s-%s.tar.gz" % (d, name, version), "wb").write(packed_package(name, version, rest))
    open(d + "/lone.cabal", "w").write("cabal-version: 2.4\nname: lone\nversion: 0.1\nsynopsis: Changed here\n")
    open(d + "/preferred-versions", "w").write("foo <1.5\n")
    local = "repository local\n  url: file+noindex://%s\n" % d
    open(w.home + "/config", "a").write(local)
    # Only `update` makes its list.
    w.get("foo")
    w.update()
    for words in [["foo"], ["lone"], ["foo-1.5"], ["nosuch"], ["--index-state=@1600000000", "foo"], ["-v2", "lone"]]: w.get(*words)
    os.remove(d + "/lone-0.1.tar.gz")
    w.get("lone")
    w.update()
    w.get("lone")
    open(w.home + "/config", "w").write(config + local)
    for words in [["foo"], ["foo-1.1"], ["foo-1.5"], ["foo", "--index-state=test.repo @1600000000"], ["lone"]]: w.get(*words)
    open(w.home + "/config", "a").write("active-repositories: local\nindex-state: @1600000000\n")
    w.get("foo")
    open(w.home + "/config", "w").write(config.replace("repository test.repo", "repository new.repo"))
    w.get("foo")
    # A repository on the command line doesn't count.
    open(w.home + "/config", "w").write("remote-repo-cache: %s/cache\n" % w.home)
    w.run(["--remote-repo=test.repo:" + w.server.url, "get", "foo"])
    # A new repository is asked who signs for it, even if nothing is wanted.
    w.config()
    w.cache_gone()
    w.get()
    w.get()
    w.get("foo")
    w.config([], 0, "False")
    w.cache_gone()
    w.get("foo")
    w.update()
    for words in [["foo"], ["revised"], ["foo", "--index-state=@1600000000"]]: w.get(*words)
    w.server.rules = {"package/foo-2.0.tar.gz": ["404"]}
    w.get("foo-2.0")

# ---- Commands that tell about packages ----

RICH = """cabal-version: 3.0
name: rich
version: %s
synopsis: A package whose synopsis is so long that it doesn't fit into one line of the page that is printed
description:
    The first paragraph has some words that are long enough to fill more than a single line of the page
    and then goes on.
    .
    * A point
    .
    * Another one with @code@, "Module" and na\u00efve signs \u2200 that need more than a byte each, up to the end of the line
homepage: https://example.org/rich
bug-reports: https://example.org/rich/issues
license: MIT OR Apache-2.0
author: A. Uthor,
  B. Uthor and C. Uthor
maintainer: a@example.org, b@example.org
category: Data, Text
source-repository this
  type: git
  location: https://example.org/this
  tag: v1
source-repository head
  type: git
  location: https://example.org/head
flag zoo
  description: Animals
flag bar
  default: False
  manual: True
library
  exposed-modules: Data.Rich, Data.Rich.More, A
  other-modules: Hidden
  reexported-modules: containers:Data.Map, containers:Data.Set as Set
  build-depends: base >=4 && <5, containers <0.5 || >=0.6 && <0.7, foo:{foo, sub}, bar-baz ^>=1.2, steps >1 && <1
  default-language: Haskell2010
  if flag(zoo)
    exposed-modules: Zoo
    build-depends: zoo-animals ==1.*
library inner
  exposed-modules: Inner
  build-depends: inner-things
executable rich-tool
  main-is: Main.hs
  build-depends: rich, tool-things >=2
executable other-tool
  main-is: Main.hs
  buildable: False
test-suite t
  type: exitcode-stdio-1.0
  main-is: Main.hs
  build-depends: quick-things
"""

UNIT = """name: %(name)s
version: %(version)s
id: %(id)s
key: %(id)s
license: %(license)s
maintainer: %(maintainer)s
author: Installed Author
homepage: https://example.org/installed
synopsis: The installed one
description: Installed description
    .
    of two paragraphs
category: Installed
exposed: True
exposed-modules: %(modules)s
hidden-modules: Not.Seen
import-dirs: /nowhere
depends: %(depends)s
haddock-html: %(html)s
"""

def unit(name, version, **more):
    return {**{"name": name, "version": version, "id": "%s-%s-inplace" % (name, version), "license": "BSD-3-Clause", "maintainer": "installed@example.org", "modules": "Installed.%s" % name.replace("-", "").capitalize(), "depends": "base-4.19.2.0-inplace", "html": "/nowhere/html"}, **more}

def stock(w, installed=True):
    """More packages, and some that are installed for the user."""
    r = w.repo
    def described(name, version, text):
        r.add("%s/%s/%s.cabal" % (name, version, name), text, START + 6 * DAY)
        r.files["package/%s-%s.tar.gz" % (name, version)] = packed_archive([("%s-%s/%s.cabal" % (name, version, name), text.encode(), START)])
    for v in ["1.0", "1.0.5", "1.1.2", "2.0", "2.0.1"]: r.package("steps", v, START + 6 * DAY, LIBRARY + "  build-depends: base\n")
    for v in ["1.0", "1.0.1", "1.1", "1.2", "1.2.1", "1.2.1.1", "2.0", "2.1", "3.0", "3.0.1", "3.1", "4"]: r.package("many", v, START + 6 * DAY)
    r.add("many/preferred-versions", "many <3.1 && (<2.1 || >2.1)", START + 6 * DAY)
    for v in ["1.0", "1.5"]: described("rich", v, RICH % v)
    for i, license in enumerate(["BSD3", "BSD-3-Clause", "GPL-2", "GPL", "LGPL-2.1", "Apache-2.0", "MPL-2.0", "PublicDomain", "AllRightsReserved", "OtherLicense", "Foo", "Foo-1.2", "MIT"]):
        r.package("old-license%d" % i, "1", START + 6 * DAY, "license: %s\n" % license + LIBRARY)
    for i, license in enumerate(["NONE", "MIT AND (ISC OR MIT)", "LicenseRef-Own", "GPL-2.0-or-later WITH Classpath-exception-2.0", "AFL-3.0+"]): described("new-license%d" % i, "1", "cabal-version: 2.4\nname: new-license%d\nversion: 1\nlicense: %s\n" % (i, license) + LIBRARY)
    r.package("only-tool", "1", START + 6 * DAY, "synopsis: Only a program\nexecutable only-tool\n  main-is: Main.hs\n  default-language: Haskell2010\n  build-depends: base\n")
    r.package("two-tools", "1", START + 6 * DAY, "executable one\n  main-is: Main.hs\nexecutable two\n  main-is: Main.hs\n")
    r.package("a-name-of-more-than-sixteen-letters", "1", START + 6 * DAY, "executable one\n  main-is: Main.hs\n")
    r.package("nothing-in-it", "1", START + 6 * DAY)
    described("from-the-future", "1", "cabal-version: 99.0\nname: from-the-future\nversion: 1\nsynopsis: Unknown\n")
    described("from-the-future", "0.9", "cabal-version: 2.4\nname: from-the-future\nversion: 0.9\nsynopsis: Known\n")
    described("inside-only", "1", "cabal-version: 3.0\nname: inside-only\nversion: 1\nlibrary part\n  exposed-modules: Part\n  build-depends: base\n")
    r.write()
    w.update()
    w.steps.clear()
    if not installed: return
    os.makedirs(w.home + "/documents")
    # GHC calls it after the machine: aarch64-apple-darwin, x86_64-unknown-linux.
    machine = subprocess.run([GHC, "--print-target-platform"], check=True, capture_output=True, text=True).stdout.strip().split("-")
    db = "%s/.ghc/%s-%s-9.8.4/package.conf.d" % (w.home, machine[0], machine[2])
    os.makedirs(db)
    for u in [unit("rich", "1.5", html=w.home + "/documents"), unit("rich", "0.9"), unit("lone", "0.1", license="GPL-2.0-only OR MIT", depends="base-4.19.2.0-inplace rich-1.5-inplace steps-1.1.2-inplace", html=w.home + "/documents"), unit("lone", "0.2"),
              unit("steps", "1.1.2", modules="Installed.Steps, Z, B from base-4.19.2.0-inplace:Data.Bool"), unit("many", "3.1"), unit("many", "2.1"), unit("many", "2.0"), unit("many", "1.0"), unit("many", "0.9"), unit("Upper", "7", maintainer="", license=""),
              {**unit("z-lone-z-inner", "0.2"), "part": "package-name: lone\nlib-name: inner\n"}, {**unit("z-alone-z-part", "1"), "part": "package-name: alone\nlib-name: part\n"}]:
        open("%s/%s.conf" % (db, u["id"]), "w").write(UNIT % u + u.get("part", ""))
    subprocess.run([os.path.dirname(GHC) + "/ghc-pkg", "--package-db=" + db, "recache"], check=True, env={"HOME": w.home, "PATH": "/usr/bin:/bin"})

def outdated(w):
    stock(w, installed=False)
    own = """flag extra
flag off
  default: False
common shared
  build-depends: bar-baz ^>=0.2
library
  import: shared
  build-depends: base, foo ==1.0, revised <1, nosuch >1, mixed-case, steps >=1.0 && <1.1, foo <1.1 || >=3
  if flag(extra)
    build-depends: foo >=1 && <1.1
  if flag(off)
    build-depends: foo ==1.0.0
  if impl(ghc >=9) && os(darwin)
    build-depends: steps ^>=1.0.0
  if impl(ghc <9) || os(windows)
    build-depends: foo ==0.9
library inner
  build-depends: own, steps ==1.0
foreign-library far
  type: native-shared
  build-depends: steps ==1.0.5
executable tool
  main-is: Main.hs
  build-depends: own:inner, foo:sub <1.0.1, steps:{steps, other} ^>=1
  build-tool-depends: foo:foo ==1.0
test-suite t
  type: exitcode-stdio-1.0
  main-is: Main.hs
  build-depends: own, steps <=1.0
benchmark b
  type: exitcode-stdio-1.0
  main-is: Main.hs
  build-depends: own, steps >1 && <2, many <2, many >=1 && <3 && >1.1, many ==1.2.*
"""
    def package(text, spec="2.4", **more):
        w.clean()
        w.write("own.cabal", "cabal-version: %s\nname: own\nversion: 1\n%s" % (spec, text))
        for n, t in more.items(): w.write(n.replace("_", "."), t)
    run = lambda *args: w.run(["outdated", *args])
    run()
    package(own)
    for args in [[], ["--simple-output"], ["--exit-code"], ["--exit-code", "--simple-output"], ["-q"], ["--quiet", "-v2"], ["-v0"], ["-v0", "--exit-code"], ["-v2"], ["--ignore=foo"], ["--ignore=foo,steps"], ["--ignore", "foo,steps,many", "-q"], ["--ignore=foo", "--ignore=many"], ["--ignore="], ["--ignore=foo, steps"],
                 ["--ignore=foo-1.0"], ["--ignore"], ["--minor"], ["--minor=steps"], ["--minor=steps,many"], ["--minor=foo", "--minor=steps"], ["--minor=foo", "--minor"], ["--minor="], ["--minor=foo bar"], ["foo", "bar"], ["--freeze-file"], ["--v1-freeze-file"], ["--v2-freeze-file"], ["--new-freeze-file"],
                 ["--project-dir=."], ["--project-file=cabal.project"], ["--ignore-project"], ["--list-options"], ["--nothing"], ["--simple"], ["-x"]]: run(*args)
    package("library\n  build-depends: steps ==2.0.1, foo >=1\n")
    for args in [[], ["-q"], ["--exit-code"], ["--simple-output"]]: run(*args)
    package("build-type: Custom\ncustom-setup\n  setup-depends: steps ==1.0\nlibrary\n  build-depends: foo ==1.0\n  build-tools: alex\n  pkgconfig-depends: zlib\n")
    run()
    package("library\n  build-depends: steps ==1.0\n  buildable: False\ntest-suite t\n  type: exitcode-stdio-1.0\n  main-is: Main.hs\n  build-depends: foo ==1.0\n  buildable: False\n")
    run()
    package("Library\n    build-depends: steps == 1.0.*, foo > 0.9 && < 1.1, many (>= 1 && < 2) || == 3.0\n    unknown-field: x\n", spec=">= 1.10")
    run()
    package("library\n  build-depends: {\n")
    run()
    package("library\n", other_cabal="name: other\n")
    run()

def outdated_frozen(w):
    stock(w, installed=False)
    run = lambda *args, where="here": w.run(["outdated", *args], where)
    limits = "constraints: any.foo ==1.0,\n             foo ==1.0,\n             foo:setup.steps ==1.0,\n             setup.steps <1.1,\n             many +flag -other,\n             many installed,\n             steps source,\n             steps test,\n             bar-baz <1,\n             many >=1 && <2 || ^>=2.0\n"
    w.write("cabal.config", limits)
    for args in [["--freeze-file"], ["--freeze-file", "--minor"], ["--v1-freeze-file", "--simple-output"], ["--freeze-file", "--v2-freeze-file"], ["--freeze-file", "--project-dir=."], ["--freeze-file", "-v2"]]: run(*args)
    for text in ["constraints: foo ==1.0\nconstraints: steps ==1.0\n", "-- nothing\n", "", "constraints: foo ==\n", "constraints: foo ==1.0\nnonsense: 1\npreferences: steps <1\n", "constraints: foo ==1.0\nnonsense\n", "constraints: foo ==1.0,\n", "constraints:\n  foo ==1.0,\n  steps ==1.0\noptimization: maybe\n", "package foo\n  flags: +x\n"]:
        w.write("cabal.config", text)
        run("--freeze-file")
    w.clean()
    w.write("cabal.project.freeze", "active-repositories: test.repo:merge\n" + limits + "index-state: test.repo 2020-09-14T00:00:00Z\n")
    for args in [["--v2-freeze-file"], ["--new-freeze-file", "--minor=steps"], ["--v2-freeze-file", "--project-dir=."], ["--v2-freeze-file", "--project-dir=" + w.home + "/here"], ["--v2-freeze-file", "--project-file=cabal.project"], ["--v2-freeze-file", "--project-dir=none"], ["--v2-freeze-file", "-v2"]]: run(*args)
    os.makedirs(w.home + "/here/sub")
    run("--v2-freeze-file", where="here/sub")
    w.write("cabal.project", "packages: none\n")
    for args in [["--v2-freeze-file"], ["--v2-freeze-file", "--project-file=cabal.project"], ["--v2-freeze-file", "--project-file=other.project"]]: run(*args)
    run("--v2-freeze-file", where="here/sub")
    w.write("other.project", "nonsense\n")
    run("--v2-freeze-file", "--project-file=other.project")
    w.write("other.project.freeze", "constraints: many ==1.0\n")
    for args in [["--project-file=other.project"], ["--project-file=other.project", "--project-dir=."], ["--project-file=" + w.home + "/here/other.project"]]: run("--v2-freeze-file", *args)
    for text in ["constraints: foo ==\n", "nonsense: 1\nconstraints: foo ==1.0\n", "if impl(ghc >=9)\n  constraints: foo ==1.0\nelse\n  constraints: steps ==1.0\n", "import: more.config\nconstraints: foo ==1.0\n", "import: none.config\n", "package foo\n  flags: maybe\n", "constraints: foo ==1.0\nconstraints: steps ==1.0,,\n", ""]:
        w.write("cabal.project.freeze", text)
        w.write("more.config", "constraints: steps ==1.0\n")
        run("--v2-freeze-file")

def bounds(w):
    stock(w)
    run = lambda *args: w.run(["gen-bounds", *args])
    def package(text, spec="2.4", name="own"):
        w.clean()
        w.write("own.cabal", "cabal-version: %s\nname: %s\nversion: 1\n%s" % (spec, name, text))
    run()
    package("library\n  build-depends: base, foo, steps >=1, many\n")
    for args in [[], ["-v0"], ["-v2"], ["word"], ["--list-options"], ["--nothing"], ["-w", "ghc"]]: run(*args)
    for text in ["library\n  build-depends: base <5, foo <2\n", "library\n  build-depends: base >=4, foo ==1.*, steps ^>=1.0, many <1 || >3, containers >=0.6 && <0.7 || >=0.8\n", "", "library\nexecutable e\n  main-is: Main.hs\n  build-depends: own, rich >=1, steps <2\n",
                 "library\n  build-depends: base\ntest-suite t\n  type: exitcode-stdio-1.0\n  main-is: Main.hs\n  build-depends: foo\nbenchmark b\n  type: exitcode-stdio-1.0\n  main-is: Main.hs\n  build-depends: steps\n",
                 "flag extra\nflag off\n  default: False\nlibrary\n  build-depends: base <5\n  if flag(extra)\n    build-depends: foo\n  if flag(off)\n    build-depends: steps\n  if os(windows)\n    build-depends: many\n", "library\n  build-depends: base, nosuch\n", "library\n  build-depends: foo >2\n",
                 "library\n  build-depends: lone, steps, mtl, containers\n", "library\n  build-depends: many\n  build-tool-depends: only-tool:only-tool\n", "library\n  build-depends: foo\n  buildable: False\nexecutable e\n  main-is: Main.hs\n  build-depends: steps\n",
                 "library\n  build-depends: base, foo:sub\n", "library inner\n  build-depends: foo\nlibrary\n  build-depends: inner, own:inner, steps\n", "library\n  build-depends: base, foo <2, foo, steps, steps <2\n", "build-type: Custom\ncustom-setup\n  setup-depends: base, Cabal\nlibrary\n  build-depends: foo\n",
                 "library\n  build-depends: {\n", "library\n  build-depends: base\n  nonsense: 1\n"]:
        package(text)
        run()
    # There is a package of this name, which is newer.
    package("library\n  build-depends: base, steps\n", name="foo")
    run()
    package("Library\n    build-depends: base, foo\n", spec=">= 1.10")
    run()
    w.write("other.cabal", "name: other\n")
    run()
    package("library\n  build-depends: base, foo, steps\n")
    for text in ["constraints: foo ==1.0, steps <2\n", "constraints: foo ==1.0\nnonsense: 1\n", "preferences: foo <1.1\nsolver: modular\n"]:
        w.write("cabal.config", text)
        run()

def list_packages(w):
    stock(w)
    w.language = "en_US.UTF-8"
    run = lambda *args: w.run(["list", *args])
    for args in [[], ["foo"], ["FOO"], ["-I", "FOO"], ["-I", "-i", "MIXED"], ["--strict-case", "Mixed"], ["--ignore-case", "Mixed"], ["^foo$"], ["o{2}", "foo"], ["s$", "^s"], ["rich"], ["many"], ["license"], ["tool"], ["nothing"], ["future"], ["inside"], ["nosuch"], ["lone"], ["upper"], ["bar-baz", "revised"], ["."], ["(foo|rich)"],
                 ["("], ["["], ["*"], ["a**"], ["foo", ")", "("], [""], ["a{3,1}"], ["foo-1.0"], ["foo ==1.0"], ["-v0", "foo"], ["-v0", "nosuch"], ["-v2", "foo"], ["--list-options"], ["--nothing"], ["--simple"],
                 ["--simple-output"], ["--simple-output", "foo", "rich", "lone"], ["--simple-output", "nosuch"], ["--simple-output", "foo", "foo"], ["--simple-output", "-v0", "foo"], ["--index-state=HEAD", "foo"]]: run(*args)

def list_installed(w):
    stock(w)
    w.language = "en_US.UTF-8"
    run = lambda *args: w.run(["list", *args])
    db = w.home + "/own.db"
    for args in [["--installed"], ["--installed", "rich"], ["--installed", "lone"], ["--installed", "steps"], ["--installed", "many"], ["--installed", "upper"], ["--installed", "-I", "upper"], ["--installed", "foo"], ["--installed", "nosuch"], ["--installed", "alone"], ["--installed", "inner"], ["--installed", "base"], ["--installed", "ghc"],
                 ["--installed", "--simple-output"], ["--installed", "--simple-output", "many", "rich"], ["--installed", "--simple-output", "foo"], ["--installed", "--simple-output", "many", "man", "lone"], ["-w", "ghc", "lone", "rich"], ["-wghc", "many"], ["-w", "ghc", "--simple-output", "many", "lone"], ["-w", "nosuch", "foo"], ["-w", w.home + "/nosuch", "foo"], ["-w", "ghc", "--simple-output"],
                 ["--installed", "--package-db=clear", "rich"], ["--installed", "--package-db=clear", "--package-db=global", "rich"], ["--installed", "--package-db=clear", "--package-db=global", "--package-db=user", "rich"], ["--installed", "--package-db=clear", "--package-db=user", "."], ["--installed", "--package-db=" + db, "rich"],
                 ["--installed", "--package-db=none", "-v2", "rich"], ["--package-db=clear", "rich"], ["--installed", "-v2", "rich"]]: run(*args)
    os.makedirs(db)
    for u in [unit("rich", "1.5", id="rich-1.5-other", license="ISC"), unit("rich", "3"), unit("local", "1")]: open("%s/%s.conf" % (db, u["id"]), "w").write(UNIT % u)
    subprocess.run([os.path.dirname(GHC) + "/ghc-pkg", "--package-db=" + db, "recache"], check=True, env={"HOME": w.home, "PATH": "/usr/bin:/bin"})
    for args in [["rich"], ["local"], ["--simple-output", "rich", "local"], ["--package-db=clear", "--package-db=global", "rich"]]: run("--installed", "--package-db=" + db, *args)

def info(w):
    stock(w)
    w.language = "en_US.UTF-8"
    run = lambda *args: w.run(["info", *args])
    archive = packed_package("own", "3", "synopsis: From an archive\n" + LIBRARY + "  build-depends: foo\n", Main="main = pure ()\n")
    for args in [[], ["foo"], ["foo-1.0"], ["foo ==1.0"], ["foo >=1"], ["foo <1"], ["foo >=2"], ["foo-3"], ["foo -any"], ["foo >=0"], ["rich"], ["rich-1.0"], ["rich-0.9"], ["rich <1"], ["rich >1 && <1"], ["steps"], ["steps-1.1.2"], ["steps ^>=1.0"], ["many"], ["many-1.2"], ["many >3"], ["lone"], ["lone-0.1"], ["lone-0.2"], ["lone ==7"], ["Upper"], ["upper"],
                 ["alone"], ["base"], ["ghc"], ["containers"], ["nosuch"], ["nosuch", "nothing"], ["FOO"], ["mixed-case"], ["MIXED-case"], ["only-tool"], ["two-tools"], ["a-name-of-more-than-sixteen-letters"], ["nothing-in-it"], ["from-the-future"], ["from-the-future-0.9"], ["inside-only"], ["revised"], ["foo", "bar-baz", "rich"], ["foo", "nosuch", "rich"], ["foo-1.0", "foo-1.1"],
                 ["-v0", "foo"], ["-v2", "foo"], ["--list-options"], ["--nothing"], ["-w", "ghc", "foo"], ["--package-db=clear", "rich"], ["--package-db=clear", "lone"], ["--package-db=clear", "--package-db=global", "rich"], ["--package-db=none", "foo"]] + [["old-license%d" % i] for i in range(13)] + [["new-license%d" % i] for i in range(5)]: run(*args)
    w.run(["get", "foo-1.0"], silent=True)
    for args in [["foo-1.0"], ["foo"], ["foo ==1.*"]]: run(*args)
    w.run(["get", "foo-1.1"], silent=True)
    run("foo")
    w.clean()
    w.write("own.tar.gz", archive)
    w.write("sub/foo-1.0.tar.gz", packed_package("foo", "1.0", "synopsis: Another foo\n"))
    w.write("dir/own.cabal", "cabal-version: 1.10\nname: own\nversion: 3\nsynopsis: From a directory\nbuild-type: Simple\n" + LIBRARY)
    w.write("rich/rich.cabal", RICH % "7")
    w.write("empty/x")
    for args in [["own.tar.gz"], ["sub/foo-1.0.tar.gz"], ["dir"], ["dir/own.cabal"], ["dir/"], ["rich/"], ["empty"], ["no.tar.gz"], ["no.cabal"], ["foo", "dir", "rich-1.0"], ["dir", "nosuch"], ["x y"]]: run(*args)

def configured(w):
    """What the user's configuration and that of the directory have to say."""
    stock(w)
    config = open(w.home + "/config").read()
    # A program of the user's own that fetches files.
    w.write("tools/curl", "#!/bin/sh\necho fetching >> %s/fetched\nexec /usr/bin/curl \"$@\"\n" % w.home)
    os.chmod(w.home + "/here/tools/curl", 0o755)
    os.rename(w.home + "/here/tools", w.home + "/tools")
    def fetched():
        path = w.home + "/fetched"
        w.steps[-1]["out"] += "(with the user's own program)\n" if os.path.exists(path) else ""
        if os.path.exists(path): os.remove(path)
    def runs():
        for args in [["list", "foo"], ["list", "--installed", "rich"], ["info", "rich-1.5"], ["outdated"], ["gen-bounds"], ["get", "steps-1.0"]]:
            w.clean()
            w.write("own.cabal", "cabal-version: 2.4\nname: own\nversion: 1\nlibrary\n  build-depends: base, foo ==1.0, steps >1\n")
            if local is not None: w.write("cabal.config", local)
            w.forget()
            w.run(args)
            fetched()
    local = None
    for more in ["extra-prog-path: %s/tools\n" % w.home, "with-compiler: nosuch\n", "package-db: clear\n", "package-db: clear, global\n", "user-install: False\n", "index-state: @1600000000\nactive-repositories: :none\nconstraints: foo ==1.0\n", "nonsense: 1\nverbose: 2\n", "with-hc-pkg: %s/tools/none\n" % w.home,
                 "nix: True\n", "default-user-config: %s/none.config\n" % w.home]:
        open(w.home + "/config", "w").write(config + more)
        runs()
    open(w.home + "/config", "w").write(config)
    for local in ["with-compiler: nosuch\n", "package-db: clear\n", "constraints: steps <2, foo ==1.0\npreferences: steps ==1.1.2\n", "nonsense: 1\n  x\n", "extra-prog-path: %s/tools\n" % w.home, "repository test.repo\n  url: http://localhost:1/\n", "remote-repo: test.repo:http://localhost:1/\n",
                  "user-install: False\nverbose: 2\n", "constraints: steps ==\n", "{\n"]: runs()

TRIED = [get_packages, get_options, get_verbosely, in_the_way, words, source_repositories, get_damaged, other_repositories, outdated, outdated_frozen, bounds, list_packages, list_installed, info, configured]

if __name__ == "__main__": update.main(TRIED, Shelf, "lookup")
