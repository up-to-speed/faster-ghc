#!/usr/bin/env python3
"""Takes the .cabal files of the packages in plans.json from the index (`get --only-package-description`), writes each anew with `format`,
and compares the files and the messages with the original's. The answers in format.json are hashes; --why NAME runs the original too and
shows the differences. With --random SEED COUNT it does that for packages chosen from all of Hackage, whose answers aren't kept.

    format.py [--again] [--why] [--random SEED COUNT] [NAME-VERSION..]
"""
import concurrent.futures, difflib, json, os, random, re, shutil, subprocess, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import places
WORK = places.WORK + "/format"
KEPT = places.ANSWERS + "/format.json"

def run(program, *args, where):
    r = subprocess.run([program, *args], cwd=where, env=places.environment(places.home()), stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace")
    return "%d\n%s%s" % (r.returncode, r.stdout, r.stderr)

def fresh(name):
    top = "%s/%s" % (WORK, name)
    shutil.rmtree(top, ignore_errors=True)
    os.makedirs(top)
    return top

def read(path): return open(path, encoding="utf-8", errors="replace").read() if os.path.exists(path) else ""

def descriptions(program, names, where):
    """Fetches the .cabal files of some packages, 200 at a time. Of two versions of a package in one command, cabal would take the same one twice."""
    top, batches = fresh(where), []
    for n in names:
        package = n.rsplit("-", 1)[0]
        batch = next((b for b in batches if package not in b and len(b) < 200), None)
        if batch is None: batches.append(batch := {})
        batch[package] = n
    return top, [run(program, "get", "--only-package-description", *b.values(), where=top) for b in batches]

def formatted(program, top, names):
    """What becomes of each file, and what is said about it. The files in TOP stay as they are."""
    def one(name):
        place = fresh("%s.%d/%s" % (os.path.basename(top), os.getpid(), name))
        shutil.copy("%s/%s.cabal" % (top, name), place)
        said = run(program, "format", name + ".cabal", where=place)
        text = read("%s/%s.cabal" % (place, name))
        shutil.rmtree(place)
        return {"file": read("%s/%s.cabal" % (top, name)), "said": said, "text": text}
    with concurrent.futures.ThreadPoolExecutor(4) as pool: return dict(zip(names, pool.map(one, names)))

def show(name, theirs, ours):
    for k in theirs:
        if theirs[k] != ours[k]: print("-- %s: %s\n%s" % (name, k, "\n".join(list(difflib.unified_diff(theirs[k].split("\n"), ours[k].split("\n"), "cabal", "ours", lineterm="", n=1))[2:22])))

def main():
    args = sys.argv[1:]
    if "--random" in args:
        at = args.index("--random")
        seed, count = int(args[at + 1]), int(args[at + 2])
        listed = subprocess.run([places.OURS, "list", "--simple-output"], env=places.environment(places.home()), capture_output=True, text=True).stdout.split("\n")
        names = sorted(random.Random(seed).sample([l.replace(" ", "-") for l in listed if l], count))
        top, _ = descriptions(places.OURS, names, "ours")
        names = [n for n in names if os.path.exists("%s/%s.cabal" % (top, n))]
        theirs, ours = formatted(places.CABAL, top, names), formatted(places.OURS, top, names)
        bad = [n for n in names if theirs[n] != ours[n]]
        for n in bad[:20]: show(n, theirs[n], ours[n])
        print("format: %d of %d the same" % (len(names) - len(bad), len(names)))
        sys.exit(1 if bad else 0)
    names = [a for a in args if not a.startswith("--")]
    answers = json.load(open(KEPT)) if os.path.exists(KEPT) else {}
    hashes = lambda a: {k: places.digest(v) for k, v in a.items()}
    if "--again" in args or not answers:
        todo = names or sorted(json.load(open(places.HERE + "/plans.json")))
        top, said = descriptions(places.CABAL, todo, "cabal")
        answers.update({n: hashes(a) for n, a in formatted(places.CABAL, top, todo).items()})
        if not names: answers["get"] = {"said": places.digest("".join(said))}
        os.makedirs(places.ANSWERS, exist_ok=True)
        json.dump(answers, open(KEPT, "w"), indent=0, sort_keys=True)
    some = names or sorted(n for n in answers if n != "get")
    top, said = descriptions(places.OURS, some, "ours")
    got = formatted(places.OURS, top, some)
    bad = [n for n in some if answers[n] != hashes(got[n])]
    if not names and answers["get"]["said"] != places.digest("".join(said)): print("get says something else:\n" + "".join(said)[:2000])
    for n in bad: print("%s: different %s" % (n, ", ".join(k for k, v in hashes(got[n]).items() if answers[n][k] != v)))
    if bad and "--why" in args:
        top, _ = descriptions(places.CABAL, bad, "cabal")
        for n, a in formatted(places.CABAL, top, bad).items(): show(n, a, got[n])
    shutil.rmtree(WORK, ignore_errors=True)
    print("format: %d of %d the same" % (len(some) - len(bad), len(some)))
    sys.exit(1 if bad else 0)

if __name__ == "__main__": main()
