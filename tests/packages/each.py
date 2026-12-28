#!/usr/bin/env python3
"""each.py PROJECT [-j N] [-k DIR] [MODULE..]: compiles every module of a project again with `ghc -c` and compares its interface file and its object with those that
fhc's exact compiler left in dist-newstyle/fhc/exact.

GHC gets the options that fhc gives it for a single module, and reads the interfaces and objects that fhc wrote for the other modules: so a difference in one module
doesn't spread to those that import it. -k keeps GHC's files in DIR. Prints one line for each module that differs, and a summary."""
import json, os, re, shutil, struct, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

GHC = os.environ.get('GHC') or shutil.which('ghc') or sys.exit('this needs GHC 9.8.4: put it on PATH, or its file name in GHC')
# The environment that GHC gets, if not this program's own.
ENVIRONMENT = None
# `_LcAbC_info`, `_sX1_closure`, `lvl_rX2`: the number of a local name is a letter and digits to base 62.
NUMBER = re.compile(rb'(?<![0-9A-Za-z])(_?L?)([a-zA-Z])[0-9a-zA-Z]+(?=_|$)')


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


class Module:
    def __init__(self, unit, m, words, out):
        self.name, self.file, self.boot = m['name'], m['file'], m['boot']
        self.iface, self.object, self.words = m['iface'], m['object'], words
        self.dir, self.out = unit['dir'], '%s/%s/%s%s' % (out, unit['id'], m['name'], '-boot' if m['boot'] else '')

    def compare(self, most=6):
        """How the files differ from GHC's: a pair of words, and lines to print, `most` of each compiler's."""
        os.makedirs(os.path.dirname(self.out), exist_ok=True)
        # As the driver names it: it is in strings of the program.
        file = os.path.relpath(self.file, self.dir) if self.file.startswith(self.dir + '/') else self.file
        r = subprocess.run(['bash', '-c', 'ulimit -s 65520; exec "$@"', '-', GHC, '-c', '-v0', '@' + self.words, file, '-o', self.out + '.dyn_o', '-ohi', self.out + '.dyn_hi'],
                           cwd=self.dir, env=ENVIRONMENT, capture_output=True, text=True, errors='replace')
        # The second is what GHC says all the time when Rosetta runs it.
        if r.returncode: return 'GHC fails', '', [l for l in r.stderr.split('\n') if l.strip() and 'setlocale: ' not in l and 'Ticker: poll failed' not in l][:8]
        notes = []
        mine, theirs = read(self.iface), read(self.out + '.dyn_hi')
        iface = 'same' if mine == theirs else 'different'
        if mine != theirs: notes += lines_that_differ(self.out + '.dyn_hi', self.iface, most)
        if self.boot: return iface, 'same', notes
        mine, theirs = read(self.object), read(self.out + '.dyn_o')
        object_ = 'same' if mine == theirs else 'numbers' if shape(mine) == shape(theirs) else 'different'
        return iface, object_, notes


def main():
    words, jobs, keep, project = sys.argv[1:], 4, None, None
    names = []
    while words:
        w = words.pop(0)
        if w == '-j': jobs = int(words.pop(0))
        elif w == '-k': keep = os.path.abspath(words.pop(0))
        elif project is None: project = os.path.abspath(w)
        else: names.append(w)
    exact = project + '/dist-newstyle/fhc/exact'
    order = json.load(open(exact + '/order.json'))
    with tempfile.TemporaryDirectory() as temporary:
        out = keep or temporary
        modules = [Module(order['units'][m['unit']], m, '%s/%s.words' % (exact, order['units'][m['unit']]['id']), out) for m in order['modules']]
        modules = [m for m in modules if (not names or m.name in names) and os.path.exists(m.iface)]
        count = {}
        with ThreadPoolExecutor(jobs) as pool:
            for m, (iface, object_, notes) in zip(modules, pool.map(Module.compare, modules)):
                count['interface ' + iface] = count.get('interface ' + iface, 0) + 1
                if object_: count['object ' + object_] = count.get('object ' + object_, 0) + 1
                if iface != 'same' or object_ == 'different':
                    print('%s%s: interface %s, object %s' % (m.name, ' (boot)' if m.boot else '', iface, object_))
                    for l in notes: print(l[:300])
        print('%d modules: %s' % (len(modules), ', '.join('%s %d' % x for x in sorted(count.items()))))


if __name__ == '__main__': main()
