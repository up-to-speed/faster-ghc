#!/usr/bin/env python3
"""Runs the sessions in tests/cabal/cases with this project's cabal and compares each step with
what the original cabal did.

A case is a directory with `project/`, the files to start from, and `session`, a shell command on
each line; `cabal` in it is the program that is tested. After every step the output, the exit
status and, unless the case has a file `no-trees`, the files that were made are compared. What the
original did is kept in `answers.json`; --again records it anew. Each case has a home directory of
its own, with a clone of the package index.

If the case has a file `mock`, stand-ins take the place of GHC and its tools (see mock.py), and how
they were called is compared too. That file may have the word `more`, for alex, happy and others.

The cases in tests/cabal/real build packages from Hackage with the real tools, which takes minutes.
Their file `archives` names the packages; an archive comes from the user's cache or from Hackage.

    session.py [--again] [--shown N] [--real] [NAME..]

The programs are those in places.py: out/cabal and out/mock unless the environment names others.
"""
import concurrent.futures, difflib, json, os, platform, re, shutil, subprocess, sys, tarfile, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import places
from places import CABAL, GHC, HERE, MOCK, OURS, digest
import mock
WORK = places.WORK + "/work"
# GHC's folder for the user's packages has the machine in its name. In the sessions that is a Mac with Apple silicon.
SYSTEM = "%s-%s" % ({"arm64": "aarch64"}.get(platform.machine(), platform.machine()), sys.platform)

# Where files are compared, below the directory of the case.
TREES = {"p": "p", "store": "store", "logs": "logs", "home-store": "home/.local/state/cabal/store", "home-logs": "home/.cache/cabal/logs", "scripts": "home/.cache/cabal/script-builds",
    "bin": "home/.local/bin", "ghc": "home/.ghc"}

def make_home(top):
    """A home directory with a copy of the package index, which takes no room on the disk."""
    old, home = places.home(), top + "/home"
    for d in (".cache/cabal/packages", ".config/cabal"):
        os.makedirs(os.path.dirname(home + "/" + d), exist_ok=True)
        subprocess.run([*places.COPY, "-R", old + "/" + d, home + "/" + d], check=True)
    config = open(home + "/.config/cabal/config").read()
    open(home + "/.config/cabal/config", "w").write(config.replace(old, home))
    return home

# Files with contents that differ in ways that don't matter: what both programs note for themselves.
def is_private(path):
    if "/.git/" in path: return not path.endswith("/.git/HEAD")
    if "/dist-newstyle/src/" in "/" + path and path.endswith(".cache"): return True
    return "/cache/" in "/" + path and not path.endswith("plan.json") or path.endswith(("/package.cache", ".lock", "/setup-config")) or "multi/paths/" in path

def names(case):
    """What stands for the places that the tests happen to use."""
    out = []
    for a, b in ((os.path.join(WORK, os.path.basename(case)), "@CASE@"), (os.path.join(WORK, "mock"), "@MOCK@"), (os.path.dirname(os.path.dirname(GHC)), "@GHC@")):
        out += [(x, b) for x in dict.fromkeys((os.path.realpath(a), a))]
    return out

def scripts(top):
    """What stands for the directories in which scripts are built. Their names are hashes of the scripts' paths."""
    out, d = [], os.path.join(top, TREES["scripts"])
    for name in os.listdir(d) if os.path.exists(d) else []:
        where = os.path.join(d, name, "scriptlocation")
        if len(name) == 52 and os.path.exists(where): out.append((name, "@SCRIPT " + os.path.relpath(open(where).read(), os.path.realpath(top + "/p")).replace("/", ":") + "@"))
    return out

def documents(path):
    """What is in an archive with documentation, without the times. The original has the files in no order."""
    with tarfile.open(path) as t: return b"\n".join(sorted(b"%s %o " % (m.name.encode(), m.mode) + (t.extractfile(m).read() if m.isfile() else b"") for m in t))

def without_numbers(text):
    """The same without the numbers of processes."""
    text = re.sub(r"/environment\.-\d+", "/environment.-N", text)
    text = re.sub(r"/incoming/new-\d+", "/incoming/new-N", text)
    text = re.sub(r"/cabal-(repl|install)\.-\d+", r"/cabal-\1.-N", text)
    text = re.sub(r"/hsc2hscall\d+-", "/hsc2hscallN-", text)
    # The directories in which a package's own Setup.hs tries things.
    text = re.sub(r"(^| from )(test\w+)-\d+/", r"\1\2-N/", text, flags=re.M)
    return re.sub(r"/dist-newstyle/tmp/src-\d+", "/dist-newstyle/tmp/src-N", text)

def tree(top, places_):
    out = {}
    for d, dirs, files in os.walk(top):
        # What is recorded has the order of a Mac's file system. Others list first what was made first.
        if sys.platform != "darwin":
            dirs.sort()
            files.sort()
        dirs.sort()
        for f in files + [x for x in dirs if os.path.islink(os.path.join(d, x))]:
            p = os.path.join(d, f)
            r = os.path.relpath(p, top)
            if is_private(r): continue
            if os.path.islink(p): out[r] = "-> " + os.readlink(p)
            else:
                data = documents(p) if f.endswith("-docs.tar.gz") else open(p, "rb").read()
                for a, b in places_: data = data.replace(a.encode(), b.encode())
                if f.endswith(".log"): data = without_numbers(data.decode(errors="replace"))
                # `cabal init` writes this year into a license.
                if f.startswith("LICENSE"): data = data.replace(b"%d" % time.localtime().tm_year, b"YEAR")
                out[r] = digest(data) + (" x" if os.access(p, os.X_OK) else "")
    return out

def source(case):
    """The directory that describes a case. It can be given itself."""
    if "/" in case: return case
    real = os.path.join(HERE, "real", case)
    return real if os.path.exists(real) else os.path.join(HERE, "cases", case)

def play(case, program):
    """Runs a case and gives what every step printed and left behind."""
    top = os.path.join(WORK, os.path.basename(case))
    shutil.rmtree(top, ignore_errors=True)
    src = source(case)
    shutil.copytree(os.path.join(src, "project"), os.path.join(top, "p"))
    os.makedirs(top + "/bin")
    os.symlink(program, top + "/bin/cabal")
    tools, log = [os.path.dirname(GHC)], ""
    if os.path.exists(os.path.join(src, "mock")):
        root = os.path.join(WORK, "mock")
        tools, log = [root + "/bin"], top + "/calls"
        if "more" in open(os.path.join(src, "mock")).read(): tools.append(root + "/more")
    home = make_home(top)
    if os.path.exists(src + "/archives"):
        for a in open(src + "/archives").read().split(): places.archive(home, a)
    if os.path.exists(src + "/packages"): subprocess.run([*places.COPY, "-R", src + "/packages/.", os.path.join(home, places.INDEX)], check=True)
    env = {"HOME": home, "PATH": ":".join([top + "/bin"] + tools + ["/usr/bin", "/bin"]), "CASE": top}
    if log: env["MOCK_LOG"] = log
    steps, setups, known = [], set(), names(case)
    for line in open(os.path.join(src, "session")):
        line = line.strip()
        if not line or line.startswith("#"): continue
        if log: open(log, "w").close()
        t = time.time()
        r = subprocess.run(["/bin/sh", "-c", line.replace("aarch64-darwin", SYSTEM)], cwd=top + "/p", env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace")
        step = {"line": line, "out": places.without_ticker(r.stdout), "err": places.without_ticker(r.stderr), "code": r.returncode, "ms": round((time.time() - t) * 1000)}
        if log: step["calls"] = mock.calls(log, env, "-j1" in line, setups)
        made = [x for x in scripts(top) if x not in known]
        known += made
        if not os.path.exists(os.path.join(src, "no-trees")): step["files"] = {d + "/" + f: h for d, place in TREES.items() for f, h in tree(os.path.join(top, place), known).items()}
        text = json.dumps(step)
        for a, b in known[len(names(case)):]: text = text.replace(a, b)
        steps.append(json.loads(text))
    shutil.rmtree(top + "/home/.cache/cabal/packages", ignore_errors=True)
    return steps

def plain(steps, case):
    """The same without what differs between computers and days."""
    text = json.dumps(steps)
    for a, b in names(case): text = text.replace(a, b)
    text = re.sub(r"is \d+ days old", "is N days old", text)
    return json.loads(without_numbers(text))

def packed(steps):
    """The steps with only those files that a step made, changed or, with None, removed."""
    out, before = [], {}
    for s in steps:
        if "files" in s:
            now = s["files"]
            s = dict(s, files={**{f: h for f, h in now.items() if before.get(f) != h}, **{f: None for f in before if f not in now}})
            before = now
        out.append(s)
    return out

def unpacked(steps):
    out, files = [], {}
    for s in steps:
        if "files" in s:
            files = {f: h for f, h in {**files, **s["files"]}.items() if h is not None}
            s = dict(s, files=files)
        out.append(s)
    return out

def call_differences(a, b):
    """The lines that differ; of two that are alike only the words that differ."""
    out = []
    for kind, a0, a1, b0, b1 in difflib.SequenceMatcher(None, a, b, False).get_opcodes():
        if kind == "equal": continue
        olds, news = a[a0:a1], b[b0:b1]
        while olds and news and olds[0].split(":")[0].split("=")[0] == news[0].split(":")[0].split("=")[0]:
            x, y = olds.pop(0).split(" "), news.pop(0).split(" ")
            out.append("~ " + " ".join(x[:3]) + " ..")
            for k, x0, x1, y0, y1 in difflib.SequenceMatcher(None, x, y, False).get_opcodes():
                if k != "equal": out.append("    -[%s] +[%s] after %s" % (" ".join(x[x0:x1]), " ".join(y[y0:y1]), " ".join(x[max(0, x0 - 2):x0])))
        out += ["-" + x for x in olds] + ["+" + y for y in news]
    return out

def differences(want, got):
    out = []
    for part in ("out", "err", "code"):
        a, b = str(want[part]), str(got[part])
        # Units that are built at the same time talk at the same time.
        if "files" in want and "-j1" not in want["line"] and sorted(a.split("\n")) == sorted(b.split("\n")): continue
        if a != b: out += [part + ":"] + list(difflib.unified_diff(a.split("\n"), b.split("\n"), "cabal", "ours", lineterm="", n=1))[2:]
    if want.get("calls") != got.get("calls"):
        a, b = ["\n".join(x.get("calls", [])).split("\n") for x in (want, got)]
        out += ["calls:"] + call_differences(a, b)
    if "files" in want and "files" in got:
        a, b = want["files"], got["files"]
        for p in sorted(set(a) | set(b)):
            if p not in b: out.append("missing file: " + p)
            elif p not in a: out.append("extra file: " + p)
            elif a[p] != b[p]: out.append("different file: " + p)
    return out

def main():
    args = sys.argv[1:]
    again = "--again" in args
    shown = 10
    if "--shown" in args:
        i = args.index("--shown")
        shown = int(args[i + 1])
        del args[i:i + 2]
    real = "--real" in args
    cases = [a for a in args if not a.startswith("--")] or sorted(os.listdir(os.path.join(HERE, "real" if real else "cases")))
    places.home()
    mock.prepare(os.path.join(WORK, "mock"), MOCK, GHC)
    os.makedirs(places.ANSWERS, exist_ok=True)
    def compare(case):
        answers = os.path.join(source(case), "answers.json") if places.ANSWERS == HERE else os.path.join(places.ANSWERS, os.path.basename(case) + ".json")
        if again or not os.path.exists(answers):
            json.dump(packed(plain(play(case, CABAL), case)), open(answers, "w"), indent=0, sort_keys=True)
            # What it left is kept, to look at.
            top = os.path.join(WORK, os.path.basename(case))
            shutil.rmtree(top + ".cabal", ignore_errors=True)
            os.rename(top, top + ".cabal")
        want = unpacked(json.load(open(answers)))
        got = plain(play(case, OURS), case)
        fine, said = 0, []
        for a, b in zip(want, got):
            d = differences(a, b)
            if a["line"] != b["line"]: d = ["the session has changed since the answers were recorded: use --again"]
            if d: said.append("-- %s: %s\n%s" % (case, a["line"], "\n".join("   " + x for x in d[:shown])))
            else: fine += 1
        said.append("%s: %d of %d steps the same; cabal %d ms, ours %d ms" % (case, fine, len(want), sum(s["ms"] for s in want), sum(s["ms"] for s in got)))
        return fine, len(want), "\n".join(said)
    good = total = 0
    with concurrent.futures.ThreadPoolExecutor(1 if real else 4) as pool:
        for fine, steps, said in pool.map(compare, cases):
            good, total = good + fine, total + steps
            print(said, flush=True)
    print("%d of %d steps the same" % (good, total))
    sys.exit(0 if good == total else 1)

if __name__ == "__main__": main()
