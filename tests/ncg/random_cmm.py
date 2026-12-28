#!/usr/bin/env python3
"""random_cmm.py SEED PROCEDURES [x64]: prints a Cmm file with procedures of random code.

Uses every operation that GHC 9.8.4 can compile for arm64, at every width, on local registers, memory and constants,
with enough live variables to run out of machine registers. Every 25th seed adds a procedure that needs more stack
slots than GHC has room for without moving the stack pointer. With `x64` it leaves out the operations for which GHC
writes instructions that x86-64 doesn't have."""
import random, sys

INT = [8, 16, 32, 64]
FLOAT = [32, 64]
BINARY = ['add', 'sub', 'mul', 'quot', 'rem', 'divu', 'modu', 'and', 'or', 'xor']
SHIFT = ['shl', 'shrl', 'shra']
COMPARE = ['eq', 'ne', 'ge', 'le', 'gt', 'lt', 'geu', 'leu', 'gtu', 'ltu']
FCOMPARE = ['feq', 'fne', 'fge', 'fle', 'fgt', 'flt']
MATH = ['sin', 'cos', 'tan', 'sinh', 'cosh', 'tanh', 'asin', 'acos', 'atan', 'asinh', 'acosh', 'log', 'log1p', 'exp', 'expM1']
EDGES = [0, 1, 2, 3, 4, 7, 8, 9, 15, 16, 31, 32, 63, 64, 100, 127, 128, 255, 256, 511, 512, 1000, 4095, 4096, 4097, 8191, 65535, 65536,
         65537, 0xfff000, 0xffffff, 1 << 24, 0x7fffffff, 0x80000000, 0xffffffff, 1 << 32, 0x123456789, 0xffff0000ffff0000,
         0x7fffffffffffffff, 0x8000000000000000, 0xfffffffffffffff8, 0xffffffffffffffff, 0xaaaaaaaaaaaaaaaa, 0xff00ff00ff00ff]


class Proc:
    def __init__(self, r, name):
        self.r, self.name, self.labels = r, name, 0
        self.ints = {w: ['i%d_%d' % (w, i) for i in range(r.choice([1, 2, 4, 9] if w == 64 else [1, 2, 3]))] for w in INT}
        self.floats = {w: ['f%d_%d' % (w, i) for i in range(r.choice([1, 2, 5, 12]))] for w in FLOAT}

    def number(self, w):
        r = self.r
        n = r.choice(EDGES) if r.random() < .7 else r.getrandbits(r.randint(1, 64))
        if r.random() < .2: n = -n
        n &= (1 << w) - 1
        if r.random() < .4 and n >> (w - 1): return '(%d :: bits%d)' % (n - (1 << w), w)
        return '(%d :: bits%d)' % (n, w)

    def address(self, depth):
        r = self.r
        base = r.choice(self.ints[64]) if r.random() < .8 else r.choice(['Sp', 'Hp', 'R1', 'R2', 'BaseReg'])
        k = r.random()
        if k < .3: return base
        if k < .7: return '%s + %d' % (base, r.choice([1, 2, 4, 8, 16, 24, 255, 256, 257, 4088, 4095, 4096, 32760, 32768, 1 << 20]))
        if k < .85: return '%s - %d' % (base, r.choice([1, 8, 16, 248, 255, 256, 257, 4096]))
        if depth <= 0: return base
        return '%s + %s' % (base, self.int(64, depth - 1))

    def int(self, w, depth):
        r = self.r
        k = r.random()
        if depth <= 0 or k < .12: return r.choice(self.ints[w])
        if k < .22: return self.number(w)
        if k < .30: return 'bits%d%s[%s]' % (w, r.choice(['', '', '^']), self.address(depth - 1))
        if k < .60:
            a, b = self.int(w, depth - 1), self.int(w, depth - 1)
            if r.random() < .35: b = self.number(w)
            return '%%%s(%s, %s)' % (r.choice(BINARY), a, b)
        if k < .72:
            by = '(%d :: bits%d)' % (r.randrange(w), w) if r.random() < .6 else self.int(w, depth - 1)
            return '%%%s(%s, %s)' % (r.choice(SHIFT), self.int(w, depth - 1), by)
        if k < .78: return '%%%s(%s)' % (r.choice(['com', 'neg']), self.int(w, depth - 1))
        if k < .90:
            others = [x for x in INT if x != w]
            f = r.choice(others)
            if f > w: return '%%lobits%d(%s)' % (w, self.int(f, depth - 1))
            return '%%%s%d(%s)' % (r.choice(['zx', 'sx']), w, self.int(f, depth - 1))
        if k < .94 and w >= 32: return '%%f2i%d(%s)' % (w, self.float(r.choice(FLOAT), depth - 1))
        if w == 64:
            if r.random() < .5: return '(%s)' % self.condition(depth - 1, False)
            if r.random() < .5: return '%s' % r.choice(['datum', 'datum+8', 'datum+4096', 'stg_ap_0_fast', 'outside'])
        return r.choice(self.ints[w])

    def float(self, w, depth):
        r = self.r
        k = r.random()
        if depth <= 0 or k < .25: return r.choice(self.floats[w])
        if k < .33: return '(%s :: float%d)' % (r.choice(['0.0', '1.0', '2.5', '1.0e10', '0.1', '3.0e-5']), w)
        if k < .42: return 'float%d%s[%s]' % (w, r.choice(['', '', '^']), self.address(depth - 1))
        if k < .72: return '%%%s(%s, %s)' % (r.choice(['fadd', 'fsub', 'fmul', 'fquot']), self.float(w, depth - 1), self.float(w, depth - 1))
        if k < .78: return '%%fneg(%s)' % self.float(w, depth - 1)
        if k < .84: return '%%%s(%s)' % (r.choice(['fmadd', 'fmsub', 'fnmadd', 'fnmsub']), ', '.join(self.float(w, depth - 1) for _ in range(3)))
        if k < .90: return '%%f2f%d(%s)' % (w, self.float(96 - w, depth - 1))
        return '%%i2f%d(%s)' % (w, self.int(r.choice(INT[2:] if X64 else INT), depth - 1))

    def condition(self, depth, any_=True):
        r = self.r
        if r.random() < .75:
            w = r.choice(INT)
            b = self.number(w) if r.random() < .5 else self.int(w, depth - 1)
            if r.random() < .2: b = '(0 :: bits%d)' % w
            return '%%%s(%s, %s)' % (r.choice(COMPARE), self.int(w, depth - 1), b)
        w = r.choice(FLOAT)
        return '%%%s(%s, %s)' % (r.choice(FCOMPARE), self.float(w, depth - 1), self.float(w, depth - 1))

    def block(self, size, depth, pad):
        return ''.join(self.statement(depth, pad) for _ in range(size))

    def statement(self, depth, pad):
        r = self.r
        k = r.random()
        if k < .30:
            w = r.choice(INT)
            return '%s%s = %s;\n' % (pad, r.choice(self.ints[w]), self.int(w, 3))
        if k < .42:
            w = r.choice(FLOAT)
            return '%s%s = %s;\n' % (pad, r.choice(self.floats[w]), self.float(w, 3))
        if k < .54:
            w = r.choice(INT)
            return '%sbits%d[%s] = %s;\n' % (pad, w, self.address(1), self.int(w, 2))
        if k < .59:
            w = r.choice(FLOAT)
            return '%sfloat%d[%s] = %s;\n' % (pad, w, self.address(1), self.float(w, 2))
        if k < .70: return self.call(pad)
        if k < .83: return self.primitive(pad)
        if k < .93 and depth > 0:
            s = '%sif (%s) {\n%s%s}' % (pad, self.condition(2), self.block(r.randint(1, 4), depth - 1, pad + '    '), pad)
            if r.random() < .5: s += ' else {\n%s%s}' % (self.block(r.randint(1, 4), depth - 1, pad + '    '), pad)
            return s + '\n'
        if k < .97 and depth > 0:
            w = r.choice(INT)
            keys = sorted(r.sample(range(0, 12), r.randint(1, 7)))
            s = '%sswitch [0 .. 12] (%s) {\n' % (pad, self.int(64, 2))
            while keys:
                n = min(len(keys), r.randint(1, 2))
                s += '%s    case %s: {\n%s%s    }\n' % (pad, ', '.join(map(str, keys[:n])), self.block(r.randint(1, 2), depth - 1, pad + '        '), pad)
                keys = keys[n:]
            return s + '%s    default: {\n%s%s    }\n%s}\n' % (pad, self.block(1, depth - 1, pad + '        '), pad, pad)
        if depth > 0:
            self.labels += 1
            l = 'again%d' % self.labels
            return '  %s:\n%s%sif (%s) goto %s;\n' % (l, self.block(r.randint(1, 5), depth - 1, pad), pad, self.condition(2), l)
        return ''

    def call(self, pad):
        r = self.r
        args = []
        for _ in range(r.choice([0, 1, 2, 3, 4, 7, 9, 12])):
            k = r.random()
            if k < .35: args.append(self.int(64, 1) + (r.choice([' "ptr"', ' "signed"', '']) if True else ''))
            elif k < .65:
                args.append(self.int(r.choice([8, 16, 32]), 1) + r.choice([' "signed"', '']))
            else: args.append(self.float(r.choice(FLOAT), 1))
        k = r.random()
        if k < .3: result = ''
        elif k < .7: result = '(%s%s) = ' % (r.choice(['"ptr" ', '"signed" ', '']), r.choice(self.ints[r.choice(INT)]))
        else: result = '(%s) = ' % r.choice(self.floats[r.choice(FLOAT)])
        if result.startswith('("ptr"'): result = '("ptr" %s) = ' % r.choice(self.ints[64])
        target = r.choice(['foreign_function', 'another'])
        return '%s%sccall %s(%s);\n' % (pad, result, target, ', '.join(args))

    def primitive(self, pad):
        r = self.r
        w = r.choice(INT)
        x, v = r.choice(self.ints[w]), lambda: self.int(w, 1)
        a = self.address(1)
        k = r.randrange(12)
        if k == 0: return '%sprim %%%s(%s, %s, %s, %d);\n' % (pad, r.choice(['memcpy', 'memmove']), self.address(1), self.address(1), self.int(64, 1), r.choice([1, 2, 4, 8]))
        if k == 1: return '%sprim %%memset(%s, %s, %s, %d);\n' % (pad, self.address(1), self.int(64, 1), self.int(64, 1), r.choice([1, 2, 4, 8]))
        if k == 2: return '%s(%s) = prim %%memcmp(%s, %s, %s, 1);\n' % (pad, r.choice(self.ints[32]), self.address(1), self.address(1), self.int(64, 1))
        if k == 3: return '%s(%s) = prim %%popcnt%d(%s);\n' % (pad, x, w, v())
        if k == 4: return '%s(%s) = prim %%cmpxchg%d(%s, %s, %s);\n' % (pad, x, w, a, v(), v())
        if k == 5 and (w == 64 or not X64): return '%s(%s) = prim %%xchg%d(%s, %s);\n' % (pad, x, w, a, v())
        if k == 6: return '%s(%s) = prim %%%s%d(%s);\n' % (pad, x, r.choice(['load_relaxed', 'load_acquire', 'load_seqcst']), w, a)
        if k == 7: return '%sprim %%%s%d(%s, %s);\n' % (pad, r.choice(['store_release', 'store_seqcst']), w, a, v())
        if k == 8: return '%s(%s) = prim %%fetch_%s%d(%s, %s);\n' % (pad, x, r.choice(['add', 'sub', 'and', 'nand', 'or', 'xor']), w, a, v())
        if k == 9: return '%s(%s) = prim %%%s%d(%s, %s);\n' % (pad, x, r.choice(['pdep', 'pext']), w, v(), v())
        if k == 10: return '%sprim %%%s();\n' % (pad, r.choice(['read_barrier', 'write_barrier']))
        w = r.choice(FLOAT)
        y = r.choice(self.floats[w])
        if r.random() < .2: return '%s(%s) = prim %%pow%df(%s, %s);\n' % (pad, y, w, self.float(w, 1), self.float(w, 1))
        return '%s(%s) = prim %%%s%df(%s);\n' % (pad, y, r.choice(MATH + ['fabs', 'sqrt']), w, self.float(w, 1))

    def text(self):
        r = self.r
        params = r.sample([('bits%d' % w, x) for w in INT for x in self.ints[w]] + [('float%d' % w, x) for w in FLOAT for x in self.floats[w]], 3)
        out = '%s (%s)\n{\n' % (self.name, ', '.join('%s %s' % p for p in params))
        for w in INT:
            for x in self.ints[w]:
                if ('bits%d' % w, x) not in params: out += '    bits%d %s;\n' % (w, x)
        for w in FLOAT:
            for x in self.floats[w]:
                if ('float%d' % w, x) not in params: out += '    float%d %s;\n' % (w, x)
        for w in INT:
            for x in self.ints[w]:
                if ('bits%d' % w, x) not in params: out += '    %s = bits%d[R1 + %d];\n' % (x, w, 8 * r.randrange(64))
        for w in FLOAT:
            for x in self.floats[w]:
                if ('float%d' % w, x) not in params: out += '    %s = float%d[R1 + %d];\n' % (x, w, 8 * r.randrange(64))
        out += self.block(r.randint(4, 14), 3, '    ')
        sums = ['%s' % x for x in self.ints[64]] + ['%%zx64(%s)' % x for w in INT[:3] for x in self.ints[w]]
        for x in sums[1:]: out += '    %s = %s ^ %s;\n' % (sums[0], sums[0], x)
        f = self.floats[64][0]
        for x in self.floats[64][1:] + ['%%f2f64(%s)' % x for x in self.floats[32]]: out += '    %s = %%fadd(%s, %s);\n' % (f, f, x)
        return out + '    return (%s, %s);\n}\n' % (sums[0], f)


def many(r):
    """A procedure with so many live variables that GHC has to make room on the C stack."""
    n, out = r.randint(2030, 2300), 'many (W_ p)\n{\n    W_ s;\n'
    out += ''.join('    W_ x%d;\n' % i for i in range(n)) + ''.join('    x%d = W_[p + %d];\n' % (i, 8 * i) for i in range(n))
    out += '    ccall foreign_function(p);\n    s = 0;\n  again:\n' + ''.join('    s = s + x%d;\n' % i for i in range(n))
    out += '    if (s > 100) goto again;\n    if (s > 50) { return (p); }\n    ccall another(s);\n'
    return out + ''.join('    s = s ^ x%d;\n' % i for i in range(0, n, 7)) + '    return (s);\n}\n'


X64 = sys.argv[3:] == ['x64']
r = random.Random(int(sys.argv[1]))
print('#include "Cmm.h"\nimport CLOSURE outside;\nsection "data" { datum: W_ 1; W_ 2; bits32 3; bits16 4; bits8 5; bits8 6; float64 1.5; float32 2.5; }')
for i in range(int(sys.argv[2])): print(Proc(r, 'proc%d' % i).text())
if int(sys.argv[1]) % 25 == 0: print(many(r))
