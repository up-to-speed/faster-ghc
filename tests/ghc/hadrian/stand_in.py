"""Stands in for the tools that Hadrian runs: writes down every call and leaves placeholders instead of compiling.

    stand_in.py PLACE set-up TREE GHC     makes the stand-ins, PLACE/bin, and PLACE/system.config, which names them
    stand_in.py PLACE ROLE ARGS..         one call; the programs in PLACE/bin do this

Each call becomes a line of PLACE/calls.jsonl: when it was, the tool, the kind of call, the directory and the
arguments, with the words of response files in their place. Compilers, archivers and linkers leave files with the
right names. What Hadrian needs an answer from runs for real: questions to GHC, `ghc -M`, `configure`, ghc-pkg,
hsc2hs, the C compiler, and the programs that write source files.
"""
import json
import os
import re
import shlex
import shutil
import sys
import time

# The lines of `system.config` that name a tool, and the role of its stand-in. `0` marks the installed ones, `1` those of stage 0's build.
ROLES = {
    "ar": "ar", "autoreconf": "autoreconf", "cc": "cc", "git": "git", "hs-cpp": "cc", "ld": "ld", "make": "make", "merge-objects": "ld", "nm": "nm",
    "objdump": "objdump", "patch": "patch", "python": "python3", "ranlib": "ranlib", "system-ar": "ar0", "system-cc": "cc0", "system-ghc": "ghc0",
    "system-ghc-pkg": "ghc-pkg0", "system-merge-objects": "ld", "tar": "tar",
}
# Programs that write source files: Hadrian builds and then starts them, so they are compiled for real.
GENERATORS = ("genprimopcode", "deriveConstants", "genapply")
MARK = b"placeholder written by stand_in.py\n"


def program(role, place):
    return "#!/bin/sh\nexec %s -I -S %s %s %s \"$@\"\n" % tuple(map(shlex.quote, (sys.executable, os.path.abspath(__file__), place, role)))


def put(path, data=MARK, mode=None):
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    if os.path.lexists(path):
        os.remove(path)
    with open(path, "wb") as file:
        file.write(data)
    if mode:
        os.chmod(path, mode)


def set_up(place, tree, ghc):
    root = os.path.join(os.path.dirname(os.path.dirname(os.path.realpath(ghc))), "lib/ghc-9.8.4")
    real = {"root": root}
    lines = []
    for line in open(os.path.join(tree, "hadrian/cfg/system.config")):
        name, sign, value = line.partition("=")
        role, found = ROLES.get(name.strip()), shutil.which(value.strip()) if value.strip() else None
        if sign and role and found:
            real.setdefault(role, found)
            line = "%s= %s\n" % (name, os.path.join(place, "bin", role))
        lines.append(line)
    for role in real:
        if role != "root":
            put(os.path.join(place, "bin", role), program(role, place).encode(), 0o755)
    with open(os.path.join(place, "tools.json"), "w") as file:
        json.dump(real, file, indent=1)
    with open(os.path.join(place, "system.config"), "w") as file:
        file.writelines(lines)


class Call:
    def __init__(self, place, role, args):
        self.place, self.args = place, args
        # The role of a tool of stage 0's build also says where its library directory is.
        self.role, _, self.library = role.partition(":")
        with open(os.path.join(place, "tools.json")) as file:
            self.real = json.load(file)
        self.words, self.files = [], {}
        for a in args:
            if a.startswith("@") and os.path.isfile(a[1:]):
                with open(a[1:], errors="surrogateescape") as file:
                    inner = shlex.split(file.read())
                self.files[a] = len(inner)
                self.words += inner
            else:
                self.words.append(a)

    def record(self, kind, **more):
        line = {"t": time.time(), "role": self.role, "kind": kind, "cwd": os.getcwd(), "args": self.words, **({"files": self.files} if self.files else {}), **more}
        out = os.open(os.path.join(self.place, "calls.jsonl"), os.O_WRONLY | os.O_APPEND | os.O_CREAT, 0o644)
        os.write(out, (json.dumps(line) + "\n").encode("utf-8", "surrogateescape"))
        os.close(out)

    def value(self, option):
        """The last value of an option that stands before it."""
        found = [b for a, b in zip(self.words, self.words[1:]) if a == option]
        return found[-1] if found else None

    def run(self, *command):
        os.execv(command[0], list(command) + self.args)

    def tool_of_ghc(self, name):
        return os.path.join(self.real["root"], "bin", name)

    def ghc(self, library):
        words = self.words
        real = (self.tool_of_ghc("ghc-9.8.4"), "-B" + library)
        questions = ("--info", "--version", "-V", "--numeric-version", "--supported-languages", "--supported-extensions")
        if any(w in questions or w.startswith("--print") for w in words):
            self.record("query")
            self.run(*real)
        if "--abi-hash" in words:
            self.record("abi-hash")
            print("0123456789abcdef0123456789abcdef")
            return
        if "-M" in words:
            self.record("deps")
            self.run(*real)
        out = self.value("-o")
        if any("/%s/" % g in w for g in GENERATORS for w in words):
            self.record("compile-real" if "-c" in words else "link-real")
            self.run(*real)
        if "-c" in words:
            source = words[words.index("-o") - 1] if out else words[-1]
            self.record("compile", src=source, out=out)
            boot = "-boot" if source.endswith("-boot") else ""
            if source.endswith((".hs", ".lhs", "-boot")):
                stem = out[: -len("." + (self.value("-osuf") or "o") + boot)]
                put(stem + "." + (self.value("-hisuf") or "hi") + boot)
                if not boot and re.search(rb"foreign\s+export", open(source, "rb").read()):
                    put(stem + "_stub.h", b"/* placeholder */\n")
            put(out)
        elif out:
            self.record("link", out=out)
            name, base = os.path.basename(out), os.path.dirname(os.path.dirname(os.path.abspath(out)))
            # Stage 0's build has the tools for stage 1.
            next_stage = name in ("ghc", "ghc-pkg", "hsc2hs", "unlit")
            put(out, program("%s1:%s/lib" % (name, base), self.place).encode() if next_stage else b"#!/bin/sh\n# placeholder\nexit 0\n", 0o755)
        else:
            self.record("other")
            self.run(*real)

    def make(self):
        """`ar`, `ld` and `ranlib`: real unless one of the files is a placeholder."""
        def is_placeholder(path):
            try:
                with open(path, "rb") as file:
                    return file.read(len(MARK)) == MARK
            except OSError:
                return False
        fake = any(map(is_placeholder, self.words))
        self.record("fake" if fake else "run")
        if not fake:
            self.run(self.real[self.role])
        if self.role.startswith("ar"):
            put(next(w for w in self.words if w.endswith(".a")))
        elif self.role == "ld":
            put(self.value("-o"))

    def do(self):
        library = os.path.join(self.real["root"], "lib")
        if self.role == "ghc0":
            self.ghc(library)
        elif self.role == "ghc1":
            self.ghc(self.library)
        elif self.role in ("ghc-pkg0", "ghc-pkg1"):
            self.record("run")
            self.run(self.tool_of_ghc("ghc-pkg"), "--global-package-db", (self.library or library) + "/package.conf.d")
        elif self.role in ("hsc2hs1", "unlit1"):
            self.record("run")
            self.run(self.tool_of_ghc(self.role[:-1]))
        elif self.role in ("ar", "ar0", "ld", "ranlib"):
            self.make()
        else:
            kinds = {"-MM": "deps", "-M": "deps", "-E": "preprocess", "-c": "compile"} if self.role in ("cc", "cc0") else {}
            self.record(next((kinds[w] for w in kinds if w in self.words), "run"))
            self.run(self.real[self.role])


if __name__ == "__main__":
    place, role, args = sys.argv[1], sys.argv[2], sys.argv[3:]
    if role == "set-up":
        set_up(os.path.realpath(place), *args)
    else:
        Call(place, role, args).do()
