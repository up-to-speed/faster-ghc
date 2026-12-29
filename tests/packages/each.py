#!/usr/bin/env python3
"""each.py PROJECT [-j N] [-k DIR] [MODULE..]: compiles every module of a project again with `ghc -c` and compares its interface file and its object with those that
fhc's exact compiler left in dist-newstyle/fhc/exact.

GHC gets the options that fhc gives it for a single module, and reads the interfaces and objects that fhc wrote for the other modules: so a difference in one module
doesn't spread to those that import it. If the project is built with options such as `-ddump-splices -ddump-to-file`, the files with dumps are compared, too. -k keeps
GHC's files in DIR. Prints one line for each module that differs, and a summary."""
import difflib, json, os, re, shutil, struct, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

GHC = os.environ.get('GHC') or shutil.which('ghc') or sys.exit('this needs GHC 9.8.4: put it on PATH, or its file name in GHC')
# The environment that GHC gets, if not this program's own.
ENVIRONMENT = None
# `_LcAbC_info`, `_sX1_closure`, `lvl_rX2`: the number of a local name is a letter and digits to base 62.
NUMBER = re.compile(rb'(?<![0-9A-Za-z])(_?L?)([a-zA-Z])[0-9a-zA-Z]+(?=_|$)')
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


class Module:
    def __init__(self, unit, m, words, out):
        self.name, self.file, self.boot = m['name'], m['file'], m['boot']
        self.iface, self.object, self.words = m['iface'], m['object'], words
        self.dir, self.out = unit['dir'], '%s/%s/%s%s' % (out, unit['id'], m['name'], '-boot' if m['boot'] else '')
        self.unit = unit
        # The object files of the project's other components that this one uses, and whether GHC needed them for a splice
        self.below, self.helped = [], False
        # How the files with dumps compare, and lines about those that differ
        self.dumps, self.in_dumps = 'same', []

    def by_ghc(self, out, options=()):
        """What GHC says when it writes the module's files, named `out`."""
        # GHC looks for the interface of the module's own hs-boot file beside the interface that it writes.
        if not self.boot and os.path.exists(self.iface + '-boot'): shutil.copyfile(self.iface + '-boot', out + '.dyn_hi-boot')
        # As the driver names it: it is in strings of the program.
        file = os.path.relpath(self.file, self.dir) if self.file.startswith(self.dir + '/') else self.file
        def run(objects): return subprocess.run(['bash', '-c', 'ulimit -s 65520; exec "$@"', '-', GHC, '-c', '-v0', '@' + self.words, *options, file, *objects, '-o', out + '.dyn_o', '-ohi', out + '.dyn_hi'],
                                                cwd=self.dir, env=ENVIRONMENT, capture_output=True, text=True, errors='replace')
        r = run([])
        # A splice that runs code of another component of the project
        if r.returncode and self.below and 'find the following symbol' in r.stderr: r, self.helped = run(self.below), True
        return r

    def compare(self, most=6):
        """How the files differ from GHC's: a pair of words, and lines to print, `most` of each compiler's."""
        os.makedirs(os.path.dirname(self.out), exist_ok=True)
        file = os.path.relpath(self.file, self.dir) if self.file.startswith(self.dir + '/') else self.file
        # Its files with dumps get a folder of their own, else they would replace those of fhc.
        given = read(self.words).decode().split('\n')
        dumps = given[given.index('-dumpdir') + 1] if '-dumpdir' in given else ''
        apart = ['-dumpdir', self.out + '.dumps'] if dumps else []
        r = self.by_ghc(self.out, apart)
        # The second is what GHC says all the time when Rosetta runs it.
        if r.returncode: return 'GHC fails', '', [l for l in r.stderr.split('\n') if l.strip() and 'setlocale: ' not in l and 'Ticker: poll failed' not in l][:8]
        notes = []
        mine, theirs = read(self.iface), read(self.out + '.dyn_hi')
        iface = 'same' if mine == theirs else 'different'
        if mine != theirs:
            notes = lines_that_differ(self.out + '.dyn_hi', self.iface, 1000 if self.helped else most)
            # fhc's interface names the files with the code that a splice ran, GHC's doesn't if they came on its command line.
            if self.helped and all(re.search(r'  interface hash: |  addDependentFile ".*/dist-newstyle/fhc/', l) for l in notes): iface, notes = 'same', []
            notes = notes[:2 * most]
        if self.boot: return iface, 'same', notes
        if dumps:
            path = os.path.splitext(file)[0]
            mine, theirs = dumps_of(dumps, path), dumps_of(self.out + '.dumps', path)
            self.dumps, self.in_dumps = 'same' if mine == theirs else 'different', []
            for kind in sorted(mine.keys() | theirs.keys()):
                a, b = theirs.get(kind), mine.get(kind)
                if a is None or b is None: self.in_dumps.append(f'      {kind}: only {"fhc" if a is None else "GHC"} writes it')
                elif a != b: self.in_dumps += [f'      {kind}:', *('      ' + l for l in list(difflib.unified_diff(a.split('\n'), b.split('\n'), 'GHC', 'fhc', lineterm='', n=1))[:5 * most])]
        mine, theirs = read(self.object), read(self.out + '.dyn_o')
        object_ = 'same' if mine == theirs else 'numbers' if shape(mine) == shape(theirs) else 'different'
        return iface, object_, notes


def second_look(modules, found):
    """What `Module.compare` has found about each of these modules, after a second look at components with modules that import each other in a circle.

    With cabal, one run of `ghc --make` compiles a component. If it has compiled a module before one that reaches only the module's `hs-boot` file, it gives the latter the module
    itself, and so does fhc. `ghc -c` reads the interface of the `hs-boot` file. So if something differs in such a component, `ghc --make` compiles it, too, in a folder of its own.
    Then only the flag hash may differ, which depends on the folder, and what says where object files are. Object files of one run differ in the order of numbers: they are
    compared with those that `ghc -c` writes when it finds the interfaces that `ghc --make` had."""
    def lines(path): return [l for l in shown(path) if not re.match(r'  (flag|interface) hash: |addDependentFile |Loaded package environment ', l)]
    found, circles = list(found), {m.words for m in modules if m.boot}
    for words in {m.words for m, f in zip(modules, found) if m.words in circles and f[:2] != ('same', 'same')}:
        mine = [(i, m) for i, m in enumerate(modules) if m.words == words]
        folder = os.path.dirname(mine[0][1].out)
        whole, targets = folder + '/whole', [m.file if m.name == 'Main' else m.name for _, m in mine if not m.boot]
        shutil.rmtree(whole, ignore_errors=True)
        subprocess.run(['bash', '-c', 'ulimit -s 65520; exec "$@"', '-', GHC, '--make', '-j1', '-v0', '-no-link', '@' + words, '-outputdir', whole, '-hisuf', 'dyn_hi', '-osuf', 'dyn_o', *targets,
                        *mine[0][1].below], cwd=mine[0][1].dir, env=ENVIRONMENT, capture_output=True)
        def theirs(m): return '%s/%s.dyn_hi%s' % (whole, m.name.replace('.', '/'), '-boot' if m.boot else '')
        def when(m): return os.stat(theirs(m)).st_mtime_ns if os.path.exists(theirs(m)) else None
        for i, m in mine:
            iface, object_, notes = found[i]
            if (iface, object_) == ('same', 'same') or not when(m): continue
            if lines(theirs(m)) == lines(m.iface): iface = 'same'
            if object_ != 'same' and iface == 'same':
                # The folder with the interfaces: the module itself where it was there before this one
                had, there = m.out + '.had', {o.name: o for _, o in mine if not o.boot}
                shutil.rmtree(had, ignore_errors=True)
                for _, o in mine:
                    if o.name == m.name: continue
                    real = o.boot and o.name in there and (when(there[o.name]) or when(m)) < when(m)
                    link = '%s/%s.dyn_hi%s' % (had, o.name.replace('.', '/'), '-boot' if o.boot else '')
                    os.makedirs(os.path.dirname(link), exist_ok=True)
                    os.symlink(there[o.name].iface if real else o.iface, link)
                if m.by_ghc(m.out + '.again', ['-hidir', had]).returncode == 0:
                    a, b = read(m.object), read(m.out + '.again.dyn_o')
                    object_ = 'same' if a == b else 'numbers' if shape(a) == shape(b) else 'different'
            found[i] = iface, object_, notes
    return found


def modules_of(project, out, names=()):
    """What fhc's exact compiler has compiled in the project; GHC's files are to go into the folder `out`."""
    exact = project + '/dist-newstyle/fhc/exact'
    order = json.load(open(exact + '/order.json'))
    units, objects = {u['id']: u for u in order['units']}, {}
    modules = [Module(order['units'][m['unit']], m, '%s/%s.words' % (exact, order['units'][m['unit']]['id']), out) for m in order['modules']]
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
    code = {i: [linked(o) for d in below(u, []) for o in objects.get(d, [])] for i, u in units.items()}
    for m in modules: m.below = code[m.unit['id']]
    return [m for m in modules if (not names or m.name in names) and os.path.exists(m.iface)]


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
        modules = modules_of(project, keep or temporary, names)
        count = {}
        with ThreadPoolExecutor(jobs) as pool:
            for m, (iface, object_, notes) in zip(modules, second_look(modules, pool.map(Module.compare, modules))):
                count['interface ' + iface] = count.get('interface ' + iface, 0) + 1
                if object_: count['object ' + object_] = count.get('object ' + object_, 0) + 1
                if m.dumps != 'same': count['dumps ' + m.dumps] = count.get('dumps ' + m.dumps, 0) + 1
                if iface != 'same' or object_ == 'different' or m.dumps != 'same':
                    print('%s%s: interface %s, object %s%s' % (m.name, ' (boot)' if m.boot else '', iface, object_, '' if m.dumps == 'same' else ', dumps ' + m.dumps))
                    for l in notes + m.in_dumps: print(l[:300])
        print('%d modules: %s' % (len(modules), ', '.join('%s %d' % x for x in sorted(count.items()))))


if __name__ == '__main__': main()
