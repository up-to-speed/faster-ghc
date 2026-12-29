#!/usr/bin/env python3
"""Plans packages from Hackage (`build all --dry-run`) and compares the output and dist-newstyle/cache/plan.json with the
original's. The answers in plans.json are hashes; --why NAME runs the original too and shows the differences.

    plans.py [--again] [--why] [NAME..]

The packages are those in the folder that HACKAGE names, each unpacked as NAME-VERSION/NAME-VERSION.
"""
import concurrent.futures, difflib, json, os, re, shutil, subprocess, sys, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import places
HACKAGE = places.hackage()
WORK = places.WORK + "/plans"
KEPT = places.ANSWERS + "/plans.json"

def plan(program, name):
    """What a program says, and its plan, without what differs between computers and days."""
    top = "%s/%s" % (WORK, name)
    shutil.rmtree(top, ignore_errors=True)
    os.makedirs(top)
    source = "%s/%s/%s" % (HACKAGE, name, name)
    open(top + "/cabal.project", "w").write("packages: %s\n" % source)
    t = time.time()
    r = subprocess.run([program, "build", "all", "--dry-run"], cwd=top, env=places.environment(places.home(), [os.path.dirname(places.GHC)]), capture_output=True, text=True, errors="replace")
    ms = (time.time() - t) * 1000
    made = top + "/dist-newstyle/cache/plan.json"
    out = {"out": r.stdout, "err": r.stderr, "code": str(r.returncode), "plan": open(made).read() if os.path.exists(made) else ""}
    shutil.rmtree(top)
    for k, text in out.items():
        for a, b in ((os.path.realpath(source), "@SOURCE@"), (source, "@SOURCE@"), (os.path.realpath(top), "@TOP@"), (top, "@TOP@"), (places.home(), "@HOME@")): text = text.replace(a, b)
        out[k] = re.sub(r"is \d+ days old", "is N days old", places.without_ticker(text))
    return out, ms

def hashes(answer): return {k: v if k == "code" else places.digest(v) for k, v in answer.items()}

def main():
    args = sys.argv[1:]
    names = [a for a in args if not a.startswith("--")]
    answers = json.load(open(KEPT)) if os.path.exists(KEPT) else {}
    if "--again" in args or not answers:
        with concurrent.futures.ThreadPoolExecutor(4) as pool:
            todo = names or sorted(n for n in os.listdir(HACKAGE) if os.path.isdir("%s/%s/%s" % (HACKAGE, n, n)))
            for n, (a, ms) in zip(todo, pool.map(lambda n: plan(places.CABAL, n), todo)): answers[n] = {**hashes(a), "ms": round(ms)}
        os.makedirs(places.ANSWERS, exist_ok=True)
        json.dump(answers, open(KEPT, "w"), indent=0, sort_keys=True)
    good, theirs, ours = 0, [], []
    names = names or sorted(answers)
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        for n, (got, ms) in zip(names, pool.map(lambda n: plan(places.OURS, n), names)):
            want = answers[n]
            bad = [k for k, v in hashes(got).items() if want[k] != v]
            theirs, ours = theirs + [want["ms"]], ours + [ms]
            if not bad: good += 1; continue
            print("%s: different %s" % (n, ", ".join(bad)))
            if "--why" not in args: continue
            full, _ = plan(places.CABAL, n)
            for k in bad:
                a, b = [json.dumps(json.loads(x), indent=1) if k == "plan" and x else x for x in (full[k], got[k])]
                print("\n".join(list(difflib.unified_diff(a.split("\n"), b.split("\n"), "cabal", "ours", lineterm="", n=1))[:40]))
    print("plans: %d of %d the same; median cabal %d ms, ours %d ms" % (good, len(names), sorted(theirs)[len(names) // 2], sorted(ours)[len(names) // 2]))
    sys.exit(0 if good == len(names) else 1)

if __name__ == "__main__": main()
