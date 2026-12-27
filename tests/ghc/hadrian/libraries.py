"""Writes the orders for GHC's own first libraries, ghc-prim, ghc-bignum and base, which ../packages.py compiles.

    libraries.py TREE BUILD OUT

TREE is GHC's source tree, BUILD a `_build` directory in which Hadrian has made the first stage: its genprimopcode writes a
module of ghc-prim. $GHC is an installed GHC of the same version. It answers for the compiler that Hadrian has made by
then, and each library is compiled against the installed ones that come before it. OUT gets LIBRARY.json, the modules that
are generated, and a package database for each library.
"""
import json
import os
import re
import shutil
import subprocess
import sys

NEEDS = {"ghc-prim": ["rts"], "ghc-bignum": ["rts", "ghc-prim"], "base": ["rts", "ghc-prim", "ghc-bignum"]}
SOURCES = {"ghc-prim": "libraries/ghc-prim", "ghc-bignum": "libraries/ghc-bignum/src", "base": "libraries/base"}
INCLUDES = {"ghc-prim": [], "ghc-bignum": ["libraries/ghc-bignum/include"], "base": ["libraries/base/include"]}
# What Hadrian says for all modules of these libraries in the flavour `quickest`.
OPTIONS = ["-Wall", "-Wcompat", "-hide-all-packages", "-no-user-package-db", "-package-env", "-", "-XHaskell2010", "-Wnoncanonical-monad-instances"]
MORE = {"ghc-prim": ["-Wno-trustworthy-safe"], "ghc-bignum": ["-optP-DBIGNUM_GMP"], "base": ["-Wno-trustworthy-safe"]}


def ask(*words, **more):
    run = subprocess.run(words, capture_output=True, text=True, **more)
    if run.returncode != 0:
        sys.exit("%s ends with status %d:\n%s" % (" ".join(words[:2]), run.returncode, run.stderr[:2000]))
    return run.stdout


class Compiler:
    def __init__(self):
        self.ghc = os.environ["GHC"]
        self.bin = os.path.dirname(self.ghc)
        self.pkg = self.bin + "/ghc-pkg"

    def field(self, library, name):
        said = ask(self.pkg, "--global", "field", library, name, "--simple-output", "--expand-pkgroot").replace(",", " ")
        # A library can also offer a module of another one: `M from UNIT:M`.
        return re.sub(r"\S+ +from +\S+", " ", said).split()

    def database(self, place, libraries):
        """A database that has only these installed libraries."""
        if os.path.isdir(place):
            return
        ask(self.pkg, "init", place)
        for library in libraries:
            text = ask(self.pkg, "--global", "describe", library, "--expand-pkgroot")
            ask(self.pkg, "--global-package-db", place, "--global", "update", "-", "--force", "-v0", input=text)


def macros(versions):
    out = []
    for name, version in versions:
        a, b, c = (version.split(".") + ["0", "0"])[:3]
        out.append('#define VERSION_%s "%s"' % (name.replace("-", "_"), version))
        out.append("#define MIN_VERSION_%s(major1,major2,minor) (\\" % name.replace("-", "_"))
        out.append("  (major1) <  %s || \\" % a)
        out.append("  (major1) == %s && (major2) <  %s || \\" % (a, b))
        out.append("  (major1) == %s && (major2) == %s && (minor) <= %s)" % (a, b, c))
    return "\n".join(out) + "\n"


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as file:
        file.write(text)


def order(compiler, library, tree, build, out):
    made = "%s/made/%s" % (out, library)
    source = "%s/%s" % (tree, SOURCES[library])
    needs = NEEDS[library]
    database = "%s/db/%s" % (out, library)
    compiler.database(database, needs)
    write(made + "/cabal_macros.h", macros([(n, compiler.field(n, "version")[0]) for n in [library] + needs]))
    include = ["%s/%s" % (tree, i) for i in INCLUDES[library]]
    # The installed libraries have the headers that `configure` writes.
    include += [d for n in [library] + needs[::-1] for d in compiler.field(n, "include-dirs")]
    options = OPTIONS + ["-no-global-package-db", "-package-db", database]
    for n in needs:
        options += ["-package-id", compiler.field(n, "id")[0]]
    options += ["-i", "-i" + made, "-i" + source] + ["-I" + i for i in include]
    options += ["-optP-include", "-optP" + made + "/cabal_macros.h", "-optP-Wno-nonportable-include-path", "-this-unit-id", library] + MORE[library]

    files = []
    for module in compiler.field(library, "exposed-modules") + compiler.field(library, "hidden-modules"):
        path = module.replace(".", "/")
        if module == "GHC.Prim":  # It has no source.
            continue
        if module == "GHC.PrimopWrappers":
            with open(build + "/stage0/compiler/build/primops.txt") as primops:
                write(made + "/" + path + ".hs", ask(build + "/stageBoot/bin/genprimopcode", "--make-haskell-wrappers", stdin=primops))
        if os.path.exists("%s/%s.hsc" % (source, path)):
            os.makedirs(os.path.dirname(made + "/" + path), exist_ok=True)
            ask(compiler.bin + "/hsc2hs", "--cflag=-D__GLASGOW_HASKELL__=908", "--cflag=-include" + made + "/cabal_macros.h", *["-I" + i for i in include], "-o", made + "/" + path + ".hs", "%s/%s.hsc" % (source, path))
        for top in (made, source):
            if os.path.exists("%s/%s.hs" % (top, path)):
                files.append((module, False, "%s/%s.hs" % (top, path)))
                boot = "%s/%s.hs-boot" % (source, path)
                if os.path.exists(boot):
                    # It lies beside the module, also if that is generated.
                    if top == made:
                        shutil.copy(boot, "%s/%s.hs-boot" % (top, path))
                    files.append((module, True, "%s/%s.hs-boot" % (top, path)))
                break
        else:
            sys.exit("%s: there is no source for %s" % (library, module))

    # GHC says which modules need which.
    rules = made + "/rules.mk"
    ask(compiler.ghc, "-M", "-dep-suffix", "", "-dep-makefile", rules, "-odir", "/o", "-hidir", "/o", *options, *[f[2] for f in files if not f[1]])
    wanted = {("/o/" + m.replace(".", "/") + ".o" + ("-boot" if boot else "")): i for i, (m, boot, _) in enumerate(files)}
    direct = [set() for _ in files]
    with open(rules) as file:
        for line in file:
            rule = re.fullmatch(r"(/o/\S+) : (/o/\S+)\.hi(-boot)?\n", line)
            if rule and rule[1] in wanted:
                direct[wanted[rule[1]]].add(wanted[rule[2] + ".o" + (rule[3] or "")])

    # Each module after those it needs.
    place, modules = {}, []
    while len(modules) < len(files):
        ready = [i for i in range(len(files)) if i not in place and all(n in place for n in direct[i])]
        if not ready:
            sys.exit("%s: modules need each other" % library)
        for i in ready:
            module, boot, path = files[i]
            place[i] = len(modules)
            modules.append({"name": module, "boot": boot, "source": path, "needs": sorted(place[n] for n in direct[i])})
    with open("%s/%s.json" % (out, library), "w") as file:
        json.dump({"options": options, "modules": modules, "place": tree + "/one"}, file)
    print("%s: %d modules" % (library, len(modules)))


def main(words):
    if len(words) != 3:
        sys.exit(__doc__)
    tree, build, out = [os.path.abspath(w) for w in words]
    compiler = Compiler()
    for library in NEEDS:
        order(compiler, library, tree, build, out)


if __name__ == "__main__":
    main(sys.argv[1:])
