#!/usr/bin/env python3
"""run.py [OPTIONS] [KIND[/MODULE]..]: compiles small modules about everything that GHC's own libraries export, with `ghc -c` and with fhc, and compares interfaces, objects and messages.
A package uses a small part of these libraries. This suite has fhc read all of it, and what the compiler reads, and when, decides about the numbers in the names of an object.

The kinds of modules (all, if none is given; `modules.py` makes them from what `List.hs` finds in the libraries):

  matches       functions that match the constructors of a data type, some of them with clauses that are missing or too many
  records       values of a record without some fields, updates, and matches by field
  values        40 values of a library module, each bound once more without a signature
  calls         the functions among these, called with all their arguments. With --option=-O this reads their unfoldings
  classes       an instance without methods
  instances     20 instances, each asked for at its own type
  exports       a library module exported once more as a whole
  deriving      types with a field of a library type that derive all there is to derive
  reify         what a splice hears about a type, a class or a family
  reify-values  the same for 40 values and constructors

MODULE is a module's name (`matches/M0697`) or a part of what it is about (`matches/CheckAction`). Prints a line for each module that isn't as GHC has it, and a summary. GHC's answers stay
in out/libraries: the first run has GHC compile 16,000 modules, which takes about 13 minutes with eight processes; the next ones need fhc only.

  -j N        processes at once (default 4)
  --fhc FILE  the compiler (default out/fhc)
  --option O  one more option for both, as in --option=-O
  --keep      leaves the files of both in out/libraries/files/KIND/MODULE
  --lines N   lines of different messages for each module (default 6)
  --list      only prints the modules and what they are about"""
import collections, difflib, hashlib, importlib.util, json, os, re, shutil, subprocess, sys, tempfile, threading
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.realpath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = ROOT + '/out/libraries'
spec = importlib.util.spec_from_file_location('modules', HERE + '/modules.py')
modules = importlib.util.module_from_spec(spec)
sys.dont_write_bytecode = True
spec.loader.exec_module(modules)

o, keep, only_list, options, wanted, args = {'j': '4', 'fhc': ROOT + '/out/fhc', 'lines': '6'}, False, False, [], [], sys.argv[1:]
while args:
    a, _, value = args.pop(0).partition('=')
    if a == '--keep': keep = True
    elif a == '--list': only_list = True
    elif a.startswith('-'):
        a = a.lstrip('-')
        if a not in [*o, 'option'] or not value and not args: print(__doc__); sys.exit(2)
        value = value or args.pop(0)
        if a == 'option': options.append(value)
        else: o[a] = value
    else: wanted.append(a)
if any(w.split('/')[0] not in modules.KINDS for w in wanted): print(__doc__); sys.exit(2)
GHC = os.environ.get('GHC') or shutil.which('ghc') or sys.exit('this needs GHC 9.8.4: put it on PATH, or its file name in GHC')
FHC, LINES = os.path.abspath(o['fhc']), int(o['lines'])
# fhc's caches and logs belong there and not in the user's folders.
OWN = {**os.environ, 'HOME': OUT + '/home', 'FHC_CACHE': OUT + '/cache', 'FHC_HOME': ROOT, 'FHC_GHC': GHC, 'FHC_GHC_ONLY': '1', 'FHC_GHC_WHY': '1'}
OWN.pop('LINES', None)
for name in ('list', 'home', 'tmp'): os.makedirs(f'{OUT}/{name}', exist_ok=True)
LEFT = 'ghc: the real GHC does this: '


def run(command, cwd=OUT):
    try: r = subprocess.run(command, cwd=cwd, env=OWN, capture_output=True, text=True, errors='replace', timeout=600)
    except subprocess.TimeoutExpired: return 1, 'no answer in ten minutes\n'
    return r.returncode, r.stdout + r.stderr


def hash_of(text): return hashlib.sha256(text.encode() if isinstance(text, str) else text).hexdigest()[:32]


def libraries():
    """What the lister says about GHC's libraries. It runs again when it or GHC has changed."""
    known = f'{OUT}/list/{hash_of(open(HERE + "/List.hs").read() + os.path.realpath(GHC))}'
    if not os.path.exists(known):
        # The program is large: it has all of GHC in it.
        with tempfile.TemporaryDirectory(dir=OUT + '/tmp') as folder:
            for command in ([GHC, '-v0', '-O0', '-package', 'ghc', '-outputdir', folder, '-o', folder + '/list', HERE + '/List.hs'], [GHC, '--print-libdir'], [folder + '/list']):
                code, said = run(command if command[0] == GHC else [*command, said.strip()])
                if code: sys.exit(said)
        open(known, 'w').write(said)
    return modules.Library(open(known).read())


class Kept:
    """Answers of GHC that stay from run to run, by the hash of the question."""
    def __init__(self, name):
        self.file, self.lock, self.new = f'{OUT}/{name}.json', threading.Lock(), 0
        self.known = json.load(open(self.file)) if os.path.exists(self.file) else {}

    def get(self, key, ask):
        if key not in self.known:
            answer = ask()
            with self.lock:
                self.known[key] = answer
                self.new += 1
                if self.new % 200 == 0: self.save()
        return self.known[key]

    def save(self):
        open(self.file + '.new', 'w').write(json.dumps(self.known))
        os.replace(self.file + '.new', self.file)


class Module:
    def __init__(self, kind, number, about, text):
        self.kind, self.name, self.about = kind, f'M{number:04}', about
        self.text = text.replace('THIS', self.name)

    def write(self, text): open(f'{OUT}/{self.kind}/{self.name}.hs', 'w').write(text)

    def key(self, *more): return hash_of(repr((os.path.realpath(GHC), OPTIONS, self.name, self.text, *more)))

    def trimmed(self):
        """The text without what GHC refuses: a line, or a paragraph if the module has paragraphs."""
        head, _, body = self.text.partition('\n\n')
        first = head.count('\n') + 3
        parts = [p.split('\n') for p in body.rstrip('\n').split('\n\n')]
        if len(parts) == 1: parts = [[l] for l in parts[0]]
        gap = '\n' if body.count('\n\n') == 0 else '\n\n'
        for _ in range(12):
            self.write(f'{head}\n\n{gap.join(chr(10).join(p) for p in parts)}\n')
            code, said = run([GHC, '-v0', '-fno-code', '-w', *OPTIONS, '-c', self.name + '.hs'], f'{OUT}/{self.kind}')
            bad = {int(n) for n in re.findall(rf'^{self.name}\.hs:\(?(\d+)[:,]\d+[^\n]*error', said, re.M)}
            left, at = [], first
            for p in parts:
                if not any(at <= b < at + len(p) for b in bad): left.append(p)
                at += len(p) + len(gap) - 1
            if not code or len(left) == len(parts): break
            parts = left
        return f'{head}\n\n{gap.join(chr(10).join(p) for p in parts)}\n'

    def compiled(self, command, folder):
        """The hashes of the object, the interface and the messages, and the messages."""
        os.makedirs(folder)
        _, said = run([*command, '-v0', '-O0', *OPTIONS, '-c', self.name + '.hs', '-odir', folder, '-hidir', folder], f'{OUT}/{self.kind}')
        made = [f'{folder}/{self.name}.{end}' for end in ('o', 'hi')]
        return [hash_of(open(f, 'rb').read()) if os.path.exists(f) else '' for f in made] + [hash_of(said)], said

    def verdict(self):
        """What differs, and lines about it."""
        folder = f'{OUT}/files/{self.kind}/{self.name}' if keep else tempfile.mkdtemp(dir=OUT + '/tmp')
        if keep: shutil.rmtree(folder, ignore_errors=True)
        try:
            if self.kind in modules.TRIMMED: self.text = TRIMMED[self.kind].get(self.key('trimmed'), self.trimmed)
            self.write(self.text)
            real = ANSWERS[self.kind].get(self.key(), lambda: self.compiled([GHC], folder + '/first')[0])
            ours, said = self.compiled([FHC, '--as-ghc'], folder + '/fhc')
            if keep or real != ours: _, there = self.compiled([GHC], folder + '/ghc')
            if real == ours: return ('the same' if real[0] else 'refused in the same words'), []
            if said.startswith(LEFT): return 'left to GHC', [said[len(LEFT):].strip()]
            what = 'fhc refuses it' if not ours[0] and real[0] else 'fhc accepts it' if ours[0] and not real[0] else ', '.join(w for w, a, b in zip(('object', 'interface', 'messages'), real, ours) if a != b)
            return what, [l for l in difflib.unified_diff(there.split('\n'), said.split('\n'), 'GHC', 'fhc', n=0, lineterm='') if not l.startswith(('---', '+++', '@@'))]
        finally:
            if not keep: shutil.rmtree(folder, ignore_errors=True)


library = libraries()
OPTIONS = ['-Wall'] + [w for p in library.hidden() for w in ('-package', p)] + options
ANSWERS, TRIMMED = ({kind: Kept(kind + ending + ''.join(options)) for kind in modules.KINDS} for ending in ('', '-trimmed'))
chosen = []
for kind, make in modules.KINDS.items():
    words = [w.partition('/')[2] for w in wanted if w.split('/')[0] == kind]
    if wanted and not words: continue
    os.makedirs(f'{OUT}/{kind}', exist_ok=True)
    chosen += [m for m in (Module(kind, n, *x) for n, x in enumerate(make(library), 1)) if '' in words or not wanted or any(w == m.name or not re.fullmatch(r'M\d+', w) and w in m.about for w in words)]
if only_list:
    for m in chosen: print(f'{m.kind}/{m.name} {m.about}')
    sys.exit()
counts = collections.defaultdict(collections.Counter)
with ThreadPoolExecutor(int(o['j'])) as pool:
    for m, (what, lines) in zip(chosen, pool.map(Module.verdict, chosen)):
        counts[m.kind][what] += 1
        if what in ('the same', 'refused in the same words'): continue
        print(f'{m.kind}/{m.name} {m.about}: {what}', flush=True)
        for l in lines[:LINES]: print('    ' + l[:200], flush=True)
for kept in [*ANSWERS.values(), *TRIMMED.values()]:
    if kept.new: kept.save()
for kind, c in counts.items(): print(f'{kind}: {sum(c.values()):,} modules: ' + ', '.join(f'{n:,} {what}' for what, n in c.most_common()))
sys.exit(any(what not in ('the same', 'refused in the same words', 'left to GHC') for c in counts.values() for what in c))
