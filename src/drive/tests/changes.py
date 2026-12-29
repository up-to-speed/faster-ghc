"""Random edits to a generated project. After each of them, a build that continues from the last one must give what a build from nothing gives.

    changes.py [--seed N] [--steps N] [--modules N] [--share | --new | --ghc] [--keep DIR] [--every N] [--write DIR]

The project has three packages. The highest one sees the modules of the lowest one directly, through the one between them, or under other names. A fourth has a program that makes the
text of some modules. The modules use each other's functions, types, classes, instances, type families, operators, patterns and splices, so a change in one of
them reaches others in many ways, often without a change in their text. Files also appear where others were found before: a module in a folder that is searched earlier, or without marks
beside a literate one, and a header in front of another. Compared are the exit status, every interface and object file, and the warnings.
Needs what run.sh needs. --share lets the builds that continue use shared modules. --new makes a new folder for each of them, as a new worktree is one: they only have the shared modules to continue from.
--ghc has GHC compile, as in projects with another GHC than 9.8.4, and makes no edits after which GHC itself leaves modules alone that it shouldn't (docs/using.md).
--every N compares with a build from nothing only after each Nth edit. What differs is kept in DIR (default: out/changes) with the project before
and after the edit. --write DIR only writes the project that a seed starts with.
"""
import argparse, bisect, copy, os, random, re, shutil, struct, subprocess, sys, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.realpath(__file__)))))
PACKAGES = ["low", "mid", "top"]
WAYS = ["direct", "passed", "others passed", "mixin"]
BASE = '''{-# LANGUAGE TemplateHaskell #-}
module Low.Base where
import Language.Haskell.TH
import Language.Haskell.TH.Syntax (addDependentFile)

class Conv a where conv :: a -> Int
instance Conv Int where conv = id
instance Conv Integer where conv = fromIntegral
instance Conv Bool where conv b = if b then 1 else 2
instance Conv a => Conv [a] where conv = sum . map conv
instance Conv a => Conv (Maybe a) where conv = maybe 7 conv
instance (Conv a, Conv b) => Conv (a, b) where conv (a, b) = conv a * 3 + conv b

number :: Int -> Q Exp
number = litE . integerL . fromIntegral

-- | How long the description of a declaration is
sizeOf :: Name -> Q Exp
sizeOf n = reify n >>= number . length . show

-- | Whether a type is an instance of a class
hasInst :: Name -> Name -> Q Exp
hasInst c t = isInstance c [ConT t] >>= \\b -> number (if b then 1 else 0)

-- | An instance made from the declaration of a type, as a value's constructor and the number of its fields
makeConv :: Name -> Q [Dec]
makeConv t = do
  cs <- constructors <$> reify t
  pure [InstanceD Nothing [] (AppT (ConT ''Conv) (ConT t)) [FunD 'conv [Clause [RecP c []] (NormalB (LitE (IntegerL (k + 10 * fromIntegral n)))) [] | ((c, n), k) <- zip cs [1 ..]]]]

-- | A type with as many constructors as another one, and a function to it
makeTwin :: String -> Name -> Q [Dec]
makeTwin new t = do
  cs <- constructors <$> reify t
  x <- newName "x"
  let twin c = mkName (new ++ nameBase c)
  pure [ DataD [] (mkName new) [] Nothing [NormalC (twin c) [] | (c, _) <- cs] [DerivClause Nothing [ConT ''Show]]
       , SigD (mkName ("to" ++ new)) (AppT (AppT ArrowT (ConT t)) (ConT (mkName new)))
       , FunD (mkName ("to" ++ new)) [Clause [VarP x] (NormalB (CaseE (VarE x) [Match (RecP c []) (NormalB (ConE (twin c))) [] | (c, _) <- cs])) []] ]

constructors :: Info -> [(Name, Int)]
constructors i = case i of
  TyConI (DataD _ _ _ _ cs _) -> map one cs
  TyConI (NewtypeD _ _ _ _ c _) -> [one c]
  _ -> []
  where one c = case c of { NormalC n fs -> (n, length fs); RecC n fs -> (n, length fs); _ -> error "another kind of constructor" }

fileLen :: FilePath -> Q Exp
fileLen p = addDependentFile p >> runIO (readFile p) >>= number . length
'''
# Types that `conv` takes, with a value for the number x
TYPES = {"Int": "x", "Integer": "fromIntegral x", "Bool": "(x > 2)", "[Int]": "[x, 2]", "Maybe Int": "Just x", "(Int, Bool)": "(x, x > 3)"}
SYMBOLS = "!#%&*+/<>?^|~"


def fixity(r):
    """Operators of one precedence get one associativity: an expression may hold any two of them."""
    level = r.randint(4, 8)
    return ("infixl", "infixr")[level % 2], level


class Ent:
    def __init__(self, id, kind, name, mod, **a): self.id, self.kind, self.name, self.mod, self.dead, self.a = id, kind, name, mod, False, a


class Module:
    def __init__(self, name, pkg):
        self.name, self.pkg, self.imports, self.hides, self.passes, self.hidden = name, pkg, {}, {}, set(), set()
        self.ents, self.listed, self.comments, self.th, self.bad, self.gone, self.warned = [], False, 0, False, None, False, None
        # Whether only its own package may import it, and whether it uses a package that isn't the project's
        self.inner, self.maps = False, False
        # Whether its file is literate, and where another file of it is that takes the place of this one
        self.literate, self.front = False, None


class Project:
    """What the project is made of. Everything random comes from `rnd`."""

    def __init__(self, rnd, count, left_out=()):
        # The kinds of edits that it doesn't make
        self.left_out = left_out
        self.rnd, self.mods, self.ents, self.next = rnd, [], {}, 1
        # Those named h are for CPP, the others for C code. Any of them can be found in front of the usual place.
        self.headers, self.files, self.options = {"h1": 3, "h2": 5, "c1": 4, "c2": 9}, {1: "one", 2: "two words"}, {p: [] for p in PACKAGES}
        self.fronts = {}
        # The module whose file has been deleted while others still import it, and whether the package still lists it
        self.lost, self.listed_still = None, False
        # How the package `top` gets the modules of `low`: it depends on it, `mid` passes them on (under their names, or others), or a mixin gives them other names
        self.way = rnd.choice(WAYS)
        # What the descriptions of the packages say: versions, a number for CPP with and without the flag `big`, whether that is on, and an extension
        self.versions, self.sizes = {p: 1 for p in PACKAGES}, {p: [1, 100] for p in PACKAGES}
        self.big, self.extension = {p: False for p in PACKAGES}, {p: None for p in PACKAGES}
        self.tool = 1
        # Options that `cabal.project` has for a package
        self.above = {p: [] for p in PACKAGES}
        for _ in range(count): self.new_module()

    # -- What there is

    def seen(self, j, pkg):
        """What modules of a package call module j; -1 is `Low.Base`."""
        name = self.mods[j].name if j >= 0 else "Low.Base"
        return "Under." + name if pkg == 2 and (j < 0 or self.mods[j].pkg == 0) and self.way in ("others passed", "mixin") else name

    def direct(self, pkg):
        """The packages of the project that a package names in `build-depends`."""
        return PACKAGES[:pkg] if pkg < 2 or self.way in ("direct", "mixin") else ["mid"]

    def alive(self, kind=None, mod=None): return [e for e in self.ents.values() if not e.dead and (kind is None or e.kind == kind) and (mod is None or e.mod == mod)]
    def explicit(self, i): m = self.mods[i]; return m.listed or bool(m.passes) or bool(m.hidden)
    def exported(self, e): return not e.dead and not self.mods[e.mod].gone and (not self.explicit(e.mod) or e.id not in self.mods[e.mod].hidden)
    def shows(self, j, e): return e.mod == j and self.exported(e) or any(self.shows(k, e) for k in self.mods[j].passes)

    def provider(self, i, e):
        """The import through which module i has e; i itself for its own."""
        if e.mod == i: return i
        for j in sorted(self.mods[i].imports):
            if not self.mods[j].gone and self.shows(j, e) and not (self.mods[i].imports[j] == "hide" and e.id in self.mods[i].hides.get(j, ())): return j
        return None

    def sees(self, i, e): return not e.dead and self.provider(i, e) is not None

    def has_field(self, e):
        """Whether the first constructor is a record whose first field `conv` takes."""
        return e.a["record"] and bool(e.a["cons"][0][1]) and isinstance(e.a["cons"][0][1][0][0], str)

    def below(self, i):
        out, todo = set(), [i]
        while todo:
            for j in self.mods[todo.pop()].imports:
                if j not in out and not self.mods[j].gone: out.add(j); todo.append(j)
        return out | {i}

    def pick(self, i, kind, ok=lambda e: True):
        found = [e for e in self.alive(kind) if self.sees(i, e) and ok(e)]
        return self.rnd.choice(found) if found else None

    def instance(self, i, c, t):
        near = self.below(i)
        return next((e for e in self.alive("inst") if e.a["cls"] == c and e.a["typ"] == t and e.mod in near), None)

    # -- New things

    def new_module(self):
        r, i = self.rnd, len(self.mods)
        pkg = min(2, i * 3 // 14) if i < 14 else r.choice([0, 1, 2])
        m = Module(f"{PACKAGES[pkg].capitalize()}.M{i}", pkg)
        self.mods.append(m)
        under = [j for j in range(i) if self.mods[j].pkg <= pkg and not self.mods[j].gone]
        for j in r.sample(under, min(len(under), r.choice([1, 2, 2, 3, 4]))): m.imports[j] = r.choice(["open", "open", "open", "qual", "list", "hide"])
        m.passes = {j for j, s in m.imports.items() if s == "open" and r.random() < 0.2}
        m.listed, m.th, m.literate = r.random() < 0.6, r.random() < 0.3, r.random() < 0.15
        if r.random() < 0.4: self.new_ent(i, "place")
        for _ in range(r.randint(2, 5)): self.new_ent(i, r.choice(["data", "newt", "syn", "cls", "inst", "over", "fam", "faminst", "op", "th", "pat", "gen", "hasty", "derived", "twin", "datafam", "assoc"]))
        for _ in range(r.randint(2, 4)): self.new_ent(i, "fun")
        return i

    def add(self, i, kind, name, **a):
        e = Ent(self.next, kind, name, i, **a); self.next += 1
        self.ents[e.id] = e; self.mods[i].ents.append(e.id)
        return e

    def new_ent(self, i, kind, name=None):
        r, n = self.rnd, self.next
        if kind == "fun": return self.add(i, "fun", name or f"f{n}", type=r.choice(["Int", "Int", "Integer"]), c=r.randint(1, 99), pragma=None, sig=r.random() < 0.9, terms=[t for t in (self.new_term(i) for _ in range(r.randint(1, 4))) if t])
        if kind == "hasty": return self.add(i, "fun", "helper%d" % r.randint(1, 3), type="Int", c=r.randint(1, 99), pragma=None, sig=True, terms=[]) if self.free_helper(i) else None
        if kind == "data":
            other = self.pick(i, "data")
            fields = lambda: [(r.choice([*TYPES, other.id if other else "Int"]), r.random() < 0.3) for _ in range(r.randint(0, 2))]
            return self.add(i, "data", f"T{n}", cons=[("ABCDEFGH"[k], fields()) for k in range(r.randint(1, 3))], record=r.random() < 0.4, derives=["Show", "Eq"][: r.choice([1, 2])], abstract=False)
        if kind == "place": return self.add(i, "place", f"s{n}")
        if kind == "newt": return self.add(i, "newt", f"N{n}", type=r.choice(["Int", "Integer"]))
        if kind == "syn": return self.add(i, "syn", f"S{n}", type=r.choice([*TYPES]))
        if kind == "cls": return self.add(i, "cls", f"C{n}", default=r.choice([None, 4]), extra=r.random() < 0.3, extra_default=r.random() < 0.5, show=r.random() < 0.3, c=r.randint(1, 9), minimal=False)
        if kind == "inst":
            c, t = self.pick(i, "cls"), self.pick(i, "data")
            if not c or not t or any(e.a["cls"] == c.id and e.a["typ"] == t.id for e in self.alive("inst")): return None
            return self.add(i, "inst", f"i{n}", cls=c.id, typ=t.id, c=r.choice([None, 5, 6]))
        if kind == "over":
            c = self.pick(i, "cls")
            if not c or any(e.a["cls"] == c.id for e in self.alive("over")): return None
            return self.add(i, "over", f"o{n}", cls=c.id, c=r.randint(1, 9))
        if kind == "fam": return self.add(i, "fam", f"F{n}", closed=r.random() < 0.4, type=r.choice([*TYPES]))
        if kind == "faminst":
            f, t = self.pick(i, "fam", lambda e: not e.a["closed"]), self.pick(i, "data")
            if not f or not t or any(e.a["fam"] == f.id and e.a["typ"] == t.id for e in self.alive("faminst")): return None
            return self.add(i, "faminst", f"g{n}", fam=f.id, typ=t.id, type=r.choice([*TYPES]))
        if kind == "op":
            # In a module with CPP a comment would start at "/*".
            text = "".join(SYMBOLS[(n // 13 ** k) % 13] for k in (0, 1, 2)).replace("/*", "/-") + "+"
            return self.add(i, "op", text, fix=fixity(r), c=r.randint(2, 9))
        if kind == "th":
            f = self.pick(i, "fun", lambda e: e.mod != i or True)
            return self.add(i, "th", f"th{n}", how=r.choice(["lit", "quote"] + (["run", "refer"] if f else [])), fun=f.id if f else None, c=r.randint(1, 99))
        if kind == "pat":
            t = self.pick(i, "data")
            return self.add(i, "pat", f"P{n}", typ=t.id, c=r.randint(1, 9), complete=r.random() < 0.5) if t else None
        if kind in ("derived", "twin"):
            # Top-level splices stand at the end, and what they ask about is in another module, as in most programs.
            t = self.pick(i, "data", lambda e: e.mod != i)
            if not t or kind == "derived" and any(e.a["typ"] == t.id for e in self.alive("derived")): return None
            return self.add(i, kind, f"{'d' if kind == 'derived' else 'W'}{n}", typ=t.id)
        if kind == "datafam": return self.add(i, "datafam", f"D{n}", cons=r.randint(1, 3), type=r.choice([*TYPES]))
        if kind == "assoc": return self.add(i, "assoc", f"A{n}", type=r.choice([*TYPES]), default=r.random() < 0.5)
        if kind == "gen":
            c = self.pick(i, "cls")
            return self.add(i, "gen", f"w{n}", cls=c.id, c=r.randint(1, 9), show=r.random() < 0.3) if c else None

    def free_helper(self, i): return not any(self.ents[e].name.startswith("helper") and not self.ents[e].dead for e in self.mods[i].ents) and (self.mods[i].hidden.add(self.next) or True)

    def new_term(self, i):
        """An expression for a function in module i: what it is, and what it uses."""
        r = self.rnd
        for _ in range(8):
            kind = r.choice(["call", "call", "call", "show", "match", "field", "dot", "method", "method", "mlist", "op", "op", "splice", "splice", "reify", "ask", "fam", "faminst", "syn", "synsig", "newt", "coerce", "pat", "gen",
                             "macro", "capi", "has", "place", "file", "local", "boom", "helper", "derived", "derived", "twin", "datafam", "assoc", "wild", "version", "size", "paths", "tool"])
            t = None
            if kind == "call" and (f := self.pick(i, "fun", lambda e: not e.name.startswith(("helper", "y")) and e.mod != i)): t = (kind, f.id)
            elif kind == "show" and (d := self.pick(i, "data")): t = (kind, d.id)
            elif kind == "match" and (d := self.pick(i, "data", lambda e: not e.a["abstract"])): t = (kind, d.id, tuple(c for c, _ in d.a["cons"]))
            elif kind in ("field", "dot", "wild") and (d := self.pick(i, "data", lambda e: not e.a["abstract"] and self.has_field(e))): t = (kind, d.id)
            elif kind == "method" and (c := self.pick(i, "cls")) and (d := self.pick(i, "data", lambda e: self.instance(i, c.id, e.id))): t = (kind, c.id, d.id)
            elif kind == "ask" and (c := self.pick(i, "cls", lambda e: e.mod != i)) and (d := self.pick(i, "data", lambda e: e.mod != i)): t = (kind, c.id, d.id)
            elif kind == "mlist" and (c := self.pick(i, "cls")): t = (kind, c.id)
            elif kind == "op" and (a := self.pick(i, "op")) and (b := self.pick(i, "op")): t = (kind, a.id, b.id)
            elif kind == "splice" and (h := self.pick(i, "th", lambda e: e.mod != i)): t = (kind, h.id)
            elif kind == "reify" and (d := self.pick(i, r.choice(["data", "newt", "cls", "syn"]), lambda e: e.mod != i)): t = (kind, d.id)
            elif kind in ("fam", "faminst", "syn", "newt") and (d := self.pick(i, kind)): t = (kind, d.id)
            elif kind in ("datafam", "assoc") and (d := self.pick(i, kind)): t = (kind, d.id)
            elif kind == "derived" and (d := self.some("derived", lambda e: e.mod != i and e.mod in self.below(i) and self.sees(i, self.ents[e.a["typ"]]))): t = (kind, d.id)
            elif kind == "twin" and (d := self.pick(i, "twin", lambda e: e.mod != i and self.sees(i, self.ents[e.a["typ"]]))): t = (kind, d.id)
            elif kind == "synsig" and (d := self.pick(i, "syn")): t = (kind, d.id)
            elif kind == "coerce" and (d := self.pick(i, "newt", lambda e: e.a["type"] == "Int")): t = (kind, d.id)
            elif kind == "pat" and (p := self.pick(i, "pat", lambda e: self.sees(i, self.ents[e.a["typ"]]))): t = (kind, p.id)
            elif kind == "gen" and (g := self.pick(i, "gen")) and (d := self.pick(i, "data", lambda e: self.instance(i, g.a["cls"], e.id))): t = (kind, g.id, d.id)
            elif kind == "macro" or kind == "capi" and "early" not in self.left_out: t = (kind, r.choice([h for h in self.headers if (h[0] == "h") == (kind == "macro")]))
            elif kind == "has" and "has" not in self.left_out: t = (kind,)
            elif kind == "place" and (s := self.pick(i, "place")): t = (kind, s.id)
            elif kind == "file": t = (kind, r.choice([*self.files]))
            elif kind == "local": t = (kind, "y%d" % r.randint(1, 3))
            elif kind in ("boom", "size", "paths"): t = (kind,)
            elif kind == "version" and (q := self.direct(self.mods[i].pkg)): t = (kind, r.choice(q))
            # GHC doesn't look again at the text that another program makes of a module that it leaves alone.
            elif kind == "tool" and self.mods[i].pkg > 0 and not self.mods[i].literate and "tool" not in self.left_out: t = (kind,)
            elif kind == "helper" and (own := [e for e in self.alive("fun", i) if e.name.startswith("helper")]): t = (kind, own[0].id)
            if t: return t
        return None

    def valid(self, i, t):
        """Whether a term still means something in module i."""
        es = [self.ents[x] for x in t[1:] if isinstance(x, int)] if t[0] != "file" else []
        if t[0] == "version": return t[1] in self.direct(self.mods[i].pkg)
        if t[0] == "tool": return self.mods[i].pkg > 0 and not self.mods[i].literate
        if t[0] == "derived": return not es[0].dead and es[0].mod != i and es[0].mod in self.below(i) and self.sees(i, self.ents[es[0].a["typ"]])
        if not all(self.sees(i, e) for e in es): return False
        if t[0] == "match": return not (es[0].a["abstract"] and es[0].mod != i) and set(t[2]) <= {c for c, _ in es[0].a["cons"]}
        if t[0] in ("field", "dot", "wild"): return not (es[0].a["abstract"] and es[0].mod != i) and self.has_field(es[0])
        if t[0] == "method": return self.instance(i, t[1], t[2]) is not None
        if t[0] == "gen": return self.instance(i, es[0].a["cls"], t[2]) is not None
        if t[0] == "coerce": return es[0].a["type"] == "Int"
        if t[0] in ("pat", "twin"): return self.sees(i, self.ents[es[0].a["typ"]]) and (t[0] == "pat" or es[0].mod != i)
        # A splice sees nothing of its own module, since all of that is one group of declarations.
        if t[0] in ("splice", "reify", "ask"): return all(e.mod != i for e in es)
        return True

    def repair(self):
        """What a careful person does after an edit: takes out what has lost its meaning. Again and again, since one thing leads to another."""
        while True:
            changed = False
            for i, m in enumerate(self.mods):
                if m.gone: continue
                for j in [j for j in m.imports if self.mods[j].gone]: del m.imports[j]; m.passes.discard(j); changed = True
                for e in (self.ents[x] for x in m.ents):
                    if e.dead: continue
                    if e.kind == "fun":
                        good = [t for t in e.a["terms"] if self.valid(i, t)]
                        changed, e.a["terms"] = changed or good != e.a["terms"], good
                        continue
                    if e.kind == "data":
                        for _, fields in e.a["cons"]:
                            for k, (t, s) in enumerate(fields):
                                if isinstance(t, int) and not self.sees(i, self.ents[t]): fields[k] = ("Int", s); changed = True
                                elif isinstance(t, int) and "Eq" in e.a["derives"]: e.a["derives"] = ["Show"]; changed = True
                    needs = [e.a[k] for k in ("cls", "typ", "fam", "fun") if e.a.get(k)]
                    lost = [x for x in needs if not self.sees(i, self.ents[x])]
                    if e.kind == "th" and lost: e.a["how"], e.a["fun"], changed = "lit", None, True
                    elif lost or e.kind == "faminst" and self.ents[e.a["fam"]].a["closed"] or e.kind in ("derived", "twin") and self.ents[e.a["typ"]].mod == i: e.dead = changed = True
            if not changed: return

    # -- The text

    def places(self, i):
        """The file of a module, and the one that takes its place."""
        m = self.mods[i]; top, name = PACKAGES[m.pkg], m.name.replace(".", "/")
        folder, _, ending = (m.front or "").partition(" ")
        return f"{top}/src/{name}.{'lhs' if m.literate else 'hs'}", f"{top}/{folder}/{name}.{ending}" if m.front else None

    def behind(self):
        """The files whose place others have taken."""
        return {self.places(i)[0] for i, m in enumerate(self.mods) if m.front}

    def text(self, i, front=False):
        """The text of a module, or that of the file that takes its place."""
        m, used, lang, r = self.mods[i], {}, set(), []

        def ref(e, name=None, item=None, op=False):
            """How module i calls something of e, and a note for the import list."""
            name, j = name or e.name, self.provider(i, e)
            if j is None or j == i: return name if not op or name[0].isalpha() else name
            used.setdefault(j, set()).add(item or name)
            return f"Q{j}.{name}" if m.imports[j] == "qual" else name

        E = self.ents.__getitem__
        whole = lambda e: ("pattern " + e.name) if e.kind == "pat" else e.name + "(..)" if e.kind in ("data", "newt", "cls", "syn", "twin", "datafam", "assoc") and not (e.kind == "syn" or e.a.get("abstract")) else e.name if e.kind != "op" else f"({e.name})"
        name = lambda e: ref(e, None, whole(e))
        make = lambda e, x="x": f"{ref(e, 'mk' + e.name)} {x}"
        method = lambda e: ref(e, "m" + e.name, whole(e))

        def term(t):
            kind = t[0]
            if kind == "call": return f"fromIntegral ({ref(E(t[1]))} (fromIntegral x))"
            if kind == "helper": return f"{E(t[1]).name} x"
            if kind == "show": return f"length (show ({make(E(t[1]))}))"
            if kind == "match":
                e = E(t[1]); arms = " ".join(f"{ref(e, e.name + c, whole(e))} {{}} -> {k + 1};" for k, c in enumerate(t[2]))
                return f"(case {make(e)} of {{ {arms} }})"
            if kind == "wild": lang.add("RecordWildCards"); e = E(t[1]); c = ref(e, e.name + e.a["cons"][0][0], whole(e)); return f"(case {make(e, '0')} of {{ {c} {{..}} -> conv {'p' + e.name}{'; _ -> 3' if len(e.a['cons']) > 1 else ''} }})"
            if kind == "derived": return f"conv ({make(E(E(t[1]).a['typ']))})"
            if kind == "twin": e = E(t[1]); return f"length (show ({ref(e, 'to' + e.name)} ({make(E(e.a['typ']))})))"
            if kind == "datafam": e = E(t[1]); return f"length (show ({ref(e, 'v' + e.name)} x))"
            if kind == "assoc": e = E(t[1]); return f"conv ({ref(e, 'r' + e.name, whole(e))} x)"
            if kind == "field": e = E(t[1]); return f"conv ({ref(e, 'p' + e.name, whole(e))} ({make(e, '0')}))"
            if kind == "dot": lang.add("OverloadedRecordDot"); e = E(t[1]); ref(e, "p" + e.name, whole(e)); return f"conv ({make(e, '0')}).p{e.name}"
            if kind == "method": return f"{method(E(t[1]))} ({make(E(t[2]))})"
            if kind == "mlist": return f"{method(E(t[1]))} [x, 1]"
            if kind == "op": a, b = E(t[1]), E(t[2]); return f"(x {ref(a, None, whole(a))} 2 {ref(b, None, whole(b))} 3)"
            if kind == "splice": lang.add("TemplateHaskell"); return f"$({ref(E(t[1]))} 3)"
            if kind == "reify": lang.add("TemplateHaskell"); return f"$(sizeOf ''{name(E(t[1]))})"
            if kind == "ask": lang.add("TemplateHaskell"); return f"$(hasInst ''{name(E(t[1]))} ''{name(E(t[2]))})"
            if kind in ("fam", "syn"): e = E(t[1]); return f"conv ({ref(e, 'v' + e.name)} x)"
            if kind == "faminst": e = E(t[1]); return f"conv ({ref(e)} ({make(E(e.a['typ']))}))" if self.sees(i, E(e.a["typ"])) else f"length [{ref(e)}]"
            if kind == "synsig": e = E(t[1]); return f"(let {{ z :: {name(e)}; z = {ref(e, 'v' + e.name)} x }} in conv z)"
            if kind == "newt": e = E(t[1]); return f"conv ({ref(e, 'un' + e.name, whole(e))} ({make(e)}))"
            if kind == "coerce": e = E(t[1]); ref(e, None, whole(e)); return f"sum (coerce [{make(e)}] :: [Int])"
            if kind == "pat": e = E(t[1]); return f"(case {make(E(e.a['typ']))} of {{ {name(e)} v -> v + 1 }})"
            if kind == "gen": return f"{ref(E(t[1]))} ({make(E(t[2]))})"
            if kind == "macro": lang.add("CPP"); return t[1].upper()
            if kind == "has": lang.add("CPP"); return "HAS"
            if kind == "capi": lang.add("CApiFFI"); return f"fromIntegral {t[1]}in{i}"
            if kind == "place": return f"conv {ref(E(t[1]))}"
            if kind == "version": lang.add("CPP"); return f"sum (map fromEnum VERSION_{t[1]})"
            if kind == "size": lang.add("CPP"); return "SIZE"
            if kind == "paths": return "sum (versionBranch Paths.version)"
            # Either CPP or the program makes a module's text.
            if kind == "tool": return "(@@)"
            if kind == "file": lang.add("TemplateHaskell"); return f'$(fileLen "data/d{t[1]}.txt")'
            if kind == "local": return f"(let {t[1]} = x + 1 in {t[1]} * 2)"
            if kind == "boom": return '(if x > 1000 then error "no" else 1)'

        def typ(t): return name(E(t)) if isinstance(t, int) else t
        def value(t): return f"({make(E(t))})" if isinstance(t, int) else f"({TYPES[t]})"
        macros = sorted({t[1] for x in m.ents if not E(x).dead and E(x).kind == "fun" for t in E(x).a["terms"] if t[0] == "macro"})
        for e in (E(x) for x in m.ents):
            if e.dead: continue
            a, n, k = e.a, e.name, e.kind
            if k == "fun":
                if a["pragma"]: r.append(f'{{-# {a["pragma"]} {n}{" " + chr(34) + "old " + str(a["c"] % 5) + chr(34) if a["pragma"] == "DEPRECATED" else ""} #-}}')
                if a["sig"]: r.append(f"{n} :: {a['type']} -> {a['type']}")
                r.append(f"{n} x0 = fromIntegral (let {{ x :: Int; x = fromIntegral x0 }} in {' + '.join([str(a['c']), 'x'] + [term(t) for t in a['terms']])} :: Int)")
            elif k == "data":
                cons = []
                for q, (c, fields) in enumerate(a["cons"]):
                    ts = [("!" if s else "") + (typ(t) if isinstance(t, str) and " " not in t or isinstance(t, int) else f"({t})") for t, s in fields]
                    cons.append(f"{n}{c} {{ p{n} :: {ts[0]}{''.join(f', p{n}{w} :: {x}' for w, x in enumerate(ts[1:]))} }}" if a["record"] and q == 0 and ts else " ".join([n + c] + ts))
                r.append(f"data {n} = {' | '.join(cons)} deriving ({', '.join(a['derives'])})")
                r.append(f"mk{n} :: Int -> {n}")
                arms = [f"{q if q + 1 < len(cons) else '_'} -> {' '.join([n + c] + [value(t) for t, _ in fields])}" for q, (c, fields) in enumerate(a["cons"])]
                r.append(f"mk{n} x = case x `mod` {len(cons) + 1} of {{ {'; '.join(arms)} }}")
            elif k == "place": r += [f"{n} :: {'Integer' if front else 'Int'}", f"{n} = {2 if front else 1}"]
            elif k == "newt": r += [f"newtype {n} = {n} {{ un{n} :: {a['type']} }} deriving (Show)", f"mk{n} :: Int -> {n}", f"mk{n} x = {n} (fromIntegral x)"]
            elif k == "syn": r += [f"type {n} = {a['type']}", f"v{n} :: Int -> {n}", f"v{n} x = {TYPES[a['type']]}"]
            elif k == "cls":
                r.append(f"class {'Show a => ' if a['show'] else ''}{n} a where")
                r.append(f"  m{n} :: a -> Int")
                if a["default"] is not None: r.append(f"  m{n} _ = {a['default']}")
                if a["extra"]: r.append(f"  e{n} :: a -> Int")
                if a["extra"] and a["extra_default"]: r.append(f"  e{n} v = m{n} v + 1")
                if a["minimal"]: r.append(f"  {{-# MINIMAL m{n} #-}}")
                r += [f"instance {n} Int where", f"  m{n} v = v + {a['c']}", f"instance {{-# OVERLAPPABLE #-}} {n} a => {n} [a] where", f"  m{n} = sum . map m{n}"]
            elif k == "inst":
                c = E(a["cls"]); r.append(f"instance {name(c)} {name(E(a['typ']))}{' where' if a['c'] is not None else ''}")
                if a["c"] is not None: r.append(f"  m{c.name} _ = {a['c']}")
            elif k == "over": c = E(a["cls"]); r += [f"instance {{-# OVERLAPPING #-}} {name(c)} [Int] where", f"  m{c.name} v = length v * {a['c']}"]
            elif k == "fam":
                if a["closed"]: r.append(f"type family {n} a where {{ {n} Int = {a['type']}; {n} a = Int }}")
                else: r += [f"type family {n} a", f"type instance {n} Int = {a['type']}"]
                r += [f"v{n} :: Int -> {n} Int", f"v{n} x = {TYPES[a['type']]}"]
            elif k == "faminst":
                f, t = name(E(a["fam"])), name(E(a["typ"]))
                r += [f"type instance {f} {t} = {a['type']}", f"{n} :: {t} -> {f} {t}", f"{n} v = let x = length (show v) in {TYPES[a['type']]}"]
            elif k == "datafam":
                content = a["type"]
                r += [f"data family {n} a", f"data instance {n} Int = {' | '.join(f'{n}{chr(65 + q)} ({content})' for q in range(a['cons']))} deriving (Show)", f"v{n} :: Int -> {n} Int"]
                r.append(f"v{n} x = case x `mod` {a['cons'] + 1} of {{ " + "; ".join(f"{q if q + 1 < a['cons'] else '_'} -> {n}{chr(65 + q)} ({TYPES[a['type']]})" for q in range(a["cons"])) + " }")
            elif k == "assoc":
                r += [f"class {n} a where", f"  type R{n} a"] + ([f"  type R{n} a = {a['type']}"] if a["default"] else []) + [f"  r{n} :: a -> R{n} a"]
                r += [f"instance {n} Int where"] + ([] if a["default"] else [f"  type R{n} Int = {a['type']}"]) + [f"  r{n} x = {TYPES[a['type']]}"]
            elif k == "op": r += [f"{a['fix'][0]} {a['fix'][1]} {n}", f"({n}) :: Int -> Int -> Int", f"a {n} b = a * {a['c']} + b"]
            elif k == "th":
                lang.add("TemplateHaskell"); f = E(a["fun"]) if a["fun"] else None
                call = f"fromIntegral ({ref(f)} (fromIntegral n))" if f and a["how"] in ("run", "refer") else ""
                r += [f"{n} :: Int -> Q Exp", f"{n} n = " + {"lit": f"number (n + {a['c']})", "quote": f"[| n + {a['c']} :: Int |]", "run": f"number ({call} + {a['c']})", "refer": f"[| {call} + {a['c']} :: Int |]"}[a["how"]]]
            elif k == "pat":
                t = E(a["typ"]); tn = name(t)
                if a["complete"]: r.append(f"{{-# COMPLETE {n} #-}}")
                r += [f"pattern {n} :: Int -> {tn}", f"pattern {n} v <- (o{n} -> v) where {n} v = {make(t, 'v')}", f"o{n} :: {tn} -> Int", f"o{n} v = length (show v) + {a['c']}"]
            elif k == "gen": c = E(a["cls"]); r += [f"{n} :: ({name(c)} a{', Show a' if a['show'] else ''}) => a -> Int", f"{n} v = {method(c)} v + {a['c']}"]
        for e in (E(x) for x in m.ents if not E(x).dead and E(x).kind in ("derived", "twin")):
            lang.add("TemplateHaskell"); t = name(E(e.a["typ"])); r.append(f"makeConv ''{t}" if e.kind == "derived" else f"makeTwin \"{e.name}\" ''{t}")
        if m.bad == "type": r += ["wrong :: Int", "wrong = 'x'"]
        if m.bad == "scope": r += ["wrong :: Int", "wrong = notThere"]
        if m.bad == "parse": r += ["wrong :: Int", "wrong = (1"]
        extra = lambda e: {"data": ["mk"], "newt": ["mk"], "syn": ["v"], "fam": ["v"], "datafam": ["v"], "twin": ["to"]}.get(e.kind, [])
        shown = [whole(e) for e in (E(x) for x in m.ents) if not e.dead and e.id not in m.hidden and e.kind not in ("inst", "over", "derived")]
        shown += [p + e.name for e in (E(x) for x in m.ents) if not e.dead and e.id not in m.hidden for p in extra(e)]
        shown += [f"module {self.seen(j, m.pkg)}" for j in sorted(m.passes)]
        where = f" ({', '.join(shown)})" if self.explicit(i) else ""
        head = [f"-- comment {c}" for c in range(m.comments)]
        lang |= {"TemplateHaskell"} if m.th else set()
        head += [f"{{-# LANGUAGE {x} #-}}" for x in sorted(lang)]
        head.append(f"module {m.name}{f' {{-# DEPRECATED {chr(34)}{m.warned}{chr(34)} #-}}' if m.warned else ''}{where} where")
        head += [f'#include "{h}.h"' for h in macros]
        terms = [t for x in m.ents if not E(x).dead and E(x).kind == "fun" for t in E(x).a["terms"]]
        said = {t[0] for t in terms}
        if "has" in said: head += ['#if __has_include("extra.h")', "#define HAS 1", "#else", "#define HAS 0", "#endif"]
        if "capi" in said: head.append("import Foreign.C.Types (CInt (..))")
        # They stand in front of the splices at the end, which cut a module into groups.
        r[:0] = [f'foreign import capi "{c}.h value {c.upper()}" {c}in{i} :: CInt' for c in sorted({t[1] for t in terms if t[0] == "capi"})]
        if m.maps: head.append("import qualified Data.Map.Strict as Map"); r += [f"size{i} :: Int", f"size{i} = Map.size (Map.fromList [(1 :: Int, 'x')])"]
        if "paths" in said: head += [f"import qualified Paths_{PACKAGES[m.pkg]} as Paths", "import Data.Version (versionBranch)"]
        if "tool" in said:
            if "CPP" in lang: r = [line.replace("(@@)", "1") for line in r]
            else: head.insert(0, "{-# OPTIONS_GHC -F -pgmF counter #-}")
        head += ["import Data.Coerce (coerce)", "import Language.Haskell.TH (Q, Exp)", f"import {self.seen(-1, m.pkg)}"]
        for j, style in sorted(m.imports.items()):
            n = self.seen(j, m.pkg)
            if style == "open": head.append(f"import {n}")
            elif style == "qual": head.append(f"import qualified {n} as Q{j}")
            elif style == "list": head.append(f"import {n} ({', '.join(sorted(used.get(j, ())))})")
            else: head.append(f"import {n} hiding ({', '.join(E(x).name if E(x).name[0].isalpha() else f'({E(x).name})' for x in sorted(m.hides.get(j, ())))})")
        lines = head + [""] + r
        # The C preprocessor's lines have no mark.
        if (self.places(i)[1] if front else self.places(i)[0]).endswith(".lhs"): lines = ["Words about this module.", ""] + [x if x.startswith("#") else "> " + x for x in lines]
        return "\n".join(lines) + "\n"

    def all_files(self):
        about = {p: ["  flags: +big"] * self.big[p] + [f"  ghc-options: {' '.join(self.above[p])}"] * bool(self.above[p]) for p in PACKAGES}
        out = {"cabal.project": "packages: low mid top tool\n" + "".join("\n".join([f"package {p}", *lines, ""]) for p, lines in about.items() if lines), "low/src/Low/Base.hs": BASE}
        for q, p in enumerate(PACKAGES):
            listed = [m for i, m in enumerate(self.mods) if m.pkg == q and not m.gone and (i != self.lost or self.listed_still)]
            own, inner = [m.name for m in listed if not m.inner], [m.name for m in listed if m.inner]
            if q == 0: low = ["Low.Base"] + own
            below, sizes, more = self.direct(q), self.sizes[p], ["containers"] * any(m.maps for m in listed)
            others = ", ".join(f"{n} as Under.{n}" for n in low)
            mixins = [f"  mixins: low ({others})"] if q == 2 and self.way == "mixin" else []
            passed = {"passed": ", ".join(low), "others passed": ", ".join(f"low:{n} as Under.{n}" for n in low)}.get(self.way) if q == 1 else None
            out[f"{p}/{p}.cabal"] = "\n".join([
                "cabal-version: 3.0", f"name: {p}", f"version: {self.versions[p]}.0", "build-type: Simple", "extra-source-files: data/*.txt include/*.h", "flag big", "  default: False", "  manual: True", "library", "  default-language: GHC2021", "  hs-source-dirs: first src",
                "  default-extensions: TypeFamilies PatternSynonyms ViewPatterns UndecidableInstances" + (f" {self.extension[p]}" if self.extension[p] else ""), "  include-dirs: early include",
                "  if flag(big)", f"    cpp-options: -DSIZE={sizes[1]}", "  else", f"    cpp-options: -DSIZE={sizes[0]}", f"  autogen-modules: Paths_{p}", *(["  build-tool-depends: tool:counter"] if q else []), "  ghc-options: " + " ".join(["-Wall"] + self.options[p]),
                "  build-depends: " + ", ".join(["base", "template-haskell"] + more + below), "  exposed-modules: " + " ".join((["Low.Base"] if q == 0 else []) + own)] + [f"  other-modules: Paths_{p} " + " ".join(inner)] + mixins + ([f"  reexported-modules: {passed}"] if passed else []) + ([
                    "executable show-all", "  default-language: GHC2021", "  main-is: Main.hs", "  build-depends: base, " + ", ".join(below + ["top"])] + mixins if q == 2 else [])) + "\n"
            for h, v in self.headers.items(): out[f"{p}/include/{h}.h"] = f"#define {h.upper()} {v}\n"
            for d, v in self.files.items(): out[f"{p}/data/d{d}.txt"] = v
        for i, m in enumerate(self.mods):
            if not m.gone and i != self.lost:
                for file, front in zip(self.places(i), (False, True)):
                    if file: out[file] = self.text(i, front)
        for file, (h, v) in self.fronts.items(): out[file] = f"#define {h.upper()} {v}\n"
        funs = [e for e in self.alive("fun") if self.exported(e) and e.name[0] == "f" and e.a["sig"]]
        first = next((e for e in funs if self.mods[e.mod].pkg == 0 and not self.mods[e.mod].inner), None)
        out["tool/tool.cabal"] = "cabal-version: 3.0\nname: tool\nversion: 1.0\nexecutable counter\n  default-language: GHC2021\n  main-is: Main.hs\n  build-depends: base, low\n"
        out["tool/Main.hs"] = "module Main (main) where\nimport System.Environment\n" + (f"import qualified {self.seen(first.mod, 0)} as Low\n" if first else "") + f'''
number :: Integer
number = {self.tool} + {f"toInteger (Low.{first.name} 2) `mod` 1000" if first else "0"}

main :: IO ()
main = do {{ _ : from : to : _ <- getArgs; text <- readFile from; writeFile to (put text) }}
  where put ('@' : '@' : more) = show number ++ put more
        put (c : more) = c : put more
        put [] = []
'''
        mods = sorted({e.mod for e in funs})
        out["top/Main.hs"] = "module Main (main) where\n" + "".join(f"import qualified {self.seen(j, 2)} as Q{j}\n" for j in mods) + "main :: IO ()\nmain = do\n" + "".join(
            f'  putStrLn ("{e.name} " ++ show (Q{e.mod}.{e.name} 2))\n' for e in funs) + '  putStrLn "done"\n'
        return out

    # -- Edits. Each says what it did, or None if there was nothing to do.

    def some(self, kind, ok=lambda e: True): found = [e for e in self.alive(kind) if not self.mods[e.mod].gone and ok(e)]; return self.rnd.choice(found) if found else None
    def spot(self): return self.rnd.choice([i for i, m in enumerate(self.mods) if not m.gone])
    def called(self, e): return f"{e.name} in {self.mods[e.mod].name}"

    def edit(self):
        r = self.rnd
        kind = r.choice(["body"] * 3 + ["type", "pragma", "sig", "term", "term", "unterm", "new", "new", "new", "drop", "drop", "cons", "cons", "field", "strict", "record", "derive", "abstract", "newt", "syn", "default", "extra", "minimal", "super",
                         "clsbody", "inst", "over", "fam", "faminst", "fix", "fix", "op", "th", "th", "header", "file", "hide", "listed", "style", "style", "import", "unimport", "pass", "module", "unmodule", "comment", "touch", "option", "clash",
                         "shadow", "complete", "pat", "gen", "warned", "bad", "lost", "move", "move", "datafam", "assoc", "derived", "derived", "way", "inner", "version", "size", "size", "big", "extension", "package", "tool", "rename", "library", "above", "front", "front", "front", "literate", "early", "early", "early", "has"])
        if kind in self.left_out: return None
        if kind == "body" and (e := self.some("fun")): e.a["c"] += r.randint(1, 5); return f"body of {self.called(e)}"
        if kind == "type" and (e := self.some("fun")): e.a["type"] = "Int" if e.a["type"] == "Integer" else "Integer"; return f"type of {self.called(e)}"
        if kind == "pragma" and (e := self.some("fun")): e.a["pragma"] = r.choice([x for x in (None, "INLINE", "NOINLINE", "DEPRECATED") if x != e.a["pragma"]]); return f"{e.a['pragma']} for {self.called(e)}"
        if kind == "sig" and (e := self.some("fun")): e.a["sig"] = not e.a["sig"]; return f"signature of {self.called(e)}: {e.a['sig']}"
        if kind == "term" and (e := self.some("fun")) and (t := self.new_term(e.mod)): e.a["terms"].append(t); return f"{self.called(e)} uses {t}"
        if kind == "unterm" and (e := self.some("fun", lambda e: e.a["terms"])): t = e.a["terms"].pop(r.randrange(len(e.a["terms"]))); return f"{self.called(e)} no longer uses {t}"
        if kind == "new" and (e := self.new_ent(self.spot(), r.choice(["fun", "fun", "fun", "data", "newt", "syn", "cls", "inst", "inst", "over", "over", "fam", "faminst", "op", "th", "pat", "gen", "derived", "derived", "twin", "datafam", "assoc"]))): return f"new {e.kind} {self.called(e)}"
        if kind == "drop" and (e := self.some(None)): e.dead = True; return f"{e.kind} {self.called(e)} is gone"
        if kind == "cons" and (e := self.some("data")):
            if r.random() < 0.6 and len(e.a["cons"]) < 8: e.a["cons"].append((next(c for c in "ABCDEFGHIJ" if c not in [x for x, _ in e.a["cons"]]), [("Int", False)][: r.randint(0, 1)])); return f"a constructor more in {self.called(e)}"
            if len(e.a["cons"]) > 1: e.a["cons"].pop(r.randrange(len(e.a["cons"]))); return f"a constructor less in {self.called(e)}"
        if kind == "field" and (e := self.some("data", lambda e: any(f for _, f in e.a["cons"]))):
            fields = r.choice([f for _, f in e.a["cons"] if f]); k = r.randrange(len(fields)); fields[k] = (r.choice([*TYPES]), fields[k][1]); return f"a field's type in {self.called(e)}"
        if kind == "strict" and (e := self.some("data", lambda e: any(f for _, f in e.a["cons"]))):
            fields = r.choice([f for _, f in e.a["cons"] if f]); k = r.randrange(len(fields)); fields[k] = (fields[k][0], not fields[k][1]); return f"a field's strictness in {self.called(e)}"
        if kind == "record" and (e := self.some("data")): e.a["record"] = not e.a["record"]; return f"{self.called(e)} is a record: {e.a['record']}"
        if kind == "derive" and (e := self.some("data")): e.a["derives"] = ["Show"] if len(e.a["derives"]) > 1 else ["Show", "Eq"]; return f"{self.called(e)} derives {e.a['derives']}"
        if kind == "abstract" and (e := self.some("data", lambda e: self.explicit(e.mod))): e.a["abstract"] = not e.a["abstract"]; return f"{self.called(e)} hides its constructors: {e.a['abstract']}"
        if kind == "newt" and (e := self.some("newt")): e.a["type"] = "Int" if e.a["type"] == "Integer" else "Integer"; return f"type of the newtype {self.called(e)}"
        if kind in ("syn", "fam", "faminst", "datafam", "assoc") and (e := self.some(kind)): e.a["type"] = r.choice([t for t in TYPES if t != e.a["type"]]); return f"{kind} {self.called(e)} is {e.a['type']}"
        if kind == "move" and (e := self.some("fun", lambda e: not e.name.startswith(("helper", "y")))):
            old, new = e.mod, self.spot()
            if new != old: self.mods[old].ents.remove(e.id); self.mods[new].ents.append(e.id); e.mod = new; return f"{e.name} moves from {self.mods[old].name} to {self.mods[new].name}"
        if kind == "derived" and (e := self.some("derived")): self.ents[e.a["typ"]].a["cons"].append((next(c for c in "ABCDEFGHIJKLMNOP" if c not in [x for x, _ in self.ents[e.a["typ"]].a["cons"]]), [])); return f"a constructor more in {self.called(self.ents[e.a['typ']])}, from which {self.mods[e.mod].name} derives an instance"
        if kind == "default" and (e := self.some("cls")): e.a["default"] = r.choice([x for x in (None, 4, 8) if x != e.a["default"]]); return f"default method of {self.called(e)}: {e.a['default']}"
        if kind == "extra" and (e := self.some("cls")): e.a["extra"], e.a["extra_default"] = r.choice([x for x in ((True, True), (True, False), (False, False)) if x != (e.a["extra"], e.a["extra_default"])]); return f"another method of {self.called(e)}: {e.a['extra']}, {e.a['extra_default']}"
        if kind == "minimal" and (e := self.some("cls")): e.a["minimal"] = not e.a["minimal"]; return f"MINIMAL for {self.called(e)}: {e.a['minimal']}"
        if kind == "super" and (e := self.some("cls")): e.a["show"] = not e.a["show"]; return f"superclass of {self.called(e)}: {e.a['show']}"
        if kind == "clsbody" and (e := self.some("cls")): e.a["c"] += 1; return f"instance of {self.called(e)} for Int"
        if kind == "inst" and (e := self.some("inst")): e.a["c"] = r.choice([x for x in (None, 5, 6, 7) if x != e.a["c"]]); return f"method of the instance {self.called(e)}: {e.a['c']}"
        if kind == "over" and (e := self.some("over")): e.a["c"] += 1; return f"method of the overlapping instance {self.called(e)}"
        if kind == "fix" and (e := self.some("op")): e.a["fix"] = fixity(r); return f"fixity of {self.called(e)}: {e.a['fix']}"
        if kind == "op" and (e := self.some("op")): e.a["c"] += 1; return f"body of {self.called(e)}"
        if kind == "th" and (e := self.some("th")):
            if r.random() < 0.6: e.a["c"] += 1; return f"body of the splice {self.called(e)}"
            f = self.pick(e.mod, "fun"); e.a["how"], e.a["fun"] = (r.choice(["run", "refer"]), f.id) if f else ("lit", None); return f"the splice {self.called(e)} is made by {e.a['how']} {f.name if f else ''}"
        if kind == "header": h = r.choice([*self.headers]); self.headers[h] += 1; return f"header {h}.h"
        if kind == "front":
            i = self.spot(); m = self.mods[i]
            if m.front: old, m.front = self.places(i)[1], None; return f"{old} no longer takes the place of {self.places(i)[0]}"
            m.front = r.choice(["first hs", "first lhs"] + ["src hs"] * m.literate); return "{1} takes the place of {0}".format(*self.places(i))
        if kind == "literate" and r.random() < 0.5:
            i = self.spot(); m = self.mods[i]; m.literate = not m.literate
            if m.front == "src hs": m.front = None
            return f"the file of {m.name} is {self.places(i)[0]}"
        if kind == "early":
            if self.fronts and r.random() < 0.4: file = r.choice([*self.fronts]); del self.fronts[file]; return f"{file} is gone"
            h, near = r.choice([*self.headers]), os.path.dirname([f for f in self.places(self.spot()) if f][-1])
            file = f"{r.choice([f'{r.choice(PACKAGES)}/early', near])}/{h}.h"; self.fronts[file] = (h, r.randint(20, 90)); return f"{file} is there"
        if kind == "has":
            file = f"{r.choice(PACKAGES)}/include/extra.h"
            if self.fronts.pop(file, None): return f"{file} is gone"
            self.fronts[file] = ("extra", 1); return f"{file} is there"
        if kind == "file": d = r.choice([*self.files]); self.files[d] += "x"; return f"file d{d}.txt"
        if kind == "hide" and (e := self.some(None, lambda e: self.mods[e.mod].listed)): self.mods[e.mod].hidden ^= {e.id}; return f"{self.called(e)} is exported: {e.id not in self.mods[e.mod].hidden}"
        if kind == "listed": m = self.mods[self.spot()]; m.listed = not m.listed; return f"export list of {m.name}: {m.listed}"
        if kind == "style":
            i = self.spot(); m = self.mods[i]
            if m.imports:
                j = r.choice([*m.imports]); m.imports[j] = r.choice([s for s in ("open", "qual", "list", "hide") if s != m.imports[j]]); m.passes.discard(j)
                m.hides[j] = {e.id for e in self.alive() if self.shows(j, e) and e.kind in ("fun", "op") and r.random() < 0.3} if m.imports[j] == "hide" else set()
                return f"{m.name} imports {self.mods[j].name}: {m.imports[j]}"
        if kind == "import":
            i = self.spot(); m = self.mods[i]; more = [j for j in range(i) if self.mods[j].pkg <= m.pkg and j not in m.imports and not self.mods[j].gone]
            if more: j = r.choice(more); m.imports[j] = "open"; return f"{m.name} imports {self.mods[j].name}, too"
        if kind == "unimport":
            m = self.mods[self.spot()]
            if m.imports: j = r.choice([*m.imports]); del m.imports[j]; m.passes.discard(j); return f"{m.name} no longer imports {self.mods[j].name}"
        if kind == "pass":
            m = self.mods[self.spot()]; able = [j for j, s in m.imports.items() if s == "open"]
            if able: j = r.choice(able); m.passes ^= {j}; return f"{m.name} exports {self.mods[j].name}: {j in m.passes}"
        if kind == "module" and r.random() < 0.6: return f"new module {self.mods[self.new_module()].name}"
        if kind == "unmodule" and r.random() < 0.4: m = self.mods[self.spot()]; m.gone = True; return f"module {m.name} is gone"
        if kind == "inner" and r.random() < 0.5: m = self.mods[self.spot()]; m.inner = not m.inner; return f"only its own package may import {m.name}: {m.inner}"
        if kind == "way" and r.random() < 0.5: self.way = r.choice([w for w in WAYS if w != self.way]); return f"top sees low: {self.way}"
        if kind in ("version", "size", "big", "extension"):
            p = r.choice(PACKAGES)
            if kind == "version": self.versions[p] += 1; return f"version of {p}: {self.versions[p]}"
            if kind == "size": k = r.randrange(2); self.sizes[p][k] += 1; return f"SIZE in {p}{' with the flag big' if k else ''}: {self.sizes[p][k]}"
            if kind == "big": self.big[p] = not self.big[p]; return f"flag big of {p}: {self.big[p]}"
            self.extension[p] = r.choice([x for x in (None, "StrictData", "OverloadedStrings", "NoMonomorphismRestriction") if x != self.extension[p]]); return f"extension of {p}: {self.extension[p]}"
        if kind == "tool": self.tool += 1; return f"the program that makes modules: {self.tool}"
        if kind == "package":
            i = self.spot(); m = self.mods[i]
            above = [n.pkg for k, n in enumerate(self.mods) if i in n.imports and not n.gone]
            places = [q for q in range(max([self.mods[j].pkg for j in m.imports if not self.mods[j].gone], default=0), min(above, default=2) + 1) if q != m.pkg]
            if places: old, m.pkg = m.pkg, r.choice(places); return f"{m.name} moves from {PACKAGES[old]} to {PACKAGES[m.pkg]}"
        if kind == "rename": m = self.mods[self.spot()]; old, m.name = m.name, m.name + "x"; return f"{old} is {m.name} now"
        if kind == "library": m = self.mods[self.spot()]; m.maps = not m.maps; return f"{m.name} uses containers: {m.maps}"
        if kind == "comment": m = self.mods[self.spot()]; m.comments = max(0, m.comments + r.choice([1, 1, 2, -1])); return f"comments in {m.name}: {m.comments}"
        if kind == "touch": return "touch"
        if kind in ("option", "above") and r.random() < 0.5:
            p, given = r.choice(PACKAGES), self.options if kind == "option" else self.above
            given[p] = [] if given[p] else [r.choice(["-Wno-name-shadowing", "-Wno-unused-imports", "-Widentities", "-Wmissing-export-lists"])]
            return f"options of {p}{' in cabal.project' if kind == 'above' else ''}: {given[p]}"
        if kind == "clash" and (e := self.some("fun", lambda e: e.name.startswith("helper"))): self.mods[e.mod].hidden ^= {e.id}; return f"{self.called(e)} is exported: {e.id not in self.mods[e.mod].hidden}"
        if kind == "shadow":
            i = self.spot(); n = "y%d" % r.randint(1, 3); old = [e for e in self.alive("fun", i) if e.name == n]
            if old: old[0].dead = True; return f"{n} in {self.mods[i].name} is gone"
            return f"new fun {self.called(self.new_ent(i, 'fun', n))}"
        if kind == "complete" and (e := self.some("pat")): e.a["complete"] = not e.a["complete"]; return f"COMPLETE for {self.called(e)}: {e.a['complete']}"
        if kind == "pat" and (e := self.some("pat")): e.a["c"] += 1; return f"body of the pattern {self.called(e)}"
        if kind == "gen" and (e := self.some("gen")): e.a["show"] = not e.a["show"]; return f"context of {self.called(e)}: {e.a['show']}"
        if kind == "warned" and r.random() < 0.4: m = self.mods[self.spot()]; m.warned = None if m.warned else "use another"; return f"{m.name} is deprecated: {bool(m.warned)}"
        if kind == "lost" and self.lost is None: self.lost, self.listed_still = self.spot(), r.random() < 0.3; return f"the file of {self.mods[self.lost].name} is gone, and the package {'still' if self.listed_still else 'no longer'} lists it"
        if kind == "bad" and r.random() < 0.7: m = self.mods[self.spot()]; m.bad = r.choice(["type", "scope", "parse"]); return f"an error in {m.name}: {m.bad}"
        return None

    def mend(self):
        """Takes back what makes builds fail."""
        for m in self.mods: m.bad, m.inner = None, False
        self.lost = None
        for e in self.alive("fun"):
            if e.name.startswith("helper"): self.mods[e.mod].hidden.add(e.id)
        self.repair()


# -- Building

class Tree:
    """The project on disk. `build` continues from the last build; `afresh` starts from nothing in the same place."""

    def __init__(self, fhc, share, ghc):
        self.fhc, self.tmp, self.ghc = fhc, os.path.realpath(tempfile.mkdtemp()), ghc
        self.made, self.other = "fhc/o0" if ghc else "fhc/exact", f"again-{os.getpid()}"
        self.dir, self.said, self.versions, self.others = os.path.join(self.tmp, "project"), {}, {}, {}
        os.makedirs(self.dir); os.makedirs(os.path.join(self.tmp, "home"))
        self.env = {**os.environ, "PWD": self.dir, "FHC_HOME": os.path.dirname(fhc), "FHC_COMPILER": "ghc" if ghc else "exact", "FHC_CACHE": os.environ.get("FHC_CACHE", os.path.join(self.tmp, "cache")), **({} if share else {"FHC_SHARE": "off"})}
        self.text, self.behind = {}, set()

    def write(self, files, touch=(), behind=()):
        self.behind = set(behind)
        for p in self.text.keys() - files.keys(): os.remove(os.path.join(self.dir, p))
        for p, t in files.items():
            if self.text.get(p) == t and p not in touch: continue
            f = os.path.join(self.dir, p); os.makedirs(os.path.dirname(f), exist_ok=True)
            with open(f, "w") as o: o.write(t)
        self.text = dict(files)

    def run(self, **env):
        p = subprocess.run([self.fhc, "build", "all"], cwd=self.dir, env={**self.env, **env}, capture_output=True, text=True, errors="replace")
        return p.returncode, p.stdout + "\n" + p.stderr

    def move(self, step):
        """Goes on in an empty folder."""
        subprocess.run([self.fhc, "clean"], cwd=self.dir, env=self.env, capture_output=True); shutil.rmtree(self.dir)
        self.dir, self.text, self.others = os.path.join(self.tmp, f"tree{step}"), {}, {}
        os.makedirs(self.dir); self.env["PWD"] = self.dir

    def version_of(self, package):
        found = re.search(r"^version: *(\S+)", self.text.get(f"{package}/{package}.cabal", ""), re.M)
        return found[1] if found else ""

    def build(self, new=False):
        # Each version of a package has a build folder of its own, in which its modules wait with what was said about them.
        for p in {f.split("/")[0] for f in self.text if f.endswith(".cabal")}:
            before, now = self.versions.get(p), self.version_of(p)
            if before not in (None, now):
                self.others[p, before] = {f: w for f, w in self.said.items() if f.startswith(p + "/")}
                self.said = {f: w for f, w in self.said.items() if not f.startswith(p + "/")} | self.others.pop((p, now), {})
            self.versions[p] = now
        code, out = self.run()
        if not self.ghc and (whole := re.search(r"^GHC compiles this project.*", out, re.M)): raise SystemExit(whole[0])
        done = set(re.findall(r"\] Compiling (\S+)", out))
        if new: self.said = {}
        # If the text comes back that a module with errors had before, nothing is compiled and nothing is said, with GHC neither. So what was said then still holds.
        broken = set(re.findall(r"^(\S+?\.l?hs):\S+ error:", out, re.M))
        new = {f: w for f, w in warnings(out).items() if f not in broken}
        # So does what was said about a file that is away, or whose place another one has, while the build fails: it can come back as it was.
        gone = {f for f in self.said if f not in self.text or f in self.behind} if code == 0 else set()
        # Two packages have a module `Main`, so this goes by file.
        again = set(re.findall(r"\] Compiling \S+ +\( ([^\s,]+)", out))
        self.said = {f: w for f, w in self.said.items() if f not in gone and (f not in again or f in broken) and f not in new} | new
        return code, out, done

    def afresh(self):
        """From nothing in the same place, and by other processes than those that have built the project so far. GHC's are found by the user's name."""
        dist, aside, fresh = (os.path.join(self.dir, "dist-newstyle"), *(os.path.join(self.tmp, x) for x in ("aside", "fresh")))
        env = {"FHC_SHARE": "off", **({"USER": self.other} if self.ghc else {"FHC_SERVER": "off"})}
        os.rename(dist, aside)
        try: code, out = self.run(**env)
        finally:
            shutil.rmtree(fresh, ignore_errors=True)
            if os.path.exists(dist): os.rename(dist, fresh)
            server = os.path.join(fresh, "fhc", "server")
            if self.ghc and os.path.exists(server):
                os.makedirs(os.path.join(dist, "fhc")); shutil.copy(server, os.path.join(dist, "fhc"))
                subprocess.run([self.fhc, "clean"], cwd=self.dir, env={**self.env, **env}, capture_output=True)
            shutil.rmtree(dist, ignore_errors=True)
            os.rename(aside, dist)
        return code, out

    def close(self):
        subprocess.run([self.fhc, "clean"], cwd=self.dir, env=self.env, capture_output=True)
        for d in (self.tmp, f"/tmp/fhc-{self.other}"): shutil.rmtree(d, ignore_errors=True)


def warnings(text):
    """The warnings by file, in a fixed order."""
    out, at, block = {}, None, []
    for line in text.split("\n") + [""]:
        head = re.match(r"(\S+?\.l?hs):\S+ (warning|error):", line)
        if head or not line.startswith(" "):
            if at: out.setdefault(at, []).append("\n".join(block).rstrip())
            at, block = (head[1], [line]) if head and head[2] == "warning" else (None, [])
        elif at: block.append(line)
    return {f: sorted(w) for f, w in out.items()}


def meaning(said):
    """Warnings without the modules in front of names, and without the line breaks that depend on them. A module that is left alone keeps its warnings, and whether they name a module
    depends on what is in scope: a type that a module mentions without importing it can come into scope later by a re-export."""
    return sorted(re.sub(r"\s+", " ", re.sub(r"\b(?:[A-Z][\w']*\.)+(?=[\w(])", "", w)) for w in said)


def outputs(top):
    out = {}
    for d, _, files in os.walk(top):
        for f in files:
            if f.endswith((".dyn_hi", ".dyn_o", ".hi", ".o")): out[os.path.relpath(os.path.join(d, f), top)] = open(os.path.join(d, f), "rb").read()
    return out


def without_numbers(data):
    """An object file as far as it means something: its sections, its symbols without the numbers in local labels, and its relocations, those of each SRT in a fixed order.
    Both the numbers and that order depend on what else the compiler has read, so they stay as they were in a file that is left alone. (GHC's do, too.)
    The SRT of a function is in its closure, after the pointer to its code."""
    at, sections, symbols = 32, [], []
    for _ in range(struct.unpack_from("<I", data, 16)[0]):
        command, size = struct.unpack_from("<II", data, at)
        if command == 0x19:
            for k in range(struct.unpack_from("<I", data, at + 64)[0]):
                address, length, start, _, relocations, count = struct.unpack_from("<QQIIII", data, at + 72 + 80 * k + 32)
                sections.append((address, data[start:start + length], [struct.unpack_from("<II", data, relocations + 8 * r) for r in range(count)]))
        if command == 2:
            table, count, texts, _ = struct.unpack_from("<IIII", data, at + 8)
            for k in range(count):
                name, *more = struct.unpack_from("<IBBHQ", data, table + 16 * k)
                text = data[texts + name:data.index(b"\0", texts + name)]
                # Labels of this file such as _c2VO_str and _Lu22A_srt; all others name a package and a module.
                symbols.append((re.sub(rb"^_L?[a-z][0-9A-Za-z]+(?=_[a-z_]+$)", b"_N", text) if more[1] else text, more))
        at += size
    here = sorted((more[3], name) for name, more in symbols if more[1])
    out = []
    for address, content, relocations in sections:
        fixed, tables = [], {}
        for place, what in relocations:
            k = bisect.bisect_right(here, (address + place, b"\xff")) - 1
            if k >= 0 and here[k][1].endswith((b"_srt", b"_closure")): tables.setdefault(here[k], []).append((place, what))
            else: fixed.append((place, what))
        for (start, name), found in tables.items():
            code = symbols[min(found)[1] & 0xffffff][0]
            if name.endswith(b"_srt"): tables[start, name] = sorted(what for _, what in found)
            elif code.endswith(b"_info") and not code.endswith(b"_con_info"): tables[start, name] = min(found), sorted(what for _, what in found if (_, what) != min(found))
        out.append((content, fixed, tables))
    return out, symbols


def shown(file):
    """An interface as GHC prints it, without the hashes of the object files that splices have loaded, and without the hash of the whole file, which depends on them.
    GHC doesn't bring the hashes of imported modules up to date in a module that it leaves alone."""
    text = subprocess.run(["ghc", "--show-iface", file], capture_output=True, text=True, errors="replace").stdout
    text = re.sub(r'^(addDependentFile ".*o" \w+|  interface hash: .*)$', "", text, flags=re.M)
    return text if file.endswith(".dyn_hi") else re.sub(r"^(import +-/ +\S+) \w+$", r"\1", text, flags=re.M)


def differences(left, fresh):
    """The files in one folder that aren't what a build from nothing has made in the other."""
    ours, theirs, out = outputs(left), outputs(fresh), []
    for f in sorted(ours.keys() & theirs.keys()):
        if ours[f] == theirs[f]: continue
        if f.endswith("o"): same = without_numbers(ours[f]) == without_numbers(theirs[f])
        else: one = shown(os.path.join(left, f)); same = one != "" and one == shown(os.path.join(fresh, f))
        if not same: out.append(f)
    return out


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--seed", type=int, default=1); p.add_argument("--steps", type=int, default=50); p.add_argument("--modules", type=int, default=24); p.add_argument("--every", type=int, default=1)
    p.add_argument("--share", action="store_true"); p.add_argument("--new", action="store_true"); p.add_argument("--ghc", action="store_true"); p.add_argument("--keep", default=os.path.join(ROOT, "out/changes")); p.add_argument("--plant", action="store_true", help="damages a file after the last build, to see that the test notices")
    p.add_argument("--write", metavar="DIR", help="only writes the first project")
    a = p.parse_args()
    rnd = random.Random(a.seed)
    # GHC has no other names for modules if it compiles several packages in one session.
    if a.ghc: WAYS[:] = ["direct", "passed"]
    # After these GHC leaves modules alone that it would compile in another way, or with other warnings, from nothing.
    left_out = {"complete", "assoc", "warned", "option", "above", "tool", "early"} if a.ghc else set()
    # Only another folder brings what the C preprocessor says about files that aren't there up to date.
    project = Project(rnd, a.modules, left_out if a.new else left_out | {"has"})
    project.repair()
    if a.write:
        for f, t in project.all_files().items(): q = os.path.join(a.write, f); os.makedirs(os.path.dirname(q), exist_ok=True); open(q, "w").write(t)
        return 0
    # A copy of its own, so that work on fhc can go on meanwhile
    place = tempfile.mkdtemp(); shutil.copytree(os.path.join(os.environ.get("FHC_HOME", ROOT), "helper"), os.path.join(place, "helper"))
    fhc = shutil.copy(os.environ.get("FHC_PROGRAM", os.path.join(ROOT, "out/fhc")), place)
    tree, bad, failed, compiled, skipped, files, start = Tree(fhc, a.share or a.new, a.ghc), 0, 0, 0, 0, 0, time.time()
    # Earlier states of the project that it can go back to, as after `git checkout`
    past = []
    try:
        for step in range(a.steps + 1):
            old = dict(tree.text)
            did, touch = [], []
            if len(past) > 2 and rnd.random() < 0.1:
                at, project = rnd.choice(past[:-1]); project = copy.deepcopy(project); project.rnd, broken = rnd, False; did = [f"everything is as after step {at}"]
            elif step:
                want = rnd.choice([1, 1, 1, 2, 3])
                while len(did) < want:
                    if e := project.edit(): did.append(e)
                if rnd.random() < 0.9: project.repair()
                if "touch" in did: touch = [rnd.choice([f for f in tree.text if f.endswith("hs")])]
            if a.new and step: tree.move(step)
            tree.write(project.all_files(), touch, project.behind())
            code, out, done = tree.build(a.new)
            if a.plant and step == a.steps:
                stale = sorted(f for f in outputs(os.path.join(tree.dir, "dist-newstyle", tree.made)) if f.endswith("M0.dyn_hi"))[0]
                with open(os.path.join(tree.dir, "dist-newstyle", tree.made, stale), "r+b") as o: o.seek(-1, 2); last = o.read(1); o.seek(-1, 2); o.write(bytes([last[0] ^ 1]))
            if os.environ.get("SAY"): print(f"step {step}: {'; '.join(did)}: status {code}, compiled {len(done)}" + ("" if code == 0 else "\n" + "\n".join(re.findall(r"^\S+ error:.*\n(?:[ \t].*\n)*|^Error: .*", out, re.M)[:2])), flush=True)
            if log := os.environ.get("LOG"): os.makedirs(log, exist_ok=True); open(os.path.join(log, f"{a.seed}-{step}.txt"), "w").write(f"{'; '.join(did)}\nstatus {code}\n{out}")
            compiled += len(done); skipped += sum(not m.gone for m in project.mods) + 2 - len(done)
            if step == 0 or step % a.every == 0 or step == a.steps:
                code2, out2 = tree.afresh()
                wrong = []
                if code != code2: wrong.append(f"exit status {code}, from nothing {code2}")
                elif code == 0:
                    left, fresh = os.path.join(tree.dir, "dist-newstyle", tree.made), os.path.join(tree.tmp, "fresh", tree.made)
                    ours, theirs = outputs(left), outputs(fresh)
                    files += len(theirs)
                    now = {m.name for i, m in enumerate(project.mods) if not m.gone and i != project.lost}
                    # The folders of units that the project no longer has stay, as with cabal.
                    units = {f.split("/", 1)[0] for f in theirs}; ours = {f: b for f, b in ours.items() if f.split("/", 1)[0] in units}
                    if not theirs: wrong.append("no files to compare")
                    for f in sorted(ours.keys() | theirs.keys()):
                        if f not in theirs: wrong += [f"{f} is still there"] if os.path.splitext(f)[0].split("/", 1)[1].replace("/", ".") in now else []
                        elif f not in ours: wrong.append(f"{f} is missing")
                    wrong += [f"{f} differs" for f in differences(left, fresh)]
                    said = warnings(out2)
                    for f in sorted(tree.said.keys() | said.keys()):
                        if meaning(tree.said.get(f, [])) != meaning(said.get(f, [])): wrong.append(f"warnings of {f}: {len(tree.said.get(f, []))}, from nothing {len(said.get(f, []))}")
                else:
                    failed += 1
                if wrong:
                    bad += 1
                    print(f"FAILED  step {step} (seed {a.seed}): {'; '.join(did)}\n        compiled {' '.join(sorted(done)) or 'nothing'}")
                    for w in wrong[:8]: print("        " + w)
                    keep = os.path.join(a.keep, f"{a.seed}-{step}"); shutil.rmtree(keep, ignore_errors=True); os.makedirs(keep)
                    for name, texts in (("before", old), ("after", tree.text)):
                        for f, t in texts.items(): q = os.path.join(keep, name, f); os.makedirs(os.path.dirname(q), exist_ok=True); open(q, "w").write(t)
                    open(os.path.join(keep, "ours.txt"), "w").write(out); open(os.path.join(keep, "fresh.txt"), "w").write(out2)
                    if code == 0:
                        with open(os.path.join(keep, "warnings.txt"), "w") as o:
                            for f in sorted(tree.said.keys() | said.keys()):
                                if meaning(tree.said.get(f, [])) != meaning(said.get(f, [])): o.write("\n".join([f, "What a user has read since:", *tree.said.get(f, []), "From nothing:", *said.get(f, []), ""]))
                    for name, d in (("ours", os.path.join(tree.dir, "dist-newstyle")), ("fresh", os.path.join(tree.tmp, "fresh"))):
                        if os.path.exists(d): subprocess.run(["cp", "-cR", os.path.join(d, tree.made), os.path.join(keep, name)], capture_output=True)
                    sys.stdout.flush()
                    # Go on from what is right, so that one mistake isn't reported at every step.
                    shutil.rmtree(os.path.join(tree.dir, "dist-newstyle"), ignore_errors=True); os.rename(os.path.join(tree.tmp, "fresh"), os.path.join(tree.dir, "dist-newstyle"))
                    tree.said, tree.others = warnings(out2), {}
                    if a.new: shutil.rmtree(os.path.join(tree.env["FHC_CACHE"], "modules"), ignore_errors=True)
            if code != 0:
                if step == 0: print("\n".join(re.findall(r"^\S+ error:.*\n(?:[ \t].*\n)*|^Error: .*", out, re.M)[:6])); print("the first build fails"); return 2
                if broken or rnd.random() < 0.5: project, broken = copy.deepcopy(good), False; project.rnd = rnd
                else: broken = True
                project.mend()
            else: good, broken = copy.deepcopy(project), False; past = (past + [(step, good)])[-8:]
    finally:
        tree.close(); shutil.rmtree(place, ignore_errors=True)
    print(f"seed {a.seed}: {a.steps} edits, {failed} with errors on both sides; {bad} wrong; {compiled} modules compiled, {skipped} left alone; {files} files compared; {time.time() - start:.0f} s")
    return bad > 0


if __name__ == "__main__": sys.exit(main())
