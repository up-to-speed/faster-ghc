"""Sets up the stand-ins for GHC's tools that src/cabal/mock.blood describes, and reads their notes.

prepare(ROOT) puts them into ROOT/bin and asks the real programs beside GHC, once, what cabal will
ask the stand-ins. calls(LOG, ..) gives the notes in a form that can be compared.
"""
import fcntl, json, os, re, shutil, subprocess

# What cabal asks. Programs that aren't part of GHC get made-up answers.
QUESTIONS = {
    "ghc": ["--numeric-version", "--version", "--info", "--supported-languages", "--supported-extensions", "--print-global-package-db", "--print-libdir"],
    "ghc-pkg": ["--version"], "haddock": ["--version", "--ghc-version"], "hsc2hs": ["--version"], "hpc": ["version"], "runghc": ["--version"], "cc": ["-dumpversion", "--version", "-v"], "ld": ["--help", "-v"], "strip": ["--version"],
}
MADE_UP = {
    ("alex", "--version"): "Alex version 3.5.1.0, (c) 2003 Chris Dornan and Simon Marlow\n",
    ("happy", "--version"): "Happy Version 2.1.3 Copyright (c) 1993-1996 Andy Gill, Simon Marlow (c) 1997-2005 Simon Marlow\n",
    ("c2hs", "--numeric-version"): "0.28.8\n", ("cpphs", "--version"): "cpphs 1.20.9\n",
    ("pkg-config", "--version"): "0.29.2\n", ("pkg-config", "--variable"): "/usr/lib/pkgconfig\n",
    ("pkg-config", "--list-all"): "foo-c   foo-c - A library\nzlib    zlib - Compression\ntiny    tiny - Another library\n",
}
# Programs that do their work themselves.
REAL = ["ghc-pkg"]
# Programs that are only there if a case asks for them, in the directory `more`.
MORE = ["alex", "happy", "c2hs", "cpphs", "pkg-config"]

def setting(info, name):
    m = re.search(r'\("%s","([^"]*)"\)' % re.escape(name), info)
    return m.group(1) if m else ""

def prepare(root, program, ghc):
    """Makes the directory with the stand-ins, unless it's there and newer than the program. Several tests can ask at the same time."""
    os.makedirs(os.path.dirname(root), exist_ok=True)
    with open(root + ".lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        make(root, program, ghc)

def make(root, program, ghc):
    done = os.path.join(root, "done")
    if os.path.exists(done) and os.path.getmtime(done) > os.path.getmtime(program): return
    shutil.rmtree(root, ignore_errors=True)
    beside = os.path.dirname(ghc)
    info = subprocess.run([ghc, "--info"], capture_output=True, text=True).stdout
    where = {"cc": setting(info, "C compiler command"), "ld": setting(info, "ld command"), "strip": "/usr/bin/strip"}
    version = subprocess.run([ghc, "--numeric-version"], capture_output=True, text=True).stdout.strip()
    names = {"ghc": ["ghc", "ghc-" + version], "ghc-pkg": ["ghc-pkg", "ghc-pkg-" + version], "runghc": ["runghc", "runghc-" + version]}
    for t in ("haddock", "hsc2hs", "hpc"): names[t] = [t, "%s-ghc-%s" % (t, version)]
    for t in ("cc", "ld", "ar", "strip", "program", "setup"): names[t] = [t]
    for folder, tools in (("bin", names), ("more", {t: [t] for t in MORE})):
        os.makedirs(os.path.join(root, folder))
        for all_names in tools.values():
            for n in all_names: subprocess.run(["cp", "-c", program, os.path.join(root, folder, n)], check=True)
    for tool, questions in QUESTIONS.items():
        os.makedirs(os.path.join(root, "answers", tool))
        real = where.get(tool) or os.path.join(beside, tool)
        for q in questions:
            r = subprocess.run([real, q], capture_output=True, text=True, errors="replace", stdin=subprocess.DEVNULL)
            text = r.stdout
            if q == "--info":
                for setting_name, tool_name in (("C compiler command", "cc"), ("ld command", "ld"), ("Merge objects command", "ld"), ("ar command", "ar")):
                    text = text.replace('("%s","%s")' % (setting_name, setting(info, setting_name)), '("%s","%s/bin/%s")' % (setting_name, root, tool_name))
            answer(root, tool, q, r.returncode, text)
    for (tool, q), text in MADE_UP.items(): answer(root, tool, q, 0, text)
    os.makedirs(os.path.join(root, "real"))
    for tool in REAL: open(os.path.join(root, "real", tool), "w").write(os.path.join(beside, tool) + "\n")
    open(done, "w").close()

def answer(root, tool, question, code, text):
    d = os.path.join(root, "answers", tool)
    os.makedirs(d, exist_ok=True)
    open(os.path.join(d, question.replace("/", "%")), "w").write("%d\n%s" % (code, text))

# Numbers of processes in the names of files.
PIDS = [(r"/objs-\d+/", "/objs-PID/"), (r"/cabal-repl\.-\d+", "/cabal-repl.-PID"), (r"/(ar|ld)\d+-\d+\.rsp", r"/\1.rsp"), (r"/(new|src|multi-out)-\d+/", r"/\1-PID/"), (r"package-registration-(-?)\d+", "package-registration-PID"), (r"hsc2hs-response\d+-\d+\.txt", "hsc2hs-response.txt"),
    (r"/haddock-(objs|his)-\d+", r"/haddock-\1-PID"), (r"/haddock-(prologue|response)\d+-\d+\.txt", r"/haddock-\1.txt")]

def tidy(text):
    for a, b in PIDS: text = re.sub(a, b, text)
    return TRIAL.sub("/TMP", text)

# Files that exist for a moment only.
TRIAL = re.compile(r"/(?:var/folders/\S*/T|tmp)/\d+(?:-\d+)?(?:\.\w+)?(?= |$)|/ld-test-\d+/")

def is_question(call):
    """Whether cabal only wants to know something, which the two programs do in different ways."""
    words = " ".join(call["args"])
    if call["tool"] in ("ghc", "ld"): return bool(TRIAL.search(words))
    if call["tool"] == "ghc-pkg": return call["args"][0] == "dump"
    if call["tool"] == "pkg-config": return call["args"][0] == "--modversion"
    # cabal tries the C compiler even if there is nothing to look for.
    return call["tool"] == "cc" and " -l" not in words and "#include" not in "".join(call["files"])

def sort_units(call):
    """Sorts the units of a session, but for the last. cabal leaves their order to the file system."""
    words, files = call["args"], sorted(call["files"][:-1]) + call["files"][-1:]
    head = words[:words.index("-unit")]
    call["files"] = files
    call["args"] = head + [w for f in files for w in ("-unit", f.split("\n")[0])]

def calls(log, base, in_order, setups):
    """The calls noted in a file, without those that only find something out. `base` is the
    environment that all of them have. Unless the order matters, they are sorted. `setups` gets
    the calls that compile a package's own Setup."""
    out = []
    for line in open(log, errors="replace"):
        c = json.loads(line)
        if is_question(c): continue
        if "-unit" in c["args"]: sort_units(c)
        env = [e for e in c["env"] if base.get(e.split("=", 1)[0]) != e.split("=", 1)[-1]]
        text = "%s in %s: %s" % (c["tool"], c["cwd"], " ".join(quoted(a) for a in c["args"]))
        out.append(tidy("\n".join([text] + ["    " + e for e in env] + ["    " + l for f in c["files"] for l in f.split("\n")])))
    # cabal compiles a package's Setup again before each step, which has no effect.
    kept = []
    for c in out:
        if c.startswith("ghc in ") and "/setup/setup.hs" in c:
            if c in setups: continue
            setups.add(c)
        kept.append(c)
    return kept if in_order else sorted(kept)

def quoted(word): return word if re.fullmatch(r"[-\w./=:,+@%]+", word) else "'%s'" % word
