"""Compiles whole packages with `ghc --make`, GHC's and ours, and compares the files and what they print.

    make.py [--shown N] PLACE ORDER.json.. [-- OPTION..]

An ORDER is what tools/whole.py writes for a package. The OPTIONs go to both compilers. Each package is compiled anew,
then with nothing changed, and then with a remark more in the module that most others import. Both compilers work in
PLACE/NAME one after the other, and what they made stays there if it differs. The numbers in the local names of object
files don't count (see files.py). Modules that need the real GHC go to it one by one and are counted. $GHC and $OURS
name the compilers.
"""
import hashlib
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import time

WHY = "ghc: the real GHC "

spec = importlib.util.spec_from_file_location("reader", os.path.dirname(os.path.realpath(__file__)) + "/files.py")
reader = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reader)


def files(top):
    read = {}
    for folder, _, names in os.walk(top):
        for name in names:
            path = os.path.join(folder, name)
            with open(path, "rb") as file:
                read[os.path.relpath(path, top)] = file.read()
    checksums = {hashlib.md5(data).digest(): data for data in read.values()}
    return {path: hashlib.sha256(reader.loose(os.path.basename(path), data, checksums)).hexdigest() for path, data in read.items()}


def build(program, words, folder, out):
    """One run: its status, what it printed, the files afterwards, and the seconds that it took."""
    since = time.time()
    done = subprocess.run([program] + words, cwd=folder, env=dict(os.environ, FHC_GHC_WHY="1", FHC_GHC=os.environ["GHC"]), capture_output=True, text=True, errors="replace")
    took = time.time() - since
    lines = done.stderr.splitlines(True)
    return {
        "status": done.returncode,
        "out": done.stdout,
        "err": "".join(line for line in lines if not line.startswith(WHY)),
        "files": files(out),
        "why": [line.strip() for line in lines if line.startswith(WHY)],
        "took": took,
    }


def package(order, place, options):
    """Three runs with each compiler."""
    with open(order) as file:
        order = json.load(file)
    shutil.rmtree(place, ignore_errors=True)
    sources = [m["source"] for m in order["modules"]]
    root = os.path.commonpath([os.path.dirname(s) for s in sources])
    copy = place + "/source"
    given = [o for o in order["options"] if o not in ("-v0",)]
    while "-outputdir" in given:
        at = given.index("-outputdir")
        del given[at : at + 2]
    needed = [0] * len(sources)
    for m in order["modules"]:
        for n in m["needs"]:
            needed[n] += 1
    changed = max((i for i, m in enumerate(order["modules"]) if not m["boot"]), key=lambda i: needed[i])
    out = place + "/out"
    paths = [copy + s[len(root) :] for s in sources]
    words = ["--make", "-no-link", "-O0"] + given + options + ["-outputdir", out]
    words += [p for p, m in zip(paths, order["modules"]) if not m["boot"]]
    results = {}
    for name in ("GHC", "OURS"):
        shutil.rmtree(copy, ignore_errors=True)
        shutil.copytree(root, copy)
        steps = [build(os.environ[name], words, place, out), build(os.environ[name], words, place, out)]
        with open(paths[changed], "a") as file:
            file.write("\n-- a remark\n")
        steps.append(build(os.environ[name], words, place, out))
        results[name] = steps
        if os.path.exists(out):
            os.rename(out, place + "/" + name)
    return results


def with_optimization(order, why):
    """The files of modules that ask for `-O` themselves, and of those that import them. The real `ghc -c` compiles the first ones, and it sees more
    unfoldings than `ghc --make -O0`, which has read most packages' interfaces without them by then."""
    names = {line.split()[5][:-1] for line in why if ": options: -O" in line}
    found = {i for i, m in enumerate(order["modules"]) if m["name"] in names}
    while True:
        more = {i for i, m in enumerate(order["modules"]) if found.intersection(m["needs"])} - found
        if not more:
            break
        found |= more
    return {order["modules"][i]["name"].replace(".", "/") + end for i in found for end in (".o", ".hi")}


def main(words):
    options, shown = [], 12
    if "--" in words:
        at = words.index("--")
        words, options = words[:at], words[at + 1 :]
    if words and words[0] == "--shown":
        shown = int(words[1])
        words = words[2:]
    if len(words) < 2:
        sys.exit(__doc__)
    good, totals = 0, {"GHC": [0.0] * 3, "OURS": [0.0] * 3}
    for order in words[1:]:
        name = os.path.basename(order)[: -len(".json")]
        place = os.path.join(os.path.realpath(words[0]), name)
        results = package(order, place, options)
        with open(order) as file:
            skipped = with_optimization(json.load(file), results["OURS"][0]["why"])
        said = []
        for step, theirs, ours in zip(("anew", "nothing changed", "one change"), results["GHC"], results["OURS"]):
            for part in ("status", "out", "err"):
                if theirs[part] != ours[part]:
                    said.append("%s: another %s:\n%s\n--- not\n%s" % (step, part, str(ours[part])[-1500:], str(theirs[part])[-1500:]))
            a, b = theirs["files"], ours["files"]
            other = sorted(f for f in (set(a) | set(b)) - skipped if a.get(f) != b.get(f))
            if other:
                said.append("%s: %d of %d files differ: %s" % (step, len(other), len(a), " ".join(other[:shown])))
        for who, steps in results.items():
            for i, step in enumerate(steps):
                totals[who][i] += step["took"]
        times = "GHC %s s, ours %s s" % tuple(" ".join("%.2f" % s["took"] for s in results[who]) for who in ("GHC", "OURS"))
        left = results["OURS"][0]["why"]
        count = "%d files" % len(results["GHC"][0]["files"])
        if skipped:
            count += ", %d not compared because of -O" % len(skipped)
        print("%s: %s, %s, %s%s" % (name, "different" if said else "the same", count, times, ", %d to GHC" % len(left) if left else ""))
        for line in said + left[:shown]:
            print("   " + line)
        sys.stdout.flush()
        good += not said
        if not said:
            shutil.rmtree(place)
    print("%d of %d packages the same; anew, nothing changed, one change: GHC %s s, ours %s s" % (good, len(words) - 1, " ".join("%.2f" % t for t in totals["GHC"]), " ".join("%.2f" % t for t in totals["OURS"])))
    return 0 if good == len(words) - 1 else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
