"""Runs a tool on small cases and compares each step with what the original tool did.

    steps.py CASES NAME=OURS NAME=ORIGINAL [--again] [--shown N] [CASE..]

CASES is a directory with one directory for each case: `project/`, the files to start from (it may be missing), and
`session`, a shell command on each line, in which the tool is called NAME. Lines that begin with # are remarks.
After every step the output, the exit status and the files are compared. What the original did is in `answers.json`;
--again records it anew. The environment has only HOME, CASE, the names in STEPS_PLACES and STEPS_ENV (NAME=VALUE ..) and PATH, where
the directories in STEPS_PATH come before the system's. STEPS_READER=FILE.py names a module that turns files into a text to compare: `text(data)` for those
called as in its set NAMES. After a remark that ends in `(loose)` it is `loose(name, data, checksums)`, for all files; `checksums` has the content of each file by
its MD5. STEPS_JOBS says how many cases run at the same time (4).
Both programs run in the same place, out/.steps/NAME/CASE; what the original left is in CASE.original after --again.
"""
import concurrent.futures, difflib, hashlib, importlib.util, json, os, re, shutil, subprocess, sys

TREE = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
# Where the session of a case names other things that differ between computers: WORD=PATH.
PLACES = [w.split("=", 1) for w in os.environ.get("STEPS_PLACES", "").split()]
ENV = dict(w.split("=", 1) for w in os.environ.get("STEPS_ENV", "").split())

reader = None
if os.environ.get("STEPS_READER"):
    spec = importlib.util.spec_from_file_location("reader", os.environ["STEPS_READER"])
    reader = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(reader)

def tidy(data):
    """The same without the numbers of processes and without present times (a session that looks at times sets them to 2001)."""
    data = re.sub(rb"(hsc2hscall)\d+-", rb"\1PID-", data)
    return re.sub(rb"\b20[2-9]\d-\d\d-\d\d \d\d:\d\d:\d\d(\.\d+)?", b"TIME", data)

def files(top, loose=False):
    out, read = {}, {}
    for d, dirs, names in os.walk(top):
        dirs.sort()
        if not names and not dirs: out[os.path.relpath(d, top) + "/"] = "empty"
        for f in names + [x for x in dirs if os.path.islink(os.path.join(d, x))]:
            p = os.path.join(d, f)
            r = tidy(os.path.relpath(p, top).encode()).decode()
            if os.path.islink(p): out[r] = "-> " + os.readlink(p)
            elif not os.access(p, os.R_OK): out[r] = "unreadable"
            else: read[r] = p, open(p, "rb").read()
    checksums = {hashlib.md5(data).digest(): data for p, data in read.values()} if loose else {}
    for r, (p, data) in read.items():
        f = os.path.basename(p)
        if reader and loose: data = reader.loose(f, data, checksums)
        elif reader and f in reader.NAMES: data = reader.text(data)
        # Object files and programs have times and places in them.
        kind = "program" if data[:4] in (b"\xcf\xfa\xed\xfe", b"\x7fELF") else hashlib.sha256(plain(data, os.path.dirname(top))).hexdigest()[:16]
        out[r] = kind + (" x" if os.access(p, os.X_OK) else "")
    return out

def plain(data, top):
    for place, name in [(top, "@CASE@")] + [(p, "@%s@" % w) for w, p in PLACES]:
        place, name = place.encode(), name.encode()
        # GHC's package.cache has the length of each text before it.
        if data[:8] == b"\0ghcpkg\0": data = re.sub(b"(?s)(.{8})" + re.escape(place), lambda m: resized(m[1], len(name) - len(place)) + place, data)
        data = data.replace(place, name)
    return tidy(data)

def resized(length, more):
    """A length for a text that begins here with a name of another length, if it is one."""
    n = int.from_bytes(length, "big")
    return (n + more).to_bytes(8, "big") if -more <= n < 1 << 16 else length

def play(source, top, name, program):
    shutil.rmtree(top, ignore_errors=True)
    if os.path.exists(source + "/project"): shutil.copytree(source + "/project", top + "/p", symlinks=True)
    else: os.makedirs(top + "/p")
    os.makedirs(top + "/bin")
    os.symlink(program, top + "/bin/" + name)
    env = {"HOME": top, "PATH": ":".join([top + "/bin", *os.environ.get("STEPS_PATH", "").split(), "/usr/bin", "/bin"]), "CASE": top, **dict(PLACES), **ENV}
    steps, before, loose = [], {}, False
    lines = open(source + "/session").read().split("\n")
    for line in lines:
        line = line.strip()
        loose = loose or line.startswith("#") and line.endswith("(loose)")
        if not line or line.startswith("#"): continue
        r = subprocess.run(["/bin/sh", "-c", line], cwd=top + "/p", env=env, stdin=subprocess.DEVNULL, capture_output=True)
        now = files(top + "/p", loose)
        out, err = (plain(b, top).decode(errors="backslashreplace") for b in (r.stdout, r.stderr))
        steps.append({"line": line, "out": out, "err": err, "code": r.returncode, "files": {**{f: h for f, h in now.items() if before.get(f) != h}, **{f: None for f in before if f not in now}}})
        before = now
    return steps

def differences(want, got):
    out = []
    if want["line"] != got["line"]: return ["the session has changed since the answers were recorded: use --again"]
    for part in ("out", "err", "code"):
        a, b = str(want[part]), str(got[part])
        if a != b: out += [part + ":"] + list(difflib.unified_diff(a.split("\n"), b.split("\n"), lineterm="", n=1))[2:]
    a, b = want["files"], got["files"]
    for p in sorted(set(a) | set(b)):
        if a.get(p, "") != b.get(p, ""): out.append("file %s: %s, not %s" % (p, b.get(p, "as before"), a.get(p, "as before")))
    return out

def main():
    args = sys.argv[1:]
    again, shown = "--again" in args, 12
    if "--shown" in args:
        i = args.index("--shown")
        shown = int(args[i + 1])
        del args[i:i + 2]
    where, ours, original, *cases = [a for a in args if a != "--again"]
    (name, ours), (_, original) = ours.split("=", 1), original.split("=", 1)
    where, ours = os.path.realpath(where), os.path.realpath(ours)
    work = os.path.join(TREE, "out/.steps", name)
    os.makedirs(work, exist_ok=True)
    def compare(case):
        source, top = os.path.join(where, case), os.path.join(work, case)
        answers = source + "/answers.json"
        if again or not os.path.exists(answers):
            json.dump(play(source, top, name, original), open(answers, "w"), indent=0, sort_keys=True)
            shutil.rmtree(top + ".original", ignore_errors=True)
            os.rename(top, top + ".original")
        want, got = json.load(open(answers)), play(source, top, name, ours)
        fine, said = 0, []
        for a, b in zip(want, got):
            d = differences(a, b)
            if d: said.append("-- %s: %s\n%s" % (case, a["line"], "\n".join("   " + x for x in d[:shown])))
            else: fine += 1
        if len(want) != len(got): said.append("-- %s: %d steps instead of %d: use --again" % (case, len(got), len(want)))
        return fine, max(len(want), len(got)), "\n".join(said)
    good = total = 0
    with concurrent.futures.ThreadPoolExecutor(int(os.environ.get("STEPS_JOBS", "4"))) as pool:
        for fine, steps, said in pool.map(compare, cases or sorted(c for c in os.listdir(where) if os.path.exists(os.path.join(where, c, "session")))):
            good, total = good + fine, total + steps
            if said: print(said, flush=True)
    print("%d of %d steps the same" % (good, total))
    sys.exit(0 if good == total else 1)

main()
