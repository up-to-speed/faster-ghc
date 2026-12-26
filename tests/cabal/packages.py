#!/usr/bin/env python3
"""Builds packages from Hackage as one project, with stand-ins for GHC and its tools (see mock.py), and compares how the
tools were called, the files that were made and the output with what the original does.

    packages.py [--again] [--shown N] [--tests | --store] [--with OPTIONS] [NAME..]

The packages are those in HACKAGE, by default /tmp/fghc-research.sw3Ezt/hackage (dev/setup.py fetches them), or only those
named. Those that need others from Hackage are left out, because nothing is downloaded. With --tests, so are test suites
that need them or that lead to a cycle; the others are built too. With --store the packages come from their archives in the
user's cache, which is only read, and are installed into a store for a small package that uses them all. OPTIONS are added
to the command `cabal build all`. The original's answers are kept in the work folder; --again asks it anew.
"""
import json, os, shutil, subprocess, sys, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mock, places, session
from places import CABAL, GHC, MOCK, OURS
HACKAGE = os.environ.get("HACKAGE", "/tmp/fghc-research.sw3Ezt/hackage")
WORK = places.WORK + "/packages"

def project(names, tested):
    paths = " ".join("%s/%s.cabal" % (n, n.rsplit("-", 1)[0]) for n in names)
    text = "packages: %s\njobs: 1\nallow-newer: all\nallow-older: all\ntests: False\nbenchmarks: False\n" % paths
    return text + "".join("\npackage %s\n  tests: True\n" % n.rsplit("-", 1)[0] for n in tested)

def needy(names, tested):
    """The packages that need others than each other and those that come with GHC, or an error message."""
    top = WORK + "/closed"
    shutil.rmtree(top, ignore_errors=True)
    os.makedirs(top)
    for n in names: os.symlink("%s/%s/%s" % (HACKAGE, n, n), top + "/" + n)
    open(top + "/cabal.project", "w").write(project(names, tested))
    r = subprocess.run([OURS, "build", "all", "--dry-run"], cwd=top, env=places.environment(places.home(), [os.path.dirname(GHC)]), capture_output=True, text=True)
    if r.returncode: return "no plan for these packages:\n" + r.stdout[-3000:] + r.stderr[-3000:]
    units = {u["id"]: u for u in json.load(open(top + "/dist-newstyle/cache/plan.json"))["install-plan"]}
    bad = {i for i, u in units.items() if u["type"] == "configured" and u.get("style") != "local"}
    while True:
        more = {i for i, u in units.items() if i not in bad and any(d in bad for c in [u, *u.get("components", {}).values()] for d in c.get("depends", []) + c.get("exe-depends", []))}
        if not more: return {"%s-%s" % (units[i]["pkg-name"], units[i]["pkg-version"]) for i in bad}
        bad |= more

def closed(names):
    while True:
        bad = needy(names, [])
        if isinstance(bad, str): sys.exit(bad)
        if not bad: return names
        names = [n for n in names if n not in bad]

def user_project(names):
    """A project with one package that uses all these: libraries, or else programs."""
    parts = {}
    for u in json.load(open(WORK + "/closed/dist-newstyle/cache/plan.json"))["install-plan"]:
        if u["type"] == "configured": parts.setdefault(u["pkg-name"], []).extend([u["component-name"]] if "component-name" in u else u["components"])
    has_library = lambda n: "lib" in parts[n.rsplit("-", 1)[0]]
    libraries = [n.rsplit("-", 1)[0] for n in names if has_library(n)]
    programs = ["%s:%s" % (n.rsplit("-", 1)[0], c[4:]) for n in names if not has_library(n) for c in parts[n.rsplit("-", 1)[0]] if c.startswith("exe:")]
    return {
        "cabal.project": "packages: user\njobs: 1\nallow-newer: all\nallow-older: all\nconstraints: %s\n" % ", ".join("%s ==%s" % tuple(n.rsplit("-", 1)) for n in names),
        "user/user.cabal": "cabal-version: 2.4\nname: user\nversion: 1.0\nlibrary\n  exposed-modules: User\n  build-depends: base, %s\n  build-tool-depends: %s\n  default-language: Haskell2010\n" % (", ".join(libraries), ", ".join(programs)),
        "user/User.hs": "module User where\n",
    }

def archive(name):
    """A package's archive below a cache."""
    return "%s/%s/%s.tar.gz" % (*name.rsplit("-", 1), name)

def main():
    args = sys.argv[1:]
    shown = 40
    if "--shown" in args:
        i = args.index("--shown")
        shown = int(args[i + 1])
        del args[i:i + 2]
    options = ""
    if "--with" in args:
        i = args.index("--with")
        options = " " + args[i + 1]
        del args[i:i + 2]
    tests, store = "--tests" in args, "--store" in args
    os.makedirs(WORK, exist_ok=True)
    mock.prepare(os.path.join(session.WORK, "mock"), MOCK, GHC)
    named = [a for a in args if not a.startswith("--")]
    newest = {}
    for n in sorted(named or os.listdir(HACKAGE)):
        if os.path.isdir("%s/%s/%s" % (HACKAGE, n, n)) and (not store or os.path.exists(places.USERS + "/" + archive(n))): newest[n.rsplit("-", 1)[0]] = n
    chosen, tested = closed(sorted(newest.values())), []
    if tests:
        for n in chosen:
            if not needy(chosen, tested + [n]): tested.append(n)
    case = WORK + "/case" + "-tests" * tests + "-store" * store + "".join(c if c.isalnum() else "-" for c in options)
    answers = case + ".json"
    shutil.rmtree(case, ignore_errors=True)
    os.makedirs(case + "/project")
    if store:
        for n in chosen: places.clone(places.USERS + "/" + archive(n), case + "/packages/" + archive(n))
        os.makedirs(case + "/project/user")
        for f, text in user_project(chosen).items(): open(case + "/project/" + f, "w").write(text)
    else:
        for n in chosen: subprocess.run(["cp", "-cR", "%s/%s/%s" % (HACKAGE, n, n), case + "/project/" + n], check=True)
        open(case + "/project/cabal.project", "w").write(project(chosen, tested))
    open(case + "/mock", "w").write("more\n")
    open(case + "/session", "w").write(("cabal build all --keep-going%s\n" % options) * 2)
    print("%d packages, %d with test suites" % (len(chosen), len(tested)), flush=True)
    if "--again" in args or not os.path.exists(answers):
        json.dump(session.plain(session.play(case, CABAL), case), open(answers, "w"))
        # What it left is kept, to look at.
        top = os.path.join(session.WORK, os.path.basename(case))
        shutil.rmtree(top + ".cabal", ignore_errors=True)
        os.rename(top, top + ".cabal")
    want, got = json.load(open(answers)), session.plain(session.play(case, OURS), case)
    good = 0
    for a, b in zip(want, got):
        d = session.differences(a, b)
        good += not d
        print("-- %s: %d calls, %d files; cabal %d ms, ours %d ms; %s" % (a["line"], len(a["calls"]), len(a["files"]), a["ms"], b["ms"], "%d differences" % len(d) if d else "the same"))
        print("\n".join("   " + x[:400] for x in d[:shown]))
    sys.exit(0 if good == len(want) else 1)

main()
