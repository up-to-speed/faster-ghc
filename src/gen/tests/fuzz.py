#!/usr/bin/env python3
"""Writes random programs in the text form of fhc.stg, works out what they print by interpreting
them, and checks that the compiled programs print the same.

usage: fuzz.py [--tool out/gentool] [--ghc ghc] [--seeds 0:200] [--size N] [--keep DIR]
       fuzz.py ... --show SEED | --reduce SEED | --functions N

Programs are typed, so they always make sense: they use data types of all shapes, functions of up
to twelve arguments of any kind, partial and excess application, laziness, recursion, join points
and unboxed tuples. Each one is run with settings that make the garbage collector run, threads
switch and stacks grow as often as possible.
"""
import argparse, concurrent.futures, copy, glob, itertools, math, os, random, shutil, struct, subprocess, sys, tempfile, threading
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import run

SCALARS = ['w', 'i8', 'i16', 'i32', 'u8', 'u16', 'u32', 'd', 'f']
BITS = {'w': (64, True), 'i8': (8, True), 'i16': (16, True), 'i32': (32, True), 'u8': (8, False), 'u16': (16, False), 'u32': (32, False)}

def wrap(rep, v):
    bits, signed = BITS[rep]
    v &= (1 << bits) - 1
    return v - (1 << bits) if signed and v >> (bits - 1) else v

def single(x):
    try: return struct.unpack('f', struct.pack('f', x))[0]
    except OverflowError: return float('inf') if x > 0 else float('-inf')

def to_int(x):
    if x != x: return 0
    if x >= 2.0 ** 63: return 2 ** 63 - 1
    if x <= -2.0 ** 63: return -2 ** 63
    return int(x)

def rep(t): return t if isinstance(t, str) else 'p'

INT, DOUBLE = ('I',), ('D',)

class Con:
    def __init__(self, name, tag, siblings, fields): self.name, self.tag, self.siblings, self.fields = name, tag, siblings, fields

class TooLong(Exception): pass
class Bottom(Exception): pass

# Generation. Expressions are tuples whose first element says what they are.

class Generator:
    def __init__(self, seed, size, functions=None):
        self.r = random.Random(seed)
        self.size = size
        self.functions = functions or self.r.randint(2, 7)
        self.count = 0
        self.types = []       # user data types: lists of constructors
        self.lists = {}
        self.tops = []        # (name, params, result, body)
        self.funs = []        # callable top-level functions: (name, argument types, result)
        self.statics = []     # static constructors and CAFs: (name, type)
        self.con_i = Con('I', 1, 1, ['w'])
        self.con_d = Con('D', 1, 1, ['d'])
        self.con_nil = Con('Nil', 1, 2, [])
        self.con_cons = Con('Cons', 2, 2, None)
        self.threads = self.r.random() < 0.5
        # Some programs have so many variables, arguments and fields that their stack frames and
        # argument lists need more bits than fit in an info table.
        self.far = self.r.random() < 0.3
        self.wide = [40, 59, 64, 70, 130] if self.r.random() < 0.15 else []
        self.make_types()

    def fresh(self, stem):
        self.count += 1
        return '%s%d' % (stem, self.count)

    def make_types(self):
        for k in range(self.r.randint(1, 5)):
            n = self.r.choice([1, 2, 2, 3, 4, 6, 7, 8, 9, 12])
            cons = []
            t = ('T', k)
            self.types.append(cons)
            for i in range(n):
                fields = [self.any_type(2, k) for _ in range(self.r.choice([0, 0, 1, 1, 2, 2, 3, 4, 6, 9] + self.wide))]
                if i > 0 and self.r.random() < 0.3: fields.insert(self.r.randint(0, len(fields)), t)
                cons.append(Con('K%d_%d' % (k, i + 1), i + 1, n, fields))

    def any_type(self, depth, limit=None):
        limit = len(self.types) if limit is None else limit
        x = self.r.random()
        if x < 0.40: return self.r.choice(SCALARS + ['w'] * 6 + ['d'] * 2)
        if x < 0.60: return INT
        if x < 0.65: return DOUBLE
        if limit and x < 0.85: return ('T', self.r.randrange(limit))
        if depth > 0 and x < 0.93: return ('L', self.boxed_type(depth - 1, limit))
        if depth > 0: return self.fun_type(depth - 1, limit)
        return 'w'

    def boxed_type(self, depth, limit=None):
        while True:
            t = self.any_type(depth, limit)
            if not isinstance(t, str): return t

    def argument_type(self, depth, limit=None):
        return 'v' if self.r.random() < 0.08 else self.any_type(depth, limit)

    def fun_type(self, depth, limit=None):
        n = self.r.choice([1, 1, 2, 2, 3, 4, 5, 7])
        return ('F', tuple(self.argument_type(depth, limit) for _ in range(n)), self.result_type(depth, limit))

    def result_type(self, depth, limit=None):
        if self.r.random() < 0.2:
            return ('U', tuple(self.argument_type(depth, limit) for _ in range(self.r.choice([2, 2, 3, 4, 7, 10] + self.wide[:3]))))
        return self.any_type(depth, limit)

    def constructors(self, t):
        if t == INT: return [self.con_i]
        if t == DOUBLE: return [self.con_d]
        if t[0] == 'L':
            if t not in self.lists: self.lists[t] = [self.con_nil, Con('Cons', 2, 2, [t[1], t])]
            return self.lists[t]
        return self.types[t[1]]

    def literal(self, t):
        if t in ('d', 'f'): return ('lit', t, float(self.r.randint(-9, 99)) / self.r.choice([1, 2, 4]) if self.r.random() < 0.8 else 0.0)
        x = self.r.random()
        if x < 0.2: return ('lit', t, wrap(t, self.r.choice([0, 0, 1, -1, 127, 128, 255, 256, 4095, 4096, -4096, 1 << 31, 1 << 32, 1 << 63])))
        return ('lit', t, wrap(t, self.r.getrandbits(64) if x < 0.3 else self.r.randint(-5, 120)))

    def static_atom(self, t):
        found = [('g', n) for n, u in self.statics if u == t]
        found += [('g', n) for n, a, res in self.funs if ('F', a, res) == t]
        if t == INT and self.r.random() < 0.5: return None
        return self.r.choice(found) if found else None

    # An atom of type t. New closures that it needs are added to `binds`.
    def atom(self, env, t, binds, fuel):
        if t == 'v': return ('void',)
        mine = [n for n, u in env if u == t]
        if isinstance(t, str):
            if mine and self.r.random() < 0.8: return ('x', self.r.choice(mine[-6:] if self.r.random() < 0.5 else mine))
            return self.literal(t)
        if mine and (self.r.random() < 0.75 or fuel <= 0): return ('x', self.r.choice(mine))
        if self.r.random() < 0.3:
            s = self.static_atom(t)
            if s: return s
        name = self.fresh('a')
        binds.append((name, self.rhs(env, t, binds, fuel - 1)))
        return ('x', name)

    def simplest(self, t):
        cons = self.constructors(t)
        plain = [c for c in cons if t not in c.fields]
        return min(plain, key=lambda c: len(c.fields))

    def rhs(self, env, t, binds, fuel):
        if t[0] == 'F' and (fuel <= 1 or self.r.random() < 0.7):
            return self.lam(env, t, fuel)
        if t[0] != 'F' and (fuel <= 1 or self.r.random() < 0.4):
            c = self.simplest(t) if fuel <= 1 else self.r.choice(self.constructors(t))
            return ('con', c, [self.atom(env, u, binds, fuel - 1) for u in c.fields])
        if self.r.random() < 0.04: return ('thunk', ('app', ('g', 'bottom'), []))
        return ('thunk', self.expr(env, {}, t, fuel - 1))

    def lam(self, env, t, fuel):
        params = [(self.fresh('p'), u) for u in t[1]]
        return ('fun', params, self.expr(env + params, {}, t[2], fuel - 1))

    def let(self, binds, body): return ('let', binds, body) if binds else body

    # The smallest expression of type t.
    def leaf(self, env, joins, t):
        binds = []
        if isinstance(t, str): return self.let(binds, ('ret', [self.atom(env, t, binds, 0)]))
        if t[0] == 'U': 
            e = ('ret', [self.atom(env, u, binds, 0) for u in t[1]])
            return self.let(binds, e)
        return self.let(binds, ('app', self.atom(env, t, binds, 0), []))

    # An expression of type t in tail position. `joins` are the join points it may jump to.
    def expr(self, env, joins, t, fuel):
        if isinstance(t, str) and t != 'v' and self.r.random() < 0.35: return self.primitive(env, joins, t, fuel)
        r = self.r.random()
        if fuel <= 0: return self.leaf(env, joins, t)
        usable = [(n, a) for n, (a, u) in joins.items() if u == t]
        if usable and r < 0.25:
            binds = []
            n, a = self.r.choice(usable)
            e = ('jump', n, [self.atom(env, u, binds, 1) for u in a])
            return self.let(binds, e)
        if r < 0.32: return self.branch(env, joins, t, fuel)
        if r < 0.55: return self.sequence(env, joins, t, fuel)
        if r < 0.62: return self.with_join(env, joins, t, fuel)
        if r < 0.74: return self.with_let(env, joins, t, fuel)
        if r < 0.92:
            e = self.call(env, t, fuel)
            if e: return e
        if isinstance(t, str): return self.primitive(env, joins, t, fuel)
        if t[0] not in 'FU':
            c = self.r.choice(self.constructors(t))
            binds = []
            e = ('con', c, [self.atom(env, u, binds, fuel // 2) for u in c.fields])
            return self.let(binds, e)
        return self.leaf(env, joins, t)

    # A call of something whose result has type t: a known or unknown function, possibly with some
    # of its arguments missing (if t is a function) or with arguments for its result as well.
    def call(self, env, t, fuel):
        options = [(('g', n), a, res) for n, a, res in self.funs] + [(('x', n), u[1], u[2]) for n, u in env if u[0] == 'F' and not isinstance(u, str)]
        self.r.shuffle(options)
        for f, a, res in options[:12]:
            args = None
            if res == t: args = list(a)
            elif res[0] == 'F' and not isinstance(res, str) and res[2] == t: args = list(a) + list(res[1])
            elif not isinstance(t, str) and t[0] == 'F' and t[2] == res and len(t[1]) < len(a) and tuple(a[len(a) - len(t[1]):]) == t[1]:
                args = list(a[:len(a) - len(t[1])])
            if args is None: continue
            binds = []
            e = ('app', f, [self.atom(env, u, binds, fuel // 2) for u in args])
            return self.let(binds, e)
        return None

    def with_let(self, env, joins, t, fuel):
        group = []
        types = [self.boxed_type(1) for _ in range(self.r.choice([1, 1, 2, 3]))]
        names = [self.fresh('b') for _ in types]
        # Constructors and functions may refer to the group; a thunk that does could be a loop.
        inner = env + list(zip(names, types))
        extra = []
        for n, u in zip(names, types):
            if u[0] == 'F': group.append((n, self.lam(env, u, fuel // 2)))
            elif self.r.random() < 0.5:
                c = self.r.choice(self.constructors(u))
                group.append((n, ('con', c, [self.atom(inner if not isinstance(v, str) else env, v, extra, 1) for v in c.fields])))
            else: group.append((n, self.rhs(env, u, extra, fuel // 2)))
        return ('let', extra + group, self.expr(inner, joins, t, fuel - 1))

    def with_join(self, env, joins, t, fuel):
        n = self.fresh('j')
        params = [(self.fresh('q'), self.argument_type(1)) for _ in range(self.r.choice([0, 1, 1, 2, 3, 8, 11] + self.wide))]
        rhs = self.expr(env + params, joins, t, fuel // 2)
        inner = dict(joins)
        inner[n] = ([u for _, u in params], t)
        return ('join', n, params, rhs, self.branch(env, inner, t, fuel - 1))

    # Evaluate something, then go on.
    def sequence(self, env, joins, t, fuel):
        boxed = [(n, u) for n, u in env if not isinstance(u, str)]
        if boxed and self.r.random() < 0.05:
            # Put something in a mutable variable and take it out again.
            n, u = self.r.choice(boxed)
            r, x = self.fresh('r'), self.fresh('m')
            rest = ('case', ('prim', 'ReadMutVar', [('x', r), ('void',)]), ('bind', [(self.fresh('s'), 'v'), (x, u)], self.expr(env + [(x, u)], joins, t, fuel - 1)))
            return ('case', ('new', ('x', n)), ('bind', [(self.fresh('s'), 'v'), (r, ('M',))], rest))
        u = self.result_type(1)
        scrut = self.expr(env, {}, u, fuel // 2)
        if not isinstance(u, str) and u[0] == 'U':
            vars = [(self.fresh('u'), v) for v in u[1]]
        else: vars = [(self.fresh('s'), u)]
        return ('case', scrut, ('bind', vars, self.expr(env + vars, joins, t, fuel - 1)))

    def branch(self, env, joins, t, fuel):
        sub = max(fuel // 2, 0)
        if self.r.random() < 0.55:
            boxed = [(n, u) for n, u in env if not isinstance(u, str) and u[0] != 'F']
            if boxed and self.r.random() < 0.7:
                n, u = self.r.choice(boxed)
                scrut = ('app', ('x', n), [])
            else:
                u = self.boxed_type(1)
                while u[0] == 'F': u = self.boxed_type(1)
                scrut = self.expr(env, {}, u, sub)
            b = self.fresh('d')
            inner = env + [(b, u)]
            cons = list(self.constructors(u))
            some = cons if self.r.random() < 0.4 else self.r.sample(cons, self.r.randint(1, len(cons)))
            alts = []
            for c in some:
                fields = [(self.fresh('y') if self.r.random() < 0.85 else '_', v) for v in c.fields]
                alts.append((c, fields, self.expr(inner + [f for f in fields if f[0] != '_'], joins, t, sub)))
            default = None if len(some) == len(cons) and self.r.random() < 0.8 else self.expr(inner, joins, t, sub)
            return ('case', scrut, ('data', b, alts, default))
        binds = []
        if self.r.random() < 0.5:
            k = self.r.choice(['w', 'w', 'w', 'i8', 'u16', 'd', 'f'])
            op = self.r.choice({'d': ['DEq', 'DNe', 'DLt', 'DLe', 'DGt', 'DGe'], 'f': ['FEq', 'FNe', 'FLt', 'FLe', 'FGt', 'FGe']}.get(k) or
                               (['LtU', 'LeU', 'GtU', 'GeU', 'Eq', 'Ne'] if k == 'u16' else ['Eq', 'Ne', 'LtS', 'LeS', 'GtS', 'GeS']))
            scrut = ('prim', op, [self.atom(env, k, binds, 0), self.atom(env, k, binds, 0)])
            values = self.r.choice([[1], [0], [0, 1], [1, 0]])
            b, k = None, 'w'
        else:
            k = self.r.choice(['w', 'w', 'i8', 'u8', 'i32'])
            m = self.r.choice([2, 3, 5, 9, 14])
            if k == 'w' and self.r.random() < 0.8:
                scrut = ('prim', 'RemU', [self.atom(env, 'w', binds, 0), ('lit', 'w', m)])
                values = self.r.sample(range(m), self.r.randint(1, m))
            else:
                scrut = self.expr(env, {}, k, sub) if self.r.random() < 0.5 else ('ret', [self.atom(env, k, binds, 0)])
                values = list({wrap(k, v) for v in [0, 1, 5, 7, 100, -1, -5, 2 ** 40][:self.r.randint(1, 8)]})
            b = self.fresh('n')
        inner = env + ([(b, k)] if b else [])
        alts = [(v, self.expr(inner, joins, t, sub)) for v in values]
        default = None if values in ([0, 1], [1, 0]) and b is None else self.expr(inner, joins, t, sub)
        return self.let(binds, ('case', scrut, ('word', (b, k), alts, default)))

    def primitive(self, env, joins, t, fuel):
        binds = []
        a = lambda u: self.atom(env, u, binds, 0)
        if t == 'w':
            k = self.r.randrange(10)
            boxed = [n for n, u in env if not isinstance(u, str) and u[0] != 'F']
            if k == 8 and boxed:
                b = self.fresh('d')
                e = self.r.choice([('prim', 'DataToTag', [('x', b)]), ('prim', 'SamePtr', [('x', b), ('x', b)])])
                e = ('case', ('app', ('x', self.r.choice(boxed)), []), ('data', b, [], e))
            elif k >= 8: e = self.index('w')
            elif k < 3: e = ('prim', self.r.choice(['Add', 'Sub', 'Mul', 'And', 'Or', 'Xor']), [a('w'), a('w')])
            elif k == 3: e = ('prim', self.r.choice(['QuotS', 'RemS', 'QuotU', 'RemU']), [a('w'), ('lit', 'w', self.r.choice([1, 2, 3, 7, -1, -4, 1000]))])
            elif k == 4: e = ('prim', self.r.choice(['Shl', 'ShrS', 'ShrU']), [a('w'), ('lit', 'w', self.r.randint(0, 63))])
            elif k == 5: e = ('prim', self.r.choice(['Neg', 'Not']), [a('w')])
            elif k == 6: e = ('prim', 'Widen', [a(self.r.choice(['i8', 'i16', 'i32', 'u8', 'u16', 'u32']))])
            else: e = self.r.choice([('prim', 'DoubleToInt', [a('d')]), ('prim', 'FloatToInt', [a('f')]), ('prim', self.r.choice(['LtS', 'GeU', 'Eq']), [a('w'), a('w')]),
                                     ('ccall', self.r.choice(['mix', 'mix', 'mixSafe']), [a('w'), a('d'), a('i8'), a('f'), a('u16'), a('i32'), a('w'), a('u8'), a('i16'), a('w'), a('i8'), a('u32')])])
        elif self.r.random() < 0.1: e = self.index(t)
        elif t == 'd': e = self.r.choice([('prim', self.r.choice(['DAdd', 'DSub', 'DMul', 'DDiv']), [a('d'), a('d')]), ('prim', 'IntToDouble', [a('w')]), ('prim', 'FloatToDouble', [a('f')]), ('prim', 'DNeg', [a('d')])])
        elif t == 'f': e = self.r.choice([('prim', self.r.choice(['FAdd', 'FSub', 'FMul', 'FDiv']), [a('f'), a('f')]), ('prim', 'IntToFloat', [a('w')]), ('prim', 'DoubleToFloat', [a('d')]), ('prim', 'FNeg', [a('f')])])
        else: e = ('prim', 'Narrow:' + t, [a('w')])
        return self.let(binds, e)

    # Reads a value of type t out of a string constant.
    def index(self, t):
        size = {'d': 8, 'f': 4}.get(t) or BITS[t][0] // 8
        i = self.r.choice([0, 0, 1, 3, 10, 600])
        n = size * (i + 1) + self.r.randint(0, 9)
        text = bytes(self.r.choice([0, 9, 34, 65, 92, 120, 127, 128, 255, self.r.randrange(256)]) for _ in range(n))
        return ('prim', 'IndexAddr:' + t, [('str', text), ('lit', 'w', i)])

    # A top-level function. Every second one counts its first argument down and calls itself.
    def make_function(self):
        n = self.fresh('Main_f')
        args = [self.argument_type(2) for _ in range(self.r.choice(self.wide * 2 + [1, 2, 2, 3, 3, 4, 5, 6, 8, 12]))]
        res = self.result_type(2)
        params = [(self.fresh('p'), u) for u in args]
        if self.wide and self.r.random() < 0.6:
            # Everything stays alive during the calls in this one.
            u = self.result_type(1)
            vars = [(self.fresh('u'), v) for v in u[1]] if u[0] == 'U' else [(self.fresh('u'), u)]
            everything = params + vars
            self.r.shuffle(everything)
            body = ('case', self.expr(params, {}, u, self.size), ('bind', vars, self.hash_all(everything, 1)))
            self.tops.append((n, params, body))
            self.funs.append((n, tuple(args), 'w'))
            return
        if self.r.random() < 0.5:
            count = self.fresh('k')
            m = self.fresh('m')
            args = ['w'] + args
            everything = params + [(count, 'w')]
            binds = []
            again = self.fresh('r')
            # `again` stands for the recursive call; it can only be used once per level.
            call = ('app', ('g', n), [('x', m)] + [self.atom(params, u, binds, 1) for u in args[1:]])
            tail = self.r.random() < 0.4
            if tail: step = self.let(binds, call)
            else:
                vars = [(self.fresh('u'), v) for v in res[1]] if not isinstance(res, str) and res[0] == 'U' else [(again, res)]
                step = self.let(binds, ('case', call, ('bind', vars, self.expr(everything + vars, {}, res, self.size // 2))))
            body = ('case', ('prim', 'LeS', [('x', count), ('lit', 'w', 0)]), ('word', (None, 'w'), [(1, self.expr(params, {}, res, self.size // 2))],
                    ('case', ('prim', 'Sub', [('x', count), ('lit', 'w', 1)]), ('bind', [(m, 'w')], step))))
            params = [(count, 'w')] + params
        else: body = self.expr(params, {}, res, self.size)
        self.tops.append((n, params, body))
        # A counter must stay small, so only `call_counted` calls these.
        if args[0] == 'w' and params[0][0].startswith('k'):
            wrapper = self.fresh('Main_g')
            q = [(self.fresh('p'), u) for u in args[1:]]
            self.tops.append((wrapper, q, ('app', ('g', n), [('lit', 'w', self.r.randint(0, 6))] + [('void',) if u == 'v' else ('x', x) for x, u in q])))
            n, args = wrapper, args[1:]
        self.funs.append((n, tuple(args), res))

    # Functions that boil a value down to a number, looking at most `depth` levels deep.
    def hash_expr(self, name, t, depth):
        if t == 'v': return ('ret', [('lit', 'w', 3)])
        if t == 'w': return ('ret', [('x', name)])
        if t == 'd': return ('prim', 'DoubleToInt', [('x', name)])
        if t == 'f': return ('prim', 'FloatToInt', [('x', name)])
        if isinstance(t, str): return ('prim', 'Widen', [('x', name)])
        if t[0] == 'F' and len(t[1]) > 0:
            args, binds = [], []
            for u in t[1]:
                if u == 'v': args.append(('void',))
                elif isinstance(u, str): args.append(('lit', u, 3.0 if u in 'df' else 3))
                else: args.append(self.atom([], u, binds, 0))
            res = t[2]
            vars = [(self.fresh('h'), v) for v in res[1]] if not isinstance(res, str) and res[0] == 'U' else [(self.fresh('h'), res)]
            return self.let(binds, ('case', ('app', ('x', name), args), ('bind', vars, self.hash_all(vars, depth - 1))))
        return ('app', ('g', self.hash_function(t)), [('x', name), ('lit', 'w', depth)])

    def hash_all(self, vars, depth, start=7):
        vars = [v for v in vars if v[1] != 'v']
        if depth <= 0: return ('ret', [('lit', 'w', 11)])
        total = ('lit', 'w', start)
        steps = []
        for n, u in vars:
            h, a, b = self.fresh('h'), self.fresh('h'), self.fresh('h')
            steps.append((self.hash_expr(n, u, depth), h))
            steps.append((('prim', 'Mul', [total, ('lit', 'w', 31)]), a))
            steps.append((('prim', 'Add', [('x', a), ('x', h)]), b))
            total = ('x', b)
        e = ('ret', [total])
        for scrut, n in reversed(steps): e = ('case', scrut, ('bind', [(n, 'w')], e))
        return e

    def hash_function(self, t):
        name = 'Main_hash_' + ''.join(c if c.isalnum() else '_' for c in repr(t)).replace('__', '_')
        if name in self.hashes: return name
        self.hashes.add(name)
        x, k, m = self.fresh('x'), self.fresh('k'), self.fresh('m')
        alts = []
        for c in self.constructors(t):
            fields = [(self.fresh('y'), u) for u in c.fields]
            total = ('lit', 'w', c.tag)
            steps = []
            for n, u in fields:
                if u == 'v': continue
                h, a, b = self.fresh('h'), self.fresh('h'), self.fresh('h')
                if isinstance(u, str) or u[0] == 'F': e = self.hash_expr(n, u, 1 if not isinstance(u, str) else 3)
                else: e = ('app', ('g', self.hash_function(u)), [('x', n), ('x', m)])
                steps += [(e, h), (('prim', 'Mul', [total, ('lit', 'w', 31)]), a), (('prim', 'Add', [('x', a), ('x', h)]), b)]
                total = ('x', b)
            e = ('ret', [total])
            for scrut, n in reversed(steps): e = ('case', scrut, ('bind', [(n, 'w')], e))
            alts.append((c, fields, e))
        body = ('case', ('prim', 'LeS', [('x', k), ('lit', 'w', 0)]), ('word', (None, 'w'), [(1, ('ret', [('lit', 'w', 1)]))],
                ('case', ('prim', 'Sub', [('x', k), ('lit', 'w', 1)]), ('bind', [(m, 'w')], ('case', ('app', ('x', x), []), ('data', None, alts, None))))))
        self.tops.append((name, [(x, t), (k, 'w')], body))
        return name

    def program(self):
        self.hashes = set()
        # Static data and CAFs
        for _ in range(self.r.randint(0, 4)):
            t = self.boxed_type(1)
            if t[0] == 'F': continue
            n = self.fresh('Main_c')
            c = self.r.choice(self.constructors(t))
            fields = []
            for u in c.fields:
                if u == 'v': fields.append(('void',))
                elif isinstance(u, str): fields.append(self.literal(u))
                else:
                    s = self.static_atom(u)
                    if s is None: break
                    fields.append(s)
            if len(fields) == len(c.fields): self.tops.append((n, None, ('con', c, fields)))
            else: self.tops.append((n, None, ('thunk', self.expr([], {}, t, 3))))
            self.statics.append((n, t))
        for _ in range(self.functions): self.make_function()
        # Each test calls a function with arguments that depend on the round.
        tests = []
        for n, args, res in self.funs:
            i = self.fresh('i')
            env = [(i, 'w')]
            binds = []
            call = ('app', ('g', n), [self.atom(env, u, binds, 2) for u in args])
            vars = [(self.fresh('h'), v) for v in res[1]] if not isinstance(res, str) and res[0] == 'U' else [(self.fresh('h'), res)]
            t = self.fresh('Main_t')
            self.tops.append((t, [(i, 'w')], self.let(binds, ('case', call, ('bind', vars, self.hash_all(vars, 4))))))
            tests.append(t)
        return tests

# Text

class Text:
    def __init__(self): self.out = []

    def atom(self, a):
        if a[0] == 'x': return a[1]
        if a[0] == 'g': return '$' + a[1]
        if a[0] == 'void': return 'void'
        if a[0] == 'str': return '"' + ''.join('\\' + chr(b) if b in b'"\\' else chr(b) if 32 <= b < 127 else '\\x%02x' % b for b in a[1]) + '"'
        _, t, v = a
        if t == 'd': return '0x%016x:d' % struct.unpack('Q', struct.pack('d', v))[0]
        if t == 'f': return '0x%08x:f' % struct.unpack('I', struct.pack('f', v))[0]
        return str(v) if t == 'w' else '%d:%s' % (v, t)

    def atoms(self, xs): return ''.join(' ' + self.atom(a) for a in xs)

    def var(self, v):
        n, t = v
        return n if rep(t) == 'p' else '%s:%s' % (n, rep(t))

    def vars(self, vs): return '(' + ' '.join(self.var(v) for v in vs) + ')'

    def rhs(self, r, d):
        if r[0] == 'fun': return 'fun ' + self.vars(r[1]) + self.nl(d) + self.expr(r[2], d)
        if r[0] == 'thunk': return 'thunk ' + self.expr(r[1], d)
        return 'con ' + r[1].name + self.atoms(r[2])

    def nl(self, d): return '\n' + '  ' * d

    def expr(self, e, d):
        k = e[0]
        if k == 'ret': return 'return' + self.atoms(e[1])
        if k == 'app': return 'app ' + self.atom(e[1]) + self.atoms(e[2])
        if k == 'new': return 'app $newMutVar ' + self.atom(e[1]) + ' void'
        if k == 'con': return 'con ' + e[1].name + self.atoms(e[2])
        if k == 'prim': return 'prim ' + e[1] + self.atoms(e[2])
        if k == 'ccall': return 'ccall ' + e[1] + self.atoms(e[2])
        if k == 'jump': return 'jump ' + e[1] + self.atoms(e[2])
        if k == 'let': return 'let ' + (';' + self.nl(d) + '    ').join(n + ' = ' + self.rhs(r, d + 2) for n, r in e[1]) + ' in' + self.nl(d) + self.expr(e[2], d)
        if k == 'join': return 'join ' + e[1] + ' ' + self.vars(e[2]) + ' =' + self.nl(d + 1) + self.expr(e[3], d + 1) + ' in' + self.nl(d) + self.expr(e[4], d)
        _, scrut, alts = e
        s = self.expr(scrut, d + 1)
        if scrut[0] in ('case', 'let', 'join'): s = '(' + s + ')'
        if alts[0] == 'bind': return 'case ' + s + ' of ' + self.vars(alts[1]) + ' ->' + self.nl(d) + self.expr(alts[2], d)
        _, b, items, default = alts
        if alts[0] == 'data':
            head = 'data ' + (b or '')
            parts = [' '.join([c.name] + [f[0] for f in fields]) + ' -> ' + self.expr(body, d + 1) for c, fields, body in items]
        else:
            head = 'word ' + (self.var(b) if b[0] else '')
            parts = ['%d -> %s' % (v, self.expr(body, d + 1)) for v, body in items]
        if default is not None: parts.append('_ -> ' + self.expr(default, d + 1))
        return 'case ' + s + ' of ' + head + ' {' + self.nl(d + 1) + (';' + self.nl(d + 1)).join(parts) + ' }'

HEADER = '''module Main
con I = ghczmprim_GHCziTypes_Izh 1/1 (w)
con D = ghczmprim_GHCziTypes_Dzh 1/1 (d)
con Nil = ghczmprim_GHCziTypes_ZMZN 1/2 ()
con Cons = ghczmprim_GHCziTypes_ZC 2/2 (p p)
global print = base_SystemziIO_print
global showInt = base_GHCziShow_zdfShowInt
global bottom = base_GHCziErr_undefined
global unit = ghczmprim_GHCziTupleziPrim_Z0T con 1
global newMutVar = ghczmprim_GHCziPrimopWrappers_newMutVarzh fun (p v)
global newMVar = ghczmprim_GHCziPrimopWrappers_newMVarzh fun (v)
global takeMVar = ghczmprim_GHCziPrimopWrappers_takeMVarzh fun (p v)
global putMVar = ghczmprim_GHCziPrimopWrappers_putMVarzh fun (p p v)
global fork = ghczmprim_GHCziPrimopWrappers_forkzh fun (p v)
ccall mix unsafe (w d i8 f u16 i32 w u8 i16 w i8 u32) -> w
ccall mixSafe = mix safe (w d i8 f u16 i32 w u8 i16 w i8 u32) -> w
top Main_int export = fun (n:w s:v) let b = con I n in app $print $showInt b void
'''

def program_text(g, tests, rounds):
    t = Text()
    out = [HEADER]
    for k, cons in enumerate(g.types):
        for c in cons:
            out.append('con %s = Main_%s %d/%d (%s) "main:Main.%s"\n' % (c.name, c.name, c.tag, c.siblings, ' '.join(rep(f) for f in c.fields), c.name))
            if not c.fields: out.append('top Main_%s = con %s\n' % (c.name, c.name))
    for n, params, body in g.tops:
        if params is None: out.append('top %s = %s\n' % (n, t.rhs(body, 1)))
        else: out.append('top %s = fun %s\n  %s\n' % (n, t.vars(params), t.expr(body, 1)))
    for i, n in enumerate(tests):
        out.append('''top Main_loop%d = fun (i:w acc:w)
  case prim GtS i %d of word { 1 -> return acc;
  _ -> case app $%s i of (h:w) -> case prim Mul acc 31 of (a:w) -> case prim Add a h of (a:w) -> case prim Add i 1 of (j:w) -> app $Main_loop%d j a }
''' % (i, rounds, n, i))
    groups = [tests[i:i + 10] for i in range(0, len(tests), 10)]
    for k, group in enumerate(groups):
        out.append('top Main_group%d = fun (s:v)\n' % k)
        numbers = range(k * 10, k * 10 + len(group))
        if g.threads:
            # Every test runs in a thread of its own.
            for i in numbers: out.append('  case app $newMVar void of (_:v var%d) -> let run = thunk app $Main_run%d var%d in case app $fork run void of (_:v _) ->\n' % (i, i, i))
            for i in numbers: out.append('  case app $Main_result var%d void of (_:v _) ->\n' % i)
        else:
            for i in numbers: out.append('  case app $Main_loop%d 1 0 of (r:w) -> case app $Main_int r void of (_:v _) ->\n' % i)
        out.append('  return void $unit\n')
    if g.threads:
        for i in range(len(tests)):
            out.append('top Main_run%d = fun (var s:v) case app $Main_loop%d 1 0 of (r:w) -> let b = con I r in app $putMVar var b void\n' % (i, i))
        out.append('top Main_result = fun (var s:v) case app $takeMVar var void of (_:v r) -> case app r of data { I r -> app $Main_int r void }\n')
    out.append('top ZCMain_main export = fun (s:v)\n')
    for k in range(len(groups)): out.append('  case app $Main_group%d void of (_:v _) ->\n' % k)
    out.append('  app $Main_int 0 void\n')
    return ''.join(out)

# Interpretation

class Data:
    __slots__ = ('con', 'fields')
    def __init__(self, con, fields): self.con, self.fields = con, fields
class Fun:
    __slots__ = ('params', 'body', 'env')
    def __init__(self, params, body, env): self.params, self.body, self.env = params, body, env
class Pap:
    __slots__ = ('fun', 'args')
    def __init__(self, fun, args): self.fun, self.args = fun, args
class Thunk:
    __slots__ = ('body', 'env', 'value')
    def __init__(self, body, env): self.body, self.env, self.value = body, env, None

def mix(a, b, c, d, e, f, g, h, i, j, k, l):
    return wrap('w', a + 2 * to_int(b) + 3 * c + 4 * to_int(d) + 5 * e + 6 * f + 7 * g + 8 * h + 9 * i + 10 * j + 11 * k + 12 * l)

MIX_C = '''#include <stdint.h>
int64_t mix(int64_t a, double b, int8_t c, float d, uint16_t e, int32_t f, int64_t g, uint8_t h, int16_t i, int64_t j, int8_t k, uint32_t l) {
    return (int64_t)((uint64_t)a + 2 * (uint64_t)(int64_t)b + 3 * (uint64_t)(int64_t)c + 4 * (uint64_t)(int64_t)d + 5 * (uint64_t)e + 6 * (uint64_t)(int64_t)f +
        7 * (uint64_t)g + 8 * (uint64_t)h + 9 * (uint64_t)(int64_t)i + 10 * (uint64_t)j + 11 * (uint64_t)(int64_t)k + 12 * (uint64_t)l);
}
'''

class Interpreter:
    def __init__(self, g, limit):
        self.steps = limit
        self.globals = {}
        for n, params, body in g.tops:
            if params is not None: self.globals[n] = Fun([p[0] for p in params], body, {})
            elif body[0] == 'thunk': self.globals[n] = Thunk(body[1], {})
        for n, params, body in g.tops:
            if params is None and body[0] == 'con': self.globals[n] = Data(body[1], None)
        for n, params, body in g.tops:
            if params is None and body[0] == 'con': self.globals[n].fields = [self.atom(a, {}) for a in body[2]]

    def atom(self, a, env):
        if a[0] == 'x': return env[a[1]]
        if a[0] == 'g': return self.globals[a[1]] if a[1] != 'bottom' else Thunk(('bottom',), {})
        if a[0] == 'void': return None
        if a[0] == 'str': return a[1]
        return a[2]

    def whnf(self, v):
        if not isinstance(v, Thunk): return v
        if v.value is None:
            if v.env is None: raise Bottom()
            env, v.env = v.env, None
            v.value = self.eval(v.body, env, {})[0]
        return v.value

    def apply(self, f, args):
        """The function body and environment to go on with, or a value."""
        while True:
            f = self.whnf(f)
            if isinstance(f, Pap): f, args = f.fun, f.args + args
            n = len(f.params)
            if len(args) < n: return None, Pap(f, args)
            env = dict(f.env)
            env.update(zip(f.params, args))
            if len(args) == n: return f.body, env
            f, args = self.eval(f.body, env, {})[0], args[n:]

    def rhs(self, r, env):
        if r[0] == 'fun': return Fun([p[0] for p in r[1]], r[2], env)
        if r[0] == 'thunk': return Thunk(r[1], env)
        return Data(r[1], None)

    def eval(self, e, env, joins):
        while True:
            self.steps -= 1
            if self.steps < 0: raise TooLong()
            k = e[0]
            if k == 'case':
                vals = self.eval(e[1], env, {})
                alts = e[2]
                env = dict(env)
                if alts[0] == 'bind':
                    for (n, _), v in zip(alts[1], vals): env[n] = v
                    e = alts[2]
                elif alts[0] == 'data':
                    v = vals[0]
                    if alts[1]: env[alts[1]] = v
                    e = alts[3]
                    for c, fields, body in alts[2]:
                        if c.tag == v.con.tag:
                            for (n, _), x in zip(fields, v.fields): env[n] = x
                            e = body
                            break
                else:
                    v = vals[0]
                    if alts[1][0]: env[alts[1][0]] = v
                    e = alts[3]
                    for x, body in alts[2]:
                        if x == v:
                            e = body
                            break
                continue
            if k == 'let':
                env = dict(env)
                for n, r in e[1]: env[n] = self.rhs(r, env)
                for n, r in e[1]:
                    if r[0] == 'con': env[n].fields = [self.atom(a, env) for a in r[2]]
                e = e[2]
                continue
            if k == 'join':
                joins = dict(joins)
                joins[e[1]] = (e[2], e[3], env, dict(joins))
                e = e[4]
                continue
            if k == 'jump':
                args = [self.atom(a, env) for a in e[2]]
                params, body, at, outer = joins[e[1]]
                env = dict(at)
                for (n, _), v in zip(params, args): env[n] = v
                e, joins = body, outer
                continue
            if k == 'app':
                f = self.atom(e[1], env)
                if not e[2]: return [self.whnf(f)]
                body, env = self.apply(f, [self.atom(a, env) for a in e[2]])
                if body is None: return [env]
                e, joins = body, {}
                continue
            if k == 'ret': return [self.atom(a, env) for a in e[1]]
            if k == 'con': return [Data(e[1], [self.atom(a, env) for a in e[2]])]
            if k == 'bottom': raise Bottom()
            if k == 'new': return [None, self.atom(e[1], env)]
            if e[1] == 'ReadMutVar': return [None, self.atom(e[2][0], env)]
            if k == 'ccall': return [mix(*[self.atom(a, env) for a in e[2]])]
            return [self.prim(e[1], [self.atom(a, env) for a in e[2]])]

    def prim(self, op, a):
        if op.startswith('Narrow:'): return wrap(op[7:], a[0])
        x = a[0]
        y = a[1] if len(a) > 1 else None
        u = lambda v: v & (2 ** 64 - 1)
        if op.startswith('IndexAddr:'):
            t = op[10:]
            size = {'d': 8, 'f': 4}.get(t) or BITS[t][0] // 8
            part = (x + b'\0')[y * size:(y + 1) * size]
            if t in 'df': return struct.unpack('<' + t, part)[0]
            return int.from_bytes(part, 'little', signed=BITS[t][1])
        if op == 'DataToTag': return x.con.tag - 1
        if op == 'SamePtr': return 1
        if op == 'Add': return wrap('w', x + y)
        if op == 'Sub': return wrap('w', x - y)
        if op == 'Mul': return wrap('w', x * y)
        if op == 'And': return wrap('w', x & y)
        if op == 'Or': return wrap('w', x | y)
        if op == 'Xor': return wrap('w', x ^ y)
        if op == 'Neg': return wrap('w', -x)
        if op == 'Not': return wrap('w', ~x)
        if op in ('QuotS', 'RemS'):
            q = abs(x) // abs(y) * (1 if (x < 0) == (y < 0) else -1)
            return wrap('w', q) if op == 'QuotS' else wrap('w', x - q * y)
        if op == 'QuotU': return wrap('w', u(x) // u(y))
        if op == 'RemU': return wrap('w', u(x) % u(y))
        if op == 'Shl': return wrap('w', x << y)
        if op == 'ShrS': return x >> y
        if op == 'ShrU': return wrap('w', u(x) >> y)
        if op == 'Widen': return x
        if op in ('DoubleToInt', 'FloatToInt'): return to_int(x)
        if op == 'IntToDouble': return float(x)
        if op == 'IntToFloat': return int_to_single(x)
        if op == 'FloatToDouble': return x
        if op == 'DoubleToFloat': return single(x)
        if op in ('DNeg', 'FNeg'): return -x
        if op == 'DAdd': return x + y
        if op == 'DSub': return x - y
        if op == 'DMul': return x * y
        if op == 'DDiv': return divide(x, y)
        if op == 'FDiv': return single(divide(x, y))
        if op == 'FAdd': return single(x + y)
        if op == 'FSub': return single(x - y)
        if op == 'FMul': return single(x * y)
        c = op[1:] if op[0] in 'DF' else op.rstrip('SU')
        if op.endswith('U'): x, y = u(x), u(y)
        return int({'Eq': x == y, 'Ne': x != y, 'Lt': x < y, 'Le': x <= y, 'Gt': x > y, 'Ge': x >= y}[c])

def divide(x, y):
    if y: return x / y
    if x == 0 or x != x: return float('nan')
    return math.copysign(float('inf'), x) * math.copysign(1.0, y)

def int_to_single(x):
    """Rounds once, to even, as the processor does."""
    if x == 0: return 0.0
    sign, v = (-1, -x) if x < 0 else (1, x)
    shift = max(v.bit_length() - 24, 0)
    q, r = v >> shift, v & ((1 << shift) - 1)
    half = 1 << shift >> 1
    if shift and (r > half or r == half and q & 1): q += 1
    return float(sign * (q << shift))

ROUNDS = 24

def interpret(g, tests):
    """What the program prints, and how many steps it takes."""
    i = Interpreter(g, 400_000)
    out = []
    for t in tests:
        acc = 0
        for r in range(1, ROUNDS + 1): acc = wrap('w', acc * 31 + i.eval(('app', ('g', t), [('lit', 'w', r)]), {}, {})[0])
        out.append(acc)
    return ''.join('%d\n' % x for x in out + [0]), 400_000 - i.steps

def make(seed, size):
    """A program. Those that don't end, or that need a value that doesn't exist, are thrown away."""
    for attempt in range(200):
        g = Generator('%d.%d' % (seed, attempt), size)
        try:
            tests = g.program()
            return (g, tests, *interpret(g, tests))
        except (TooLong, Bottom): continue
    raise SystemExit('no program for seed %d' % seed)

VARIANTS = [
    ('plain', '', []),
    ('tiny', '', ['-A8k', '-ki1k', '-kc2k', '-kb1k', '-V0.0001', '-C0']),
    ('sanity', '_debug', ['-A8k', '-DS', '-ki1k', '-kc2k', '-kb1k']),
    ('compact', '', ['-A8k', '-c']),
    ('threaded sanity', '_thr_debug', ['-A8k', '-DS', '-N2']),
]

def problem(text, want, path, linker, tool, mix_o, g, variants=VARIANTS):
    """What is wrong with the compiled program, or None."""
    open(path, 'w').write(text)
    obj = path[:-4] + '.o'
    # Some of them with the code that is normally for very large functions.
    r = subprocess.run([tool, path, obj, *(['--far'] if g.far else [])], capture_output=True, text=True, timeout=20)
    if r.returncode: return 'compile', (r.stdout + r.stderr)[:500]
    linked = {}
    for v in variants:
        label, way, flags = v
        if way not in linked:
            exe = path[:-4] + way
            error = linker.link([linker.main, obj, mix_o], exe, way, ['base', 'ghc-prim'])
            if error: return 'link', error[:500]
            linked[way] = exe
        # GHC's runtime system can't handle these programs with so little memory. When arguments
        # fill most of a stack chunk, it tries again forever with chunks of the same size. When
        # code asks for several blocks at once, a nursery of a few blocks can end up with that
        # group as its last, which `resizeNurseriesEach` doesn't expect.
        if g.wide: flags = [f.replace('-kc2k', '-kc16k').replace('-A8k', '-A256k') for f in flags]
        try: r = subprocess.run([linked[way]] + (['+RTS'] + flags if flags else []), capture_output=True, text=True, timeout=20)
        except subprocess.TimeoutExpired: return label, 'timed out'
        if r.returncode or r.stdout != want:
            return label, 'exit code %d, printed %r, not %r\n%s' % (r.returncode, r.stdout[:300], want[:300], r.stderr[:500])
    for f in list(linked.values()) + [obj, path]: os.remove(f)
    return None

def check(seed, size, linker, tool, work, mix_o):
    g, tests, want, steps = make(seed, size)
    return seed, problem(program_text(g, tests, ROUNDS), want, os.path.join(work, 'fuzz%d.stg' % seed), linker, tool, mix_o, g), steps

# Reduction. Every step puts an expression in the place of a larger one of the same type.

def smaller(e):
    """Expressions that could replace `e`, the ones that save most first."""
    k = e[0]
    if k == 'let':
        yield e[2]
        n = len(e[1])
        if n > 3:
            yield ('let', e[1][:n // 2], e[2])
            yield ('let', e[1][n // 2:], e[2])
        for i in range(n):
            if n > 1: yield ('let', e[1][:i] + e[1][i + 1:], e[2])
        for i, (n, r) in enumerate(e[1]):
            if r[0] == 'con': continue
            for x in smaller(r[-1]): yield ('let', e[1][:i] + [(n, r[:-1] + (x,))] + e[1][i + 1:], e[2])
        for x in smaller(e[2]): yield ('let', e[1], x)
    elif k == 'join':
        yield e[4]
        yield e[3]
        for x in smaller(e[4]): yield e[:4] + (x,)
        for x in smaller(e[3]): yield e[:3] + (x, e[4])
    elif k == 'case':
        a = e[2]
        if a[0] == 'bind':
            yield a[2]
            for x in smaller(a[2]): yield ('case', e[1], a[:2] + (x,))
        else:
            for b in a[2]: yield b[-1]
            if a[3] is not None:
                yield a[3]
                for i in range(len(a[2])):
                    if len(a[2]) > 1: yield ('case', e[1], a[:2] + (a[2][:i] + a[2][i + 1:], a[3]))
                for x in smaller(a[3]): yield ('case', e[1], a[:3] + (x,))
            for i, b in enumerate(a[2]):
                for x in smaller(b[-1]): yield ('case', e[1], a[:2] + (a[2][:i] + [b[:-1] + (x,)] + a[2][i + 1:], a[3]))
        for x in smaller(e[1]): yield ('case', x, a)

def reduce(seed, size, linker, tool, work, mix_o):
    g, tests, want, _ = make(seed, size)
    path = os.path.join(work, 'reduced%d.stg' % seed)
    first = problem(program_text(g, tests, ROUNDS), want, path, linker, tool, mix_o, g)
    if first is None: return print('seed %d passes' % seed)
    variants = [v for v in VARIANTS if v[0] == first[0]] or VARIANTS[:1]
    numbers = itertools.count()

    def fails(program):
        h = copy.copy(g)
        h.tops, tests = program
        try: want, _ = interpret(h, tests)
        except Exception: return False
        path = os.path.join(work, 'try%d.stg' % next(numbers))
        found = problem(program_text(h, tests, ROUNDS), want, path, linker, tool, mix_o, g, variants)
        for f in glob.glob(path[:-4] + '*'): os.remove(f)
        if found is None or found[0] != first[0]: return False
        return first[0] != 'compile' or found[1].split(':')[-1] == first[1].split(':')[-1]

    def candidates(tops, tests):
        n = len(tests)
        if n > 3:
            yield tops, tests[:n // 2]
            yield tops, tests[n // 2:]
        for t in tests: yield tops, [u for u in tests if u != t]
        for t in tops: yield [u for u in tops if u is not t], tests
        for i, (n, params, body) in enumerate(tops):
            if params is not None: found = smaller(body)
            elif body[0] == 'thunk': found = (('thunk', x) for x in smaller(body[1]))
            else: continue
            for x in found: yield tops[:i] + [(n, params, x)] + tops[i + 1:], tests

    threading.stack_size(256 << 20)
    program = g.tops, tests
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        skip, since = 0, 0
        while True:
            # Go on where the last success was, and stop after a whole round without one.
            found = None
            tries = itertools.islice(candidates(*program), skip, None)
            done = skip
            while found is None:
                batch = list(itertools.islice(tries, os.cpu_count()))
                if not batch: break
                for i, ok in enumerate(pool.map(fails, batch)):
                    if ok and found is None: found, skip = batch[i], done + i
                done += len(batch)
            if found is not None: program, since = found, 1
            elif since: skip, since = 0, 0
            else: break
    g.tops, tests = program
    text = program_text(g, tests, ROUNDS)
    want, _ = interpret(g, tests)
    print(text)
    print('-- %s: %s' % problem(text, want, path, linker, tool, mix_o, g, variants))

def main():
    p = argparse.ArgumentParser()
    p.add_argument('--tool', default=os.path.join(run.ROOT, 'out/gentool'))
    p.add_argument('--ghc', default=os.environ.get('GHC', 'ghc'))
    p.add_argument('--seeds', default='0:200', help='FIRST:COUNT')
    p.add_argument('--size', type=int, default=6)
    p.add_argument('--keep')
    p.add_argument('--show', type=int, metavar='SEED', help='print a program')
    p.add_argument('--functions', type=int, metavar='N', help='print a program with this many functions, to measure the speed of the compiler')
    p.add_argument('--reduce', type=int, metavar='SEED', help='find the smallest program that fails like this one')
    a = p.parse_args()
    if a.functions:
        g = Generator(a.show or 0, a.size, a.functions)
        return print(program_text(g, g.program(), ROUNDS))
    if a.show is not None:
        g, tests, want, _ = make(a.show, a.size)
        print(program_text(g, tests, ROUNDS))
        print('-- prints:', want.split())
        return
    first, count = map(int, a.seeds.split(':'))
    work = a.keep or tempfile.mkdtemp(prefix='fhc-fuzz.')
    os.makedirs(work, exist_ok=True)
    try: failed = run_all(a, first, count, work)
    finally:
        if not a.keep: shutil.rmtree(work)
    sys.exit(1 if failed else 0)

def run_all(a, first, count, work):
    linker = run.Linker(a.ghc, work)
    c = os.path.join(work, 'mix.c')
    open(c, 'w').write(MIX_C)
    mix_o = linker.compile_c(c)
    if a.reduce is not None: return reduce(a.reduce, a.size, linker, a.tool, work, mix_o)
    failed = steps = 0
    with concurrent.futures.ProcessPoolExecutor(os.cpu_count(), initializer=big_stack) as pool:
        for f in concurrent.futures.as_completed([pool.submit(check, s, a.size, linker, a.tool, work, mix_o) for s in range(first, first + count)]):
            seed, why, n = f.result()
            steps += n
            if why:
                failed += 1
                print('seed %d: %s: %s' % (seed, *why), flush=True)
    print('%d of %d programs pass; %d steps each on average' % (count - failed, count, steps // count))
    return failed

def big_stack(): sys.setrecursionlimit(20000)

if __name__ == '__main__':
    big_stack()
    main()
