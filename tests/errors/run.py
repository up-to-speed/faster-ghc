#!/usr/bin/env python3
"""Compares what our `ghc` prints about code that GHC refuses or warns of, and its exit code, with GHC 9.8.4's own output, byte for byte.

    run.py [OPTIONS] [NAME..]      all tests, or those whose names contain one of the words

    --part N/M     only every Mth test, beginning with the Nth
    --jobs J       how many tests run at the same time (4)
    --again        also those whose result is known (out/errors/results.json has the results of the last build)
    --quiet        only what differs; else one line for each test
    --diff N       show up to N lines of each difference (20)
    --accept       ask GHC anew and write what it says to NAME.txt

Two kinds of tests, with GHC's answer in NAME.txt:

  FOLDER/NAME.hs, FOLDER/NAME.hs-boot: compiled alone with `ghc -c`. The first lines may say
      -- flags: OPTIONS..
      -- needs: FILE..    files in FOLDER/with/ that are compiled before; A.hi=B.hi copies an interface, A.hi= deletes it
  FOLDER/NAME.case: files and commands. `=== PATH` begins a file (its text follows), `$ COMMAND` is run by the shell; files that
      come after a command are written after it.

known.txt names the tests where we don't have GHC's words, with the reason: `NAME ghc: WHY` if we leave the module to GHC, `NAME wrong: WHY` if
we say something else. A test fails if it does anything but what that list says, also if it has GHC's words now.

TOOL=PROGRAM names a built `ghc`; else tests/build-tool.sh makes it. The real GHC 9.8.4 is GHC=PROGRAM, or the `ghc` on PATH.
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
            out[name] = {"ghc:": "left", "wrong:": "differs"}[kind]
    return out

def environment(real):
    env = {k: os.environ[k] for k in ("PATH", "TMPDIR", "LANG", "LC_ALL") if k in os.environ}
    return dict(env, FHC_GHC=real, FHC_CACHE=os.environ.get("FHC_CACHE", TREE + "/out/fhc-cache"), HOME=OUT + "/home", TERM="dumb", LANG="en_US.UTF-8")

def said(command, folder, env):
    try:
        r = subprocess.run(command, cwd=folder, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=LIMIT)
        return r.stdout.decode("utf-8", "replace") + "exit %d\n" % r.returncode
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

def case(tool, path, name, place, env):
    """Files and commands."""
    program = place + "/bin"
    top = place + "/p"
    os.makedirs(program), os.makedirs(top)
    # No links: `blood build` refuses a tree with links, also below out/.
    for name, real in ("ghc", tool), ("ghc-pkg", os.path.dirname(env["FHC_GHC"]) + "/ghc-pkg"):
        with open(program + "/" + name, "w") as f: f.write('#!/bin/sh\nexec "%s" "$@"\n' % real)
        os.chmod(program + "/" + name, 0o755)
    env = dict(env, PATH=program + ":" + env["PATH"])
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
            if line[2:].strip(): out += line + said(["/bin/sh", "-c", line[2:].strip()], top, env)
        elif file: file.write(line)
    return out

def ask(tool, path, name, env, who):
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

def compare(answer, ours):
    if ours == answer: return "same", ""
    m = re.search(r"the real GHC does this: (.*)", ours)
    if m: return "left", m[1]
    return "differs", "".join(x if x.endswith("\n") else x + "\n" for x in list(difflib.unified_diff(answer.splitlines(True), ours.splitlines(True), "GHC", "ours", n=0))[2:])

def main():
    options, words, args = {"--jobs": "4", "--diff": "20", "--part": "1/1"}, [], sys.argv[1:]
    while args:
        a = args.pop(0)
        if a in options: options[a] = args.pop(0)
        elif a in ("--again", "--quiet", "--accept"): options[a] = True
        elif a.startswith("-"): sys.exit(__doc__)
        else: words.append(a)
    real = os.path.realpath(os.environ.get("GHC") or shutil.which("ghc") or sys.exit("this needs GHC 9.8.4: put it on PATH, or its file name in GHC"))
    n, m = map(int, options["--part"].split("/"))
    todo = [(name, path) for name, path in tests().items() if not words or any(w in name for w in words)][n - 1::m]
    env = environment(real)
    os.makedirs(env["HOME"], exist_ok=True)
    pool = concurrent.futures.ThreadPoolExecutor(int(options["--jobs"]))
    if "--accept" in options:
        def accept(t):
            text = ask(real, t[1], t[0], env, "ghc")
            with open(os.path.splitext(t[1])[0] + ".txt", "w", encoding="utf-8") as f: f.write(text)
            return t[0]
        for name in pool.map(accept, todo): print(name)
        return
    tool = os.environ.get("TOOL")
    if not tool:
        tool = TREE + "/out/ghc-tool"
        r = subprocess.run(["sh", TREE + "/tests/build-tool.sh", "fhc.ghc.main", tool], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if r.returncode: sys.exit(r.stdout.decode())
    tool = os.path.realpath(tool)
    env.update(FHC_GHC_ONLY="1", FHC_GHC_WHY="1")
    before, results, build = {}, OUT + "/results.json", digest(tool)
    if os.path.exists(results): before = json.load(open(results))
    expected = known()
    def one(t):
        name, path = t
        answer = os.path.splitext(path)[0] + ".txt"
        if not os.path.exists(answer): return name, "", ["differs", "no answer of GHC (run.py --accept %s)\n" % name]
        key = digest(path, answer, *helpers(path)) + build
        if "--again" not in options and before.get(name, [""])[0] == key: return name, key, before[name][1:]
        return name, key, list(compare(open(answer, encoding="utf-8").read(), ask(tool, path, name, env, "ours")))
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
