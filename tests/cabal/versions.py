#!/usr/bin/env python3
"""Plans with other versions of cabal than the one fhc has a port of, and with fhc's planner, which is told the version. Compares
the two files plan.json byte for byte. Prints a line for each version.

    versions.py [--part I/N] CABAL [CABAL..] [NAME..]

CABAL is the path of a program, such as ~/.ghcup/bin/cabal-3.16.1.0. FHC names the fhc to test (usually out/fhc). Planned are the
packages in the folder that HACKAGE names, each unpacked as NAME-VERSION/NAME-VERSION, and the projects in cases/, each with several
options. --part 1/10 takes only every tenth of them, beginning with the first.
"""
import concurrent.futures, difflib, json, os, shlex, shutil, subprocess, sys, tempfile, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import places
HACKAGE = places.hackage()
WORK = places.WORK + "/versions"
CASES = places.HERE + "/cases"
FHC = os.environ.get("FHC", places.TREE + "/out/fhc")
OPTIONS = ["", "--enable-tests --enable-benchmarks", "--enable-documentation", "--enable-profiling --enable-shared", "-O2 --disable-per-component", "'--ghc-options=-fno-warn-tabs -DX' --enable-coverage"]

def all_names():
    out = [n for n in sorted(os.listdir(HACKAGE)) if os.path.isdir("%s/%s/%s" % (HACKAGE, n, n))]
    for case in sorted(os.listdir(CASES)):
        if os.path.exists("%s/%s/project/cabal.project" % (CASES, case)): out += [("%s %s" % (case, o)).strip() for o in OPTIONS]
    return out

def start(name):
    """A folder with this package or project, and the words to plan it with."""
    os.makedirs(WORK, exist_ok=True)
    # Paths count for some names of packages, so both programs get folders whose names have the same length.
    top = tempfile.mkdtemp(dir=WORK)
    case, *options = name.split(" ", 1)
    if os.path.isdir("%s/%s" % (HACKAGE, case)): open(top + "/cabal.project", "w").write("packages: %s/%s/%s\n" % (HACKAGE, case, case))
    else: shutil.copytree("%s/%s/project" % (CASES, case), top, symlinks=True, dirs_exist_ok=True)
    return top, ["build", "all", "--dry-run", *shlex.split("".join(options))]

def finish(top, r, t):
    made = top + "/dist-newstyle/cache/plan.json"
    plan = open(made).read().replace(os.path.realpath(top), "@TOP@") if os.path.exists(made) and not r.returncode else ""
    shutil.rmtree(top)
    return plan, r.stderr, (time.time() - t) * 1000

def run(words, top, home):
    return subprocess.run(words, cwd=top, env=places.environment(home, [os.path.dirname(places.GHC)]), stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace")

def original(cabal, home, name):
    (top, words), t = start(name), time.time()
    return finish(top, run([cabal, *words], top, home), t)

def ours(version, home, name):
    (top, words), t = start(name), time.time()
    order = {"like": version, "root": top, "words": words, "fewer": [], "untested": top + "/untested", "cabals": [], "checkouts": top, "kept": top + "/kept", "answers": "", "own": "", "names": "",
        "optimized": False, "better": "", "environment": top + "/environment", "from_git": top + "/from-git"}
    json.dump(order, open(top + "/order.json", "w"))
    return finish(top, run([FHC, "--planner", top + "/order.json"], top, home), t)

def compare(cabal, version, home, name):
    (a, said, ms), (b, why, our_ms) = original(cabal, home, name), ours(version, home, name)
    # What fhc has no plan for is planned by the project's cabal.
    kind = "none" if not a and not b else "same" if a == b else "left to cabal" if not b else "different"
    text = why.strip().split("\n")[0][:200] if kind == "left to cabal" else ""
    if kind == "different":
        lines = [json.dumps(json.loads(x), indent=1).split("\n") if x else y.split("\n")[-6:] for x, y in ((a, said), (b, why))]
        text = "\n".join(list(difflib.unified_diff(*lines, "cabal " + version, "fhc", lineterm="", n=1))[:24])
    return name, kind, text, ms, our_ms

def main():
    args, part, parts = sys.argv[1:], 1, 1
    if "--part" in args:
        at = args.index("--part")
        part, parts = (int(x) for x in args[at + 1].split("/"))
        del args[at:at + 2]
    cabals = [os.path.abspath(a) for a in args if "/" in a]
    names = [a for a in args if "/" not in a] or all_names()[part - 1::parts]
    bad = 0
    for cabal in cabals:
        version = subprocess.run([cabal, "--numeric-version"], capture_output=True, text=True, check=True).stdout.strip()
        home = places.make_home("%s/home-%s" % (WORK, version))
        # A version with another layout for the list of packages writes it anew, which only one process may do.
        original(cabal, home, names[0])
        with concurrent.futures.ThreadPoolExecutor(4) as pool: rows = list(pool.map(lambda n: compare(cabal, version, home, n), names))
        for name, kind, text, _, _ in [r for r in rows if r[2]][:20]: print("%s, %s: %s\n%s" % (version, name, kind, text))
        count = {k: sum(r[1] == k for r in rows) for k in ("same", "different", "left to cabal", "none")}
        bad += count["different"]
        middle = [sorted(r[i] for r in rows)[len(rows) // 2] for i in (3, 4)]
        print("cabal %s: %d plans the same, %d different, %d only by cabal, %d without a plan; median %.0f ms, fhc %.0f ms" % (version, *count.values(), *middle), flush=True)
        shutil.rmtree(home)
    sys.exit(1 if bad else 0)

if __name__ == "__main__": main()
