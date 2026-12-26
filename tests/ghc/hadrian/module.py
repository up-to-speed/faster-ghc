"""Compiles single modules of GHC again, with the commands of a build that build.sh made.

    module.py PLACE REFERENCE MODULE.o.. [OPTION..]

PLACE is build.sh's, with the commands of the build with our tools; REFERENCE is the `_build` that the original's tools
made. `GHC/Types/Error.o` stands for the command whose output ends so. For each module this says whether our program
($OURS/ghc) writes the same object and interface file, which go to PLACE/modules. The interfaces of other modules come
from the tree's own `_build`, which may be a link to the REFERENCE.

With ORIGINAL=1 the real GHC ($GHC) compiles instead, with more OPTIONS such as `-ddump-stg-final -ddump-to-file`.
"""
import json
import os
import shutil
import subprocess
import sys


def main(words):
    place, reference, words = os.path.abspath(words[0]), os.path.abspath(words[1]), words[2:]
    modules = [w for w in words if w.endswith(".o")]
    options = [w for w in words if not w.endswith(".o")]
    original = bool(os.environ.get("ORIGINAL"))
    program = os.environ["GHC"] if original else os.path.join(os.environ["OURS"], "ghc")
    with open(os.path.join(place, "commands.jsonl")) as file:
        commands = [json.loads(line) for line in file if line.startswith("{")]
    different = 0
    for module in modules:
        found = [c for c in commands if "-c" in c["words"] and any(w == module or w.endswith("/" + module) for w in c["words"])]
        if not found:
            print(module + ": not in the build")
            different += 1
            continue
        command, folder = list(found[-1]["words"]), found[-1]["dir"]
        at = command.index("-o") + 1
        target = os.path.join(folder, command[at])[: -len("o")]
        out = os.path.join(place, "modules", "original" if original else "ours", module[: -len(".o")].replace("/", "."))
        shutil.rmtree(out, ignore_errors=True)
        os.makedirs(out)
        # A module with an hs-boot file has its interface beside its own.
        if os.path.exists(target + "hi-boot"):
            shutil.copy(target + "hi-boot", out + "/x.hi-boot")
        command[at] = out + "/x.o"
        command += ["-ohi", out + "/x.hi", "-dumpdir", out + "/"] + options
        env = dict(os.environ, FHC_GHC_WHY="1", FHC_GHC_ONLY="1")
        done = subprocess.run([program] + command, cwd=folder, env=env, capture_output=True, text=True)
        said = (done.stdout + done.stderr).strip()
        result = "" if done.returncode == 0 else " status %d" % done.returncode
        for kind in ("o", "hi"):
            # The place of the REFERENCE takes that of the `_build` that the command names.
            theirs = os.path.join(reference, target.split("/_build/", 1)[1] + kind)
            mine = out + "/x." + kind
            if os.path.exists(mine) and os.path.exists(theirs):
                with open(theirs, "rb") as a, open(mine, "rb") as b:
                    same = a.read() == b.read()
                result += " %s %s" % (kind, "same" if same else "DIFFERENT")
                different += not same
            else:
                result += " no .%s" % kind
                different += 1
        print(module + ":" + result + ("\n" + said[:3000] if said else ""))
    return 1 if different else 0


sys.exit(main(sys.argv[1:]))
