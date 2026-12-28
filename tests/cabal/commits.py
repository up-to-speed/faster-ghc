#!/usr/bin/env python3
"""Git packages as fhc gets them against git packages as cabal gets them.

The driver plans a project with `fhc --planner`, which fetches only the commits that are needed, all at once, and keeps the
packed packages for all projects. Our cabal does the same if it's fhc that runs it. Alone, it clones whole repositories as the
original does (`cases/checkouts` compares it with the original). All must arrive at the same plan and the same packed packages.
The repositories are made here, so nothing is fetched from the network.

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
    # A submodule of which the package names only parts, one of them in a submodule of its own. What nobody names lies in `other`.
    big, parts = REPOS + "/big", REPOS + "/parts"
    os.makedirs(big)
    git(big, "init", "-q", "-b", "main")
    for name in ("data/a.txt", "data/b.txt", "one.txt", "other/unread.txt", "headers/plain.h", "links/real/x.h"): write(f"{big}/{name}", name + "\n")
    os.symlink("../links/real/x.h", big + "/headers/linked.h")
    git(big, "submodule", "add", "-q", "../inner", "lib/inner")
    git(big, "config", "uploadpack.allowFilter", "true")
    commit(big, 1)
    os.makedirs(parts)
    git(parts, "init", "-q", "-b", "main")
    package(parts + "/some", "some", "Some", "vendor/big/data/*.txt vendor/big/one.txt vendor/big/lib/inner/deep/*.txt")
    package(parts + "/headers", "headers", "Headers", "vendor/big/headers/*.h")
    package(parts + "/none", "none", "None", "*.txt")
    for name in ("some", "headers", "none"): git(parts, "submodule", "add", "-q", "../big", name + "/vendor/big")
    git(parts, "submodule", "add", "-q", "../whole", "none/whole")
    ids["parts"] = commit(parts, 1)
    package(parts + "/through", "through", "Through", "short/*.txt")
    git(parts, "submodule", "add", "-q", "../big", "through/vendor/big")
    os.symlink("vendor/big/data", parts + "/through/short")
    ids["through"] = commit(parts, 2)
    return ids

def section(location, tag=None, subdir=None, more=""):
    out = f"source-repository-package\n  type: git\n  location: {location}\n"
    if tag: out += f"  tag: {tag}\n"
    if subdir: out += f"  subdir: {subdir}\n"
    return out + more

def cases(ids):
    """By name: the project's sections, what the app depends on, and settings of git. Some also say which repositories are fetched, and which file of `big` isn't read."""
    tools, whole, parts = "file://" + REPOS + "/tools", "file://" + REPOS + "/whole", "file://" + REPOS + "/parts"
    several = section(tools, ids["first"], "one") + section(tools, ids["first"], "two") + section(whole, ids["whole"])
    return {
        "several packages of one commit": (several, "one, two, whole", {}),
        "a server that doesn't give single commits": (several, "one, two, whole", OLD_SERVER),
        "two commits of a repository": (section(tools, ids["second"], "one") + section(tools, ids["third"], "two"), "one, two", {}),
        "a commit that only a tag names": (section(tools, ids["tagged"], "one"), "one", OLD_SERVER),
        "a tag": (section(tools, "v1", "one two") + section(whole, ids["whole"]), "one, two, whole", {}),
        "a branch": (section(tools, None, "one", "  branch: main\n"), "one", {}),
        # Git's hooks have variables that name the repository they belong to.
        "a branch, from a hook": (section(tools, None, "one", "  branch: main\n"), "one", {"GIT_DIR": REPOS + "/deep/.git", "GIT_INDEX_FILE": REPOS + "/deep/.git/index"}),
        "no commit": (section(whole), "whole", {}),
        "a path": (section(REPOS + "/tools", ids["first"], "two"), "two", {}),
        "a path from cabal's directory": (section("../../../repos/tools", ids["first"], "two") + section("../../../repos/whole", "main"), "two, whole", {}),
        "a command after the checkout": (section(tools, ids["first"], "one two", "  post-checkout-command: sh -c \"echo said; echo more >> one/README.md\"\n") + section(whole, ids["whole"]), "one, two, whole", {}),
        "a commit that isn't there": (section(tools, "0123456789012345678901234567890123456789", "one"), "one", {}),
        "a directory without a package": (section(tools, ids["first"], "one three"), "one", {}),
        "a submodule behind a symbolic link": (section("file://" + REPOS + "/linked", ids["linked"]), "linked", {}),
        "a part of a submodule": (section(parts, ids["parts"], "some"), "some", {}, ["parts", "big", "inner", "deep"], "other/unread.txt"),
        "a part of a submodule from a server that has no parts": (section(parts, ids["parts"], "some"), "some", OLD_SERVER, ["parts", "big", "big", "inner", "deep"]),
        "a part of a submodule with links": (section(parts, ids["parts"], "headers"), "headers", {}, ["parts", "big"]),
        "a link into a submodule": (section(parts, ids["through"], "through"), "through", {}, ["parts", "big"]),
        "submodules that no package names": (section(parts, ids["parts"], "none"), "none", {}, ["parts"]),
        # Nobody can read the package's description before its submodule is there, so the others come, too.
        "a package in a submodule": (section(parts, ids["parts"], "none/whole"), "whole", {}, ["parts", "big", "big", "big", "whole"]),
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

def without_git(text):
    """What a cabal prints without git's messages about its work, and these messages. fhc's own lines are left out."""
    ours, gits = "", ""
    for line in text.splitlines(True):
        if line.startswith(("Fetching ", "fhc: leaving this to cabal: ", "fhc: leaving the rest to cabal: ")): continue
        if line.startswith(("Cloning into '", "HEAD is now at ", "Submodule ", "Skipping submodule ", "Entering '", "done.")): gits += line
        else: ours += line
    return ours, gits

def unread(name):
    """The file with a version of a file that git keeps in `big`"""
    id = git(REPOS + "/big", "rev-parse", "HEAD:" + name)
    return f"{REPOS}/big/.git/objects/{id[:2]}/{id[2:]}"

def run(name, sections, depends, settings, home, fetched=None, hidden=None):
    p, kept = TOP + "/p", TOP + "/kept"
    env = {**places.environment(home, [os.path.dirname(places.GHC)]), **settings}
    words = ["build", "all", "--dry-run", "--enable-tests"]
    project(p, sections, depends)
    # Our cabal, in the directory where the original works too.
    r = subprocess.run([places.OURS, *words], cwd=p, env={k: v for k, v in env.items() if k not in ("GIT_DIR", "GIT_INDEX_FILE")}, capture_output=True, text=True)
    theirs = outcome(p + "/dist-newstyle/cache/plan.json", glob.glob(p + "/dist-newstyle/src/*.tar.gz"), p + "/dist-newstyle") if r.returncode == 0 else None
    status, printed, said = r.returncode, r.stdout, r.stderr
    shutil.rmtree(p + "/dist-newstyle")
    shutil.rmtree(kept, ignore_errors=True)
    problems = []
    # First with nothing at hand. Then another build directory of the same project: what is kept has to do for it, unless only git knows what a name stands for.
    whole = "tag: v1" not in sections and "tag: main" not in sections and "branch" not in sections and "tag" in sections and "command" not in sections
    for turn in (1, 2):
        builddir = f"{p}/dist-newstyle/fhc/{turn}/cabal"
        order = {"like": "3.14.1.0", "root": p, "words": words + ["--builddir=" + builddir], "cabals": [p + "/app/app.cabal"], "checkouts": p + "/dist-newstyle/src", "kept": kept, "answers": "", "own": "", "names": "", "optimized": False, "better": "", "environment": builddir + "/environment-file", "from_git": builddir + "/from-git.json"}
        write(TOP + "/order.json", json.dumps(order))
        now = {**env, "PATH": os.path.dirname(places.GHC) + ":" + TOP + "/nogit:/bin"} if turn == 2 and whole else env
        # A server that reads this file fails.
        if hidden: os.rename(unread(hidden), TOP + "/hidden")
        r = subprocess.run([FHC, "--planner", TOP + "/order.json"], cwd=p, env=now, capture_output=True, text=True)
        if hidden: os.rename(TOP + "/hidden", unread(hidden))
        told = [line.split()[1].split("/")[-1] for line in r.stderr.splitlines() if line.startswith("Fetching ")]
        if r.returncode == 0 and len(told) != len(r.stderr.splitlines()): problems.append(f"turn {turn}: it says more than what it fetches: {r.stderr[:300]}")
        if fetched is not None and told != (fetched if turn == 1 else []): problems.append(f"turn {turn}: it fetches {told}, not {fetched if turn == 1 else []}")
        ours = outcome(builddir + "/cache/plan.json", glob.glob(kept + "/*/*.tar.gz") + glob.glob(builddir + "/src/*.tar.gz"), builddir) if r.returncode == 0 else None
        if ours != theirs: problems.append(f"turn {turn}: status {r.returncode}, {r.stderr.strip()[:300]}\n    cabal: {said.strip()[-300:]}\n    {theirs and theirs[1]}\n    {ours and ours[1]}")
        noted = {os.path.basename(k["archive"]).split("-", 1)[1] for k in json.load(open(builddir + "/from-git.json"))} if ours else set()
        if ours and noted != set(ours[1]): problems.append(f"turn {turn}: it notes other archives: {noted}")
        if ours and (len(r.stdout.splitlines()) != 1 or not r.stdout.startswith("{")): problems.append("its answer isn't alone on standard output: " + r.stdout[:200])
        if glob.glob(kept + "/new/*"): problems.append("something is left in kept/new")
        if os.listdir(OUTSIDE): problems.append("something was written outside of the checkouts")
        if theirs is None: break
    # Then our cabal as fhc runs it, in the same place as alone. With nothing at hand, with what it has kept, and with only that.
    shutil.rmtree(p + "/dist-newstyle", ignore_errors=True)
    cache = TOP + "/cache"
    shutil.rmtree(cache, ignore_errors=True)
    for turn in ("new", "again", "offline"):
        if turn == "offline" and not (whole and theirs): break
        tools = [os.path.dirname(places.GHC), TOP + "/original"]
        now = {**env, "FHC_CACHE": cache, "PATH": ":".join(tools + (["/bin"] if turn != "new" and whole and theirs else ["/usr/bin", "/bin"]))}
        r = subprocess.run([FHC, "--as-cabal", *words, *(["--offline"] if turn == "offline" else [])], cwd=p, env=now, capture_output=True, text=True)
        told = [line for line in r.stderr.splitlines(True) if line.startswith("Fetching ")]
        (out, cloned), (err, cloning) = without_git(r.stdout), without_git(r.stderr)
        expected = without_git(printed)[0], without_git(said)[0]
        if turn == "offline":
            # First it warns about the repositories that it leaves alone.
            at = max(0, err.find("Configuration is affected"))
            if "skipping sync of repositories" not in " ".join(err[:at].split()): problems.append("fhc's cabal doesn't say what it leaves out offline")
            err = err[at:]
        if r.returncode != status or (out, err) != expected: problems.append(f"fhc's cabal, {turn}: status {r.returncode}, not {status}, {out[-300:]}\n    {err[-300:]}\n    cabal: {expected[0][-300:]}\n    {expected[1][-300:]}")
        if turn != "new" and whole and theirs and told: problems.append(f"fhc's cabal, {turn}: it fetches {told}")
        if whole and theirs and cloned + cloning: problems.append(f"fhc's cabal, {turn}: git says {(cloned + cloning)[:300]}")
        if theirs:
            archives = glob.glob(cache + "/checkouts/*/*.tar.gz") + glob.glob(p + "/dist-newstyle/src/*.tar.gz")
            ours = outcome(p + "/dist-newstyle/cache/plan.json", archives, p + "/dist-newstyle")
            if ours != theirs: problems.append(f"fhc's cabal, {turn}: another plan, or other archives: {ours and ours[1]}\n    {theirs[1]}")
            if whole and glob.glob(p + "/dist-newstyle/src/*"): problems.append(f"fhc's cabal, {turn}: it makes clones")
        shutil.rmtree(p + "/dist-newstyle", ignore_errors=True)
    return problems

def damaged(home):
    """A checkout that has lost its repository, in a project that git tracks: git takes the project's own then if it may, and resets that."""
    p, env = TOP + "/p", places.environment(home, [os.path.dirname(places.GHC)])
    project(p, section("file://" + REPOS + "/tools", None, "one", "  branch: main\n"), "one")
    ask = lambda: subprocess.run([places.OURS, "build", "all", "--dry-run"], cwd=p, env=env, capture_output=True, text=True)
    first = ask()
    git(p, "init", "-q", "-b", "main")
    git(p, "remote", "add", "origin", "file://" + REPOS + "/whole")
    git(p, "add", "app", "cabal.project")
    git(p, "commit", "-q", "-m", "1")
    for d in glob.glob(p + "/dist-newstyle/src/tools-*/.git"): shutil.rmtree(d)
    write(p + "/app/Main.hs", "changed\n")
    # One more package of the repository: git has to look at the checkout again.
    write(p + "/cabal.project", open(p + "/cabal.project").read().replace("subdir: one", "subdir: one two"))
    second = ask()
    kept = open(p + "/app/Main.hs").read() == "changed\n"
    return [] if first.returncode == 0 and second.returncode != 0 and kept else [f"status {first.returncode}, then {second.returncode}, the project's own files are {'as they were' if kept else 'RESET'}: {second.stderr[-300:]}"]

def unfinished(home, commit):
    """Checkouts of the wanted commit without their submodules, as an interrupted build leaves them, in both places where the driver's planner looks for some that it can use."""
    p, kept, builddir = TOP + "/p", TOP + "/kept", TOP + "/p/dist-newstyle/fhc/cabal"
    env = places.environment(home, [os.path.dirname(places.GHC)])
    project(p, section("file://" + REPOS + "/tools", commit, "two"), "two")
    problems = []
    subprocess.run([places.OURS, "build", "all", "--dry-run"], cwd=p, env=env, check=True, capture_output=True)
    whole = {os.path.basename(f).split("-", 1)[1]: places.digest(open(f, "rb").read()) for f in glob.glob(p + "/dist-newstyle/src/*.tar.gz")}
    name = os.path.basename(glob.glob(p + "/dist-newstyle/src/tools-*/")[0].rstrip("/"))
    shutil.rmtree(p + "/dist-newstyle")
    order = {"like": "3.14.1.0", "root": p, "words": ["build", "all", "--dry-run", "--builddir=" + builddir], "cabals": [p + "/app/app.cabal"], "checkouts": p + "/dist-newstyle/src", "kept": kept, "answers": "", "own": "", "names": "", "optimized": False, "better": "", "environment": builddir + "/env.json", "from_git": builddir + "/from-git.json"}
    write(TOP + "/order.json", json.dumps(order))
    for where in (p + "/dist-newstyle/src", builddir + "/src"):
        shutil.rmtree(kept, ignore_errors=True)
        shutil.rmtree(p + "/dist-newstyle", ignore_errors=True)
        os.makedirs(where)
        git(where, "clone", "-q", "file://" + REPOS + "/tools", name)
        git(where + "/" + name, "checkout", "-q", commit)
        r = subprocess.run([FHC, "--planner", TOP + "/order.json"], cwd=p, env=env, capture_output=True, text=True)
        now = {os.path.basename(f).split("-", 1)[1]: places.digest(open(f, "rb").read()) for f in glob.glob(kept + "/*/*.tar.gz")}
        if r.returncode != 0 or now != whole: problems.append(f"in {where[len(p) + 1:]}: status {r.returncode}, {r.stderr.strip()[-300:]}\n    {now}\n    {whole}")
    return problems

def main():
    wanted = sys.argv[1:]
    shutil.rmtree(TOP, ignore_errors=True)
    os.makedirs(TOP + "/nogit")
    os.makedirs(OUTSIDE)
    # fhc runs our cabal in the place of one that has the same version.
    os.makedirs(TOP + "/original")
    write(TOP + "/original/cabal", "#!/bin/sh\necho 3.14.1.0\n")
    os.chmod(TOP + "/original/cabal", 0o755)
    ids = make_repositories()
    home = places.home()
    write(home + "/.gitconfig", "[protocol \"file\"]\n\tallow = always\n[advice]\n\tdetachedHead = false\n")
    bad = count = 0
    for name, (sections, depends, settings, *more) in cases(ids).items():
        if wanted and name not in wanted: continue
        count += 1
        problems = run(name, sections, depends, settings, home, *more)
        bad += bool(problems)
        for x in problems: print(f"{name}: {x}")
    if not wanted or "a damaged checkout" in wanted:
        count += 1
        problems = damaged(home)
        bad += bool(problems)
        for x in problems: print(f"a damaged checkout: {x}")
    if not wanted or "an unfinished checkout" in wanted:
        count += 1
        problems = unfinished(home, ids["first"])
        bad += bool(problems)
        for x in problems: print(f"an unfinished checkout: {x}")
    os.remove(home + "/.gitconfig")
    print(f"commits: {count - bad} of {count} projects the same")
    shutil.rmtree(TOP, ignore_errors=True)
    return bad > 0

if __name__ == "__main__": sys.exit(main())
