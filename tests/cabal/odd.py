#!/usr/bin/env python3
"""Damages the files and options that cabal reads, and compares what our cabal makes of them with what the original does:
which it refuses, in what words, and what it understands of the others.

    odd.py [--again] [--shown N] [KIND..]            compares with the recorded answers; --again records them anew
    odd.py --random SEED COUNT [--shown N] [KIND..]  damages the files in other ways, and asks both programs

The kinds, each with an undamaged text in odd/KIND.txt:

    package   a .cabal file of formats 2.2 to 3.14, for `cabal check`
    old       the same for formats 1.2 to 2.0
    project   cabal.project, for `cabal build all --dry-run`
    local     cabal.project.local, which `cabal configure --enable-append` reads and writes
    config    the user's configuration, for `cabal build all --dry-run`
    options   arguments, one on each line, for `cabal configure`
    build     a .cabal file that is built with stand-ins for GHC's tools. Most of its texts aren't damaged but shorter, or
              have other fields from odd/instead.txt, and half of them are built with options from odd/ways.txt. The calls and
              the files are compared, too.
"""
import difflib, json, os, random, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mock, places, session
from places import ANSWERS, CABAL, GHC, HERE, MOCK, OURS
WORK = places.WORK + "/odd"
STAND_INS = places.WORK + "/work/mock"
# How many places there are for each program.
WIDTH = 3
KINDS = ["package", "old", "project", "local", "config", "options", "build"]
FORMATS = {"package": ["2.2", "2.4", "3.0", "3.4", "3.6", "3.8", "3.12", "3.14"], "old": ["1.2", "1.6", "1.8", "1.10", "1.18", "2.0"],
    "build": ["3.0", "3.4", "3.6", "3.8", "3.12", "3.14"]}
# What damage puts between, or in the place of, what is there.
ODD = [
    ",", ".", ":", "(", ")", "{", "}", "[", "\"", "'", "-", "--", "=", "==", ">", "<", ">=", "^>=", "&&", "||", "|", "&", "*", "!", "/", "\\",
    "0", "07", "12345678901", "a", "A", "as", " ", "  ", "_", "+", "\u00e9", "\u00dc", "hiding", "any", "none", "all", "WITH", "OR", "AND", "\t", ", ,",
    "x-y", "1.2.3-tag", "\\\"", "\\n", "@", "#", "$", "%", ";", "~", "True", "false", "installed", "5", "-1", "HEAD",
]
BYTES = ["\udcff", "\udcc3", "\udce2\udc82"]

def base(kind): return open("%s/odd/%s.txt" % (HERE, kind)).read()

def varied(rnd, lines):
    """Leaves out some of the fields, and gives others another value. A field that isn't there takes the place of any other."""
    some, out = rnd.choice([0.05, 0.3, 0.6]), {}
    for i, line in enumerate(lines):
        field = line.strip().split(":")[0]
        if not re.match(r" *[a-z0-9-]+:", line) or field in ("type", "main-is", "test-module", "name", "version", "cabal-version", "build-type"): continue
        needed = field in ("build-depends", "exposed-modules", "other-modules", "autogen-modules", "hs-source-dirs", "default-language")
        if rnd.random() < (0.02 if needed else some): out[i] = None
    for new in rnd.sample(base("instead").splitlines(), rnd.choice([0, 1, 1, 2, 3])):
        fields = [i for i, line in enumerate(lines) if re.match(r" *[a-z0-9-]+:", line)]
        same = [i for i in fields if lines[i].strip().split(":")[0] == new.split(":")[0]]
        i = rnd.choice(same or [i for i in fields if lines[i][0] == " "])
        out[i] = " " * (len(lines[i]) - len(lines[i].lstrip())) + new
    return out

def damaged(rnd, lines, whole):
    """Changes one or two lines, and gives the new texts by number. WHOLE says that a line has no field's name to leave alone."""
    out = {}
    # The original can't print refused options with bytes that aren't UTF-8.
    odd = ODD if whole else ODD + BYTES
    for _ in range(rnd.choice([1, 1, 1, 1, 2])):
        while True:
            i = rnd.randrange(len(lines))
            line = out.get(i, lines[i])
            # Unlike ours, the original keeps its plan when only `package-dbs` changes.
            if line.strip() and "\n" not in line and not line.startswith("package-db") and (i or whole or rnd.random() < 0.1): break
        colon = line.find(":") + 1
        low = min(0 if whole else colon if colon else len(line) - len(line.lstrip()) + 3, len(line))
        p, q = sorted((rnd.randint(low, len(line)), rnd.randint(low, len(line))))
        how = rnd.random()
        if how < 0.35: line = line[:p] + rnd.choice(odd) + line[p:]
        elif how < 0.55: line = line[:p] + line[p + rnd.choice([1, 1, 1, 2, 3]):]
        elif how < 0.7:
            words = line[low:].split(" ")
            at = rnd.randrange(len(words))
            if rnd.random() < 0.5: words.pop(at)
            else: words[at] = rnd.choice(odd)
            line = line[:low] + " ".join(words)
        elif how < 0.8: line = line[:p] + rnd.choice(odd) + line[q:]
        elif how < 0.9 and not whole: line = line[:p] + "\n      " + line[p:]
        elif how < 0.95: line = line[:low]
        else: line = line[:q] + line[p:q] + line[q:]
        out[i] = line
    return out

class Place:
    """A project and a home for one program. Both programs' places have paths of the same length."""
    def __init__(self, name, program):
        self.top, self.program = "%s/%s" % (WORK, name), "%s/%s/bin/cabal" % (WORK, name)
        shutil.rmtree(self.top, ignore_errors=True)
        # The original calls itself by the name it is started with.
        os.makedirs(self.top + "/bin")
        os.symlink(program, self.program)
        for a, b in (("project", "p"), ("built", "b")): shutil.copytree("%s/odd/%s" % (HERE, a), "%s/%s" % (self.top, b))
        self.config = self.top + "/home/.config/cabal/config"
        os.makedirs(os.path.dirname(self.config))
        self.env = places.environment(self.top + "/home", [STAND_INS + "/bin"])
        # The undamaged text of each kind, and what is made of it.
        self.whole, self.usual = {}, {}

    def write(self, name, text):
        if text is None:
            if os.path.exists(name): os.remove(name)
        else: open(name, "w", errors="surrogateescape").write(text)

    def run(self, *args, folder="p", env=None):
        r = subprocess.run([self.program, *args], cwd="%s/%s" % (self.top, folder), env=env or self.env, stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace")
        # The original asks all programs for their versions, ours only those that are needed.
        said = re.sub(r'Warning: cannot determine version of .* :\n".*"\n', "", places.without_ticker(r.stdout + r.stderr))
        return "%d\n%s" % (r.returncode, said)

    def read(self, name, folder="p"):
        path = "%s/%s/%s" % (self.top, folder, name)
        if not os.path.exists(path): return []
        text = open(path, errors="replace").read()
        return (json.dumps(json.loads(text), indent=1) if name.endswith(".json") else text).splitlines()

    def build(self, text, options):
        """Builds a package from nothing. Gives what was said and what was made."""
        log, top = self.top + "/calls", self.top + "/b/"
        for name in ("dist-newstyle", "logs"): shutil.rmtree(top + name, ignore_errors=True)
        self.write(top + "some-pkg2.cabal", text)
        self.write(top + "cabal.project", "packages: .\n")
        self.write(log, "")
        env = dict(places.environment(self.top + "/home", [STAND_INS + "/bin", STAND_INS + "/more"]), MOCK_LOG=log)
        said = self.run("build", "all", "--enable-tests", "--enable-benchmarks", "-j1", *[o.replace("$PWD", top[:-1]) for o in options], folder="b", env=env)
        calls = "\n".join(mock.calls(log, env, True, set())).split("\n")
        places_ = [(os.path.realpath(self.top), "@TOP@"), (self.top, "@TOP@"), (os.path.realpath(STAND_INS), "@MOCK@"), (STAND_INS, "@MOCK@")]
        return said, self.read("dist-newstyle/cache/plan.json", "b") + calls + ["%s %s" % x for x in session.tree(top, places_).items()]

    def answer(self, kind, text, options=(), whole=False):
        """What the program says, and in what the file it makes differs from the one it makes of the undamaged text. For that
        text itself, or with WHOLE, the whole file."""
        files = {"package": "some-pkg2.cabal", "old": "some-pkg2.cabal", "project": "cabal.project", "local": "cabal.project.local"}
        p, made = self.top + "/p/", []
        self.write(p + "some-pkg2.cabal", None if kind in ("package", "old") else base("small"))
        self.write(p + "cabal.project", "packages: . sub\n")
        self.write(p + "cabal.project.local", None)
        self.write(self.config, "jobs: 1\n")
        text = text.replace("@TOP@", self.top)
        if kind == "build": said, made = self.build(text, options)
        if kind in files: self.write(p + files[kind], text)
        if kind == "config": self.write(self.config, text)
        if kind == "build": pass
        elif kind in ("package", "old"): said = self.run("check")
        elif kind == "options":
            said = self.run("configure", *[x for x in text.split("\n") if x])
            made = self.read("cabal.project.local") if said[0] == "0" else []
        elif kind == "local":
            said = self.run("configure", "--enable-append", "--disable-backup")
            made = self.read("cabal.project.local") if said[0] == "0" else []
        else:
            said = self.run("build", "all", "--dry-run")
            made = self.read("dist-newstyle/cache/plan.json") if said[0] == "0" else []
        self.usual.setdefault(kind, made)
        if made and not whole and text != self.whole.setdefault(kind, text): made = [x for x in difflib.unified_diff(self.usual[kind], made, lineterm="", n=0) if x[:2] not in ("--", "++", "@@")]
        out = "\n".join([said] + made)
        for a, b in ((self.top, "@TOP@"), (STAND_INS, "@MOCK@"), (os.path.dirname(os.path.dirname(GHC)), "@GHC@")): out = out.replace(os.path.realpath(a), b).replace(a, b)
        return out

def answers(tasks, program):
    """What the program answers to each (kind, text, options). Some answers depend on what was there before, so the tasks of each
    place are always the same."""
    out = [None] * len(tasks)
    def some(first):
        place = Place("place%d" % first, program)
        for i in range(first, len(tasks), WIDTH):
            if tasks[i][0] not in place.usual: place.answer(tasks[i][0], text_of(tasks[i][0], {}, None))
            out[i] = place.answer(*tasks[i])
    with ThreadPoolExecutor(WIDTH) as pool: list(pool.map(some, range(WIDTH)))
    return out

def short(answer):
    """A long answer's beginning, and something that tells whether the rest is the same."""
    return answer if len(answer) < 3000 else "%s\n.. %d lines in all, %s" % (answer[:2000], answer.count("\n") + 1, places.digest(answer))

def text_of(kind, changes, form):
    lines = base(kind).split("\n")
    if kind == "options" and not changes: return ""
    if kind == "options": lines = [lines[int(i)] for i in changes]
    for n, (i, line) in enumerate(changes.items()): lines[n if kind == "options" else int(i)] = line
    text = "\n".join(l for l in lines if l is not None).replace("@FORMAT@", form or FORMATS.get(kind, [""])[-1])
    # Older formats don't have this module.
    return text.replace(", PackageInfo_some_pkg2", "") if form and "." in form and int(form.split(".")[1]) < 12 and form[0] == "3" and kind == "build" else text

def tasks_of(kind, seed, count):
    rnd, lines, out = random.Random("%s %s" % (kind, seed)), base(kind).split("\n"), [{"kind": kind, "format": None, "changes": {}}]
    ways = base("ways").splitlines()
    for _ in range(count):
        form = rnd.choice(FORMATS.get(kind, [None]))
        changes = varied(rnd, lines) if kind == "build" and rnd.random() < 0.7 else damaged(rnd, lines, kind == "options")
        out.append({"kind": kind, "format": form, "changes": {str(i): t for i, t in changes.items()}})
        if kind == "build" and rnd.random() < 0.5: out[-1]["options"] = rnd.sample(ways, rnd.choice([1, 1, 2, 3]))
    return out

def compare(tasks, want, got, shown):
    good = 0
    for t, a, b in zip(tasks, want, got):
        good += a == b
        if a == b or shown == 0: continue
        shown -= 1
        print("-- %s %s: %s %s" % (t["kind"], t["format"] or "", ", ".join(i if x is None else "%s %s" % (i, json.dumps(x)) for i, x in t["changes"].items()), " ".join(t.get("options", []))))
        for line in list(difflib.unified_diff(a.split("\n"), b.split("\n"), lineterm="", n=1))[2:18]: print("   " + line[:300])
    refused = sum(a[0] != "0" for a in want)
    print("%s: %d of %d the same, %d of them refused" % (", ".join(dict.fromkeys(t["kind"] for t in tasks)), good, len(tasks), refused))
    return good == len(tasks)

def main():
    args, shown, chance = sys.argv[1:], 12, None
    if "--shown" in args:
        i = args.index("--shown")
        shown = int(args[i + 1])
        del args[i:i + 2]
    if "--random" in args:
        i = args.index("--random")
        chance = args[i + 1], int(args[i + 2])
        del args[i:i + 3]
    kinds = [a for a in args if not a.startswith("--")] or KINDS
    os.makedirs(WORK, exist_ok=True)
    mock.prepare(STAND_INS, MOCK, GHC)
    fine = True
    for kind in kinds:
        recorded = "%s/odd/%s.json" % (HERE, kind)
        if chance or "--again" in args:
            # Building takes longer than reading.
            tasks = tasks_of(kind, *(chance or ("recorded", 60 if kind == "build" else 150)))
            want = answers([(kind, text_of(kind, t["changes"], t["format"]), t.get("options", ())) for t in tasks], CABAL)
            if not chance:
                want = [short(a) for a in want]
                with open(recorded, "w") as f: f.write("[\n" + ",\n".join(json.dumps(dict(t, answer=a)) for t, a in zip(tasks, want)) + "\n]\n")
        else:
            tasks = json.load(open(recorded))
            want = [t["answer"] for t in tasks]
            if ANSWERS != HERE:
                kept = "%s/odd-%s.json" % (ANSWERS, kind)
                if not os.path.exists(kept):
                    os.makedirs(ANSWERS, exist_ok=True)
                    want = [short(a) for a in answers([(kind, text_of(kind, t["changes"], t["format"]), t.get("options", ())) for t in tasks], CABAL)]
                    with open(kept, "w") as f: json.dump(want, f)
                with open(kept) as f: want = json.load(f)
        got = answers([(kind, text_of(kind, t["changes"], t["format"]), t.get("options", ())) for t in tasks], OURS)
        if not chance: got = [short(a) for a in got]
        fine = compare(tasks, want, got, shown) and fine
    sys.exit(0 if fine else 1)

if __name__ == "__main__": main()
