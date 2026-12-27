#!/usr/bin/env python3
"""Runs `configure` scripts by themselves and with tools/config.site, and compares what they say, find out and write.

    configure.py [--answers] [--shown N] [--keep PLACE] PACKAGE.. [-- WORD..]

PACKAGE is a directory with a script that autoconf has written, such as GHC's `libraries/unix`; the WORDs go to all scripts. With --answers each script runs twice more
with a common FHC_ANSWERS directory. PLACE gets a folder with everything for each package and way.
"""
import difflib, os, re, shutil, subprocess, sys, tempfile, time

SITE = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "tools/config.site")

def part(log, title):
    """What a script has written to config.log under this title."""
    found = re.search(r"^## %s\. ##\n## -+ ##\n(.*?)(?=^## -+ ##$|\Z)" % re.escape(title), log, re.M | re.S)
    return found[1].strip() if found else ""

class Result:
    """What is left of one run"""

    def __init__(self, package, place, words, more):
        env = {k: v for k, v in os.environ.items() if k not in ("CONFIG_SITE", "FHC_ANSWERS")}
        start = time.time()
        p = subprocess.run(["sh", package + "/configure", *words], cwd=place, env={**env, **more}, stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace")
        self.seconds = time.time() - start
        log = open(place + "/config.log", errors="replace").read()
        # Each command that a script tries is in its log with the line that asked for it.
        self.commands = len(re.findall(r"^configure:\d+: (?!checking|result|\$\?).* >&5$", log, re.M))
        said = re.sub(r"^configure: loading site script .*\n", "", p.stdout, flags=re.M).replace("(cached) ", "")
        self.parts = {"exit code": str(p.returncode), "output": said, "errors": p.stderr, "constants": part(log, "confdefs.h"), "variables": part(log, "Cache variables"), "results": part(log, "Output variables")}
        for top, _, files in os.walk(place):
            for n in files:
                if n not in ("config.log", "config.status", "config.cache"): self.parts[os.path.relpath(os.path.join(top, n), place)] = open(os.path.join(top, n), errors="replace").read()

def main():
    args, words = sys.argv[1:], []
    if "--" in args: args, words = args[:args.index("--")], args[args.index("--") + 1:]
    def option(name, default):
        if name not in args: return default
        args.pop(at := args.index(name))
        return args.pop(at)
    shown, kept = int(option("--shown", 10)), option("--keep", None)
    answers = "--answers" in args
    packages = [os.path.abspath(a) for a in args if a != "--answers"]
    top = os.path.abspath(kept) if kept else tempfile.mkdtemp(prefix="fhc-", dir="/tmp")
    good = total = 0
    try:
        for package in packages:
            name = os.path.basename(package)
            ways = [("original", {}), ("site", {"CONFIG_SITE": SITE})]
            if answers:
                os.makedirs(top + "/answers", exist_ok=True)
                ways += [(w, {"CONFIG_SITE": SITE, "FHC_ANSWERS": top + "/answers"}) for w in ("answers", "again")]
            results = []
            for way, more in ways:
                # All ways use one place, because scripts write down where they run.
                place = "%s/%s" % (top, name)
                shutil.rmtree(place, ignore_errors=True)
                os.makedirs(place)
                results.append(Result(package, place, words, more))
                if kept: shutil.move(place, "%s/%s.%s" % (top, name, way))
            print("%-12s %s" % (name, ", ".join("%s %.2f s (%d commands)" % (way, r.seconds, r.commands) for (way, _), r in zip(ways, results))), flush=True)
            for (way, _), r in zip(ways[1:], results[1:]):
                for what in {**results[0].parts, **r.parts}:
                    total += 1
                    a, b = results[0].parts.get(what), r.parts.get(what)
                    if a == b: good += 1; continue
                    print("-- %s, %s: other %s" % (name, way, what))
                    lines = [l for l in difflib.unified_diff((a or "").splitlines(), (b or "").splitlines(), lineterm="", n=0) if l[:3] not in ("---", "+++") and l[:2] != "@@"]
                    print("\n".join("   " + l[:200] for l in lines[:shown]))
    finally:
        if not kept: shutil.rmtree(top)
    print("configure: %d of %d results the same" % (good, total))
    sys.exit(0 if good == total else 1)

if __name__ == "__main__": main()
