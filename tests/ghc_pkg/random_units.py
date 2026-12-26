"""Compares our ghc-pkg with the original on GHC's own package database and on random units.

    random_units.py OURS GHC_DIR WORK [SEED [NUMBER]]

OURS is a copy of GHC's wrapper script that starts our program. Random units are registered together in one database,
whose cache, files and listings are compared. Then NUMBER files with mistakes are registered one by one.
"""
import concurrent.futures, os, random, re, shutil, subprocess, sys

ours, ghc, work = os.path.abspath(sys.argv[1]), sys.argv[2], os.path.abspath(sys.argv[3])
seed = int(sys.argv[4]) if len(sys.argv) > 4 else 1
number = int(sys.argv[5]) if len(sys.argv) > 5 else 300
original = ghc + "/bin/ghc-pkg-9.8.4"
rnd = random.Random(seed)

MODULES = ["A", "B.C", "Data.Map", "Foo_Bar", "X'", "Größe.Über", "M1.M2.M3", "Prelude", "Z"]
IDS = ["base-4.19.2.0-inplace", "a-1", "b-2.0-abc123", "z_x+y", "c.d-3", "e-1-f", "0", "üb-1"]
WORDS = ["-Wall", "-DX=1", "m", "stdc++", "c", "/usr/lib", "${pkgroot}/lib", "a b", "with, comma", "--dashes", "colon:", "", "tab\tx", 'quote"d', "back\\slash", "naïve", "x" * 70, "/a/" + "y" * 90, "\u3042\u3044", "\x7f\x01"]
TEXTS = ["Some text", "Text with: a colon", "Größe", "one\ntwo", "one\n\n  three\n four", ".", "a\n.\nb", "-- no comment", "{ braces }", " leading", "x" * 120, "tab\there"]
LICENSES = ["MIT", "BSD-3-Clause", "GPL-2.0-only WITH Classpath-exception-2.0", "MIT OR Apache-2.0", "(MIT OR ISC) AND Zlib", "NONE", "GPL-3", "BSD3", "LicenseRef-X", "PublicDomain", "AGPL-3.0-or-later", "LGPL-2.1", "Foo-1"]
ABIS = ["", "0", "00112233445566778899aabbccddeeff", "ABC"]

def quoted(w):
    """A word as a file has it, in quotes if it needs them."""
    if w and not w.startswith("--") and not w.endswith(":") and not any(c < "!" or c in ",\x7f" for c in w) and rnd.random() < 0.8: return w
    return '"' + "".join({'"': '\\"', "\\": "\\\\", "\t": "\\t", "\x7f": "\\DEL", "\x01": "\\SOH"}.get(c, c) for c in w) + '"'

def some(items, most=6): return [rnd.choice(items) for _ in range(rnd.randrange(most + 1))]

def listed(words):
    """Words with blanks, or with commas, or with some of both."""
    style = rnd.randrange(4)
    if style == 0: return ", ".join(words)
    if style == 1: return " ".join(words)
    if style == 2: return ("\n    " + rnd.choice(["", ", "])).join(words)
    return "\n    ".join(words)

def module(depth=0):
    if rnd.random() < 0.3: return "<%s>" % rnd.choice(MODULES)
    unit = rnd.choice(IDS)
    if depth < 2 and rnd.random() < 0.3: unit = "c-9[%s]" % ",".join("%s=%s" % (rnd.choice(MODULES), module(depth + 1)) for _ in range(rnd.randrange(4)))
    return "%s:%s" % (unit, rnd.choice(MODULES))

def exposed():
    return rnd.choice(MODULES) + (" from " + module() if rnd.random() < 0.2 else "")

def free(t): return "\n    ".join(l if l else rnd.choice([".", ""]) for l in t.split("\n"))

LISTS = {"import-dirs": WORDS, "library-dirs": WORDS, "library-dirs-static": WORDS, "dynamic-library-dirs": WORDS, "hs-libraries": WORDS, "extra-libraries": WORDS, "extra-libraries-static": WORDS, "extra-ghci-libraries": WORDS,
         "include-dirs": WORDS, "includes": WORDS, "cc-options": WORDS, "cxx-options": WORDS, "ld-options": WORDS, "framework-dirs": WORDS, "frameworks": WORDS, "haddock-interfaces": WORDS, "haddock-html": WORDS}
PATHS = ["import-dirs", "library-dirs", "library-dirs-static", "dynamic-library-dirs", "include-dirs", "includes", "framework-dirs", "haddock-interfaces", "haddock-html"]

def unit(n):
    """The file of a unit whose id has the number n."""
    name = rnd.choice(["foo", "bar-baz", "z-a-z-b", "z-foo-zz-z-lib-x", "a1", "z", "z-a", "Ab"])
    id = "%s-%d" % (name, n)
    f = [("name", name), ("version", rnd.choice(["1", "0.1.2", "4.19.2.0", "10.0"])), ("id", id), ("key", id)]
    if rnd.random() < 0.3: f.append(("package-name", rnd.choice(["foo", "other"])))
    if rnd.random() < 0.3: f.append(("lib-name", rnd.choice(["lib", "z-l", "internal"])))
    if rnd.random() < 0.6: f.append(("visibility", rnd.choice(["public", "private"])))
    if rnd.random() < 0.8: f.append(("license", rnd.choice(LICENSES)))
    for t in ["copyright", "maintainer", "author", "stability", "homepage", "package-url", "synopsis", "description", "category"]:
        if rnd.random() < 0.5: f.append((t, free(rnd.choice(TEXTS))))
    if rnd.random() < 0.8: f.append(("abi", rnd.choice(ABIS)))
    for t in ["indefinite", "exposed", "trusted"]:
        if rnd.random() < 0.6: f.append((t, rnd.choice(["True", "False"])))
    if rnd.random() < 0.7: f.append(("exposed-modules", (", " if rnd.random() < 0.7 else " ").join(exposed() for _ in range(rnd.randrange(12)))))
    if rnd.random() < 0.4: f.append(("hidden-modules", listed([m if rnd.random() < 0.8 else '"%s"' % m for m in some(MODULES, 9)])))
    if rnd.random() < 0.2: f.append(("instantiated-with", ",".join("%s=%s" % (rnd.choice(MODULES), module()) for _ in range(rnd.randrange(4)))))
    if rnd.random() < 0.3: f.append(("data-dir", quoted(rnd.choice([w for w in WORDS if w]))))
    for t, words in LISTS.items():
        if rnd.random() < 0.5: f.append((t, listed([quoted(w) for w in some([w for w in words if w or t not in PATHS])])))
    if rnd.random() < 0.7: f.append(("depends", listed(some(IDS))))
    if rnd.random() < 0.5: f.append(("abi-depends", listed([i + "=" + rnd.choice(ABIS) for i in some(IDS)])))
    if rnd.random() < 0.3: f.append(("pkgroot", '"/somewhere"'))
    if rnd.random() < 0.3: rnd.shuffle(f)
    return "".join("%s:%s%s\n" % (k, rnd.choice([" ", "\n    ", "      "]), v) for k, v in f if v or rnd.random() < 0.3)

def spoiled(text):
    """The same with a few characters changed, taken out or put in."""
    out = list(text)
    for _ in range(rnd.randrange(1, 4)):
        i = rnd.randrange(len(out))
        what = rnd.randrange(3)
        c = rnd.choice(" ,:\"\\-<>[]=.\n\t{}ax1Aüß\u2003()*'+/")
        if what == 0: out[i] = c
        elif what == 1: out.insert(i, c)
        else: del out[i]
        if not out: return " "
    return "".join(out)

def run(program, args, cwd):
    r = subprocess.run([program, "--no-user-package-db", *args], cwd=cwd, env={"HOME": work, "PATH": "/usr/bin:/bin", "LC_ALL": "en_US.UTF-8"}, stdin=subprocess.DEVNULL, capture_output=True)
    return r.returncode, r.stdout, re.sub(rb"(?m)^Timestamp \S+ \S+ UTC", b"Timestamp", r.stderr)

def files(top): return {f: open(top + "/" + f, "rb").read() for f in sorted(os.listdir(top))}

bad = 0
def compare(what, a, b):
    global bad
    if a == b: return
    bad += 1
    if bad > 10: return
    print("DIFFERENT:", what)
    for x, y in zip(a, b):
        if x == y: continue
        if isinstance(x, dict):
            print("   files:", [f for f in sorted({*x, *y}) if x.get(f) != y.get(f)])
            continue
        i = next((i for i, (p, q) in enumerate(zip(x, y)) if p != q), min(len(x), len(y))) if isinstance(x, bytes) else 0
        print("   ours    ", x[max(0, i - 80):i + 120] if isinstance(x, bytes) else x)
        print("   original", y[max(0, i - 80):i + 120] if isinstance(y, bytes) else y)

NAMES = "name version package-name lib-name visibility id instantiated-with key license copyright maintainer author stability homepage package-url synopsis description category abi indefinite exposed exposed-modules hidden-modules trusted import-dirs library-dirs library-dirs-static dynamic-library-dirs data-dir hs-libraries extra-libraries extra-libraries-static extra-ghci-libraries include-dirs includes depends abi-depends cc-options cxx-options ld-options framework-dirs frameworks haddock-interfaces haddock-html pkgroot".split()
LISTINGS = [["dump"], ["dump", "--expand-pkgroot"], ["list"], ["list", "-v2"], ["list", "--simple-output"], ["check"], ["check", "--simple-output"], ["dot"], ["field", "*", ",".join(NAMES)], ["field", "*", ",".join(NAMES), "--simple-output"], ["describe", "*a*"], ["find-module", "*a*"], ["recache"], ["recache", "-v2"], ["hide", "*", "--force"], ["dump"], ["unregister", "*z*", "--force"], ["dump"]]

def copied(top):
    """A copy of a database in `work`, which may be written even if the original may not."""
    shutil.rmtree(work + "/db", ignore_errors=True)
    os.makedirs(work + "/db")
    for f in sorted(os.listdir(top)): shutil.copyfile(top + "/" + f, work + "/db/" + f)

def whole(top, what):
    """Uses both programs on one database, one after the other in the same place."""
    got = []
    for program in (ours, original):
        copied(top)
        steps = [run(program, ["recache", "--package-db=db"], work) + (files(work + "/db"),)]
        if steps[0][0] != 0: print("%s doesn't take the database: %s" % (what, steps[0][2].decode()))
        for args in LISTINGS: steps.append(run(program, [*args, "--package-db=db"], work) + (files(work + "/db"),))
        got.append(steps)
    for args, a, b in zip([["recache"], *LISTINGS], *got): compare(what + " " + " ".join(args)[:60], a, b)

shutil.rmtree(work, ignore_errors=True)
os.makedirs(work + "/units")
whole(ghc + "/lib/ghc-9.8.4/lib/package.conf.d", "GHC's units:")
for n in range(150): open(work + "/units/u%d.conf" % n, "w").write(unit(n))
whole(work + "/units", "random units:")

def one(n, text):
    top = "%s/one%d" % (work, n)
    got = []
    for program in (ours, original):
        shutil.rmtree(top, ignore_errors=True)
        os.makedirs(top + "/db")
        open(top + "/x.conf", "w").write(text)
        got.append(run(program, ["update", "x.conf", "--force", "--package-db=db"], top) + (files(top + "/db"),))
    shutil.rmtree(top)
    return text, got

cases = [spoiled(unit(n)) for n in range(number)]
refused = 0
with concurrent.futures.ThreadPoolExecutor(4) as pool:
    for text, (a, b) in pool.map(lambda c: one(*c), enumerate(cases)):
        refused += b[0] != 0
        if a != b and bad < 10: print("----\n" + text)
        compare("one unit", a, b)
print("random units: GHC's %d units, 150 random ones and %d files with mistakes (%d refused): %d different" % (len([f for f in os.listdir(ghc + "/lib/ghc-9.8.4/lib/package.conf.d") if f.endswith(".conf")]), number, refused, bad))
sys.exit(1 if bad else 0)
