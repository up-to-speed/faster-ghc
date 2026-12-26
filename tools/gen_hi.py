#!/usr/bin/env python3
"""gen_hi.py src/exact/hi/format.txt src/exact/hi: writes skip.blood, show.blood and copy.blood, which go over the values of an interface file."""
import re, sys

BUILTIN = {'Byte', 'Bool', 'Int', 'Word', 'Char', 'Integer', 'FS', 'Name', 'Binder', 'Selector', 'Bytes'}
# Records whose fields can also be skipped and copied one by one. Fields behind a pointer are, there, without the pointer.
APART = {'ModIface', 'Dependencies'}


def snake(x):
    x = re.sub(r'(.)([A-Z][a-z]+)', r'\1_\2', x)
    return re.sub(r'([a-z0-9])([A-Z])', r'\1_\2', x).lower()


# A field: ('type', T), ('list', f, starred), ('maybe', f), ('lazy', f), ('tuple', [f]).
class Fields:
    def __init__(self, text):
        self.toks = re.findall(r'\[\*?|[\](){}?~|]|[A-Za-z_0-9]+:|[A-Za-z_0-9]+', text)
        self.i = 0

    def peek(self):
        return self.toks[self.i] if self.i < len(self.toks) else None

    def next(self):
        self.i += 1
        return self.toks[self.i - 1]

    def one(self):
        t = self.next()
        if t in ('[', '[*'):
            inner = self.one()
            assert self.next() == ']', self.toks
            return ('list', inner, t == '[*')
        if t == '?': return ('maybe', self.one())
        if t == '~': return ('lazy', self.one())
        if t == '(':
            parts = []
            while self.peek() != ')': parts.append(self.one())
            self.next()
            return ('tuple', parts)
        assert re.match(r'[A-Z]', t), (t, self.toks)
        return ('type', t)

    def named(self):
        out = []
        while self.peek() is not None:
            label = self.next()[:-1] if self.peek().endswith(':') else None
            out.append((label, self.one()))
        return out


def parse(text):
    types = {}
    for line in text.split('\n'):
        if not line.strip() or line.startswith('#'): continue
        name, rhs = line.split(' = ', 1)
        alts = []
        for alt in rhs.split(' | '):
            m = re.match(r'(?:(\d+) )?(\w+) ?(.*)$', alt)
            alts.append((None if m[1] is None else int(m[1]), m[2], Fields(m[3]).named()))
        assert len(alts) == 1 or all(a[0] is not None for a in alts), name
        assert name not in types, name
        types[name] = alts
    used = set()
    def note(f):
        if f[0] == 'type': used.add(f[1])
        elif f[0] == 'tuple': [note(x) for x in f[1]]
        else: note(f[1])
    for alts in types.values():
        for _, _, fields in alts: [note(f) for _, f in fields]
    assert not used - set(types) - BUILTIN, used - set(types) - BUILTIN
    assert not set(types) - used - {'ModIface'}, set(types) - used
    return types


def enum(alts):
    return all(t is not None and not f for t, _, f in alts)


class Out:
    def __init__(self): self.lines, self.n = [], 0
    def put(self, ind, s): self.lines.append('    ' * ind + s)
    def var(self):
        self.n += 1
        return f'n{self.n}'


SKIP = {'Byte': 'r.at += 1', 'Bool': 'r.at += 1', 'Int': 'h.skip_number(mut r)', 'Word': 'h.skip_number(mut r)', 'Char': 'h.skip_number(mut r)',
        'Integer': 'h.skip_integer(mut r)', 'FS': 'h.skip_number(mut r)', 'Name': 'h.skip_number(mut r)', 'Binder': 'h.skip_number(mut r)', 'Selector': 'h.skip_number(mut r)', 'Bytes': 'h.skip_bytes(mut r)'}


def skip(o, types, f, ind):
    kind = f[0]
    if kind == 'type':
        t = f[1]
        if t in BUILTIN: o.put(ind, SKIP[t])
        elif enum(types[t]): o.put(ind, 'r.at += 1')
        else: o.put(ind, f'h.skip_{snake(t)}(mut r)')
    elif kind == 'list':
        o.put(ind, 'for _ in 0..h.count(mut r) {')
        skip(o, types, f[1], ind + 1)
        o.put(ind, '}')
    elif kind == 'maybe':
        o.put(ind, 'if h.byte(mut r) != 0 {')
        skip(o, types, f[1], ind + 1)
        o.put(ind, '}')
    elif kind == 'lazy': o.put(ind, 'h.skip_lazy(mut r)')
    else:
        for x in f[1]: skip(o, types, x, ind)


def show(o, types, f, ind):
    kind = f[0]
    if kind == 'type':
        t = f[1]
        if t in BUILTIN: o.put(ind, f'h.show_{snake({"Binder": "Name", "Selector": "Name"}.get(t, t))}(names, mut r, mut o)')
        else: o.put(ind, f'h.show_{snake(t)}(names, mut r, mut o, d)')
    elif kind == 'list':
        star = f[2]
        n, i = o.var(), o.var()
        o.put(ind, f'let {n} = h.count(mut r)')
        o.put(ind, 'o.push_str("[")')
        o.put(ind, f'for {i} in 0..{n} {{')
        if star:
            o.put(ind + 1, 'hi_line(mut o, d + 1)')
            o.put(ind + 1, 'let outer = d')
            o.put(ind + 1, '{')
            o.put(ind + 2, 'let d = outer + 1')
            show(o, types, f[1], ind + 2)
            o.put(ind + 1, '}')
        else:
            o.put(ind + 1, f'if {i} > 0 {{ o.push_str(", ") }}')
            show(o, types, f[1], ind + 1)
        o.put(ind, '}')
        o.put(ind, 'o.push_str("]")')
    elif kind == 'maybe':
        o.put(ind, 'if h.byte(mut r) != 0 {')
        show(o, types, f[1], ind + 1)
        o.put(ind, '} else { o.push_str("-") }')
    elif kind == 'lazy':
        o.put(ind, 'h.enter_lazy(mut r)')
        show(o, types, f[1], ind)
    else:
        o.put(ind, 'o.push_str("(")')
        for k, x in enumerate(f[1]):
            if k: o.put(ind, 'o.push_str(" ")')
            show(o, types, x, ind)
        o.put(ind, 'o.push_str(")")')


# Types without strings, names and pointers: their bytes are the same everywhere.
def plain_types(types):
    plain = set(types)
    def ok(f):
        if f[0] == 'type': return f[1] in plain or f[1] in {'Byte', 'Bool', 'Int', 'Word', 'Char', 'Integer', 'Bytes'}
        if f[0] == 'tuple': return all(ok(x) for x in f[1])
        return f[0] != 'lazy' and ok(f[1])
    while True:
        bad = {t for t in plain if not all(ok(f) for _, _, fields in types[t] for _, f in fields)}
        if not bad: return ok
        plain -= bad


def copy(o, types, plain, f, ind):
    kind = f[0]
    if plain(f):
        at = o.var()
        o.put(ind, f'let {at} = r.at')
        skip(o, types, f, ind)
        o.put(ind, f'h.copy_raw({at}, r.at, mut o)')
    elif kind == 'type': o.put(ind, f'h.copy_{snake(f[1])}(names, mut r, mut o)')
    elif kind == 'list':
        n = o.var()
        o.put(ind, f'let {n} = h.count(mut r)')
        o.put(ind, f'o.count({n})')
        o.put(ind, f'for _ in 0..{n} {{')
        copy(o, types, plain, f[1], ind + 1)
        o.put(ind, '}')
    elif kind == 'maybe':
        b = o.var()
        o.put(ind, f'let {b} = h.byte(mut r)')
        o.put(ind, f'o.byte({b})')
        o.put(ind, f'if {b} != 0 {{')
        copy(o, types, plain, f[1], ind + 1)
        o.put(ind, '}')
    elif kind == 'lazy':
        at = o.var()
        o.put(ind, 'h.enter_lazy(mut r)')
        o.put(ind, f'let {at} = o.begin_lazy()')
        copy(o, types, plain, f[1], ind)
        o.put(ind, f'o.end_lazy({at})')
    else:
        for x in f[1]: copy(o, types, plain, x, ind)


HEAD = '''/// %s
///
/// Made by `tools/gen_hi.py` from `format.txt`; change that.
namespace fhc.exact.core
'''


def main():
    types = parse(open(sys.argv[1]).read())
    o = Out()
    for t, alts in types.items():
        if enum(alts): continue
        o.put(0, f'\nfn Hi.skip_{snake(t)}(h: Hi, mut r: HiAt) {{')
        if alts[0][0] is None:
            for _, f in alts[0][2]: skip(o, types, f, 1)
        else:
            o.put(1, 'match h.byte(mut r) {')
            for tag, con, fields in alts:
                if fields:
                    o.put(2, f'{tag} => {{')
                    for _, f in fields: skip(o, types, f, 3)
                    o.put(2, '}')
            bare = [str(tag) for tag, _, fields in alts if not fields]
            if bare: o.put(2, ' | '.join(bare) + ' => {}')
            o.put(2, f'_ => r.unknown("{t}")')
            o.put(1, '}')
        o.put(0, '}')
        if t in APART:
            for label, f in alts[0][2]:
                if f[0] == 'lazy': f = f[1]
                o.put(0, f'\nfn Hi.skip_{snake(t)}_{label}(h: Hi, mut r: HiAt) {{')
                skip(o, types, f, 1)
                o.put(0, '}')
    open(sys.argv[2] + '/skip.blood', 'w').write(HEAD % 'Goes past values of an interface file.' + '\n'.join(o.lines) + '\n')

    o = Out()
    for t, alts in types.items():
        top = t == 'ModIface'
        o.put(0, f'\nfn Hi.show_{snake(t)}(h: Hi, names: fhc.exact.Names, mut r: HiAt, mut o: Vec<u8>, d: u32) {{')
        def fields_of(con, fields, ind):
            wrap = fields and not top
            if wrap: o.put(ind, f'o.push_str("({con}")')
            else: o.put(ind, f'o.push_str("{con}")')
            for label, f in fields:
                if top: o.put(ind, f'o.push_str("\\n{label}: ")')
                else: o.put(ind, f'o.push_str(" {label + "=" if label else ""}")')
                show(o, types, f, ind)
            if wrap: o.put(ind, 'o.push_str(")")')
        if alts[0][0] is None: fields_of(alts[0][1], alts[0][2], 1)
        else:
            o.put(1, 'match h.byte(mut r) {')
            for tag, con, fields in alts:
                o.put(2, f'{tag} => {{')
                fields_of(con, fields, 3)
                o.put(2, '}')
            o.put(2, f'_ => r.unknown("{t}")')
            o.put(1, '}')
        o.put(0, '}')
    open(sys.argv[2] + '/show.blood', 'w').write(HEAD % 'Writes the values of an interface file as text, for comparing two files.' + '\n'.join(o.lines) + '\n')

    o = Out()
    plain = plain_types(types)
    for t, alts in types.items():
        if t in APART:
            for label, f in alts[0][2]:
                if f[0] == 'lazy': f = f[1]
                o.put(0, f'\nfn Hi.copy_{snake(t)}_{label}(h: Hi, names: fhc.exact.Names, mut r: HiAt, mut o: HiOut) {{')
                copy(o, types, plain, f, 1)
                o.put(0, '}')
        if t == 'ModIface' or plain(('type', t)): continue
        o.put(0, f'\nfn Hi.copy_{snake(t)}(h: Hi, names: fhc.exact.Names, mut r: HiAt, mut o: HiOut) {{')
        if alts[0][0] is None:
            for _, f in alts[0][2]: copy(o, types, plain, f, 1)
        else:
            o.put(1, 'let tag = h.byte(mut r)')
            o.put(1, 'o.byte(tag)')
            o.put(1, 'match tag {')
            for tag, con, fields in alts:
                if fields:
                    o.put(2, f'{tag} => {{')
                    for _, f in fields: copy(o, types, plain, f, 3)
                    o.put(2, '}')
            bare = [str(tag) for tag, _, fields in alts if not fields]
            if bare: o.put(2, ' | '.join(bare) + ' => {}')
            o.put(2, f'_ => r.unknown("{t}")')
            o.put(1, '}')
        o.put(0, '}')
    open(sys.argv[2] + '/copy.blood', 'w').write(HEAD % 'Copies values of an interface file to a `HiOut`, which numbers strings and names anew or writes them in full.' + '\n'.join(o.lines) + '\n')


main()
