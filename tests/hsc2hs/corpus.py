"""Compares our hsc2hs with the original on real .hsc files: corpus.py OURS WORK [--plainly] [NAME..]

The files are those below the folder that $W names: src/ghc/ghc-9.8.4 has GHC's source, src/ghc-testsuite its tests, hackage/NAME-VERSION/NAME-VERSION
unpacked packages, and project a project that was built, with its packages from git. Each file is converted by both programs with the options that
cabal would give, and output, messages, exit status and files left behind must be the same.
"""
import os
import re
import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

GHC = Path(os.environ.get("GHC_DIR", "/nix/store/149bdvyldc5jg3wb1d6klmljn9wwab4i-ghc-9.8.4"))
CC = os.environ.get("HSC_CC", "/nix/store/xpja3ad45p55aryvgng6g9grp8yivvsd-clang-wrapper-19.1.7/bin/cc")
RESEARCH = Path(os.environ["W"])
LIBRARIES = GHC / "lib/ghc-9.8.4/lib/aarch64-osx-ghc-9.8.4"
ORIGINAL = GHC / "bin/hsc2hs-ghc-9.8.4"
TEMPLATE = GHC / "lib/ghc-9.8.4/lib/template-hsc.h"
WRAPPER = ["--cflag=--target=arm64-apple-darwin", "--cflag=-Qunused-arguments", "--lflag=--target=arm64-apple-darwin",
           "--lflag=-Wl,-no_fixup_chains", "--lflag=-Wl,-no_warn_duplicate_libraries"]


def macros(work):
    """A header like cabal_macros.h."""
    path = work / "macros.h"
    names = "base bytestring containers directory filepath process time unix network Win32 text ghc_prim deepseq hashable rts".split()
    path.write_text("".join(f"#define MIN_VERSION_{n}(a,b,c) 1\n" for n in names))
    (work / "HsDirectoryConfig.h").write_text("".join(f"#define HAVE_{n} 1\n" for n in "UTIMENSAT FCNTL_H TIME_H SYS_STAT_H SYS_TYPES_H UNISTD_H LIMITS_H".split()))
    (work / "ffi.h").write_text("#include <ffi/ffi.h>\n")
    return path


def configured(work, source):
    """A copy of a package after ./configure."""
    to = work / source.name
    if not to.exists():
        shutil.copytree(source, to)
        subprocess.run(["sh", "./configure", "--build=aarch64-apple-darwin"], cwd=to, env={**os.environ, "CC": CC}, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)
    return to


def groups(work):
    """Files with the directory to run in and the directories with headers."""
    libraries = RESEARCH / "src/ghc/ghc-9.8.4/libraries"
    installed = sorted(LIBRARIES.glob("*/include"))
    rts = RESEARCH / "src/ghc/ghc-9.8.4/rts"
    for name in sorted(p.name for p in libraries.iterdir() if p.is_dir()):
        top = libraries / name
        files = sorted(top.rglob("*.hsc"))
        if files:
            yield name, top, files, [top / "include", top / "cbits", top, *installed, rts, rts / "include", work]
    hackage = RESEARCH / "hackage"
    for package in sorted(p for p in hackage.glob("*/*") if p.is_dir()):
        files = sorted(package.rglob("*.hsc"))
        if not files:
            continue
        if (package / "configure").exists():
            package = configured(work, package)
            files = sorted(package.rglob("*.hsc"))
        yield package.name, package, files, [package / "include", package / "cbits", package]
    tests = RESEARCH / "src/ghc-testsuite/ghc-9.8.4/testsuite/tests/hsc2hs"
    yield "testsuite", tests, sorted(tests.glob("*.hsc")), [tests]
    for package in sorted((RESEARCH / "project/dist-newstyle/src").glob("*/*/")):
        files = sorted(package.rglob("*.hsc"))
        if files:
            yield package.name, package, files, [package / "include", package / "cbits", package, package / "vendor/tree-sitter/lib/include"]


def run(program, args, cwd, out):
    """Exit status, messages and all files that a run leaves."""
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    start = time.perf_counter()
    r = subprocess.run([str(program), *args], cwd=cwd, stdin=subprocess.DEVNULL, capture_output=True)
    took = time.perf_counter() - start
    tidy = lambda b: re.sub(rb"hsc2hscall\d+-", b"hsc2hscallPID-", b).replace(str(out).encode(), b"@OUT@")
    files = {p.name: tidy(p.read_bytes()) if p.suffix not in (".o", "") else b"" for p in sorted(out.iterdir())}
    return (r.returncode, tidy(r.stdout), tidy(r.stderr), files), took


def main():
    ours, work = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
    extra = [a for a in sys.argv[3:] if a.startswith("--") and a != "--why" and not a.startswith("--both=")]
    both = [a[len("--both="):] for a in sys.argv[3:] if a.startswith("--both=")]
    only = [a for a in sys.argv[3:] if not a.startswith("--")]
    work.mkdir(parents=True, exist_ok=True)
    header = macros(work)
    jobs = [(name, top, f, dirs) for name, top, files, dirs in groups(work) for f in files if not only or name in only or f.stem in only]

    def compare(job):
        name, top, file, dirs = job
        place = work / "out" / name / str(file.relative_to(top)).replace("/", "_")
        args = [*both, f"--cc={CC}", f"--ld={CC}", "--cflag=-D__GLASGOW_HASKELL__=908", "--cflag=-Ddarwin_HOST_OS=1", "--cflag=-Daarch64_HOST_ARCH=1",
                "--cflag=-include", f"--cflag={header}", *[f"-I{d}" for d in dirs if d.exists()]]
        results = []
        for program, more in [(ORIGINAL, []), (ours, [f"--template={TEMPLATE}", *WRAPPER, f"-I{GHC}/include/include/", *extra])]:
            # The original's options from its wrapper script come first, but for the include directory, which comes last.
            before = [a for a in more if not a.startswith("-I") and a not in extra]
            after = [a for a in more if a.startswith("-I")]
            results.append(run(program, [*extra_of(program, extra), *before, *args, *after, "-o", str(place / f"{file.stem}.hs"), str(file)], top, place))
        return job, results

    def extra_of(program, extra):
        return extra if program == ours else []

    same = wrong = failed = 0
    slow = quick = 0.0
    times = []
    with ThreadPoolExecutor(4) as pool:
        for (name, top, file, _), ((a, ta), (b, tb)) in pool.map(compare, jobs):
            failed += a[0] != 0
            if a[0] and "--why" in sys.argv:
                print(f"{name}: {file.relative_to(top)}: {next((l for l in a[2].decode('utf-8', 'replace').splitlines() if 'error:' in l and l != 'error:'), a[2][:200])[-160:]}")
            slow += ta
            if a[0] == 0:
                times.append((tb, ta, name, file.name))
            quick += tb
            if a == b:
                same += 1
                continue
            wrong += 1
            print(f"-- {name}: {file.relative_to(top)}: exit {a[0]} and {b[0]}")
            for what, x, y in [("out", a[1], b[1]), ("err", a[2], b[2]), *[(n, a[3].get(n), b[3].get(n)) for n in sorted({*a[3], *b[3]})]]:
                if x != y:
                    show(what, x, y)
    times.sort()
    for tb, ta, name, file in times[-12:]:
        print(f"{name} {file}: {ta * 1000:.0f} ms and {tb * 1000:.0f} ms")
    print(f"{same} of {same + wrong} files the same ({failed} of them refused by both); original {slow:.1f} s, ours {quick:.1f} s")
    sys.exit(wrong != 0)


def show(what, x, y):
    if x is None or y is None:
        print(f"   {what}: only {'ours' if x is None else 'the original'} has it")
        return
    import difflib
    lines = list(difflib.unified_diff(x.decode("utf-8", "replace").split("\n"), y.decode("utf-8", "replace").split("\n"), lineterm="", n=1))[2:]
    print(f"   {what}:")
    for line in lines[:14]:
        print("      " + line[:240])


main()
