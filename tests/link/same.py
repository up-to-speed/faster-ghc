"""same.py A B: whether two programs for macOS on ARM64 say the same, wherever things are in them.

Compared are the libraries and search paths, the symbols and exports, the contents of every section between one
symbol and the next, and what each address in code and data stands for. Not compared are the tables for unwinding
the stack of C code and what says how Objective-C was compiled, which the linker in src/link leaves out, the list of
functions to run first, which it writes in another form, and the first values of variables that each thread has for
itself, which it keeps in one section. Names that GHC makes up from numbers may be missing in the second program."""
import array, bisect, collections, re, struct, sys

NUMBERED = re.compile(r'_L[a-z][0-9A-Za-z]*_(info|closure|srt|btm)( |$)')


class Program:
    def __init__(self, path):
        self.b = b = open(path, 'rb').read()
        assert struct.unpack_from('<I', b)[0] == 0xfeedfacf, path
        self.sections, self.segments, self.libraries, self.paths = [], [], [], []
        at = 32
        for _ in range(struct.unpack_from('<I', b, 16)[0]):
            kind, size = struct.unpack_from('<II', b, at)
            if kind == 0x19:
                name = b[at + 8:at + 24].rstrip(b'\0').decode()
                address, length, where, filled = struct.unpack_from('<4Q', b, at + 24)
                self.segments.append((name, address, length, where, filled))
                for k in range(struct.unpack_from('<I', b, at + 64)[0]):
                    x = at + 72 + 80 * k
                    a, s = struct.unpack_from('<2Q', b, x + 32)
                    o, align, _, _, flags, r1, r2 = struct.unpack_from('<7I', b, x + 48)
                    self.sections.append((name + ',' + b[x:x + 16].rstrip(b'\0').decode(), a, s, o, flags, r1, r2, align))
            elif kind == 0x2:
                self.symtab = struct.unpack_from('<4I', b, at + 8)
            elif kind == 0xb:
                self.indirect = struct.unpack_from('<2I', b, at + 56)
            elif kind in (0xc, 0x80000018, 0x8000001f):
                name = at + struct.unpack_from('<I', b, at + 8)[0]
                self.libraries.append((b[name:b.index(b'\0', name)].decode(),) + struct.unpack_from('<2I', b, at + 16))
            elif kind == 0x8000001c:
                self.paths.append(b[at + 12:b.index(b'\0', at + 12)].decode())
            elif kind == 0x80000034:
                self.fixups = struct.unpack_from('<2I', b, at + 8)
            elif kind == 0x80000033:
                self.trie = struct.unpack_from('<2I', b, at + 8)
            elif kind == 0x80000022:
                self.old = struct.unpack_from('<10I', b, at + 8)
                self.trie = self.old[8:]
            elif kind == 0x80000028:
                self.main = struct.unpack_from('<Q', b, at + 8)[0]
            elif kind == 0x32:
                self.system = struct.unpack_from('<3I', b, at + 8)
            at += size
        self.base = next(s[1] for s in self.segments if s[0] == '__TEXT')
        self.read_symbols()
        self.read_exports()
        self.read_pointers()

    def text(self, at):
        return self.b[at:self.b.index(b'\0', at)].decode()

    def read_symbols(self):
        at, count, names, _ = self.symtab
        self.symbols, self.imports, order, seen = {}, {}, [], collections.Counter()
        for i in range(count):
            name, kind, section, more, value = struct.unpack_from('<IBBHQ', self.b, at + 16 * i)
            name = self.text(names + name)
            order.append(name)
            if kind & 0xe == 0xe:
                assert name not in self.symbols or kind & 1 == 0, name
                self.symbols[f'{name} {seen[name]}' if seen[name] else name] = (kind, section, value)
                seen[name] += 1
            else:
                assert kind == 1 and section == 0, (name, kind, section)
                self.imports[name] = self.libraries[(more >> 8) - 1][0]
        # `ld` puts a word of its own in front of the data or behind it, for functions that are looked up at their first call.
        if '__dyld_private' in self.symbols:
            own = self.symbols.pop('__dyld_private')[2]
            self.sections = [(n, a + 8, s - 8, o + 8, *more) if a == own else (n, a, s - 8, o, *more) if a + s == own + 8 else (n, a, s, o, *more) for n, a, s, o, *more in self.sections]
            self.imports.pop('dyld_stub_binder', None)
        start, count = self.indirect
        self.slots, self.stubs = {}, {}
        for name, address, size, _, flags, first, stub, _ in self.sections:
            if flags & 0xff == 8:
                for k in range(size // stub):
                    self.stubs[address + k * stub] = order[struct.unpack_from('<I', self.b, start + 4 * (first + k))[0]]
            if flags & 0xff in (6, 7):
                for k in range(size // 8):
                    self.slots[address + 8 * k] = order[struct.unpack_from('<I', self.b, start + 4 * (first + k))[0]]

    def number(self, at):
        n = shift = 0
        while True:
            n |= (self.b[at] & 0x7f) << shift
            shift += 7
            at += 1
            if self.b[at - 1] < 0x80:
                return n, at

    def read_exports(self):
        b, (start, size) = self.b, self.trie
        self.exports = {}
        work = [(0, b'')]
        while work:
            node, name = work.pop()
            length, at = self.number(start + node)
            if length:
                flags, x = self.number(at)
                address, x = self.number(x)
                assert flags in (0, 1) and x == at + length, (name, flags)
                self.exports[name.decode()] = (address + self.base, flags)
            at += length
            count = b[at]
            at += 1
            for _ in range(count):
                end = b.index(b'\0', at)
                to, after = self.number(end + 1)
                work.append((to, name + b[at:end]))
                at = after

    def read_pointers(self):
        self.pointers = {}
        if hasattr(self, 'old'):
            self.read_old_pointers()
            return
        b, start = self.b, self.fixups[0]
        version, starts, imports, names, count, form, _ = struct.unpack_from('<7I', b, start)
        assert version == 0 and form in (1, 2)
        table = []
        for i in range(count):
            w, far = struct.unpack_from('<Ii', b, start + imports + 8 * i) if form == 2 else (struct.unpack_from('<I', b, start + imports + 4 * i)[0], 0)
            table.append((self.text(start + names + (w >> 9)), self.libraries[(w & 0xff) - 1][0], far))
        for name, library, _ in table:
            assert self.imports[name] == library, name
        for i in range(struct.unpack_from('<I', b, start + starts)[0]):
            offset = struct.unpack_from('<I', b, start + starts + 4 + 4 * i)[0]
            if offset == 0:
                continue
            x = start + starts + offset
            _, page, form, segment, _, pages = struct.unpack_from('<IHHQIH', b, x)
            assert page == 0x4000 and form == 6 and self.segments[i][1] == segment + self.base
            for k in range(pages):
                first = struct.unpack_from('<H', b, x + 22 + 2 * k)[0]
                if first == 0xffff:
                    continue
                at = self.segments[i][3] + k * page + first
                while True:
                    w = struct.unpack_from('<Q', b, at)[0]
                    address = at - self.segments[i][3] + self.segments[i][1]
                    if w >> 63:
                        name, library, far = table[w & 0xffffff]
                        self.pointers[address] = (name, library, far + (w >> 24 & 0xff))
                    else:
                        self.pointers[address] = (w & 0xfffffffff) + self.base
                    step = w >> 51 & 0xfff
                    if step == 0:
                        break
                    at += 4 * step

    def read_old_pointers(self):
        """The form that ld uses when names may be missing: small programs that write the pointers."""
        b, old = self.b, self.old
        at, end, address = old[0], old[0] + old[1], 0

        def rebase(times, step):
            nonlocal address
            for _ in range(times):
                where = next(s[3] + address - s[1] for s in self.segments if s[1] <= address < s[1] + s[2])
                self.pointers[address] = struct.unpack_from('<Q', b, where)[0]
                address += step
        while at < end and b[at]:
            code, low = b[at] & 0xf0, b[at] & 0xf
            at += 1
            if code == 0x20:
                n, at = self.number(at)
                address = self.segments[low][1] + n
            elif code == 0x30:
                n, at = self.number(at)
                address += n
            elif code == 0x40:
                address += 8 * low
            elif code == 0x50:
                rebase(low, 8)
            elif code == 0x60:
                n, at = self.number(at)
                rebase(n, 8)
            elif code == 0x70:
                n, at = self.number(at)
                rebase(1, 8 + n)
            elif code == 0x80:
                n, at = self.number(at)
                m, at = self.number(at)
                rebase(n, 8 + m)
            else:
                assert code == 0x10, hex(code)
        for first, size in (old[2:4], old[6:8]):
            at, name, library, extra = first, '', 0, 0
            while at < first + size:
                code, low = b[at] & 0xf0, b[at] & 0xf
                at += 1
                step, times = None, 1
                if code == 0x10:
                    library = low
                elif code == 0x20:
                    library, at = self.number(at)
                elif code == 0x40:
                    name = self.text(at)
                    at += len(name) + 1
                elif code == 0x60:
                    extra, at = self.number(at)
                elif code == 0x70:
                    n, at = self.number(at)
                    address = self.segments[low][1] + n
                elif code == 0x80:
                    n, at = self.number(at)
                    address = address + n & (1 << 64) - 1
                elif code == 0x90:
                    step = 8
                elif code == 0xa0:
                    n, at = self.number(at)
                    step = 8 + n
                elif code == 0xb0:
                    step = 8 + 8 * low
                elif code == 0xc0:
                    times, at = self.number(at)
                    n, at = self.number(at)
                    step = 8 + n
                else:
                    assert code in (0, 0x50), hex(code)
                if step is not None:
                    for _ in range(times):
                        self.pointers[address] = (name, self.libraries[library - 1][0], extra)
                        address = address + step & (1 << 64) - 1

    def index(self):
        """Where symbols start, so that an address can be told as a symbol and a distance."""
        named = sorted((v[2], n) for n, v in self.symbols.items() if ' ' not in n and v[0] & 1)
        self.starts, self.names = [a for a, _ in named], [n for _, n in named]

    def tell(self, address):
        if address in self.stubs:
            return 'stub ' + self.stubs[address]
        if address in self.slots:
            return 'slot ' + self.slots[address]
        i = bisect.bisect_right(self.starts, address) - 1
        # An address right behind a section belongs to it if nothing starts there.
        for past in (0, 1):
            for name, start, size, at, flags, _, _, _ in self.sections:
                if start <= address < start + size + past:
                    # `ld` keeps one of several equal strings, or two.
                    if flags & 0xff == 2 and not past:
                        return 'string ' + self.text(at + address - start)
                    return (self.names[i], address - self.starts[i]) if i >= 0 and self.starts[i] >= start else (name, address - start)
        return address - self.base


def signed(n, bits):
    return n - (1 << bits) if n >> (bits - 1) else n


def same_distance(a, b, at_a, at_b, v, w):
    """Whether two words are distances to the same thing. They count from a place a little after them."""
    return any(a.tell(at_a + signed(v, 32) + k) == b.tell(at_b + signed(w, 32) + k) for k in range(0, 64, 4))


def compare(a, b):
    wrong = []

    def check(what, x, y):
        if x != y:
            wrong.append(f'{what}: {str(x)[:300]} and {str(y)[:300]}')

    def check_all(what, x, y):
        check(what + ' of the first only', [n for n in x if n not in y][:5], [])
        check(what + ' of the second only', [n for n in y if n not in x][:5], [])
    a.index()
    b.index()
    check('system', a.system, b.system)
    check_all('libraries', a.libraries, b.libraries)
    check('order of libraries', [n[0] for n in a.libraries], [n[0] for n in b.libraries])
    check('search paths', a.paths, b.paths)
    check('start', a.tell(a.main + a.base), b.tell(b.main + b.base))
    check_all('imports', a.imports.items(), b.imports.items())
    check_all('symbols', [n for n in a.symbols if not NUMBERED.match(n)], b.symbols.keys())
    check_all('exports', a.exports.keys(), b.exports.keys())
    for n, (kind, section, value) in a.symbols.items():
        if n in b.symbols:
            check('kind of ' + n, kind, b.symbols[n][0])
            # C variables without a value have a section of their own in `ld`'s programs.
            check('section of ' + n, a.sections[section - 1][0].replace('__common', '__bss').replace('__thread_bss', '__thread_data'), b.sections[b.symbols[n][1] - 1][0])
    for p in (a, b):
        for n, (address, flags) in p.exports.items():
            if p.symbols[n][2] != address:
                wrong.append(f'{n} is exported from the wrong place')
            # The loader has to know which ones are variables that each thread has for itself.
            if flags != (p.sections[p.symbols[n][1] - 1][0] == '__DATA,__thread_vars'):
                wrong.append(f'{n} is exported as something else')
    # Contents.
    known = {s[0]: s for s in b.sections}
    skipped = ('__TEXT,__stub_helper', '__TEXT,__unwind_info', '__TEXT,__init_offsets', '__DATA_CONST,__mod_init_func', '__DATA_CONST,__objc_imageinfo', '__DATA,__thread_vars', '__DATA,__thread_data', '__DATA,__thread_bss')
    words = 0
    for name, address, size, at, flags, _, _, _ in a.sections:
        if flags & 0xff in (1, 2, 6, 7, 8) or name in skipped:
            continue
        if name not in known:
            wrong.append(f'the second has no section {name}')
            continue
        other = known[name]
        check('size of ' + name, size, other[2])
        if size != other[2]:
            continue
        x, y = a.b[at:at + size], b.b[other[3]:other[3] + size]
        if name == '__TEXT,__text':
            words += compare_code(a, b, address, other[1], x, y, wrong)
        else:
            compare_data(a, b, name, address, other[1], x, y, wrong)
    return wrong, words


def compare_code(a, b, start_a, start_b, x, y, wrong):
    x, y = array.array('I', x[:len(x) // 4 * 4]), array.array('I', y[:len(y) // 4 * 4])
    pages_a, pages_b = {}, {}
    for i, (v, w) in enumerate(zip(x, y)):
        top = v >> 24
        if v == w and top & 0x9f != 0x90 and top & 0x7c != 0x14 and not (pages_a and v >> 5 & 31 in pages_a):
            continue
        here_a, here_b = start_a + 4 * i, start_b + 4 * i
        if len(wrong) > 20:
            return len(x)
        if top & 0x9f == 0x90 and w >> 24 & 0x9f == 0x90 and v & 31 == w & 31:
            for pages, word, here in ((pages_a, v, here_a), (pages_b, w, here_b)):
                pages[word & 31] = (here >> 12 << 12) + (signed((word >> 5 & 0x7ffff) << 2 | word >> 29 & 3, 21) << 12)
        elif top & 0x7c == 0x14 and v >> 26 == w >> 26:
            s, t = a.tell(here_a + 4 * signed(v & 0x3ffffff, 26)), b.tell(here_b + 4 * signed(w & 0x3ffffff, 26))
            if s != t:
                wrong.append(f'call at {a.tell(here_a)}: {s} and {t}')
        elif v >> 5 & 31 in pages_a and v & 0xffc003ff == w & 0xffc003ff:
            base = v >> 5 & 31
            scale = 0 if v & 0x3b000000 != 0x39000000 else 4 if v >> 30 == 0 and v & 0x4800000 == 0x4800000 else v >> 30
            if v & 0x3b000000 != 0x39000000 and v & 0x7f800000 != 0x11000000:
                if v != w:
                    wrong.append(f'code at {a.tell(here_a)}: {v:08x} and {w:08x}')
                continue
            s, t = a.tell(pages_a[base] + ((v >> 10 & 0xfff) << scale)), b.tell(pages_b[base] + ((w >> 10 & 0xfff) << scale))
            if s != t:
                wrong.append(f'address at {a.tell(here_a)}: {s} and {t}')
            if v & 31 == base:
                del pages_a[base], pages_b[base]
        elif v != w and not same_distance(a, b, here_a, here_b, v, w):
            wrong.append(f'code at {a.tell(here_a)}: {v:08x} and {w:08x}')
    return len(x)


def compare_data(a, b, name, start_a, start_b, x, y, wrong):
    for i in range(0, len(x), 8):
        p, q = a.pointers.get(start_a + i), b.pointers.get(start_b + i)
        if (p is None) != (q is None):
            wrong.append(f'pointer at {a.tell(start_a + i)}: {p} and {q}')
        elif p is None:
            if x[i:i + 8] != y[i:i + 8]:
                wrong.append(f'data at {a.tell(start_a + i)} in {name}: {x[i:i + 8].hex()} and {y[i:i + 8].hex()}')
        else:
            s, t = p if isinstance(p, tuple) else a.tell(p), q if isinstance(q, tuple) else b.tell(q)
            if s != t:
                wrong.append(f'pointer at {a.tell(start_a + i)}: {s} and {t}')
        if len(wrong) > 40:
            return


if __name__ == '__main__':
    a, b = Program(sys.argv[1]), Program(sys.argv[2])
    wrong, words = compare(a, b)
    for w in wrong[:20]:
        print(w)
    print(f'{len(a.symbols)} symbols, {len(a.exports)} exports, {len(a.imports)} imports, {len(a.pointers)} pointers, {words} instructions: ' + ('the same' if not wrong else f'{len(wrong)} differences or more'))
    sys.exit(bool(wrong))
