#!/usr/bin/env python3
"""Compares fhc's parser with GHC's over many files.

  parse.py list [-FLAG...] ROOT|FILE...
                                  print one line per distinct .hs file: its path and the GHC flags
                                  that its .cabal file or package.yaml gives it, then the FLAGs
  parse.py break LIST DIR COUNT   write COUNT broken copies of LIST's files, each with one small edit,
                                  and their own list, DIR/broken.txt, to compare error messages with
  parse.py ghc LIST DIR           run GHC over LIST (slow; needed once per list)
  parse.py ours LIST DIR          run our parser over LIST
  parse.py diff DIR [-n N] [-k TEXT] [-v TEXT] [text]
                                  compare the two and show the first N files that differ (-k: only
                                  those whose report holds TEXT; -v: only those whose doesn't).
                                  Errors are compared by place and code; `text` compares their words too

Add `spans` after DIR to also compare where every expression, pattern and type stands.
Environment: GHC (default: ghc on PATH) builds and runs ParseDump.hs. DIR holds the output, and
the directory above it the two programs, which other lists can then share.
"""
import hashlib, os, random, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
JOBS = 8


def fields(text, name):
    """The words of every `name:` field, continued on the lines indented under it."""
    out = []
    lines = text.split("\n")
    for i, line in enumerate(lines):
        m = re.match(r"(\s*)" + name + r"\s*:(.*)", line, re.I)
        if not m:
            continue
        body = [m[2]]
        for more in lines[i + 1 :]:
            if more.strip() and len(more) - len(more.lstrip()) <= len(m[1]) and not (more.lstrip().startswith("- ") and name.startswith("default-")):
                break
            body.append(re.sub(r"--.*", "", more))
        out += re.split(r"[\s,]+", " ".join(body).replace("- ", " "))
    return [w for w in out if w]


def project(path, cache={}):
    """Flags from the nearest package description above `path`."""
    d = os.path.dirname(os.path.abspath(path))
    if d in cache:
        return cache[d]
    flags = None
    try:
        names = sorted(os.listdir(d))
    except OSError:
        names = []
    for n in names:
        if n.endswith((".cabal", ".cabal.in")) or n == "package.yaml":
            text = open(os.path.join(d, n), errors="replace").read()
            langs = [w for w in fields(text, "default-language") if re.fullmatch(r"Haskell98|Haskell2010|GHC2021", w)]
            exts = [w for w in fields(text, "default-extensions") if re.fullmatch(r"[A-Z]\w+", w)]
            # hpack writes no language into the .cabal file it generates unless asked to
            flags = ["-X" + (langs[0] if langs else "Haskell2010")]
            flags += ["-X" + e for e in dict.fromkeys(exts)]
            flags += ["-I" + os.path.normpath(os.path.join(d, w)) for w in dict.fromkeys(fields(text, "include-dirs"))]
            break
    if flags is None:
        up = os.path.dirname(d)
        flags = [] if up == d else project(d, cache)
    cache[d] = flags
    return flags


def list_(args):
    seen = set()
    extra = [a for a in args if a.startswith("-")]
    for r in (a for a in args if not a.startswith("-")):
        files = [r] if os.path.isfile(r) else sorted(
            os.path.join(d, f) for d, _, fs in os.walk(r) for f in fs if f.endswith((".hs", ".hs-boot"))
        )
        for f in files:
            key = hashlib.sha1(open(f, "rb").read()).digest()
            if key not in seen:
                seen.add(key)
                print("\t".join([f] + project(f) + extra))


TOKEN = re.compile(r"""[\w']+|"(?:\\.|[^"\\\n])*"|[!#$%&*+./<=>?@\\^|~:-]+|[^\s]""")
EXTRA = "( ) [ ] { } , ; ` = | -> <- => :: @ ! ~ \\ .. - $ + . if then else case of do let in where import module data type class instance deriving infixl 0 1.5 'a' \"s\" x X _ M.x M.X".split(" ")


def break_(list_file, out, count):
    """Each copy has one edit of the kind people and agents make: a token dropped, doubled, swapped, replaced or
    added, a line dropped or moved sideways, or the rest of the file missing."""
    os.makedirs(f"{out}/broken", exist_ok=True)
    rng = random.Random(1)
    files = []
    for line in open(list_file).read().splitlines():
        words = line.split("\t")
        text = open(words[0], errors="replace").read()
        if 200 < len(text) < 20000 and "CPP" not in text and "-XCPP" not in words:
            files.append((words, text))
    with open(f"{out}/broken.txt", "w") as lists:
        for n in range(count):
            words, text = files[n % len(files)] if count >= len(files) else rng.choice(files)
            tokens = [(m.start(), m.end()) for m in TOKEN.finditer(text)]
            i = rng.randrange(len(tokens) - 1)
            (a, b), (c, d) = tokens[i], tokens[i + 1]
            kind = rng.choice(["drop", "drop", "double", "swap", "replace", "add", "add", "line", "shift", "shift", "cut"])
            if kind == "drop":
                new = text[:a] + text[b:]
            elif kind == "double":
                new = text[:b] + " " + text[a:]
            elif kind == "swap":
                new = text[:a] + text[c:d] + text[b:c] + text[a:b] + text[d:]
            elif kind == "replace":
                new = text[:a] + rng.choice(EXTRA) + text[b:]
            elif kind == "add":
                new = text[:a] + rng.choice(EXTRA) + " " + text[a:]
            elif kind == "cut":
                new = text[:a]
            else:
                start = text.rfind("\n", 0, a) + 1
                end = (text.find("\n", a) + 1) or len(text)
                row = text[start:end]
                if kind == "line":
                    row = ""
                elif rng.random() < 0.5 and row.startswith(" "):
                    row = row[rng.randint(1, 4) :] if row.startswith("    ") else row[1:]
                else:
                    row = " " * rng.randint(1, 4) + row
                new = text[:start] + row + text[end:]
            path = f"{out}/broken/{n:05}-{kind}.hs"
            open(path, "w").write(new)
            lists.write("\t".join([path] + words[1:]) + "\n")


def parts(list_file, out):
    lines = open(list_file).read().splitlines()
    names = []
    for i in range(JOBS):
        name = f"{out}/list.{i}"
        open(name, "w").write("\n".join(lines[i::JOBS]) + "\n")
        names.append(name)
    return names


def run(commands, log):
    """Runs the parts side by side. What they print goes to `log`."""
    with open(log, "w") as f:
        procs = [subprocess.Popen(c, stderr=f) for c in commands]
        if any([p.wait() for p in procs]):
            sys.exit(f"a part failed: see {log}")


def ghc(list_file, out, spans):
    compiler = os.environ.get("GHC", "ghc")
    top = os.path.dirname(os.path.abspath(out))
    exe = f"{top}/parsedump-ghc"
    src = f"{HERE}/ParseDump.hs"
    if not os.path.exists(exe) or os.path.getmtime(exe) < os.path.getmtime(src):
        # `-dynamic` keeps the program small: with GHC's library linked in, it's 160 MB.
        subprocess.check_call([compiler, "-v0", "-O0", "-dynamic", "-package", "ghc", "-package", "bytestring", "-outputdir", f"{top}/obj", "-o", exe, src])
    libdir = subprocess.check_output([compiler, "--print-libdir"], text=True).strip()
    run([[exe, libdir, f"{out}/ghc.{i}{'.spans' if spans else ''}", part] + (["spans"] if spans else []) for i, part in enumerate(parts(list_file, out))], f"{out}/ghc.log")


def ours(list_file, out, spans):
    exe = f"{os.path.dirname(os.path.abspath(out))}/parsedump-ours"
    subprocess.check_call(["blood", "build", "fhc.parsedump.main", "-o", exe], stdout=subprocess.DEVNULL)
    run([[exe, f"{out}/ours.{i}{'.spans' if spans else ''}", part] + (["spans"] if spans else []) for i, part in enumerate(parts(list_file, out))], f"{out}/ours.log")


def read(out, who, spans):
    files = {}
    for i in range(JOBS):
        text = open(f"{out}/{who}.{i}{'.spans' if spans else ''}", errors="replace").read()
        for chunk in ("\n" + text).split("\nFILE ")[1:]:
            path, _, body = chunk.partition("\n")
            files[path] = body.split("\n")
    return files


def around(a, b, width=110):
    """The two lines cut down to where they part."""
    i = next((k for k, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
    s = max(0, i - 50)
    return a[:18] + " .." + a[s : i + width], b[:18] + " .." + b[s : i + width]


def words(error):
    """An error line in one spelling of quotes and spaces."""
    return " ".join(re.sub("[‘’`']", "'", error).split())


def diff(out, spans, text, show, only, never):
    g, o = read(out, "ghc", spans), read(out, "ours", spans)
    same = errors = 0
    bad = []
    for path, want in g.items():
        got = o.get(path, ["missing"])
        if want[0].startswith("ERROR"):
            errors += 1
            # GHC's message may quote pretty-printed code: compare the place and the code. What fails before
            # the parser runs has neither here.
            early = {"exception": ("cpp", "pragma")}.get(want[0].split(" ")[1], ())
            if got[0].split(" ")[:3] == want[0].split(" ")[:3] and not (text and words(got[0]) != words(want[0])) or got[0].startswith("ERROR ") and got[0].split(" ")[1] in early:
                same += 1
            else:
                bad.append((path, want[0], got[0]))
        elif want == got:
            same += 1
        else:
            i = next((k for k, (x, y) in enumerate(zip(want, got)) if x != y), min(len(want), len(got)))
            line = lambda ls: ls[i] if i < len(ls) else "(end)"
            bad.append((path, line(want), line(got)))
    shown = 0
    for path, w, m in bad:
        if only and only not in path + w + m or never and never in path + w + m:
            continue
        if shown == show:
            break
        shown += 1
        a, b = around(w, m)
        print(f"{path}\n  ghc : {a}\n  ours: {b}")
    print(f"{len(g)} files, {same} the same ({errors} of the files are ones GHC rejects), {len(bad)} differ")


def main():
    a = sys.argv[1:]
    if not a or a[0] not in ("list", "break", "ghc", "ours", "diff"):
        sys.exit(__doc__)
    if a[0] == "list":
        return list_(a[1:])
    if a[0] == "break":
        return break_(a[1], a[2], int(a[3]))
    spans = "spans" in a
    opt = lambda k, d: a[a.index(k) + 1] if k in a else d
    if a[0] == "diff":
        return diff(a[1], spans, "text" in a, int(opt("-n", 10)), opt("-k", ""), opt("-v", ""))
    os.makedirs(a[2], exist_ok=True)
    (ghc if a[0] == "ghc" else ours)(a[1], a[2], spans)


main()
