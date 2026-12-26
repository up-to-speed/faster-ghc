"""Checks fhc's idea of compiled code against the compiled code itself.

usage: symbols.py SYMBOLS DYLIB_DIR...

SYMBOLS is what `fhc.dbdump symbols` writes. For every function it names, the info table in the
package's dynamic library must have the same arity and the same kinds of arguments; for every
constructor, the same tag and the same numbers of pointer and other words.
"""
import collections, glob, mmap, multiprocessing, os, struct, sys

SIZE = {1: 8, 2: 1, 3: 2, 4: 4, 5: 1, 6: 2, 7: 4, 8: 8, 9: 4}
KIND = {0: 'P', 8: 'D', 9: 'F'}
# rts/include/rts/storage/FunTypes.h
PATTERNS = {3: '', 4: 'N', 5: 'P', 6: 'F', 7: 'D', 8: 'L', 12: 'NN', 13: 'NP', 14: 'PN', 15: 'PP',
            16: 'NNN', 17: 'NNP', 18: 'NPN', 19: 'NPP', 20: 'PNN', 21: 'PNP', 22: 'PPN', 23: 'PPP',
            24: 'PPPP', 25: 'PPPPP', 26: 'PPPPPP', 27: 'PPPPPPP', 28: 'PPPPPPPP'}
FUN = range(8, 15)

want = {}


def read(path):
    """The function info tables, constructor info tables and closures of one library."""
    out = {}
    with open(path, 'rb') as f:
        m = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
    ncmds, = struct.unpack_from('<I', m, 16)
    at, segments, symtab = 32, [], None
    for _ in range(ncmds):
        cmd, size = struct.unpack_from('<II', m, at)
        if cmd == 0x19:
            vm, vmsize, off, filesize = struct.unpack_from('<QQQQ', m, at + 24)
            if filesize: segments.append((vm, vm + filesize, off - vm))
        elif cmd == 2:
            symtab = struct.unpack_from('<IIII', m, at + 8)
        at += size
    symoff, nsyms, stroff, strsize = symtab
    strings = m[stroff:stroff + strsize]

    def where(addr):
        for lo, hi, delta in segments:
            if lo <= addr < hi: return addr + delta
        raise ValueError(hex(addr))

    for strx, kind, sect, _, addr in struct.iter_unpack('<IBBHQ', m[symoff:symoff + 16 * nsyms]):
        if kind & 0xE0 or kind & 0x0E != 0x0E: continue
        name = strings[strx + 1:strings.index(b'\0', strx)]
        base, _, suffix = name.rpartition(b'_')
        if suffix == b'closure':
            if base in want: out.setdefault(base, {})['closure'] = True
        elif suffix == b'info':
            con = base.endswith(b'_con')
            if con: base = base[:-4]
            if base not in want: continue
            p = where(addr)
            if con:
                ptrs, others, _, tag = struct.unpack_from('<IIII', m, p - 16)
                out.setdefault(base, {})['con'] = (ptrs, others, tag)
            else:
                closure_type, = struct.unpack_from('<I', m, p - 8)
                if closure_type in FUN:
                    bitmap, fun_type, arity = struct.unpack_from('<QII', m, p - 32)
                    if fun_type == 0:
                        n = bitmap & 63
                        shape = ''.join('N' if bitmap >> (6 + i) & 1 else 'P' for i in range(n))
                    else:
                        shape = PATTERNS.get(fun_type)  # None when there are too many arguments
                    out.setdefault(base, {})['fun'] = (arity, shape)
                else:
                    out.setdefault(base, {})['other'] = closure_type
    return os.path.basename(path), out


def shape_of(reps):
    return ''.join(KIND.get(r, 'N') for r in reps if r != 10)


def words_of(reps):
    """How many pointer words and other words a constructor's fields take."""
    ptrs = sum(r == 0 for r in reps)
    at = 0
    for r in reps:
        if r in (0, 10): continue
        size = SIZE[r]
        at = (at + size - 1) // size * size + size
    # An object always has room for the pointer that replaces it when the collector moves it.
    return ptrs, max((at + 7) // 8, 1 - ptrs)


def main():
    for line in open(sys.argv[1], 'rb'):
        what, symbol, a, b, reps = line.split()
        reps = [] if reps == b'-' else [int(r) for r in reps.split(b',')]
        want[symbol] = (what.decode(), int(a), int(b), reps)
    libs = [p for d in sys.argv[2:] for p in glob.glob(d + '/*.dylib')]
    with multiprocessing.get_context('fork').Pool(8) as pool:
        got = {}
        for _, part in pool.imap_unordered(read, libs):
            for k, v in part.items(): got.setdefault(k, {}).update(v)

    count, examples, unknown = collections.Counter(), collections.defaultdict(list), collections.defaultdict(list)

    def bad(why, symbol, *detail):
        count['BAD ' + why] += 1
        if len(examples[why]) < 12: examples[why].append((symbol.decode(), *detail))

    for symbol, (what, a, b, reps) in want.items():
        have = got.get(symbol)
        if what == 'id':
            if a in (4, 7):  # primitive operations, and functions GHC always replaces
                count['no code needed'] += 1
                continue
            if not have:
                bad('function missing', symbol, 'flavour %d' % a)
            elif 'closure' not in have:
                bad('no closure', symbol, have)
            elif 'fun' in have:
                arity, shape = have['fun']
                mine = shape_of(reps)
                # Long argument lists don't tell floating point from other words.
                loose = lambda s: s.replace('F', 'N').replace('D', 'N').replace('L', 'N') if len(s) > 1 else s
                if not reps:
                    # Compiled without optimization: the interface doesn't tell.
                    count['function of unknown arity'] += 1
                    unknown[symbol.split(b'_')[0].decode()].append(symbol.decode())
                elif arity != len(reps):
                    bad('arity', symbol, 'mine', reps, 'code', arity, shape)
                elif 11 in reps or shape is None: count['has an argument of unknown kind'] += 1
                elif loose(mine) != loose(shape): bad('argument kinds', symbol, 'mine', reps, 'code', arity, shape)
                else: count['function matches'] += 1
            elif reps:
                bad('not a function', symbol, 'mine', reps, have)
            else:
                count['value matches'] += 1
        else:
            if not have or 'con' not in have:
                bad('constructor missing', symbol)
            elif 11 in reps:
                count['has a field of unknown kind'] += 1
            else:
                ptrs, others, tag = have['con']
                if (ptrs, others) != words_of(reps): bad('constructor size', symbol, 'mine', reps, words_of(reps), 'code', (ptrs, others))
                elif tag != a - 1: bad('constructor tag', symbol, 'mine', a - 1, 'code', tag)
                else: count['constructor matches'] += 1
    for k, n in sorted(count.items()): print(f'{n:8} {k}')
    for unit, xs in unknown.items(): print(f'{len(xs):8} of unknown arity in {unit}, such as {xs[0]}')
    for why, xs in examples.items():
        print('\n' + why)
        for x in xs: print('  ', *x)


if __name__ == '__main__':
    main()
