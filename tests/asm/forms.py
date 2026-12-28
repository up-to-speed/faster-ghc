"""forms.py SEED COUNT [linux]: assembly in GHC's syntax with every instruction and operand form its arm64
printer can write, chosen at random, whether or not GHC's code generator uses it today; for macOS, or as GHC
writes it on Linux."""
import random, re, sys

random.seed(int(sys.argv[1]))
count = int(sys.argv[2])
r, choice = random.randrange, random.choice


def x(sp=False): return choice(['x%d' % r(31), 'x%d' % r(31), 'xzr'] + (['sp'] if sp else []))
def w(): return choice(['w%d' % r(31), 'w%d' % r(31), 'wzr'])
def g(wide): return x() if wide else w()
def f(size): return size + str(r(32))


def bitmask(bits):
    size = choice([s for s in (2, 4, 8, 16, 32, 64) if s <= bits])
    ones = r(1, size)
    e = (1 << ones) - 1
    t = r(size)
    e = (e >> t | e << (size - t)) & ((1 << size) - 1)
    v = 0
    for i in range(0, bits, size):
        v |= e << i
    return v


def imm12():
    return choice([r(4096), r(4096) << 12, -r(4096), 0, 4095])


def fimm():
    return '%s%s' % (choice(['', '-']), repr(r(16, 32) / 16 * 2.0 ** r(-3, 5)))


def address(scale):
    off = choice([r(-256, 256), r(4096) << scale, 0, 8, -8])
    return choice(['[ x%d ]' % r(31), '[ sp ]', '[ x%d, %d ]' % (r(31), off), '[ sp, %d ]' % off, '[ x%d, x%d ]' % (r(31), r(31))])


def one(labels):
    wide = r(2) == 1
    bits = 64 if wide else 32
    G = lambda: g(wide)
    size = choice('ds')
    kind = r(38)
    if kind == 0:
        op = choice(['add', 'sub'])
        if wide and r(4) == 0: return '%s %s, %s, #%d' % (op, choice(['x%d' % r(31), 'sp']), choice(['x%d' % r(31), 'sp']), imm12())
        n = '%s%d' % ('x' if wide else 'w', r(31))
        return '%s %s, %s, #%d' % (op, '%s%d' % (n[0], r(31)), n, imm12())
    if kind == 1: return '%s %s, %s, %s' % (choice(['add', 'sub', 'and', 'ands', 'bic', 'bics', 'eon', 'eor', 'orn', 'orr', 'mul', 'sdiv', 'udiv', 'lsl', 'lsr', 'asr', 'ror']), G(), G(), G())
    if kind == 2: return '%s %s, %s, %s, %s #%d' % (choice(['add', 'sub']), G(), G(), G(), choice(['lsl', 'lsr', 'asr']), r(bits))
    if kind == 3: return '%s %s, %s, %s, %s #%d' % (choice(['and', 'ands', 'bic', 'bics', 'eon', 'eor', 'orn', 'orr']), G(), G(), G(), choice(['lsl', 'lsr', 'asr', 'ror']), r(bits))
    if kind == 4:
        ext = choice(['uxtb', 'uxth', 'uxtw', 'sxtb', 'sxth', 'sxtw'])
        d, n = ('x%d' % r(31), choice(['sp', 'x%d' % r(31)])) if wide else ('w%d' % r(31), 'w%d' % r(31))
        by = r(5)
        return '%s %s, %s, w%d, %s%s' % (choice(['add', 'sub']), d, n, r(31), ext, ', #%d' % by if by else '')
    if kind == 5: return '%s %s, %s' % (choice(['cmp', 'cmn']), G(), choice([G(), '#%d' % r(4096)]) if r(2) else G())
    if kind == 6: return 'cmp %s%d, #%d' % ('x' if wide else 'w', r(31), imm12())
    if kind == 7: return 'tst %s, %s' % (G(), choice([G(), '#%d' % bitmask(bits)]))
    if kind == 8: return 'msub %s, %s, %s, %s' % (G(), G(), G(), G())
    if kind == 9: return 'smulh %s, %s, %s' % (x(), x(), x())
    if kind == 10: return 'smull %s, %s, %s' % (x(), w(), w())
    if kind == 11: return 'neg %s, %s' % (G(), G())
    if kind == 12: return '%s %s, %s, #%d, #%d' % (choice(['sbfm', 'ubfm']), G(), G(), r(bits), r(bits))
    if kind == 13:
        a = r(bits)
        return '%s %s, %s, #%d, #%d' % (choice(['sbfx', 'ubfx']), G(), G(), a, r(1, bits - a + 1))
    if kind == 14: return '%s %s, %s' % (choice(['sxtb', 'sxth']), G(), w())
    if kind == 15: return '%s %s, %s' % (choice(['uxtb', 'uxth']), w(), w())
    if kind == 16:
        d = '%s%d' % ('x' if wide else 'w', r(31))
        return '%s %s, %s, #%d' % (choice(['and', 'eor', 'orr', 'ands']), d, G(), bitmask(bits))
    if kind == 17: return '%s %s, %s, #%d' % (choice(['lsl', 'lsr', 'asr', 'ror']), G(), G(), r(bits))
    if kind == 18: return 'mov %s, %s' % (G(), G())
    if kind == 19: return choice(['mov x%d, sp', 'mov sp, x%d']) % r(31)
    if kind == 20:
        v = choice([r(1 << 16) << 16 * r(bits // 16), ~(r(1 << 16) << 16 * r(bits // 16)), bitmask(bits), 0, -1, 1])
        if not wide and v < 0: v = v & 0xffffffff if r(2) else v
        if not wide and v < -(1 << 31): v = -1
        return 'mov %s%d, #%d' % ('x' if wide else 'w', r(31), v)
    if kind == 21: return 'movk %s, #%d, lsl #%d' % (G(), r(1 << 16), 16 * r(bits // 16))
    if kind == 22: return 'mvn %s, %s' % (G(), G())
    if kind == 23: return 'cset %s, %s' % (G(), choice(['eq', 'ne', 'lt', 'le', 'ge', 'gt', 'lo', 'ls', 'hs', 'hi', 'vs', 'vc', 'mi', 'pl']))
    if kind == 24: return '%s %s, %s' % (choice(['cbz', 'cbnz']), G(), choice(labels))
    if kind == 25: return 'b.%s %s' % (choice(['eq', 'ne', 'lt', 'le', 'ge', 'gt', 'lo', 'ls', 'hs', 'hi', 'vs', 'vc', 'mi', 'pl', 'al']), choice(labels))
    if kind == 26: return '%s %s' % (choice(['b', 'bl']), choice(labels + ['_there', '_f%d_info' % r(count)]))
    if kind == 27: return '%s x%d' % (choice(['br', 'blr']), r(31))
    if kind == 28:
        s = choice([('b', 0, w), ('h', 1, w), ('', 2, w), ('', 3, x), ('', 3, lambda: f('d')), ('', 2, lambda: f('s'))])
        return '%s%s %s, %s' % (choice(['str', 'ldr']), s[0], s[2](), address(s[1]))
    if kind == 29: return '%s %s, [ x%d ]' % (choice(['stlr', 'ldar']), G(), r(31))
    if kind == 30:
        t, sc = choice([('x', 3), ('w', 2), ('d', 3), ('s', 2)])
        a = r(31)
        return '%s %s%d, %s%d, %s' % (choice(['stp', 'ldp']), t, a, t, (a + 1 + r(29)) % 31, choice(['[ x%d ]' % r(31), '[ sp, %d ]' % (r(-64, 64) << sc)]))
    if kind == 31: return 'dmb sy'
    if kind == 32: return '%s %s, %s, %s' % (choice(['fadd', 'fsub', 'fmul', 'fdiv']), f(size), f(size), f(size))
    if kind == 33: return '%s %s, %s' % (choice(['fneg', 'fabs', 'fmov', 'fcmp']), f(size), f(size))
    if kind == 34: return choice(['fcvt %s, %s' % ((f('d'), f('s')) if r(2) else (f('s'), f('d'))), 'scvtf %s, %s' % (f(size), G()), 'fcvtzs %s, %s' % (G(), f(size))])
    if kind == 35: return 'fmov ' + choice(['%s, %s' % ((f('d'), x()) if wide else (f('s'), w())), '%s, %s' % ((x(), f('d')) if wide else (w(), f('s'))), '%s, #%s' % (f(size), fimm())])
    if kind == 36: return '%s %s, %s, %s, %s' % (choice(['fmadd', 'fmsub', 'fnmadd', 'fnmsub']), f(size), f(size), f(size), f(size))
    if kind == 37:
        t, l = 'x%d' % r(31), choice(['_there', '_here_closure', '_f%d_info' % r(count)])
        off = '\n\tadd %s, %s, #%d' % (t, t, r(4096)) if r(2) else ''
        if r(2): return 'adrp %s, %s@page\n\tadd %s, %s, %s@pageoff%s' % (t, l, t, t, l, off)
        return 'adrp %s, %s@gotpage\n\tldr %s, [%s, %s@gotpageoff]%s' % (t, l, t, t, l, off)


out = []
sections = ['.section\t__TEXT,__cstring,cstring_literals', '.data', '.const', '.const_data', '.section\t__DATA,__mod_init_func,mod_init_funcs']
for n in range(count):
    if r(3) == 0:
        s = choice(sections)
        out += [s, '\t.balign 8']
        if r(2): out.append('\t.globl _d%d' % n)
        out.append('_d%d:' % n)
        for _ in range(r(5)):
            if 'cstring' in s:
                out.append('\t.string "%s"' % ''.join(choice(['a', 'xyz', '\\n', '\\t', '\\"', '\\\\', '\\000', '\\377', '\\342\\200\\246', ' ', '%s']) for _ in range(r(9))))
                break
            out.append(choice(['\t.quad\t%d' % r(-1 << 63, 1 << 64), '\t.quad\t_there', '\t.quad\t_there+%d' % r(-9, 99), '\t.quad\t_d%d' % r(count),
                               '\t.long\t%d' % r(-1 << 31, 1 << 32), '\t.short\t%d' % r(1 << 16), '\t.byte\t%d' % r(256), '.space %d' % r(20),
                               '\t.quad\t_d%d+%d' % (n, r(9)), '\t.long\t_f%d_info-(_d%d)+%d' % (r(count), n, r(9)), '\t.quad\t_f%d_info-(_there)+0' % r(count)]))
        continue
    labels = ['Lc%d_%d' % (n, i) for i in range(4)]
    out += ['.text', '\t.balign 8', '\t.quad\t%d' % r(1 << 40), '\t.long\t%d' % r(99), '\t.long\t_there-(_f%d_info)+0' % n]
    if r(2): out.append('\t.globl _f%d_info' % n)
    out.append('_f%d_info:' % n)
    for l in labels:
        out.append(l + ':')
        out += ['\t' + one(labels) for _ in range(r(1, 8))]
    if r(4) == 0: out += ['\tstp x29, x30, [sp, #-16]!', '\tmov x29, sp', '\tldp x29, x30, [sp], #16']
    if sys.argv[3:] == ['linux'] and r(4): out.append('\t.size _f%d_info, .-_f%d_info' % (n, n))
out += ['.data', '\t.balign 8', '\t.globl _alias_closure', '.equiv _alias_closure,_here_closure', '\t.balign 8'][:4]
out += ['.data', '\t.balign 8', '_here_closure:', '\t.quad\t_alias_closure']


SECTIONS = {'.text': '.section .text', '.data': '.section .data', '.const': '.section .rodata', '.const_data': '.section .data.rel.ro',
            '.section\t__TEXT,__cstring,cstring_literals': '.section .rodata.str,"aMS",@progbits,1',
            '.section\t__DATA,__mod_init_func,mod_init_funcs': '.section .init_array'}


def linux(line):
    """The same line for GNU as: other names for sections, addresses and labels, and symbols have a type."""
    if line in SECTIONS: return SECTIONS[line]
    if '"' not in line:
        line = re.sub(r'(\w+)@(page|gotpage)\b', lambda m: (':got:' if m[2] == 'gotpage' else '') + m[1], line)
        line = re.sub(r'(\w+)@(pageoff|gotpageoff)\b', lambda m: (':lo12:' if m[2] == 'pageoff' else ':got_lo12:') + m[1], line)
        line = re.sub(r'\b_(?=[a-z])', '', re.sub(r'\b_d(?=\d)', 'data', re.sub(r'\bLc(?=\d)', '.Lc', line))).replace('.space', '.skip')
    m = re.fullmatch(r'\t\.globl (\w+)', line)
    return line + '\n.type %s, %s' % (m[1], choice(['@function', '@object'])) if m else line


if sys.argv[3:] == ['linux']:
    out = [linux(l) for l in out]
    out.append('.section .note.GNU-stack,"",@progbits')
print('\n'.join(out))
print('\t.ident "GHC 9.8.4"\n')
