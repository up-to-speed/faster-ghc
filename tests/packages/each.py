#!/usr/bin/env python3
"""each.py PROJECT [-j N] [-k DIR] [MODULE..]: compiles every module of a project again with `ghc -c` and compares its interface file and its object with those that
fhc's exact compiler left in dist-newstyle/fhc/exact.

GHC gets the options that fhc gives it for a single module, with its own C preprocessor and assembler, and reads the interfaces and objects that fhc wrote for the other modules: so a difference in
one module doesn't spread to those that import it. For a component with several modules GHC starts only once, and compiles each module in a copy of itself (`forks.hs`). If the project is built with options such as `-ddump-splices -ddump-to-file`, the files with dumps are compared, too. -k keeps
GHC's files in DIR. Prints one line for each module that differs, and a summary."""
import difflib, functools, glob, hashlib, json, os, re, shutil, struct, subprocess, sys, tempfile, threading
from concurrent.futures import Future, ThreadPoolExecutor

GHC = os.environ.get('GHC') or shutil.which('ghc') or sys.exit('this needs GHC 9.8.4: put it on PATH, or its file name in GHC')
# The environment that GHC gets, if not this program's own.
ENVIRONMENT = None
# `_LcAbC_info`, `_sX1_closure`, `lvl_rX2`: the number of a local name is a letter and digits to base 62.
NUMBER = re.compile(rb'(?<![0-9A-Za-z])(_?L?)([a-zA-Z])[0-9a-zA-Z]+(?=_|$)')
NAMES_FILES = 'names files'
# `TH.dump-splices`, `Main.thr.dump-splices` and `TH.th.hs`: how the code was compiled can be a part of the name.
DUMP = re.compile(r'(?:\.(?:thr|debug|p|dyn)(?:_(?:thr|debug|p|dyn))*)?\.(dump-[\w-]+|th\.hs)$')


def read(path):
    with open(path, 'rb') as f: return f.read()


def shape(data):
    """An object file without the numbers in local names: sections with their references, and symbols."""
    if data[:4] == b'\x7fELF': return shape_of_elf(data)
    if data[:4] != b'\xcf\xfa\xed\xfe': return data
    at, sections, symbols = 32, [], []
    for _ in range(struct.unpack_from('<I', data, 16)[0]):
        command, size = struct.unpack_from('<II', data, at)
        if command == 0x19:
            for i in range(struct.unpack_from('<I', data, at + 64)[0]):
                s = at + 72 + 80 * i
                sections.append((data[s:s + 32],) + struct.unpack_from('<QQIIIII', data, s + 32))
        elif command == 2:
            symoff, count, stroff = struct.unpack_from('<III', data, at + 8)
            for i in range(count):
                strx, kind, section, desc, value = struct.unpack_from('<IBBHQ', data, symoff + 16 * i)
                name = data[stroff + strx:data.index(b'\0', stroff + strx)]
                symbols.append((name if kind & 1 else NUMBER.sub(rb'\1\2#', name), kind, section, desc, value))
        at += size
    out = []
    for name, address, size, offset, align, relocations, count, flags in sections:
        zero = flags & 0xff == 1
        refs = []
        for i in range(count):
            place, word = struct.unpack_from('<iI', data, relocations + 8 * i)
            refs.append((place, word >> 24, symbols[word & 0xffffff] if word >> 27 & 1 else word & 0xffffff))
        out.append((name, address, size, align, flags, b'' if zero else data[offset:offset + size], refs))
    return out, symbols


def shape_of_elf(data):
    at, = struct.unpack_from('<Q', data, 40)
    count, names = struct.unpack_from('<HH', data, 60)
    # name, type, flags, address, offset, size, link, info, alignment, size of an entry
    heads = [struct.unpack_from('<IIQQQQIIQQ', data, at + 64 * i) for i in range(count)]
    def text(table, i):
        start = heads[table][4] + i
        return data[start:data.index(b'\0', start)]
    symbols, out = [], []
    for h in heads:
        if h[1] != 2: continue
        for name, info, other, section, value, size in struct.iter_unpack('<IBBHQQ', data[h[4]:h[4] + h[5]]):
            name = text(h[6], name)
            symbols.append((name if info >> 4 else NUMBER.sub(rb'\1\2#', name), info, other, section, value, size))
    for h in heads:
        if h[1] in (2, 3): continue
        inside = b'' if h[1] == 8 else data[h[4]:h[4] + h[5]]
        if h[1] == 4: inside = [(place, what & 0xffffffff, symbols[what >> 32], more) for place, what, more in struct.iter_unpack('<QQq', inside)]
        out.append((text(names, h[0]), h[1], h[2], h[5], h[6:], inside))
    return out, symbols


def shown(path):
    text = subprocess.run([GHC, '--show-iface', path], capture_output=True, text=True, errors='replace').stdout
    return text.split('\n')


def lines_that_differ(a, b, most):
    x, y = shown(a), shown(b)
    in_x, in_y = set(x), set(y)
    return ['      GHC  ' + l for l in x if l not in in_y][:most] + ['      fhc  ' + l for l in y if l not in in_x][:most]


def dumps_of(folder, module):
    """The files with dumps of a module, whose path without `.hs` is `module`: {the end of the name: the text}."""
    place, name = os.path.split(os.path.join(folder, module))
    found = {}
    for f in os.listdir(place) if os.path.isdir(place) else []:
        if (kind := DUMP.search(f)) and f[:kind.start()] == name: found[kind[1]] = read(place + '/' + f).decode('utf-8', 'replace')
    return found


def limited(*words):
    """A command with the largest stack that there is. It finds `PWD` as in `ENVIRONMENT`, though it starts elsewhere: that is what a splice in fhc's build reads."""
    return ['bash', '-c', 'ulimit -s 65520; PWD=$0; exec "$@"', (ENVIRONMENT or os.environ).get('PWD', os.getcwd()), *words]


class Forks:
    """A GHC that has read a component's options and package databases, and compiles each of its modules in a copy of itself (`forks.hs`)."""
    # Where `forks.hs` is compiled, and GHC's folder with libraries
    program = folder = ''

    @classmethod
    def prepare(cls, place):
        """Compiles `forks.hs` to a program in the folder `place`, if it isn't there yet. Without the program, `ghc -c` compiles each module."""
        source = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'forks.hs')
        program = '%s/forks-%s' % (place, hashlib.sha256(read(source) + GHC.encode()).hexdigest()[:12])
        if not os.path.exists(program):
            with tempfile.TemporaryDirectory(dir=place) as d:
                r = subprocess.run([GHC, '-v0', '-O0', '-dynamic', '-threaded', '-with-rtsopts=-A64m', '-package-env', '-', '-package', 'ghc', '-package', 'unix', '-outputdir', d, source, '-o', d + '/forks'],
                                   env=ENVIRONMENT, capture_output=True, text=True, errors='replace')
                if r.returncode: print('GHC cannot compile forks.hs, so it starts for each module:', r.stderr.strip()[:300], file=sys.stderr); return
                os.rename(d + '/forks', program)
        cls.program, cls.folder = program, subprocess.run([GHC, '--print-libdir'], env=ENVIRONMENT, capture_output=True, text=True).stdout.strip()

    def __init__(self, words, cwd):
        self.lock, self.waiting, self.count, self.ended = threading.Lock(), {}, 0, False
        # Without this, macOS ends a copy that loads one of Apple's libraries for a splice.
        env = {**(ENVIRONMENT or os.environ), 'OBJC_DISABLE_INITIALIZE_FORK_SAFETY': 'YES'}
        self.process = subprocess.Popen(limited(self.program, self.folder, '@' + words), cwd=cwd, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                        stderr=subprocess.DEVNULL, text=True)
        threading.Thread(target=self.listen, daemon=True).start()

    def listen(self):
        for line in self.process.stdout:
            number, code = line.split('\t')
            self.waiting.pop(int(number)).set_result(int(code))
        with self.lock:
            self.ended = True
            for f in self.waiting.values(): f.set_result(None)

    def compile(self, file, says, outputs, dumps='', ifaces='', objects=(), more=()):
        """How `ghc -c` went for a file, or None if this GHC has ended, or if something ended the copy. `outputs` are one or two pairs: the interface and the object file to write.
        `more` are options besides those of the component."""
        said = Future()
        with self.lock:
            if self.ended: return None
            self.count += 1
            self.waiting[self.count] = said
            try:
                names = [w for i, o in outputs for w in (o, i)]
                self.process.stdin.write('\t'.join([str(self.count), file, dumps, ifaces, says, ' '.join(objects), *names, *[''] * (4 - len(names)), ' '.join(more)]) + '\n')
                self.process.stdin.flush()
            except OSError: return None
        code = said.result()
        return None if code is None or code < 0 else subprocess.CompletedProcess([], code, '', read(says).decode(errors='replace'))

    def end(self):
        try: self.process.stdin.close()
        except OSError: pass
        self.process.wait()


@functools.lru_cache(None)
def options_in(file): return read(file).decode().split('\n')


class Module:
    # What the names of its files end in: interfaces, and in the same order objects
    kinds = [('dyn_hi', 'dyn_o')]

    def __init__(self, unit, m, words, out):
        self.name, self.file, self.boot = m['name'], m['file'], m['boot']
        # How GHC names the file when cabal calls it, for example `./Data/Shape.hs`: that is in strings of the program.
        self.named = m['named']
        self.iface, self.object, self.words = m['iface'], m['object'], words
        self.dir, self.out = unit['dir'], '%s/%s/%s%s' % (out, unit['id'], m['name'], '-boot' if m['boot'] else '')
        self.unit = unit
        # The object files of the project's other components that this one uses, and whether GHC needed them for a splice
        self.below, self.helped = [], False
        # How the files with dumps compare, and lines about those that differ
        self.dumps, self.in_dumps = 'same', []
        # Whether its interface is GHC's but for the names of files with code that a splice ran
        self.names_files = False
        # Whether the build compiles it twice in the same place. GHC reads the interface that lies there, also with `-fforce-recomp`, and that moves its numbers.
        self.twice = False
        # The GHC for all modules of the component, if there is one
        self.forks = None

    def given(self):
        """A hash of what GHC gets for it, without the interfaces of other modules"""
        what = [GHC.encode(), self.name.encode(), str(self.boot).encode(), self.named.encode(), read(self.words), read(os.path.join(self.dir, self.file))]
        if self.twice: what.append(b'twice')
        return hashlib.sha256(b'\0'.join(what)).hexdigest()[:32]

    def hashes(self):
        """Those of fhc's files"""
        return [hashlib.sha256(read(f)).hexdigest()[:32] for (iface, _), (object_, _) in self.files('') for f in ((iface,) if self.boot else (iface, object_))]

    def files(self, out):
        """Pairs of its files, interface and object: fhc's, and GHC's that are named `out`"""
        return [((self.iface, f'{out}.{i}'), (self.object, f'{out}.{o}')) for i, o in self.kinds]

    def by_ghc(self, out, dumps='', ifaces=''):
        """What GHC says when it writes the module's files, named `out`. `dumps` is a folder for files with dumps, and in `ifaces` it finds the interfaces of other modules."""
        for (mine, theirs), (_, object_) in self.files(out):
            # GHC would leave files from an earlier comparison as they are.
            for f in (theirs, object_):
                if os.path.exists(f): os.remove(f)
            # GHC looks for the interface of the module's own hs-boot file beside the interface that it writes.
            if not self.boot and os.path.exists(mine + '-boot'): shutil.copyfile(mine + '-boot', theirs + '-boot')
        def run(objects):
            outputs = [(f'{out}.{i}', f'{out}.{o}') for i, o in self.kinds]
            if self.forks:
                r = self.forks.compile(self.named, out + '.says', outputs, dumps, ifaces, objects)
                if r: return r
            options = [w for option, value in (('-dumpdir', dumps), ('-hidir', ifaces)) if value for w in (option, value)]
            names = [w for n, (i, o) in enumerate(outputs) for w in ('-dyno' if n else '-o', o, '-dynohi' if n else '-ohi', i)]
            return subprocess.run(limited(GHC, '-c', '-v0', '@' + self.words, *options, self.named, *objects, *names),
                                  cwd=self.dir, env=ENVIRONMENT, capture_output=True, text=True, errors='replace')
        r = run([])
        # A splice that runs code of another component of the project
        if r.returncode and self.below and 'find the following symbol' in r.stderr: r, self.helped = run(self.below), True
        return run([]) if self.twice and not r.returncode else r

    def is_optimized(self):
        """Whether GHC optimizes it, because its package or the module itself asks for that"""
        asked = [w for w in options_in(self.words) if re.fullmatch(r'-O\d?', w)]
        try: head = read(os.path.join(self.dir, self.file))[:20000].decode(errors='replace')
        except OSError: head = ''
        for words in re.findall(r'\{-#\s*OPTIONS(?:_GHC)?\s(.*?)#-\}', head, re.S): asked += [w for w in words.split() if re.fullmatch(r'-O\d?', w)]
        return bool(asked) and asked[-1] != '-O0'

    def compare(self, most=6):
        """How the files differ from GHC's: a pair of words, and lines to print, `most` of each compiler's."""
        os.makedirs(os.path.dirname(self.out), exist_ok=True)
        # Its files with dumps get a folder of their own, else they would replace those of fhc.
        given = read(self.words).decode().split('\n')
        dumps = given[given.index('-dumpdir') + 1] if '-dumpdir' in given else ''
        r = self.by_ghc(self.out, self.out + '.dumps' if dumps else '')
        # The second is what GHC says all the time when Rosetta runs it.
        if r.returncode: return 'GHC fails', '', [l for l in r.stderr.split('\n') if l.strip() and 'setlocale: ' not in l and 'Ticker: poll failed' not in l][:8]
        notes, iface, object_ = [], 'same', 'same'
        for (mine, theirs), _ in self.files(self.out):
            if iface != 'same' or read(mine) == read(theirs): continue
            iface, notes = 'different', lines_that_differ(theirs, mine, 1000)
            # fhc's interface names the files with the code that a splice ran. GHC's doesn't if they came on its command line, or if they belong to a package that GHC
            # itself is linked with, such as filepath: then it runs its own copy.
            if all(re.search(r'  interface hash: |^      fhc  addDependentFile ".*/dist-newstyle/fhc/', l) for l in notes): iface, notes, self.names_files = 'same', [], True
            notes = [l for who in ('      GHC', '      fhc') for l in [l for l in notes if l.startswith(who)][:most]]
        if self.boot: return iface, 'same', notes
        if dumps:
            path = os.path.splitext(os.path.normpath(self.named))[0]
            mine, theirs = dumps_of(dumps, path), dumps_of(self.out + '.dumps', path)
            self.dumps, self.in_dumps = 'same' if mine == theirs else 'different', []
            for kind in sorted(mine.keys() | theirs.keys()):
                a, b = theirs.get(kind), mine.get(kind)
                if a is None or b is None: self.in_dumps.append(f'      {kind}: only {"fhc" if a is None else "GHC"} writes it')
                elif a != b: self.in_dumps += [f'      {kind}:', *('      ' + l for l in list(difflib.unified_diff(a.split('\n'), b.split('\n'), 'GHC', 'fhc', lineterm='', n=1))[:5 * most])]
        return iface, how_alike([pair for _, pair in self.files(self.out)]), notes


def how_alike(pairs):
    """How object files differ: 'same', 'numbers' for those in local names, or 'different'."""
    pairs = [(read(a), read(b)) for a, b in pairs]
    return 'same' if all(a == b for a, b in pairs) else 'numbers' if all(a == b or shape(a) == shape(b) for a, b in pairs) else 'different'


def compare_all(modules, jobs, every=None, known=None):
    """What `Module.compare` finds about each of these modules, `jobs` at a time, with a second look. `every` has all modules of the project, if these are only some of them.
    `known` has the hashes of files that turned out to be as GHC makes them, by `Module.given`, and `NAMES_FILES` behind those of a module with `names_files`. A module for which fhc has written the same
    ones again needs no GHC. Those of others are added."""
    given = {i: m.given() for i, m in enumerate(modules)} if known is not None else {}
    found = {}
    for i, g in given.items():
        if g not in known or [h for h in known[g] if h != NAMES_FILES] != modules[i].hashes(): continue
        found[i], modules[i].names_files = ('same', 'same', []), NAMES_FILES in known[g]
    with ThreadPoolExecutor(jobs) as pool:
        for words in dict.fromkeys(m.words for i, m in enumerate(modules) if i not in found):
            mine = [(i, m) for i, m in enumerate(modules) if m.words == words and i not in found]
            forks = Forks(words, mine[0][1].dir) if Forks.program else None
            for _, m in mine: m.forks = forks
            try: found.update(zip((i for i, _ in mine), pool.map(Module.compare, (m for _, m in mine))))
            finally:
                if forks: forks.end()
                for _, m in mine: m.forks = None
    result = third_look(modules, second_look(modules, [found[i] for i in range(len(modules))], every or modules))
    if known is not None: known.update({given[i]: m.hashes() + [NAMES_FILES] * m.names_files for i, m in enumerate(modules) if (*result[i][:2], m.dumps) == ('same', 'same', 'same')})
    return result


def second_look(modules, found, every):
    """What `Module.compare` has found about each of these modules, after a second look at components with modules that import each other in a circle.

    With cabal, one run of `ghc --make` compiles a component. If it has compiled a module before one that reaches only the module's `hs-boot` file, it gives the latter the module
    itself, and so does fhc. `ghc -c` reads the interface of the `hs-boot` file. So if something differs in such a component, `ghc --make` compiles it, too, in a folder of its own.
    That shows the order, and with it which interfaces GHC had when it came to a module: with those, `ghc -c` compiles the module once more. What `ghc --make` itself has written can't be
    compared: it numbers things on from module to module. And what it has read of another package it keeps as the first module needed it, so a module that asks for `-O2` itself doesn't
    see the unfoldings there if one without `-O` came before."""
    found, circles = list(found), {m.words for m in every if m.boot}
    for words in {m.words for m, f in zip(modules, found) if m.words in circles and f[:2] != ('same', 'same')}:
        mine = [(i, m) for i, m in enumerate(modules) if m.words == words]
        # The order in which `ghc --make` compiles them depends on which there are.
        others = [m for m in every if m.words == words]
        whole, targets = os.path.dirname(mine[0][1].out) + '/whole', [m.file if m.name == 'Main' else m.name for m in others if not m.boot]
        shutil.rmtree(whole, ignore_errors=True)
        interface, object_ = mine[0][1].kinds[0]
        subprocess.run(limited(GHC, '--make', '-j1', '-v0', '-no-link', '@' + words, '-outputdir', whole, '-hisuf', interface, '-osuf', object_, *targets,
                        *mine[0][1].below), cwd=mine[0][1].dir, env=ENVIRONMENT, capture_output=True)
        def when(m):
            path = '%s/%s.%s%s' % (whole, m.name.replace('.', '/'), interface, '-boot' if m.boot else '')
            return os.stat(path).st_mtime_ns if os.path.exists(path) else None
        there, boots = {o.name: o for o in others if not o.boot}, {o.name: o for o in others if o.boot}
        forks = Forks(words, mine[0][1].dir) if Forks.program else None
        for i, m in mine:
            if found[i][:2] == ('same', 'same') or not when(m): continue
            # A folder with the interfaces. For a module with an `hs-boot` file `ghc --make` knows one of two, whoever asks: the module's own if it has compiled it by then, else that of the `hs-boot`
            # file. `ghc -c` may ask for either: for the module's own if nothing that it imports says that there is an `hs-boot` file.
            had = m.out + '.had'
            shutil.rmtree(had, ignore_errors=True)
            for o in others:
                if o.name == m.name: continue
                known = there[o.name] if o.name in there and (when(there[o.name]) or when(m)) < when(m) else boots.get(o.name, o)
                for (file, _), _ in known.files(''):
                    link = '%s/%s%s%s' % (had, o.name.replace('.', '/'), re.search(r'\.(dyn_)?hi', os.path.basename(file))[0], '-boot' if o.boot else '')
                    os.makedirs(os.path.dirname(link), exist_ok=True)
                    os.symlink(file, link)
            m.forks = forks
            if m.by_ghc(m.out + '.again', ifaces=had).returncode: continue
            pairs = m.files(m.out + '.again')
            wrong = [(theirs, mine) for (mine, theirs), _ in pairs if read(mine) != read(theirs)]
            found[i] = 'different' if wrong else 'same', 'same' if m.boot else how_alike([pair for _, pair in pairs]), lines_that_differ(*wrong[0], 20) if wrong else []
        if forks: forks.end()
    return found


def third_look(modules, found):
    """What is known about each of these modules, after GHC has compiled those that differ twice, in the same way both times. If its own files differ, too, there is nothing to compare: a splice can ask
    for the time or for random numbers. Then both words are 'random'."""
    found = list(found)
    left = [(i, m) for i, m in enumerate(modules) if found[i][0] != 'GHC fails' and found[i][:2] != ('same', 'same')]
    for words in dict.fromkeys(m.words for _, m in left):
        mine = [(i, m) for i, m in left if m.words == words]
        forks = Forks(words, mine[0][1].dir) if Forks.program else None
        for i, m in mine:
            m.forks = forks
            failed = m.by_ghc(m.out + '.twice').returncode
            m.forks = None
            if failed: continue
            twice = [(a, b) for first, second in zip(m.files(m.out), m.files(m.out + '.twice')) for (_, a), (_, b) in zip(first, second)]
            if any(read(a) != read(b) for a, b in twice if os.path.exists(a) and os.path.exists(b)): found[i] = 'random', 'random', []
        if forks: forks.end()
    return found


@functools.lru_cache(None)
def with_its_own_tools(words, out):
    """GHC's words for a component, in a file in the folder `out`. To save time, fhc has GHC call fhc itself for the C preprocessor and the assembler. Here GHC calls its own, so that a mistake in fhc's
    shows, too."""
    given, kept = read(words).decode().split('\n'), []
    while given:
        w = given.pop(0)
        if w == '-pgma' or w == '-pgmP' and '/fhc\\ --cpp\\ ' in given[0]: given.pop(0)
        elif not re.fullmatch(r'-opta(--assemble|-Qunused-arguments|--oldest-macos=\d+)', w): kept.append(w)
    os.makedirs(out, exist_ok=True)
    file = '%s/%s' % (out, os.path.basename(words))
    with open(file, 'w') as f: f.write('\n'.join(kept))
    return file


def modules_of(project, out):
    """What fhc's exact compiler has compiled in the project; GHC's files are to go into the folder `out`."""
    exact = project + '/dist-newstyle/fhc/exact'
    order = json.load(open(exact + '/order.json'))
    units, objects = {u['id']: u for u in order['units']}, {}
    words = {i: with_its_own_tools('%s/%s.words' % (exact, order['units'][i]['id']), out) for i in {m['unit'] for m in order['modules']}}
    modules = [Module(order['units'][m['unit']], m, words[m['unit']], out) for m in order['modules']]
    for m in modules:
        if not m.boot and m.object and os.path.exists(m.object): objects.setdefault(m.unit['id'], []).append(m.object)
    def below(unit, seen):
        for d in unit['depends']:
            if d in units and d not in seen:
                seen.append(d)
                below(units[d], seen)
        return seen
    # Links to them, because GHC takes only files that end in `.o` for object files
    links = {}
    def linked(o):
        if o not in links:
            links[o] = '%s/objects/%d.o' % (out, len(links))
            os.makedirs(out + '/objects', exist_ok=True)
            if os.path.islink(links[o]): os.remove(links[o])
            os.symlink(o, links[o])
        return links[o]
    # A splice can run a component's C code, too.
    def foreign(unit): return sorted(glob.glob('%s/dist-newstyle/fhc/o*/%s/gen/foreign/**/*.o' % (glob.escape(project), unit), recursive=True))
    code = {i: [linked(o) for d in below(u, []) for o in objects.get(d, []) + foreign(d)] for i, u in units.items()}
    for m in modules: m.below = code[m.unit['id']]
    return [m for m in modules if os.path.exists(m.iface)]


def main():
    words, jobs, keep, project = sys.argv[1:], 4, None, None
    names = []
    while words:
        w = words.pop(0)
        if w == '-j': jobs = int(words.pop(0))
        elif w == '-k': keep = os.path.abspath(words.pop(0))
        elif project is None: project = os.path.abspath(w)
        else: names.append(w)
    with tempfile.TemporaryDirectory() as temporary:
        every = modules_of(project, keep or temporary)
        modules = [m for m in every if not names or m.name in names]
        count = {}
        Forks.prepare(temporary)
        for m, (iface, object_, notes) in zip(modules, compare_all(modules, jobs, every)):
            count['interface ' + iface] = count.get('interface ' + iface, 0) + 1
            if object_: count['object ' + object_] = count.get('object ' + object_, 0) + 1
            if m.dumps != 'same': count['dumps ' + m.dumps] = count.get('dumps ' + m.dumps, 0) + 1
            if iface != 'same' or object_ == 'different' or m.dumps != 'same':
                print('%s%s: interface %s, object %s%s' % (m.name, ' (boot)' if m.boot else '', iface, object_, '' if m.dumps == 'same' else ', dumps ' + m.dumps))
                for l in notes + m.in_dumps: print(l[:300])
        print('%d modules: %s' % (len(modules), ', '.join('%s %d' % x for x in sorted(count.items()))))


if __name__ == '__main__': main()
