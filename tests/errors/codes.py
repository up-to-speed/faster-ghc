#!/usr/bin/env python3
"""Writes the tables of docs/errors.md: which codes GHC 9.8.4 has, which of the tests here show them, and which of them fhc leaves to GHC.

    codes.py            writes the tables
    codes.py --check    fails if the page isn't up to date, or if a code that GHC can print has no test
    codes.py --missing  names the codes without a test
    codes.py --source CODES_HS   compares codes.txt with compiler/GHC/Types/Error/Codes.hs of GHC's source

What a test shows is in GHC's answer beside it (NAME.txt). known.txt names the tests where fhc doesn't have GHC's words; run.py checks that this list is right, so run it first.
"""
import os, re, sys

HERE = os.path.dirname(os.path.realpath(__file__))
PAGE = os.path.dirname(os.path.dirname(HERE)) + "/docs/errors.md"
BEGIN, END = "<!-- written by tests/errors/codes.py -->", "<!-- end -->"

def codes():
    """[(group, code, GHC's name for it, why GHC can't print it or None)]"""
    out, group = [], ""
    for line in open(HERE + "/codes.txt"):
        line = line.rstrip("\n")
        if line.startswith("## "): group = line[3:]
        elif line and not line.startswith("#"):
            left, _, why = line.partition(" | ")
            code, name = left.split()
            out.append((group, code, name, why or None))
    return out

def shown():
    """{code: [test, ..]}, and all tests"""
    out, tests = {}, []
    for d, dirs, names in os.walk(HERE):
        dirs[:] = sorted(x for x in dirs if x not in ("with", "__pycache__"))
        for f in sorted(names):
            base = os.path.join(d, os.path.splitext(f)[0])
            if not f.endswith((".hs", ".hs-boot", ".case")) or not os.path.exists(base + ".txt"): continue
            name = os.path.relpath(base, HERE)
            tests.append(name)
            for c in set(re.findall(r"\[GHC-(\d{5})\]", open(base + ".txt", encoding="utf-8").read())): out.setdefault(c, []).append(name)
    return out, tests

def known():
    """{test: (kind, why)} of known.txt for macOS, where the kind is "ghc" or "wrong" """
    out = {}
    for line in open(HERE + "/known.txt", encoding="utf-8"):
        if line.strip() and not line.startswith("#"):
            name, kind, why = line.rstrip("\n").split(None, 2)
            name, _, system = name.partition("@")
            if system in ("", "macos"): out[name] = (kind[:-1], why)
    return out

def row(cells): return "| " + " | ".join(str(c).replace("|", "\\|") for c in cells) + " |\n"

def table(head, rows): return row(head) + "|" + "---|" * len(head) + "\n" + "".join(row(r) for r in rows)

def tables():
    all_codes, (tests_of, tests), others = codes(), shown(), known()
    # The tests that show only one code tell more than those that show many.
    codes_of = {t: sorted(c for c, names in tests_of.items() if t in names) for t in tests}
    some = lambda names: ", ".join(names[:2]) + (", +%d" % (len(names) - 2) if len(names) > 2 else "")
    def state(code):
        kinds = [others[n][0] if n in others else "ours" for n in tests_of.get(code, [])]
        return "none" if not kinds else "wrong" if "wrong" in kinds else kinds[0] if len(set(kinds)) == 1 else "both"
    columns = ["ours", "both", "ghc", "wrong"]
    groups = list(dict.fromkeys(c[0] for c in all_codes))
    rows = []
    for g in groups + [None]:
        mine = [c for c in all_codes if g is None or c[0] == g]
        printable = [c[1] for c in mine if not c[3]]
        rows.append([g or "**All**", len(mine), len(printable)] + [sum(state(c) == s for c in printable) or "" for s in columns])
    text = table(["Who reports it", "Codes", "9.8.4 can print", "GHC's words", "GHC's words, but not in every test", "Left to GHC", "Other words"], rows)
    number = lambda kind: sum(others[t][0] == kind for t in tests if t in others)
    text += "\n%d modules and builds show them: fhc has GHC's words in %d, leaves %d to GHC, and says something else in %d.\n" % (
        len(tests), len(tests) - number("ghc") - number("wrong"), number("ghc"), number("wrong"))
    for kind, title in ("wrong", "Other words than GHC's"), ("ghc", "Left to GHC"):
        reasons = {}
        for t in sorted(others):
            if others[t][0] == kind: reasons.setdefault(others[t][1], []).append(t)
        if reasons: text += "\n## %s\n\n" % title + table(["Why", "Codes", "Tests"],
            [[why, ", ".join(sorted({c for t in ts for c in codes_of[t]})) or "–", some(ts)] for why, ts in sorted(reasons.items(), key=lambda x: (-len(x[1]), x[0]))])
    never = {}
    for _, code, name, why in all_codes:
        if why: never.setdefault(why, []).append("%s %s" % (code, name))
    text += "\n## Codes that GHC 9.8.4 doesn't print\n\n" + table(["Why", "Codes"], [[why, ", ".join(cs)] for why, cs in sorted(never.items(), key=lambda x: (-len(x[1]), x[0]))])
    text += "\n## All codes\n\nThe tests are in `tests/errors`.\n"
    words = {"ours": "GHC's words", "both": "GHC's words, one test left to GHC", "ghc": "left to GHC", "wrong": "other words in one test", "none": "**no test**"}
    for g in groups:
        text += "\n### %s\n\n" % g + table(["Code", "GHC's name", "Tests", "fhc"],
            [[code, name, some(sorted(tests_of.get(code, []), key=lambda t: (len(codes_of[t]), t))), "–" if why else words[state(code)]] for h, code, name, why in all_codes if h == g])
    return text, [c for c in all_codes if not c[3] and state(c[1]) == "none"], [c for c in all_codes if c[3] and state(c[1]) != "none"]

def main():
    args = sys.argv[1:]
    if args[:1] == ["--source"]:
        text = open(args[1], encoding="utf-8").read()
        text = text[text.index("type family GhcDiagnosticCode"):]
        real = [(m[2].zfill(5), m[1]) for m in re.finditer(r'^ *GhcDiagnosticCode +"([^"]+)" += +(\d+)', text, re.M)]
        ours = [(c, n) for _, c, n, _ in codes()]
        for x in sorted(set(real) ^ set(ours)): print("only in " + ("codes.txt" if x in ours else args[1]) + ":", *x)
        print(len(real), "codes in the source,", len(ours), "here")
        sys.exit(set(real) != set(ours))
    text, missing, wrong = tables()
    for _, code, name, why in wrong: print("%s %s is shown by a test, but codes.txt says: %s" % (code, name, why))
    if args[:1] == ["--missing"]:
        for g, code, name, _ in missing: print(code, name)
        return
    page = open(PAGE, encoding="utf-8").read()
    new = page[:page.index(BEGIN) + len(BEGIN)] + "\n" + text + page[page.index(END):]
    if args[:1] == ["--check"]:
        if new != page: print("docs/errors.md isn't up to date: run tests/errors/codes.py")
        for _, code, name, _ in missing: print("no test shows", code, name)
        sys.exit(bool(new != page or missing or wrong))
    if args: sys.exit(__doc__)
    open(PAGE, "w", encoding="utf-8").write(new)
    print("docs/errors.md is written; %d codes have no test" % len(missing))

main()
