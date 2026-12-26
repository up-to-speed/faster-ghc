#!/usr/bin/env python3
"""Git packages as the driver gets them against git packages as cabal gets them.

The driver plans a project with `fhc --planner`, which fetches only the commits that are needed, all at once, and keeps the
packed packages for all projects. Our cabal clones whole repositories as the original does (`cases/checkouts` compares it with
the original). Both must arrive at the same plan and the same packed packages. The repositories are made here, so nothing is
fetched from the network.

    commits.py [NAME..]    status 0 if everything is the same
"""
import glob, json, os, shutil, subprocess, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import places
FHC = os.environ.get("FHC", places.TREE + "/out/fhc")
TOP = places.WORK + "/commits"
REPOS = TOP + "/repos"
OUTSIDE = TOP + "/outside"

# A server that doesn't give a commit for its name.
OLD_SERVER = {"GIT_CONFIG_COUNT": "1", "GIT_CONFIG_KEY_0": "protocol.version", "GIT_CONFIG_VALUE_0": "0"}

def git(where, *args, day=1):
    at = "2024-01-%02dT00:00:00Z" % day
    env = {"HOME": TOP, "PATH": "/usr/bin:/bin", "GIT_AUTHOR_DATE": at, "GIT_COMMITTER_DATE": at}
    return subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.org", "-c", "protocol.file.allow=always", *args], cwd=where, env=env, check=True, capture_output=True, text=True).stdout.strip()

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f: f.write(text)

def package(dir, name, module, extra=""):
    write(f"{dir}/{name}.cabal", f"cabal-version: 2.4\nname: {name}\nversion: 1.0\nextra-source-files: *.md {extra}\nlibrary\n  exposed-modules: {module}\n  build-depends: base\n  default-language: Haskell2010\n")
    write(f"{dir}/{module}.hs", f"module {module} where\n")
    write(f"{dir}/README.md", f"{name}\n")

def commit(repo, day):
    git(repo, "add", "-A")
    git(repo, "commit", "-q", "-m", str(day), day=day)
    return git(repo, "rev-parse", "HEAD")

def make_repositories():
    """Repositories with packages in directories, a package in the root, submodules one below the other, and a commit that only a tag names."""
    ids = {}
    for r in ("deep", "inner", "linked", "tools", "whole"):
        os.makedirs(f"{REPOS}/{r}")
        git(f"{REPOS}/{r}", "init", "-q", "-b", "main")
    write(REPOS + "/deep/notes.txt", "deep\n")
    commit(REPOS + "/deep", 1)
    write(REPOS + "/inner/words.txt", "first\n")
    git(REPOS + "/inner", "submodule", "add", "-q", "../deep", "deep")
    commit(REPOS + "/inner", 1)
    tools = REPOS + "/tools"
    package(tools + "/one", "one", "One")
    package(tools + "/two", "two", "Two", 'vendor/inner/*.txt vendor/inner/deep/*.txt "vendor/a name/*.txt"')
    git(tools, "submodule", "add", "-q", "../inner", "two/vendor/inner")
    git(tools, "submodule", "add", "-q", "--name", "some name", "../deep", "two/vendor/a name")
    git(tools, "submodule", "add", "-q", "../deep", "two/vendor/unused")
    git(tools, "config", "-f", ".gitmodules", "submodule.two/vendor/unused.update", "none")
    ids["first"] = commit(tools, 1)
    write(REPOS + "/inner/words.txt", "second\n")
    commit(REPOS + "/inner", 2)
    write(tools + "/one/README.md", "one, changed\n")
    ids["second"] = commit(tools, 2)
    git(tools, "checkout", "-q", "-b", "side")
    write(tools + "/one/README.md", "one, on the side\n")
    ids["tagged"] = commit(tools, 3)
    git(tools, "tag", "v1")
    git(tools, "checkout", "-q", "main")
    git(tools, "branch", "-q", "-D", "side")
    write(tools + "/two/README.md", "two, changed\n")
    ids["third"] = commit(tools, 4)
    package(REPOS + "/whole", "whole", "Whole")
    ids["whole"] = commit(REPOS + "/whole", 1)
    # A submodule in `Out`, and a symbolic link `out` that leads somewhere else. For macOS both are one name, and git puts the link there last.
    linked = REPOS + "/linked"
    package(linked, "linked", "Linked")
    write(linked + "/.gitmodules", '[submodule "x"]\n\tpath = Out/x\n\turl = ../deep\n')
    write(TOP + "/target", OUTSIDE)
    git(linked, "add", "-A")
    git(linked, "update-index", "--add", "--cacheinfo", "120000," + git(linked, "hash-object", "-w", TOP + "/target") + ",out")
    git(linked, "update-index", "--add", "--cacheinfo", "160000," + git(REPOS + "/deep", "rev-parse", "HEAD") + ",Out/x")
    git(linked, "commit", "-q", "-m", "1")
    ids["linked"] = git(linked, "rev-parse", "HEAD")
    return ids

def section(location, tag=None, subdir=None, more=""):
    out = f"source-repository-package\n  type: git\n  location: {location}\n"
    if tag: out += f"  tag: {tag}\n"
    if subdir: out += f"  subdir: {subdir}\n"
    return out + more

def cases(ids):
    """By name: the project's sections, what the app depends on, and settings of git."""
    tools, whole = "file://" + REPOS + "/tools", "file://" + REPOS + "/whole"
    several = section(tools, ids["first"], "one") + section(tools, ids["first"], "two") + section(whole, ids["whole"])
    return {
        "several packages of one commit": (several, "one, two, whole", {}),
        "a server that doesn't give single commits": (several, "one, two, whole", OLD_SERVER),
        "two commits of a repository": (section(tools, ids["second"], "one") + section(tools, ids["third"], "two"), "one, two", {}),
        "a commit that only a tag names": (section(tools, ids["tagged"], "one"), "one", OLD_SERVER),
        "a tag": (section(tools, "v1", "one two") + section(whole, ids["whole"]), "one, two, whole", {}),
        "a branch": (section(tools, None, "one", "  branch: main\n"), "one", {}),
        "no commit": (section(whole), "whole", {}),
        "a path": (section(REPOS + "/tools", ids["first"], "two"), "two", {}),
        "a path from cabal's directory": (section("../../../repos/tools", ids["first"], "two") + section("../../../repos/whole", "main"), "two, whole", {}),
        "a command after the checkout": (section(tools, ids["first"], "one two", "  post-checkout-command: sh -c \"echo said; echo more >> one/README.md\"\n") + section(whole, ids["whole"]), "one, two, whole", {}),
        "a commit that isn't there": (section(tools, "0123456789012345678901234567890123456789", "one"), "one", {}),
        "a directory without a package": (section(tools, ids["first"], "one three"), "one", {}),
        "a submodule behind a symbolic link": (section("file://" + REPOS + "/linked", ids["linked"]), "linked", {}),
    }

def project(dir, sections, depends):
    shutil.rmtree(dir, ignore_errors=True)
    write(dir + "/cabal.project", "packages: app\n" + sections)
    write(dir + "/app/app.cabal", f"cabal-version: 2.4\nname: app\nversion: 1.0\nexecutable app\n  main-is: Main.hs\n  build-depends: base, {depends}\n  default-language: Haskell2010\n")
    write(dir + "/app/Main.hs", "main :: IO ()\nmain = pure ()\n")

def outcome(plan, archives, builddir):
    if not os.path.exists(plan): return None
    text = open(plan).read()
    for d in dict.fromkeys((builddir, os.path.realpath(builddir))): text = text.replace(d, "@DIST@")
    files = {}
    for f in archives:
        with open(f, "rb") as x: files[os.path.basename(f).split("-", 1)[1]] = places.digest(x.read())
    return json.loads(text), files

def run(name, sections, depends, settings, home):
    p, kept = TOP + "/p", TOP + "/kept"
    env = {**places.environment(home, [os.path.dirname(places.GHC)]), **settings}
    words = ["build", "all", "--dry-run", "--enable-tests"]
    project(p, sections, depends)
    # Our cabal, in the directory where the original works too.
    r = subprocess.run([places.OURS, *words], cwd=p, env=env, capture_output=True, text=True)
    theirs = outcome(p + "/dist-newstyle/cache/plan.json", glob.glob(p + "/dist-newstyle/src/*.tar.gz"), p + "/dist-newstyle") if r.returncode == 0 else None
    said = r.stderr
    shutil.rmtree(p + "/dist-newstyle")
    shutil.rmtree(kept, ignore_errors=True)
    problems = []
    # First with nothing at hand. Then another build directory of the same project: what is kept has to do for it, unless only git knows what a name stands for.
    whole = "tag: v1" not in sections and "tag: main" not in sections and "branch" not in sections and "tag" in sections and "command" not in sections
    for turn in (1, 2):
        builddir = f"{p}/dist-newstyle/fhc/{turn}/cabal"
        order = {"root": p, "words": words + ["--builddir=" + builddir], "cabals": [p + "/app/app.cabal"], "checkouts": p + "/dist-newstyle/src", "kept": kept, "answers": "", "own": "", "names": "", "environment": builddir + "/environment-file"}
        write(TOP + "/order.json", json.dumps(order))
        now = {**env, "PATH": os.path.dirname(places.GHC) + ":" + TOP + "/nogit:/bin"} if turn == 2 and whole else env
        r = subprocess.run([FHC, "--planner", TOP + "/order.json"], cwd=p, env=now, capture_output=True, text=True)
        ours = outcome(builddir + "/cache/plan.json", glob.glob(kept + "/*/*.tar.gz") + glob.glob(builddir + "/src/*.tar.gz"), builddir) if r.returncode == 0 else None
        if ours != theirs: problems.append(f"turn {turn}: status {r.returncode}, {r.stderr.strip()[:300]}\n    cabal: {said.strip()[-300:]}\n    {theirs and theirs[1]}\n    {ours and ours[1]}")
        if ours and (len(r.stdout.splitlines()) != 1 or not r.stdout.startswith("{")): problems.append("its answer isn't alone on standard output: " + r.stdout[:200])
        if glob.glob(kept + "/new/*"): problems.append("something is left in kept/new")
        if os.listdir(OUTSIDE): problems.append("something was written outside of the checkouts")
        if theirs is None: break
    return problems

def main():
    wanted = sys.argv[1:]
    shutil.rmtree(TOP, ignore_errors=True)
    os.makedirs(TOP + "/nogit")
    os.makedirs(OUTSIDE)
    ids = make_repositories()
    home = places.home()
    write(home + "/.gitconfig", "[protocol \"file\"]\n\tallow = always\n[advice]\n\tdetachedHead = false\n")
    bad = count = 0
    for name, (sections, depends, settings) in cases(ids).items():
        if wanted and name not in wanted: continue
        count += 1
        problems = run(name, sections, depends, settings, home)
        bad += bool(problems)
        for x in problems: print(f"{name}: {x}")
    os.remove(home + "/.gitconfig")
    print(f"commits: {count - bad} of {count} projects the same")
    shutil.rmtree(TOP, ignore_errors=True)
    return bad > 0

if __name__ == "__main__": sys.exit(main())
