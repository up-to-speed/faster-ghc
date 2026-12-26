#!/usr/bin/env python3
"""Compares fhc's preprocessor with the C compiler GHC uses for CPP, over many files.

  cpp.py clang LIST DIR    run the C compiler over the CPP files of LIST (see parse.py list)
  cpp.py ours LIST DIR     run ours over them
  cpp.py diff DIR [-n N]   compare the text on every line, and what each reports

Environment: GHC (default: ghc on PATH) names the C compiler and its flags.
"""
import ast, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

JOBS = 8


def uses_cpp(line):
    if "-XCPP" in line or "-cpp" in line.split("\t"):
        return True
    head = open(line.split("\t")[0], "rb").read(20000)
    return re.search(rb"\{-#\s*LANGUAGE[^#]*\bCPP\b|\{-#\s*OPTIONS(_GHC)?[^#]*-cpp\b", head, re.I) is not None


def parts(list_file, out):
    lines = [l for l in open(list_file).read().splitlines() if uses_cpp(l)]
    names = []
    for i in range(JOBS):
        open(f"{out}/list.{i}", "w").write("".join(l + "\n" for l in lines[i::JOBS]))
        names.append(f"{out}/list.{i}")
    return names


def clang(list_file, out):
    ghc = os.environ.get("GHC", "ghc")
    info = dict(ast.literal_eval(subprocess.check_output([ghc, "--info"], text=True).strip()))
    libdir = subprocess.check_output([ghc, "--print-libdir"], text=True).strip()
    header = next(os.path.join(d, "ghcversion.h") for d, _, fs in os.walk(libdir) if "ghcversion.h" in fs)
    base = [info["Haskell CPP command"]] + info["Haskell CPP flags"].split() + ["-ferror-limit=0", "-include", header]
    base += "-Ddarwin_BUILD_OS -Daarch64_BUILD_ARCH -Ddarwin_HOST_OS -Daarch64_HOST_ARCH -D__GLASGOW_HASKELL_TH__".split()
    base += "-U__PIC__ -D__PIC__ -D__FMA__ -D__IO_MANAGER_MIO__=1".split()

    def one(line):
        path, *flags = line.split("\t")
        flags = [f[5:] if f.startswith("-optP") else f for f in flags if f.startswith(("-optP", "-D", "-U", "-I"))]
        r = subprocess.run(base + flags + ["-x", "assembler-with-cpp", path], capture_output=True)
        problems = [b"PROBLEM " + l for l in r.stderr.split(b"\n") if re.search(rb": (fatal error|error|warning): ", l)]
        return b"FILE " + path.encode() + b"\n" + b"".join(p + b"\n" for p in problems) + r.stdout + b"\n"

    for i, part in enumerate(parts(list_file, out)):
        with ThreadPoolExecutor(12) as pool:
            open(f"{out}/clang.{i}", "wb").write(b"".join(pool.map(one, open(part).read().splitlines())))


def ours(list_file, out):
    exe = f"{os.path.dirname(os.path.abspath(out))}/cppdump"
    subprocess.check_call(["blood", "build", "fhc.cppdump.main", "-o", exe], stdout=subprocess.DEVNULL)
    procs = [subprocess.Popen([exe, f"{out}/ours.{i}", part]) for i, part in enumerate(parts(list_file, out))]
    if any([p.wait() for p in procs]):
        sys.exit("a part failed")


def read(out, who):
    files = {}
    for i in range(JOBS):
        text = open(f"{out}/{who}.{i}", encoding="utf-8", errors="surrogateescape", newline="\n").read()
        for chunk in ("\n" + text).split("\nFILE ")[1:]:
            path, _, body = chunk.partition("\n")
            files[path] = body.split("\n")
    return files


def lines(body, path):
    """Problems, and the text that stands on each line of each file."""
    problems, text = [], []
    file, n = path, 1
    for l in body:
        if l.startswith("PROBLEM "):
            problems.append(l[8:].replace("fatal error", "error"))
            continue
        m = re.match(r'# (\d+) "((?:[^"\\]|\\.)*)"(?: \d)*$', l)
        if m:
            file, n = os.path.normpath(m[2]), int(m[1])
            continue
        if l.strip() and not re.match(r"#(pragma|ident)\b", l):
            text.append((file, n, l))
        n += 1
    return problems, text


def first(xs, ys):
    """The first place where two lists differ."""
    i = next((k for k, (x, y) in enumerate(zip(xs, ys)) if x != y), min(len(xs), len(ys)))
    return [z[i] if i < len(z) else "(end)" for z in (xs, ys)]


def diff(out, show):
    a, b = read(out, "clang"), read(out, "ours")
    same = bad_text = bad_problems = 0
    for path in a:
        path_ = os.path.normpath(path)
        pa, ta = lines(a[path], path_)
        pb, tb = lines(b.get(path, []), path_)
        ea, eb = [[p for p in ps if ": error: " in p] for ps in (pa, pb)]
        if ea == eb and ta == tb:
            same += 1
            continue
        if ea != eb:
            bad_problems += 1
        else:
            bad_text += 1
        if show > 0:
            show -= 1
            x, y = first(ea, eb) if ea != eb else first(ta, tb)
            print(f"{path}\n  clang: {x}\n  ours : {y}")
    print(f"{len(a)} files, {same} the same, {bad_text} with other text, {bad_problems} with other errors")


def main():
    a = sys.argv[1:]
    if not a or a[0] not in ("clang", "ours", "diff"):
        sys.exit(__doc__)
    if a[0] == "diff":
        return diff(a[1], int(a[a.index("-n") + 1]) if "-n" in a else 10)
    os.makedirs(a[2], exist_ok=True)
    (clang if a[0] == "clang" else ours)(a[1], a[2])


main()
