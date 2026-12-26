#!/usr/bin/env python3
"""Compares `fhc --cpp` with the C compiler that GHC uses, called as GHC calls it for modules with CPP.

  compare.py FHC DIR [LIST..]   DIR is for scratch files. LISTs name modules to compare besides `cases.py`: one
                                file or GHC flag per line, `@FILE` for a file with more flags

Exit status, messages, the text on each line and the files that GHC would record must be the same. `ghc` on PATH says
which compiler it uses and with which flags.
"""
import ast, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

import cases

SHOWN = 10


def settings():
    """The compiler, its flags, and the header with GHC's version macros."""
    info = dict(ast.literal_eval(subprocess.check_output(["ghc", "--info"], text=True).strip()))
    libdir = subprocess.check_output(["ghc", "--print-libdir"], text=True).strip()
    header = next(os.path.join(d, "ghcversion.h") for d, _, fs in os.walk(libdir) if "ghcversion.h" in fs)
    return info["Haskell CPP command"], info["Haskell CPP flags"].split(), header


def own_cases(directory):
    os.makedirs(directory + "/cases/sub", exist_ok=True)
    for name, text in list(cases.CASES.items()) + list(cases.INCLUDED.items()):
        path = f"{directory}/cases/{name}" + ("" if "." in name else ".hs")
        with open(path, "wb") as f:
            f.write(text if isinstance(text, bytes) else text.encode())
    return [(f"{directory}/cases/{name}.hs", []) for name in cases.CASES]


def listed(path):
    """The modules of a list that use CPP, with their flags."""
    flags, files = [], []
    for line in open(path).read().splitlines():
        if line.startswith("@"):
            flags += open(line[1:]).read().split()
        elif line.startswith("-"):
            flags += line.split()
        elif line.strip():
            files.append(line.strip())
    always = "-XCPP" in flags or "-cpp" in flags
    pragma = rb"\{-#\s*LANGUAGE[^#]*\bCPP\b|\{-#\s*OPTIONS(_GHC)?[^#]*-cpp\b"
    return [(f, flags) for f in files if always or re.search(pragma, open(f, "rb").read(20000), re.I)]


def arguments(module, flags, out):
    words = FLAGS + [f[5:] for f in flags if f.startswith("-optP")] + [f for f in flags if f.startswith(("-I", "-D", "-U"))]
    words += "-Ddarwin_BUILD_OS -Daarch64_BUILD_ARCH -Ddarwin_HOST_OS -Daarch64_HOST_ARCH -D__GLASGOW_HASKELL_TH__".split()
    words += ["-U__PIC__", "-D__PIC__", "-D__FMA__", "-D__IO_MANAGER_MIO__=1", "-include" + HEADER]
    return words + ["-x", "assembler-with-cpp", module, "-o", out]


def read(output, module):
    """The text on each line of each file, and the files GHC takes from the markers."""
    text, files = [], []
    file, n = "", 1
    for line in open(output, encoding="utf-8", errors="surrogateescape", newline="\n").read().split("\n"):
        m = re.match(r'# (\d+) "((?:[^"\\]|\\.)*)"(?: \d)*$', line)
        if m:
            file, n = os.path.normpath(m[2]), int(m[1])
            files.append(file)
            continue
        # GHC skips pragmas.
        if line.strip() and not line.startswith("#pragma"):
            text.append((file, n, line))
        n += 1
    found = []
    for f in reversed(files):
        if not f.startswith("<") and f != os.path.normpath(module) and f not in found:
            found.append(f)
    return text, found


def compare(job):
    i, (module, flags) = job
    a, b, log = f"{DIR}/{i}.theirs", f"{DIR}/{i}.ours", f"{DIR}/{i}.log"
    theirs = subprocess.run([COMPILER] + arguments(module, flags, a), capture_output=True)
    ours = subprocess.run([FHC, "--cpp", DIR + "/cc"] + arguments(module, flags, b), capture_output=True, env=dict(os.environ, LOG=log))
    wrong = []
    if (theirs.returncode, theirs.stderr) != (ours.returncode, ours.stderr):
        wrong.append(("messages", theirs.stderr.decode(errors="replace")[:400], ours.stderr.decode(errors="replace")[:400]))
    elif theirs.returncode == 0:
        for what, x, y in zip(("text", "files"), read(a, module), read(b, module)):
            if x != y:
                k = next((k for k, (p, q) in enumerate(zip(x, y)) if p != q), min(len(x), len(y)))
                wrong.append((what, x[k : k + 1], y[k : k + 1]))
    passed_on = os.path.exists(log)
    for p in (a, b, log):
        if os.path.exists(p):
            os.unlink(p)
    return module, wrong, passed_on


if len(sys.argv) < 3:
    sys.exit(__doc__)
FHC, DIR = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
COMPILER, FLAGS, HEADER = settings()
# fhc calls this when it leaves a module to the compiler.
with open(DIR + "/cc", "w") as f:
    f.write(f'#!/bin/sh\n: > "$LOG"\nexec "{COMPILER}" "$@"\n')
os.chmod(DIR + "/cc", 0o755)
failed = False
for name, modules in [("cases.py", own_cases(DIR))] + ([("the lists", [m for l in sys.argv[3:] for m in listed(l)])] if len(sys.argv) > 3 else []):
    with ThreadPoolExecutor(4) as pool:
        results = list(pool.map(compare, enumerate(modules)))
    bad = [r for r in results if r[1]]
    for module, wrong, _ in bad[:SHOWN]:
        print(module)
        for what, x, y in wrong:
            print(f"  {what}\n    the compiler: {x}\n    fhc: {y}")
    print(f"{name}: {len(results) - len(bad)} of {len(results)} modules the same, {sum(r[2] for r in results)} of them left to the C compiler")
    failed = failed or bad
sys.exit(1 if failed else 0)
