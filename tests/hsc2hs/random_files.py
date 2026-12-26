"""Compares our hsc2hs with the original on random files: random_files.py OURS WORK [COUNT] [SEED]

COUNT files (300) are real ones with random changes, of which only the generated C program is compared, because most of them
aren't valid any more; a tenth as many are valid files with 150 random directives each, of which the module is compared.
Differences stay in WORK. The programs are found as in corpus.py.
"""
import os
import random
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

GHC = Path(os.environ.get("GHC_DIR", "/nix/store/149bdvyldc5jg3wb1d6klmljn9wwab4i-ghc-9.8.4"))
CC = os.environ.get("HSC_CC", "/nix/store/xpja3ad45p55aryvgng6g9grp8yivvsd-clang-wrapper-19.1.7/bin/cc")
CASES = Path(__file__).resolve().parent / "cases"
RESEARCH = Path(os.environ.get("W", "/tmp/fghc-research.sw3Ezt"))
BITS = [b"#", b"##", b"#{", b"}", b"{", b'"', b"'", b"\\", b"\\\n", b"\n", b"\n\n", b" ", b"\t", b"(", b")", b"[", b"]", b"--", b"---", b"-->", b"{-", b"-}", b"/*", b"*/", b"//", b"=", b",", b"#const ", b"#enum ", b"#let ", b"#def ",
        b"#define ", b"#if ", b"#else\n", b"#endif\n", b"#include ", b"{-# LINE 7 \"x\" #-}", b"{-# COLUMN 3 #-}", b"a'", b"'a'", b"'\\''", b"x", b"_", b"0", b"\xc3\xa9", b"\xe9", b"\xa0", b"\r", b"\x00", b"\x7f", b"#x", b"#const\n", b"@", b"$", b"|#", b"#|"]


def changed(rng, text):
    text = bytearray(text)
    for _ in range(rng.choice([1, 1, 2, 3, 6, 15])):
        at = rng.randrange(len(text) + 1)
        kind = rng.randrange(4)
        if kind == 0:
            del text[at:at + rng.choice([1, 1, 2, 5, 40])]
        elif kind == 1 and text:
            other = rng.randrange(len(text))
            text[at:at] = text[other:other + rng.choice([1, 4, 20, 100])]
        else:
            text[at:at] = rng.choice(BITS)
    return bytes(text)


def literal(rng):
    """A C string literal."""
    parts = ["a", "Z", "9", " ", "\\\"", "\\\\", "\\n", "\\t", "\\001", "\\377", "\\177", "\\0339", "\\x7", "'", "?", "\\?", "%", "é", "\\0", "~", "_", "{", "}", ")", "/*", "//"]
    return '"' + "".join(rng.choice(parts) for _ in range(rng.randrange(9))).replace("\\x7", "\\x7\"\"") + '"'


def number(rng):
    n = rng.choice([0, 1, 2, 7, 255, 256, 65535, 2**31 - 1, 2**31, 2**32 - 1, 2**32, 2**63 - 1, rng.randrange(2**63), rng.randrange(1000)])
    text = rng.choice([str(n), hex(n)]) + rng.choice(["", "", "u", "L", "UL", "ULL"] if n < 2**63 else ["ULL"])
    if rng.random() < 0.3: text = "-" + text if n < 2**63 else text
    if rng.random() < 0.3: text = f"({rng.choice(['char', 'short', 'unsigned char', 'unsigned short', 'int', 'unsigned', 'long', 'unsigned long', 'signed char', '_Bool', 'long long'])}) ({text})"
    if rng.random() < 0.2: text = f"({text}) {rng.choice(['+', '-', '|', '&', '^', '<', '==', '>='])} {rng.randrange(1, 90)}"
    return text


def directives(rng, count):
    out = ["module Random where", "#include <stddef.h>", "#include <errno.h>", "#include <stdint.h>"]
    kinds = ["char", "short", "int", "long", "double", "float", "void *", "int8_t", "uint16_t", "uint32_t", "uint64_t", "long double", "size_t"]
    structs = []
    for i in range(8):
        fields = [(rng.choice(kinds), f"f{k}", rng.choice(["", "", "", "[3]", "[17]"])) for k in range(rng.randrange(1, 9))]
        out.append(f"#def {rng.choice(['struct', 'struct'])} s{i} {{ {' '.join(f'{t} {n}{a};' for t, n, a in fields)} }}{rng.choice(['', ' __attribute__((packed))'])};")
        structs.append((f"struct s{i}", [n for _, n, _ in fields]))
    lets = []
    for i in range(12):
        flags = "".join(rng.sample("-0+ #", rng.choice([0, 0, 1, 2])))
        conv = rng.choice("diuoxXc")
        width = rng.choice(["", "", "3", "12", "*"])
        precision = rng.choice(["", "", ".0", ".5", ".*", "."])
        length = rng.choice(["", "l", "ll", "h", "hh", "j", "z", "t"]) if conv != "c" else rng.choice(["", "", "", "h"])
        if conv in "cd" and "#" in flags: flags = flags.replace("#", "")
        casts = {"": "int", "l": "long", "ll": "long long", "h": "int", "hh": "int", "j": "intmax_t", "z": "size_t", "t": "ptrdiff_t"}
        extra = "".join(f", {rng.randrange(-3, 9)}" for part in (width, precision) if "*" in part)
        out.append(f'#let num{i} x = "<%{flags}{width}{precision}{length}{conv}>%%"{extra}, ({casts[length]}) (x)')
        lets.append(f"num{i}")
    for i in range(4):
        width, precision = rng.choice(["", "7", "-9", "-", "05", "-06", "0", " 8", "+3"]), rng.choice(["", ".2", ".0", "."])
        out.append(f'#let str{i} x = "[%{width}{precision}s] %s", x, #x')
    for i in range(count):
        s, fields = rng.choice(structs)
        what = rng.randrange(14)
        d = [f"const {number(rng)}", f"const_str {literal(rng)}", f"size {s}", f"alignment {s}", f"offset {s}, {rng.choice(fields)}", f"peek {s}, {rng.choice(fields)}", f"poke {s}, {rng.choice(fields)}", f"ptr {s}, {rng.choice(fields)}",
             f"type {rng.choice([k for k in kinds if k != 'void *'])}", f"{rng.choice(lets)} {number(rng)}", f"{rng.choice(lets)} {number(rng)}", f"str{rng.randrange(4)} {literal(rng)}", f"enum T{i}, C{i}, {rng.choice(['EINTR', 'E2BIG, EDOM', 'x = 5', 'a_b = -7, ENOENT'])}", "const EINTR"][what]
        line = f"#{{{d}}}" if rng.random() < 0.6 and "{" not in d and "}" not in d else f"#{d}"
        out.append(f"{'' if d.startswith('enum') else f'x{i} = '}{line}" + rng.choice(["", " ", "  -- é \\ \" %d"] if line.startswith("#{") else [""]))
        if rng.random() < 0.1: out.append(rng.choice(["", "{- %s é -}", "\ty = \"\\t%\" ++ '\"' : []", "#if EINTR > 3\nyes = #const 3\n#else\nno\n#endif"]))
    return "\n".join(out).encode() + b"\n"


def main():
    ours, work = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
    count = int(sys.argv[3]) if len(sys.argv) > 3 else 300
    seed = int(sys.argv[4]) if len(sys.argv) > 4 else random.randrange(10**6)
    rng = random.Random(seed)
    shutil.rmtree(work, ignore_errors=True)
    work.mkdir(parents=True)
    real = [p.read_bytes() for p in sorted(CASES.glob("*/project/*.hsc")) + sorted((RESEARCH / "src/ghc/ghc-9.8.4/libraries").glob("*/**/*.hsc"))[:60]]
    real = [b for b in real if len(b) < 20000]
    jobs = [(f"R{i}", changed(rng, rng.choice(real)), "--no-compile") for i in range(count)] + [(f"V{i}", directives(rng, 150), "") for i in range(count // 10)]

    def compare(job):
        name, text, option = job
        results = []
        for who, program, more in [("original", GHC / "bin/hsc2hs-ghc-9.8.4", []), ("ours", ours, [f"--template={GHC}/lib/ghc-9.8.4/lib/template-hsc.h", "--cflag=--target=arm64-apple-darwin", "--cflag=-Qunused-arguments", "--lflag=--target=arm64-apple-darwin"])]:
            place = work / name / who
            place.mkdir(parents=True)
            (place / "T.hsc").write_bytes(text)
            r = subprocess.run([str(program), *more, f"--cc={CC}", f"--ld={CC}", *([option] if option else []), "T.hsc"], cwd=place, stdin=subprocess.DEVNULL, capture_output=True, timeout=60)
            files = {p.name: p.read_bytes() for p in place.iterdir() if p.suffix not in ("", ".o", ".rsp")}
            files = {n: re.sub(rb'^#include "/nix[^\n]*\n', b"", b) for n, b in files.items()}
            # The options before and after the file's own ones differ here.
            results.append((r.returncode, re.sub(rb"command was: .*", b"", re.sub(rb"hsc2hscall\d+", b"", r.stderr)), files))
        if results[0] == results[1] and "--keep" not in sys.argv: shutil.rmtree(work / name)
        return name, results

    wrong = refused = invalid = 0
    with ThreadPoolExecutor(4) as pool:
        for name, (a, b) in pool.map(compare, jobs):
            refused += a[0] != 0
            invalid += a[0] != 0 and name.startswith("V")
            if a == b: continue
            wrong += 1
            print(f"{name}: exit {a[0]} and {b[0]}; files that differ: {[n for n in sorted({*a[2], *b[2]}) if a[2].get(n) != b[2].get(n)]}")
            if a[1] != b[1]: print("   original:", a[1][:400], "\n   ours:    ", b[1][:400])
    print(f"{len(jobs) - wrong} of {len(jobs)} random files the same ({refused} refused, {invalid} of them meant to be valid), seed {seed}")
    sys.exit(wrong != 0)


main()
