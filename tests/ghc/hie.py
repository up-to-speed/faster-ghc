"""Shows what `.hie` files say, as text.

    hie.py FILE                             the whole file
    hie.py [--loose] [--shown N] ONE TWO    the first N lines in which two files differ

The format is that of GHC 9.8.4 (GHC.Iface.Ext.Binary, GHC.Iface.Ext.Types).
Types are shown by their numbers, as in the file.

--loose leaves out what depends on the order in which GHC came across names from other modules: the order of names and types at one place, and the numbers of types.
`ghc --make` and `ghc -c` differ in this.
"""

import difflib
import hashlib
import sys

IMPORT_KINDS = ["Import", "ImportAs", "ImportHiding", "Export"]
DECLARATIONS = ["FamDec", "SynDec", "DataDec", "ConDec", "PatSynDec", "ClassDec", "InstDec"]
FIELDS = ["RecFieldDecl", "RecFieldAssign", "RecFieldMatch", "RecFieldOcc"]
# Constructors have a mark: a type can have the same name.
MARKS = ["", "'", "", ""]


class Reader:
    def __init__(self, data):
        self.data, self.at = data, 0

    def byte(self):
        self.at += 1
        return self.data[self.at - 1]

    def fixed32(self):
        self.at += 4
        return int.from_bytes(self.data[self.at - 4 : self.at], "big")

    def word(self):
        x = shift = 0
        while True:
            b = self.byte()
            x |= (b & 0x7F) << shift
            shift += 7
            if b < 0x80:
                return x

    def int(self):
        x = shift = 0
        while True:
            b = self.byte()
            x |= (b & 0x7F) << shift
            shift += 7
            if b < 0x80:
                return x - (1 << shift) if b & 0x40 else x

    def text(self):
        n = self.int()
        self.at += n
        return self.data[self.at - n : self.at]

    def list(self, item):
        return [item() for _ in range(self.int())]

    def maybe(self, item):
        return item() if self.byte() else None


def read(path):
    with open(path, "rb") as file:
        return file.read()


class Hie(Reader):
    def __init__(self, data, loose=False):
        super().__init__(data)
        self.loose = loose
        # What to call each type
        self.types = []
        self.at = self.data.index(b"\n", self.data.index(b"\n") + 1) + 1
        self.head = self.data[: self.at].decode()
        words, names = self.fixed32(), self.fixed32()
        start = self.at
        self.at = words
        self.words = [w.decode("utf-8", "replace") for w in self.list(self.text)]
        self.at = names
        self.names = self.list(self.name_entry)
        self.at = start
        self.lines = []

    def fs(self):
        return self.words[self.word()]

    def occ(self):
        space = self.byte()
        if space == 4:
            con = self.fs()
            return f"{self.fs()}({con})"
        return MARKS[space] + self.fs()

    def module(self):
        self.byte()
        unit = self.fs()
        return f"{unit}:{self.fs()}"

    def place(self):
        file = self.fs()
        line, col, end_line, end_col = (self.int() for _ in range(4))
        return f"{file}:{line}:{col}-{end_line}:{end_col}"

    def any_place(self):
        if self.byte() == 0:
            return self.place()
        reason = self.byte()
        return f"<{self.fs()}>" if reason == 4 else f"<unhelpful {reason}>"

    def name_entry(self):
        kind = self.byte()
        if kind == 2:
            tag = chr(self.word())
            return f"known {tag}{self.word()}"
        module = self.module() + "." if kind == 0 else ""
        occ = self.occ()
        return f"{module}{occ}@{self.any_place()}"

    def name(self):
        n = self.word()
        return self.names[n]

    def type_(self):
        n = self.int()
        return self.types[n] if self.loose else n

    def args(self):
        return " ".join(("" if shown else "@") + str(t) for shown, t in self.list(lambda: (self.byte(), self.type_())))

    def type(self):
        kind = self.byte()
        if kind == 0:
            return "var " + self.name()
        if kind == 1:
            return f"app {self.type_()} {self.args()}"
        if kind == 2:
            con = self.name()
            return f"con {con} {self.con_sort()} {self.args()}"
        if kind == 3:
            name, kind_, flag, body = self.name(), self.type_(), self.byte(), self.type_()
            return f"forall {name} :: {kind_}, {['required', 'specified', 'inferred'][flag]}. {body}"
        if kind == 4:
            return "fun mult {} from {} to {}".format(*(self.type_() for _ in range(3)))
        if kind == 5:
            return "qualified {} => {}".format(*(self.type_() for _ in range(2)))
        if kind == 6:
            sort = self.byte()
            if sort == 1:
                return f"number {self.integer()}"
            return f"string {self.fs()!r}" if sort == 2 else f"char {chr(self.word())!r}"
        return f"cast {self.type_()}" if kind == 7 else "coercion"

    def type_line(self):
        line = self.type()
        self.types.append(hashlib.sha256(line.encode()).hexdigest()[:12])
        return line

    def set(self, items):
        """What GHC keeps in the order of its uniques"""
        return sorted(items) if self.loose else items

    def con_sort(self):
        """`IfaceTyConInfo`"""
        promoted = "promoted " if self.byte() else ""
        sort = self.byte()
        if sort in (0, 3):
            return promoted + ["normal", "", "", "equality"][sort]
        n = self.int()
        return promoted + (f"tuple {n} {self.byte()}" if sort == 1 else f"sum {n}")

    def integer(self):
        sort = self.byte()
        if sort == 0:
            return self.int()
        value = int.from_bytes(bytes(self.list(self.byte)), "little")
        return -value if sort == 1 else value

    def scope(self):
        kind = self.byte()
        return "nowhere" if kind == 0 else "module" if kind == 2 else self.place()

    def use(self):
        kind = self.byte()
        if kind == 1:
            return IMPORT_KINDS[self.byte()]
        if kind == 3:
            how = "InstanceBind" if self.byte() else "RegularBind"
            scope = self.scope()
            return f"ValBind {how} in {scope}, {self.maybe(self.place)}"
        if kind == 4:
            one, two = self.scope(), self.scope()
            return f"PatternBind in {one}, after {two}, {self.maybe(self.place)}"
        if kind == 5:
            return f"ClassTyDecl {self.maybe(self.place)}"
        if kind == 6:
            return f"Decl {DECLARATIONS[self.byte()]} {self.maybe(self.place)}"
        if kind == 7:
            scope = self.scope()
            if self.byte() == 0:
                return f"TyVarBind in {scope}, {self.list(self.scope)}"
            names = self.list(self.name)
            return f"TyVarBind in {scope}, UNRESOLVED {names} {self.maybe(self.place)}"
        if kind == 8:
            return f"{FIELDS[self.byte()]} {self.maybe(self.place)}"
        if kind == 10:
            source = self.byte()
            what = ["pattern", "signature", "wrapper", "implicit", "instance", "let"][source]
            if source == 4:
                what += " superclass" if self.byte() else ""
                what += " of " + self.name()
            if source == 5:
                what += " " + str(self.set(self.list(self.name)))
            scope = self.scope()
            return f"EvidenceVarBind {what} in {scope}, {self.maybe(self.place)}"
        return {0: "Use", 2: "TyDecl", 9: "MatchBind", 11: "EvidenceVarUse"}[kind]

    def node(self, depth):
        at, say = len(self.lines), self.lines.append
        say(None)
        indent = "  " * depth
        for origin in range(self.int()):
            made = "made " if self.byte() else ""
            notes = self.list(lambda: self.fs() + "/" + self.fs())
            types = self.set(self.list(self.type_))
            say(f"{indent}| {made}{', '.join(notes)} :: {types}")
            for lines in self.set(self.list(lambda: self.identifier(indent))):
                self.lines += lines
        self.lines[at] = f"{indent}{self.place()}"
        for _ in range(self.int()):
            self.node(depth + 1)

    def identifier(self, indent):
        what = self.name() if self.byte() else "module " + self.fs()
        type_ = self.maybe(self.type_)
        return [f"{indent}|   {what} :: {type_}"] + self.set([f"{indent}|       {use}" for use in self.list(self.use)])

    def avail(self):
        if self.byte() == 0:
            return self.name()
        name = self.name()
        return f"{name} {self.list(self.name)}"

    def text_lines(self):
        """The whole file as lines"""
        say = self.lines.append
        say(self.head.replace("\n", " "))
        say("source " + "".join(chr(c) for c in self.list(self.word)))
        say("module " + self.module())
        low = self.int()
        high = self.int()
        types = self.list(self.type_line)
        if not self.loose:
            say(f"types {low}..{high}")
            for i, line in enumerate(types):
                say(f"type {i}: {line}")
        for _ in range(self.int()):
            say("file " + self.fs())
            self.node(1)
        for line in self.list(self.avail):
            say("export " + line)
        text = self.text()
        say(f"source text: {len(text)} bytes")
        if self.loose:
            return self.lines
        for i, name in enumerate(self.names):
            say(f"name {i}: {name}")
        for i, word in enumerate(self.words):
            say(f"word {i}: {word!r}")
        return self.lines


def main(words):
    shown, loose = 40, words[:1] == ["--loose"]
    words = words[loose:]
    if words[:1] == ["--shown"]:
        shown, words = int(words[1]), words[2:]
    if len(words) == 1:
        print("\n".join(Hie(read(words[0]), loose).text_lines()))
        return 0
    if len(words) != 2:
        sys.exit(__doc__)
    one, two = (Hie(read(path), loose).text_lines() for path in words)
    lines = list(difflib.unified_diff(one, two, *words, lineterm="", n=2))
    print("\n".join(line[:300] for line in lines[:shown]))
    return 1 if lines else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
