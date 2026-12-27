"""Compiles all modules of packages with GHC and with our `ghc`, one process for each module, and compares the files.

    packages.py [-j N] [--shown N] [--whole TOOL] [--twice] PLACE ORDER.json.. [-- OPTION..]

An ORDER is what tools/whole.py writes for a package. The OPTIONs, such as `-haddock`, go to both compilers. With
`-fwrite-ide-info` it compares the `.hie` files, too (hie.py shows how two of them differ). PLACE keeps
GHC's files, which take the most time: PLACE/NAME/o. Modules that our program leaves to GHC are counted with its reason.
Those that it leaves because of splices are compiled by TOOL (src/exact/compile/whole), which can run them. With --twice
each module that is the same is compiled again, as if only its object were gone: the compilers then look at what the
interface from the first time says about others. $GHC and $OURS name the compilers.
"""
import collections
import concurrent.futures
import json
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


class Package:
    def __init__(self, order, place, options):
        with open(order) as file:
            self.order = json.load(file)
        self.name = os.path.basename(order)[: -len(".json")]
        self.folder = os.path.join(place, self.name)
        self.files = self.folder + "/o"
        # Relative paths count from there, if there are any.
        self.start = os.path.dirname(self.order["place"])
        if not os.path.isdir(self.start):
            self.start = self.folder
        given = list(self.order["options"])
        while "-outputdir" in given:
            at = given.index("-outputdir")
            del given[at : at + 2]
        self.options = given + options + ["-outputdir", self.files]
        self.kinds = [".hi", ".o"] + ([".hie"] if "-fwrite-ide-info" in options else [])
        # With other options GHC's files are others.
        said = self.folder + "/options.json"
        if not os.path.exists(said) or json.load(open(said)) != self.options:
            shutil.rmtree(self.folder, ignore_errors=True)
            os.makedirs(self.files)
            with open(said, "w") as file:
                json.dump(self.options, file)

    def stem(self, module):
        return self.files + "/" + module["name"].replace(".", "/")


def run(words, folder, **more):
    done = subprocess.run(words, cwd=folder, env=dict(os.environ, FHC_GHC=os.environ["GHC"], **more), capture_output=True, text=True, errors="replace")
    return done.returncode, (done.stdout + done.stderr).strip()


def compile_again(package, module, words, changed):
    """The same module without its object, beside its interface: a word for the result, and what to say about it."""
    boot = "-boot" if module["boot"] else ""
    stem = package.stem(module)
    places = {}
    for name in ("GHC", "OURS"):
        place = places[name] = os.path.join(package.folder, "again", name, module["name"] + boot)
        if name == "GHC" and os.path.exists(place + "/x.o" + boot):
            continue
        shutil.rmtree(place, ignore_errors=True)
        os.makedirs(place)
        for kind in (".hi" + boot, ".hi-boot"):
            if os.path.exists(stem + kind):
                shutil.copy(stem + kind, place + "/x" + kind)
        status, said = run(
            [os.environ[name]] + words + ["-o", place + "/x.o" + boot, "-ohi", place + "/x.hi" + boot],
            package.start, FHC_GHC_WHY="1", FHC_GHC_ONLY="1",
        )
        if status:
            return "GHC fails again" if name == "GHC" else "left to GHC the second time", said[-600:]
    different = []
    for kind in (".hi", ".o"):
        with open(places["GHC"] + "/x" + kind + boot, "rb") as file:
            new = file.read()
        with open(places["OURS"] + "/x" + kind + boot, "rb") as file:
            if file.read() != new:
                different.append(kind)
        with open(stem + kind + boot, "rb") as file:
            if file.read() != new:
                changed[kind] += 1
    if different:
        return "different the second time", " ".join(different)
    shutil.rmtree(places["OURS"])
    return "the same", ""


def compare(package, module, changed):
    """One module with both compilers: a word for the result, and what to say about it. `changed` counts how often GHC's own files differ the second time."""
    boot = "-boot" if module["boot"] else ""
    stem = package.stem(module)
    words = ["-c", "-O0"] + package.options + ["-v0", module["source"]]
    if not (os.path.exists(stem + ".hi" + boot) and os.path.exists(stem + ".o" + boot)):
        status, said = run([os.environ["GHC"]] + words, package.start)
        if status:
            return "GHC fails", said[-600:]
    out = os.path.join(package.folder, "ours", module["name"] + boot)
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(out)
    if not boot and os.path.exists(stem + ".hi-boot"):
        shutil.copy(stem + ".hi-boot", out + "/x.hi-boot")
    status, said = run(
        [os.environ["OURS"]] + words + ["-o", out + "/x.o" + boot, "-ohi", out + "/x.hi" + boot, "-hiedir", out],
        package.start, FHC_GHC_WHY="1", FHC_GHC_ONLY="1",
    )
    if status:
        return "left to GHC", said[-600:]
    different = []
    for kind in package.kinds:
        mine = out + "/" + module["name"].replace(".", "/") if kind == ".hie" else out + "/x"
        with open(stem + kind + boot, "rb") as theirs, open(mine + kind + boot, "rb") as ours:
            if theirs.read() != ours.read():
                different.append(kind)
    if different:
        return "different", " ".join(different) + ("\n" + said if said else "")
    shutil.rmtree(out)
    if changed is not None:
        result, more = compile_again(package, module, words, changed)
        return result, more or said
    return "the same", said


def main(words):
    options = []
    if "--" in words:
        at = words.index("--")
        words, options = words[:at], words[at + 1 :]
    jobs, shown, whole, theirs = 4, 20, "", None
    while words and words[0].startswith("-"):
        if words[0] == "--twice":
            theirs = collections.Counter()
            words = words[1:]
            continue
        if words[0] == "-j":
            jobs = int(words[1])
        elif words[0] == "--shown":
            shown = int(words[1])
        elif words[0] == "--whole":
            whole = os.path.abspath(words[1])
        else:
            sys.exit(__doc__)
        words = words[2:]
    place = os.path.abspath(words[0])
    packages = [Package(order, place, options) for order in words[1:]]
    left = {
        (p, i): {(p, n) for n in module["needs"]}
        for p, package in enumerate(packages)
        for i, module in enumerate(package.order["modules"])
    }
    counts, running, splices = collections.Counter(), {}, collections.defaultdict(list)
    with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
        while left or running:
            for node in [node for node, needs in left.items() if not needs]:
                package = packages[node[0]]
                running[pool.submit(compare, package, package.order["modules"][node[1]], theirs)] = node
                del left[node]
            if not running:
                break
            done, _ = concurrent.futures.wait(running, return_when=concurrent.futures.FIRST_COMPLETED)
            for future in done:
                node = running.pop(future)
                package = packages[node[0]]
                module = package.order["modules"][node[1]]
                result, said = future.result()
                if result == "left to GHC" and "splice" in said and whole:
                    splices[node[0]].append(module["name"])
                    result = "with splices"
                counts[result] += 1
                if result != "with splices" and (result != "the same" or said) and shown > 0:
                    shown -= 1
                    print("%s %s: %s: %s" % (package.name, module["name"] + ("-boot" if module["boot"] else ""), result, said), flush=True)
                for needs in left.values():
                    needs.discard(node)
    counts["not reached"] += len(left)
    for p, names in splices.items():
        package = packages[p]
        order = package.folder + "/order.json"
        with open(order, "w") as file:
            json.dump(dict(package.order, options=package.options, place=package.files), file)
        status, said = run(["/bin/bash", "-c", 'ulimit -s 65520; exec "$@"', "tool", whole, ROOT + "/helper/builtin-9.8.4.txt", order, "--show", "6"] + names, package.start)
        print("%s, with splices: %s" % (package.name, said))
        counts["with splices, different"] += status != 0
    print(", ".join("%d %s" % (n, what) for what, n in counts.most_common() if n))
    if theirs is not None:
        print("GHC's own files that differ the second time: %d interfaces, %d objects" % (theirs[".hi"], theirs[".o"]))
    return 0 if set(what for what, n in counts.items() if n) <= {"the same", "with splices"} else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
