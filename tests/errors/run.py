#!/usr/bin/env python3
"""Compares what our `ghc` prints about code that GHC refuses or warns of, and its exit code, with GHC 9.8.4's own output, byte for byte.
In the folder `builds` it is what `fhc build` prints about a project, compared with what cabal and GHC print.

    run.py [OPTIONS] [NAME..]      all tests, or those whose names contain one of the words

    --part N/M     only every Mth test, beginning with the Nth
    --jobs J       how many tests run at the same time (4)
    --again        also those whose result is known (out/errors/results.json has the results of the last build)
    --quiet        only what differs; else one line for each test
    --modules      only tests of one module; those of whole builds need all of fhc
    --diff N       show up to N lines of each difference (20)
    --accept       ask GHC anew and write what it says to NAME.txt

Two kinds of tests, with the original's answer in NAME.txt:

  FOLDER/NAME.hs, FOLDER/NAME.hs-boot: compiled alone with `ghc -c`. The first lines may say
      -- flags: OPTIONS..
      -- needs: FILE..    files in FOLDER/with/ that are compiled before; A.hi=B.hi copies an interface, A.hi= deletes it
  FOLDER/NAME.case: files and commands. `=== PATH` begins a file (its text follows), `$ COMMAND` is run by the shell; files that
      come after a command are written after it. `cabal` is fhc or the real one. Of its output the lines about progress are left out.

known.txt names the tests where we don't have GHC's words, with the reason: `NAME ghc: WHY` if we leave the module to GHC, `NAME wrong: WHY` if
we say something else; `NAME@linux` and `NAME@macos` are for one system. A test fails if it does anything but what that list says, also if it has GHC's
words now.

TOOL=PROGRAM names a built `ghc`, FHC=PROGRAM a built `fhc`; else tests/build-tool.sh makes them. The real GHC 9.8.4 is GHC=PROGRAM, or the `ghc` on PATH.
--accept in `builds` also needs cabal 3.14.1.0: CABAL=PROGRAM, or the `cabal` on PATH.
The recorded answers are those of a Mac with Apple silicon. For another machine, ANSWERS=FOLDER keeps those of GHC and cabal there: they are asked when a test has none yet or has changed.
"""
import concurrent.futures, difflib, hashlib, json, os, re, shlex, shutil, subprocess, sys

HERE = os.path.dirname(os.path.realpath(__file__))
TREE = os.path.dirname(os.path.dirname(HERE))
OUT = TREE + "/out/errors"
LIMIT = 120  # seconds for one command

def tests():
    found = {}
    for d, dirs, names in os.walk(HERE):
        dirs[:] = sorted(x for x in dirs if x not in ("with", "__pycache__"))
        for f in sorted(names):
            m = re.fullmatch(r"(.*)\.(hs|hs-boot|case)", f)
            if m: found[os.path.relpath(os.path.join(d, m[1]), HERE)] = os.path.join(d, f)
    return found

def known():
    """The tests of known.txt: {name: "left" or "differs"}"""
    out = {}
    for line in open(HERE + "/known.txt", encoding="utf-8"):
        if line.strip() and not line.startswith("#"):
            name, kind = line.split()[:2]
            name, _, system = name.partition("@")
            if system in ("", {"darwin": "macos"}.get(sys.platform, sys.platform)): out[name] = {"ghc:": "left", "wrong:": "differs"}[kind]
    return out

def environment(real):
    env = {k: os.environ[k] for k in ("PATH", "TMPDIR", "LANG", "LC_ALL") if k in os.environ}
    return dict(env, FHC_GHC=real, FHC_CACHE=os.environ.get("FHC_CACHE", TREE + "/out/fhc-cache"), HOME=OUT + "/home", TERM="dumb", LANG="en_US.UTF-8" if sys.platform == "darwin" else "C.UTF-8")

# Where Rosetta translates them, GHC's programs say this now and then, in the middle of a line.
ROSETTA = re.compile(r"\S{1,200}: Ticker: poll failed: Interrupted system call: Interrupted system call\s")

def said(command, folder, env):
    try:
        r = subprocess.run(command, cwd=folder, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=LIMIT)
        return ROSETTA.sub("", r.stdout.decode("utf-8", "replace")) + "exit %d\n" % r.returncode
    except subprocess.TimeoutExpired:
        return "no answer after %d seconds\n" % LIMIT

def module(tool, path, name, place, env):
    """One module, after those that it needs."""
    folder, file = os.path.split(path)
    flags, needs = [], []
    for line in open(path, encoding="utf-8", errors="replace"):
        if line.startswith("-- flags: "): flags = shlex.split(line[10:])
        elif line.startswith("-- needs: "): needs = line[10:].split()
        else: break
    out = ""
    for n in needs:
        if "=" in n:
            a, b = (os.path.join(place, x) for x in n.split("="))
            if n.endswith("="): os.remove(a)
            else: shutil.copy(a, b)
        else: out += re.sub(r"exit 0\n$", "", said([tool, "-c", "-v0", "-outputdir", place, "with/" + n], folder, env))
    return out + said([tool, "-c", "-v0", "-fforce-recomp", "-outputdir", place] + flags + [file], folder, env)

# What a build says on its way, and about the tests' settings. fhc says less of it than cabal, and puts its empty lines elsewhere.
PROGRESS = re.compile(r"Build profile: |In order, the following will be built| - \S+ \(|(Configuring|Preprocessing|Building) .*\.\.\.$|\[ *(\d+ of +\d+|link)\] |Resolving dependencies|"
    r"Configuration is affected by the following files:|- cabal\.project$|Config file |Writing default configuration|Warning: The package list for |update' to download it\.$|"
    r"Warning: No remote package servers have been specified\.|one specified in the config file\.$|\s*$")

def case(tool, path, name, place, env):
    """Files and commands."""
    program = place + "/bin"
    top = place + "/p"
    os.makedirs(program), os.makedirs(top)
    beside = os.path.dirname(env["FHC_GHC"])
    programs = [("cabal", tool), ("ghc", env["FHC_GHC"])] if is_build(name) else [("ghc", tool)]
    # No links: `blood build` refuses a tree with links, also below out/.
    for called, real in programs + [("ghc-pkg", beside + "/ghc-pkg"), ("hsc2hs", beside + "/hsc2hs")]:
        with open(program + "/" + called, "w") as f: f.write('#!/bin/sh\nexec "%s" "$@"\n' % real)
        os.chmod(program + "/" + called, 0o755)
    env = dict(env, PATH=program + ":" + env["PATH"])
    if is_build(name):
        # A home directory with settings, because cabal writes its own ones and tells it. Without a server for splices nothing goes on after a build.
        os.makedirs(place + "/home/.config/cabal")
        open(place + "/home/.config/cabal/config", "w").close()
        env.update(HOME=place + "/home", FHC_SERVER="off", FHC_SHARE="off", FHC_HOME=TREE)
    out, file = "", None
    for line in open(path, encoding="utf-8").read().splitlines(True) + ["$ "]:
        if line.startswith("=== ") or line.startswith("$ "):
            if file: file.close()
            file = None
        if line.startswith("=== "):
            p = os.path.join(top, line[4:].strip())
            os.makedirs(os.path.dirname(p), exist_ok=True)
            file = open(p, "w", encoding="utf-8")
        elif line.startswith("$ "):
            if not line[2:].strip(): continue
            answer = said(["/bin/sh", "-c", line[2:].strip()], top, env)
            if line.startswith("$ cabal "): answer = "".join(x for x in answer.splitlines(True) if not PROGRESS.match(x))
            # GHC's folder for temporary files, which GNU's linkers name in their messages
            answer = re.sub(r"/[^\s:]*/ghc\d+_\d+/", "@TMP@/", answer)
            out += line + answer
        elif file: file.write(line)
    return out

def is_build(name): return name.startswith("builds/")

def ask(tools, path, name, env, who):
    """`tools`: a `ghc` and a `cabal`"""
    tool = tools[is_build(name)]
    place = "%s/%s/%s" % (OUT, who, name)
    shutil.rmtree(place, ignore_errors=True)
    os.makedirs(place)
    try: return (case if path.endswith(".case") else module)(tool, path, name, place, env).replace(place, "@CASE@")
    finally: shutil.rmtree(place, ignore_errors=True)

def digest(*files):
    h = hashlib.sha256()
    for f in files: h.update(open(f, "rb").read())
    return h.hexdigest()[:20]

def helpers(path):
    """What else a test reads: the files in `with` beside it."""
    d = os.path.dirname(path) + "/with"
    return [os.path.join(d, f) for f in sorted(os.listdir(d))] if os.path.isdir(d) else []

OWN = os.environ.get("ANSWERS")

def answer_file(name, path):
    """Where the original's answer is."""
    return "%s/%s.%s.txt" % (OWN, name, digest(path, *helpers(path))) if OWN else os.path.splitext(path)[0] + ".txt"

def compare(answer, ours):
    if ours == answer: return "same", ""
    m = re.search(r"the real GHC does this: (.*)|^(GHC compiles .*)", ours, re.M)
    if m: return "left", m[1] or m[2]
    return "differs", "".join(x if x.endswith("\n") else x + "\n" for x in list(difflib.unified_diff(answer.splitlines(True), ours.splitlines(True), "GHC", "ours", n=0))[2:])

def main():
    options, words, args = {"--jobs": "4", "--diff": "20", "--part": "1/1"}, [], sys.argv[1:]
    while args:
        a = args.pop(0)
        if a in options: options[a] = args.pop(0)
        elif a in ("--again", "--quiet", "--modules", "--accept"): options[a] = True
        elif a.startswith("-"): sys.exit(__doc__)
        else: words.append(a)
    real = os.path.realpath(os.environ.get("GHC") or shutil.which("ghc") or sys.exit("this needs GHC 9.8.4: put it on PATH, or its file name in GHC"))
    n, m = map(int, options["--part"].split("/"))
    todo = [(name, path) for name, path in tests().items() if (not words or any(w in name for w in words)) and not ("--modules" in options and is_build(name))][n - 1::m]
    env = environment(real)
    os.makedirs(env["HOME"], exist_ok=True)
    pool = concurrent.futures.ThreadPoolExecutor(int(options["--jobs"]))
    builds = [is_build(name) for name, _ in todo]
    asked = [t for t in todo if "--accept" in options or OWN and not os.path.exists(answer_file(*t))]
    if asked:
        cabal = os.environ.get("CABAL") or shutil.which("cabal") or any(builds) and sys.exit("this needs cabal 3.14.1.0: put it on PATH, or its file name in CABAL")
        def accept(t):
            text = ask((real, cabal), t[1], t[0], env, "ghc")
            os.makedirs(os.path.dirname(answer_file(*t)), exist_ok=True)
            with open(answer_file(*t), "w", encoding="utf-8") as f: f.write(text)
            return t[0]
        for name in pool.map(accept, asked):
            if "--accept" in options: print(name)
        if "--accept" in options: return
    def built(variable, entry, name):
        """The program that `variable` names, or a new one"""
        tool = os.environ.get(variable)
        if not tool:
            tool = TREE + "/out/" + name
            r = subprocess.run(["sh", TREE + "/tests/build-tool.sh", entry, tool], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            if r.returncode: sys.exit(r.stdout.decode())
        return os.path.realpath(tool)
    tools = (built("TOOL", "fhc.ghc.main", "ghc-tool") if not all(builds) else "", built("FHC", "fhc.main", "fhc-tool") if any(builds) else "")
    env.update(FHC_GHC_ONLY="1", FHC_GHC_WHY="1")
    # `bin/tools/ghc` is a script that starts the `out/fhc` beside it.
    programs = [x.removesuffix("/bin/tools/ghc") + "/out/fhc" if x.endswith("/bin/tools/ghc") else x for x in tools]
    before, results, build = {}, OUT + "/results.json", [digest(x) if x else "" for x in programs]
    if os.path.exists(results): before = json.load(open(results))
    expected = known()
    def one(t):
        name, path = t
        answer = answer_file(name, path)
        if not os.path.exists(answer): return name, "", ["differs", "no answer of GHC (run.py --accept %s)\n" % name]
        key = digest(path, answer, *helpers(path)) + build[is_build(name)]
        if "--again" not in options and before.get(name, [""])[0] == key: return name, key, before[name][1:]
        return name, key, list(compare(open(answer, encoding="utf-8").read(), ask(tools, path, name, env, "ours")))
    count = {"same": 0, "left": 0, "differs": 0}
    bad = 0
    for name, key, (state, what) in pool.map(one, todo):
        before[name] = [key, state, what]
        count[state] += 1
        should = expected.get(name, "same")
        bad += state != should
        if state != should or "--quiet" not in options:
            print({"same": "same    ", "left": "to GHC  ", "differs": "DIFFERS "}[state] + name + (": " + what if state == "left" else ""))
            if state == "differs": print("".join("    " + x for x in what.splitlines(True)[:int(options["--diff"])]), end="")
        if state != should: print("    known.txt says " + {"same": "nothing of this", "left": "that we leave it to GHC", "differs": "that our words are wrong"}[should])
    every = {name for name in tests()}
    for name in [x for x in before if x not in every]: del before[name]
    with open(results + ".new", "w") as f: json.dump(before, f, indent=0, sort_keys=True)
    os.replace(results + ".new", results)
    print("%d tests: %d with GHC's words, %d left to GHC, %d with other words; %d not as known.txt says" % (len(todo), count["same"], count["left"], count["differs"], bad))
    sys.exit(1 if bad else 0)

main()
