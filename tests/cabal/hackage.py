#!/usr/bin/env python3
"""Compares `list` and `info` with the original cabal on all of Hackage.

    hackage.py [--shown N] [SEED COUNT]

Both programs list everything in the copy of the package index that places.py makes, in several ways, and then describe COUNT
packages (300) that SEED (1) chooses. Says how long both took. Needs the original, which takes a minute.
"""
import difflib, os, random, subprocess, sys, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import places
from places import CABAL, GHC, OURS

def main(args):
    shown = 20
    if args[:1] == ["--shown"]: shown, args = int(args[1]), args[2:]
    seed, count = (int(a) for a in args or (1, 300))
    home = places.home()
    env = places.environment(home, [os.path.dirname(GHC)])
    here = places.WORK + "/hackage"
    os.makedirs(here, exist_ok=True)
    def run(program, words):
        since = time.time()
        done = subprocess.run([program, *words], cwd=here, env=env, capture_output=True, stdin=subprocess.DEVNULL)
        return (done.returncode, done.stdout.decode(errors="replace"), done.stderr.decode(errors="replace")), time.time() - since
    same, total, times = 0, 0, [0.0, 0.0]
    def compare(words, name):
        nonlocal same, total
        (theirs, a), (ours, b) = run(CABAL, words), run(OURS, words)
        times[0] += a
        times[1] += b
        total += 1
        same += theirs == ours
        print("%s: %s, %d lines, cabal %.2f s, ours %.3f s" % (name, "the same" if theirs == ours else "different", theirs[1].count("\n"), a, b), flush=True)
        if theirs[0] != ours[0]: print("   exit status %d, not %d" % (ours[0], theirs[0]))
        for x, y in zip(theirs[1:], ours[1:]):
            for line in list(difflib.unified_diff(x.split("\n"), y.split("\n"), "cabal", "ours", lineterm="", n=1))[2 : 2 + shown]: print("   " + line)
        return theirs[1]
    everything = compare(["list", "--simple-output"], "list --simple-output")
    for words in (["list"], ["list", "--installed"], ["list", "json"], ["list", "^aeson", "yaml$"], ["list", "--ignore-case", "HTTP"], ["list", "-v2", "conduit"]): compare(words, " ".join(words))
    names = sorted({line.split(" ")[0] for line in everything.split("\n") if line})
    chosen = random.Random(seed).sample(names, min(count, len(names)))
    for i in range(0, len(chosen), 50): compare(["info", *chosen[i : i + 50]], "info of %d packages from %s on" % (len(chosen[i : i + 50]), chosen[i]))
    print("%d of %d commands the same: cabal %.1f s, ours %.2f s" % (same, total, *times))
    return same != total

if __name__ == "__main__": sys.exit(main(sys.argv[1:]))
