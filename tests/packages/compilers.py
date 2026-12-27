#!/usr/bin/env python3
"""compilers.py A B: compares the files of two stores that fhc filled, one with GHC and one with fhc's exact compiler (see compilers.sh).

GHC compiles many modules in one process here, and what it writes depends on what that process compiled before: the numbers in names of local symbols, the order of
references to static data, the libraries that a splice finds loaded, the order of names in documentation, and with those the hashes of files that depend on them.
Everything else has to be the same. Prints how many files differ in what, and names those that differ in more."""
import os, re, shutil, struct, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

GHC = os.environ.get('GHC') or shutil.which('ghc') or sys.exit('this needs GHC 9.8.4: put it on PATH, or its file name in GHC')
FUN_STATIC = 14


def files(store):
    out = {}
    for folder, folders, names in os.walk(store):
        if 'package.db' in folders: folders.remove('package.db')
        for n in names:
            path = os.path.join(folder, n)
            out[os.path.relpath(path, store)] = path
    return out


def read(path):
    with open(path, 'rb') as f: return f.read()


class Library:
    """A Mach-O library for arm64. `code` is what it has without its symbols, `symbols` those without the names of local ones."""

    def __init__(self, data):
        self.data, self.sections, self.symbols, names = data, [], [], []
        at, link = 32, len(data)
        for _ in range(struct.unpack_from('<I', data, 16)[0]):
            command, size = struct.unpack_from('<II', data, at)
            if command == 0x19:
                if data[at + 8:at + 24].rstrip(b'\0') == b'__LINKEDIT': link = struct.unpack_from('<Q', data, at + 40)[0]
                for i in range(struct.unpack_from('<I', data, at + 64)[0]):
                    s = at + 72 + 80 * i
                    self.sections.append((data[s:s + 16].rstrip(b'\0'),) + struct.unpack_from('<QQI', data, s + 32))
            elif command == 2:
                symoff, count, stroff = struct.unpack_from('<III', data, at + 8)
                for i in range(count):
                    strx, kind, section, desc, value = struct.unpack_from('<IBBHQ', data, symoff + 16 * i)
                    name = data[stroff + strx:data.index(b'\0', stroff + strx)]
                    self.symbols.append((name if kind & 1 else b'', kind, section, desc, value))
                    if kind & 0xe == 0xe: names.append((value, name))
            at += size
        self.names = sorted(names)
        self.code = data[min(o for _, _, _, o in self.sections if o):link]

    def at(self, address):
        """The word of 4 bytes at an address."""
        for _, start, size, offset in self.sections:
            if start <= address < start + size: return struct.unpack_from('<I', self.data, offset + address - start)[0]
        return 0

    def in_order(self):
        """The sections, with the references to static data in the order of their values: those in reference tables and in static functions. Those in tables
        come at the end, all together, because GHC splits tables of more than 16."""
        out, tables = [], []
        for name, start, size, offset in self.sections:
            if not offset: continue
            bytes_ = self.data[offset:offset + size]
            if name != b'__data':
                out.append(bytes_)
                continue
            # Without the bits that say where the next pointer is
            words = [w & ~(0xfff << 51) for w, in struct.iter_unpack('<Q', bytes_[:len(bytes_) // 8 * 8])]
            mine = [(v, n) for v, n in self.names if start <= v < start + size]
            for i, (v, n) in enumerate(mine):
                end = mine[i + 1][0] if i + 1 < len(mine) else start + size
                first, last = (v - start) // 8 + 1, (end - start) // 8
                if n.endswith(b'_srt'):
                    tables += words[first:last]
                    words[first:last] = [0] * (last - first)
                elif n.endswith(b'_closure') and self.at((words[first - 1] & (1 << 36) - 1) - 8) == FUN_STATIC: words[first:last] = sorted(words[first:last])
            out.append(words)
        return out + [sorted(tables)]


def library(a, b):
    x, y = Library(read(a)), Library(read(b))
    if x.code == y.code and x.symbols == y.symbols: return 'numbers in names of local symbols'
    return 'order of references' if x.symbols == y.symbols and x.in_order() == y.in_order() else ''


def interface(a, b):
    def shown(path):
        text = subprocess.run([GHC, '--show-iface', path], capture_output=True, text=True).stdout
        return re.sub(r'\b[0-9a-f]{32}\b', 'HASH', text)
    x, y = shown(a), shown(b)
    if x == y: return 'hashes'
    def words(text): return sorted(re.findall(r'[^\s,{}\[\]]+', re.sub(r'^addDependentFile ".*\.dylib" HASH$', '', text, flags=re.M)))
    return 'loaded libraries, or order in documentation' if words(x) == words(y) else ''


def main():
    a, b = files(sys.argv[1]), files(sys.argv[2])
    wrong = sorted(set(a) ^ set(b))
    other = [f for f in sorted(set(a) & set(b)) if read(a[f]) != read(b[f])]
    print('%d files, %d with other bytes' % (len(a), len(other)))
    def look(f):
        if f.endswith('_hi'): return 'interface', interface(a[f], b[f])
        # `.hie` files are only there if the package asks for them, and then GHC compiles it.
        if f.endswith('.hie'): return 'hie file', 'made by GHC'
        return ('library', library(a[f], b[f])) if read(a[f])[:4] == read(b[f])[:4] == b'\xcf\xfa\xed\xfe' else ('file', '')
    count = {}
    with ThreadPoolExecutor(4) as pool:
        for f, (kind, why) in zip(other, pool.map(look, other)):
            if why: count[kind, why] = count.get((kind, why), 0) + 1
            else: wrong.append(f)
    for (kind, why), n in sorted(count.items()): print('%5d %s: %s' % (n, 'libraries' if kind == 'library' else kind + 's', why))
    print('%5d differ in more%s' % (len(wrong), ''.join('\n      ' + f for f in wrong[:20])))
    sys.exit(1 if wrong else 0)


main()
