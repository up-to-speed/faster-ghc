"""Tells which differences between declarations as a file has them and as we write them come from reading alone.

GHC simplifies some types when it reads them (`TYPE (BoxedRep Lifted)` becomes `Type`), and drops an empty case around something that already has the
right type. We do the same, so such a declaration can't come out as it was. Usage: normal.py OUTPUT..., where OUTPUT is what `hi decls` printed with
large limits. Fails if there are differences of another kind, and shows the first six.
"""
import re
import sys


def ty_con(name, promoted, args):
    return "(IfaceTyConApp (IfaceTyCon %s %s IfaceNormalTyCon) %s)" % (name, "IsPromoted" if promoted else "NotPromoted", args)


def arg(ty, flag="Required"):
    return "(IA_Arg %s %s IA_Nil)" % (ty, flag)


def types(name):
    return ty_con("ghc-prim:GHC.Types#" + name, False, "IA_Nil")


def con(name, args="IA_Nil"):
    return ty_con("ghc-prim:GHC.Types^" + name, True, args)


def kind(name, rep):
    return ty_con("ghc-prim:GHC.Prim#" + name, False, arg(types(rep)))


# In this order: later ones look for what earlier ones made.
SIMPLER = [
    (con("BoxedRep", arg(con("Lifted"))), types("LiftedRep")),
    (con("BoxedRep", arg(con("Unlifted"))), types("UnliftedRep")),
    (con("TupleRep", arg(con("[]", arg(types("RuntimeRep"), "Specified")))), types("ZeroBitRep")),
    (kind("TYPE", "LiftedRep"), types("Type")),
    (kind("TYPE", "UnliftedRep"), types("UnliftedType")),
    (kind("TYPE", "ZeroBitRep"), types("ZeroBitType")),
    (kind("CONSTRAINT", "LiftedRep"), types("Constraint")),
]


def end_of(text, at):
    """The end of the parenthesis that starts at `at`."""
    depth, quoted = 0, False
    while True:
        c = text[at]
        if c == '"':
            quoted = not quoted
        elif not quoted and c in "([":
            depth += 1
        elif not quoted and c in ")]":
            depth -= 1
            if depth == 0:
                return at + 1
        at += 1


def simplify(text, drop_cases):
    for old, new in SIMPLER:
        text = text.replace(old, new)
    case = "(IfaceECase "
    at = text.find(case) if drop_cases else -1
    while at >= 0:
        inner = at + len(case)
        text = text[:at] + text[inner:end_of(text, inner)] + text[end_of(text, at):]
        at = text.find(case, at)
    return text


def main():
    reading = other = 0
    for path in sys.argv[1:]:
        text = open(path, errors="replace").read()
        for m in re.finditer(r"^  ([^\s(][^\n]*)\n    file: (.*?)\n    here: (.*?)\n(?=  [^\s(]|==|\d+ files)", text, re.S | re.M):
            name, theirs, ours = m.groups()
            if any(simplify(theirs, cases) == simplify(ours, cases) for cases in (False, True)):
                reading += 1
                continue
            other += 1
            if other <= 6:
                a, b = simplify(theirs, True), simplify(ours, True)
                at = next((i for i in range(min(len(a), len(b))) if a[i] != b[i]), min(len(a), len(b)))
                print(name[:100], "\n  file:", a[max(0, at - 150):at + 250], "\n  here:", b[max(0, at - 150):at + 250])
    print(reading, "different because of reading,", other, "for another reason")
    sys.exit(other > 0)


main()
