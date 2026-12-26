#!/usr/bin/env python3
"""Makes the ids, arrays, reader and printer of the syntax tree from its definitions.

    python3 -I tools/gen_tree.py src/exact/hs/tree.blood src/exact/hs

The definitions say with `Node:`, `Form:`, `None:` and backquoted forms how GHC's constructors map to them (see the head of
tree.blood). Writes ids.blood, read.blood and show.blood into the given folder.
"""
import re
import sys
from pathlib import Path

# Types from other files: how to write "nothing" of one. Each has a reader `Reading.<snake>` in input.blood and a printer
# `Printer.<snake>` in output.blood.
KNOWN = {
    'bool': 'false', 'u32': '0', 'u64': '0',
    'Str': 'Str {}', 'Span': 'Span {}', 'LStr': 'LStr {}', 'DotField': 'DotField {}', 'DotDot': 'DotDot {}',
    'NameId': 'NameId {}', 'NameSet': 'NameSet {}', 'IdP': 'IdP {}', 'LId': 'LId {}', 'Rdr': 'Rdr {}', 'FieldOcc': 'FieldOcc {}',
    'FieldGre': 'FieldGre {}', 'ConLikeName': 'ConLikeName {}', 'IdPair': 'IdPair {}', 'MaybeRole': 'MaybeRole {}',
    'Ty': 'Ty {}', 'Tys': 'Tys {}', 'Scaled': 'Scaled {}', 'Co': 'Co {}', 'Var': 'Var {}', 'Vars': 'Vars {}', 'TyCon': 'TyCon {}',
    'Expr': 'Expr {}', 'EvBindsVar': 'EvBindsVar {}',
    'Big': 'Big {}', 'Fixity': 'Fixity {}', 'Inline': 'Inline {}', 'SccMark': 'SccMark {}', 'Activation': '.Always', 'CType': 'CType {}',
    'SrcStrict': '.None', 'SrcUnpack': '.None',
}
SPECIAL = {'NameId': 'hs_name', 'Var': 'hs_var', 'Vars': 'hs_vars', 'Ty': 'hs_ty', 'Tys': 'hs_tys', 'Co': 'hs_co',
           'bool': 'bool_', 'u32': 'u32_', 'u64': 'u64_', 'Str': 'str_', 'TyCon': 'ty_con'}
# Lists of these appear in no node, but in a whole module (module.blood).
WHOLE = {'HsGroup', 'ImportDecl', 'RuleDecls', 'ForeignDecl', 'SpecPrag'}
KEYWORDS = {'type', 'match', 'if', 'else', 'for', 'while', 'loop', 'let', 'fn', 'pub', 'priv', 'impl', 'trait', 'enum', 'struct',
            'test', 'region', 'recur', 'view', 'layer', 'service', 'mut', 'move', 'is', 'in', 'break', 'continue', 'return', 'fail',
            'try', 'catch', 'provide', 'const', 'namespace', 'where', 'needs', 'fails'}


def snake(name):
    s = re.sub(r'(?<=[a-z0-9])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])', '_', name).lower()
    return s


def accessor(name):
    s = snake(re.sub(r'^Hs(?=[A-Z])', '', name))
    return s + '_' if s in KEYWORDS else s


class Type:
    def __init__(self, kind, name, docs):
        self.kind, self.name = kind, name
        text = '\n'.join(docs)
        self.node = tag(text, 'Node')
        self.form = tag(text, 'Form')
        self.none = tag(text, 'None')
        self.variants = []  # (name, form or None, [(field, type)])
        self.fields = []


def tag(text, key):
    m = re.search(rf'^{key}: `?(.*?)`?$', text, re.M)
    return m.group(1) if m else None


def fields_of(text):
    out = []
    for part in re.split(r',\s*|\n', text):
        part = re.sub(r'\s*=\s*.*$', '', part.strip()).removeprefix('pub ')
        if part and not part.startswith('///'):
            name, ty = part.split(':', 1)
            out.append((name.strip(), ty.strip()))
    return out


def parse(source):
    types, docs = [], []
    lines = source.split('\n')
    i = 0
    while i < len(lines):
        line = lines[i]
        if line.startswith('///'):
            docs.append(line[3:].strip())
        elif m := re.match(r'pub (struct|enum) (\w+) \{(.*)$', line):
            kind, name, rest = m.groups()
            t = Type(kind, name, docs)
            if rest.strip().endswith('}'):
                body = [rest.rsplit('}', 1)[0]]
            else:
                body = []
                i += 1
                while lines[i] != '}':
                    body.append(lines[i])
                    i += 1
            if kind == 'struct':
                t.fields = fields_of('\n'.join(body))
            else:
                parse_variants(t, body)
            types.append(t)
            docs = []
        elif not line.startswith('@'):
            docs = []
        i += 1
    return types


def parse_variants(t, body):
    if len(body) == 1:
        t.variants = [(v.strip(), v.strip(), []) for v in body[0].split(',')]
        return
    form = None
    for line in body:
        line = line.strip()
        if m := re.match(r'/// `([^`]*)`', line):
            form = form or m.group(1)
        elif m := re.match(r'(\w+)(?: \{ (.*) \})?$', line):
            fs = fields_of(m.group(2) or '')
            t.variants.append((m.group(1), form or (None if m.group(1) == 'Missing' or fs else m.group(1)), fs))
            form = None


# ---- Forms ----

def parse_form(text):
    words = re.findall(r'\(,\)|\(\)|[{}|]|=>|[\w:%]+', text)
    pos = 0

    def items(stop):
        nonlocal pos
        out = []
        while pos < len(words) and words[pos] not in stop:
            w = words[pos]
            pos += 1
            if w == '{':
                alts = []
                while True:
                    alts.append(items('|}'))
                    pos += 1
                    if words[pos - 1] == '}':
                        break
                out.append(('choice', alts))
            elif w == '=>':
                out[-1] = ('peek', out[-1][1])
            elif w == '_':
                out.append(('skip',))
            elif w in ('(,)', '()') or w[0].isupper() or w[0] == ':':
                out.append(('word', w))
            else:
                out.append(('field', w))
        return out
    return items('')


def names_in(items):
    for x in items:
        if x[0] == 'field':
            yield x[1]
        elif x[0] == 'choice':
            for alt in x[1]:
                yield from names_in(alt)


class Gen:
    def __init__(self, types):
        self.types = {t.name: t for t in types}
        self.nodes = {t.node: t for t in types if t.node}

    def default(self, ty):
        if ty in KNOWN:
            return KNOWN[ty]
        if ty.startswith('Seq<'):
            return 'Seq {}'
        if ty in self.nodes:
            return ty + ' {}'
        t = self.types[ty]
        if t.kind == 'struct':
            return f'{t.name} {{ ' + ', '.join(f'{f}: {self.default(x)}' for f, x in t.fields) + ' }'
        name, _, fs = t.variants[0]
        return f'.{name}' + (' { ' + ', '.join(f'{f}: {self.default(x)}' for f, x in fs) + ' }' if fs else '')

    def fn(self, ty):
        if ty in SPECIAL:
            return SPECIAL[ty]
        m = re.match(r'Seq<(\w+)>$', ty)
        return snake(m.group(1)) + '_seq' if m else snake(ty) + ('_' if snake(ty) in KEYWORDS else '')

    # ---- ids.blood ----

    def ids(self):
        out = [HEAD, 'namespace fhc.exact.core', '']
        for node, t in self.nodes.items():
            out += [f'/// `{t.name}` by its number.', '@derive(Copy, Eq, Hash)', f'pub struct {node} {{ pub id: u32 = 0 }}', '',
                    f'impl Words for {node} {{',
                    '    fn width() -> u32 { 1 }',
                    f'    fn load(words: Vec<u32>, at: u64) -> {node} {{ {node} {{ id: words[at] }} }}',
                    f'    fn save(x: {node}, mut words: Vec<u32>) {{ words.push(x.id) }}',
                    '}', '']
        out += ['/// All syntax of one module: an array for each kind of node, and one with the spans of its nodes. Number 0 of each is a dummy.',
                'pub struct Tree {',
                '    /// What the lists hold (`Seq`).', '    pub items: Vec<u32>',
                '    /// Lists under construction.', '    pub stack: Vec<u32>',
                '    pub bags: Vec<BagNode>', '    pub rdrs: Vec<RdrName>', '    pub ev_binds_vars: Vec<EvBindsVarData>']
        for node, t in self.nodes.items():
            a = accessor(node)
            out += [f'    {a}_nodes: Vec<{t.name}>', f'    {a}_spans: Vec<Span>']
        out += ['}', '', 'pub fn Tree.new() -> Tree {', '    let t = Tree {', '        items: [0], stack: [], bags: [], rdrs: [], ev_binds_vars: []']
        for node in self.nodes:
            a = accessor(node)
            out += [f'        {a}_nodes: [], {a}_spans: [Span {{}}]']
        out += ['    }', '    t.rdrs.push(.Exact { name: NameId {} })', '    t.bags.push(.List { from: 0, len: 0 })', '    t.ev_binds_vars.push(EvBindsVarData.none())']
        for node, t in self.nodes.items():
            out += [f'    t.{accessor(node)}_nodes.push({self.default_node(t)})']
        out += ['    t', '}', '']
        for node, t in self.nodes.items():
            a = accessor(node)
            out += [f'pub fn Tree.{a}(t: Tree, x: {node}) -> {t.name} {{ t.{a}_nodes[x.id.to_u64()] }}', '',
                    f'pub fn Tree.{a}_span(t: Tree, x: {node}) -> Span {{ t.{a}_spans[x.id.to_u64()] }}', '',
                    f'pub fn Tree.add_{a.rstrip("_")}(mut t: Tree, span: Span, node: {t.name}) -> {node} {{',
                    f'    t.{a}_nodes.push(node)', f'    t.{a}_spans.push(span)',
                    f'    {node} {{ id: (t.{a}_nodes.len() - 1).to_u32() }}', '}', '']
        return '\n'.join(out)

    def has_place(self, t):
        return any(ty == 'Span' for _, _, fs in [(0, 0, t.fields)] + t.variants for _, ty in fs)

    def default_node(self, t):
        if t.kind == 'struct':
            return f'{t.name} {{ ' + ', '.join(f'{f}: {self.default(x)}' for f, x in t.fields) + ' }'
        name, _, fs = t.variants[0]
        return f'.{name}' + (' { ' + ', '.join(f'{f}: {self.default(x)}' for f, x in fs) + ' }' if fs else '')

    # ---- read.blood ----

    def steps(self, items, types, late, pad):
        """Code that reads `items`. Fields in `late` are declared already."""
        out = []
        for x in items:
            if x[0] == 'skip':
                out.append(f'{pad}r.skip()')
            elif x[0] == 'word':
                out.append(f'{pad}r.con_word("{x[1]}")')
            elif x[0] == 'peek':
                pass
            elif x[0] == 'field':
                if x[1] not in types:
                    raise SystemExit(f'no field {x[1]} among {list(types)}')
                let = '' if x[1] in late else 'let '
                out.append(f'{pad}{let}{x[1]} = r.{self.fn(types[x[1]])}()')
            else:
                out += self.choice(x[1], types, late, pad)
        return out

    def choice(self, alts, types, late, pad):
        out = []
        for n, alt in enumerate(alts):
            first, rest = alt[0], alt[1:]
            if first[0] == 'word':
                cond, body = f'r.at("{first[1]}")', [f'{pad}    r.skip_word()'] + self.steps(rest, types, late, pad + '    ')
            elif first[0] == 'peek':
                cond, body = f'r.at("{first[1]}")', self.steps(rest, types, late, pad + '    ')
            elif first[0] == 'skip':
                cond, body = 'r.at("_")', self.steps(alt, types, late, pad + '    ')
            else:
                cond, body = 'r.at_number()', self.steps(alt, types, late, pad + '    ')
            last = n == len(alts) - 1
            head = ('if ' if n == 0 else '} else if ') + cond + ' {' if not last else '} else {'
            if last and first[0] == 'word':
                body[0] = f'{pad}    r.r.expect("{first[1]}")'
            out += [f'{pad}{head}'.replace(pad + '}', pad + '}')] + body
        return out + [f'{pad}}}']

    def build(self, items, fields, make, pad, where):
        """Code that reads a value's fields and makes it."""
        types = dict(fields)
        used = list(names_in(items))
        for f in used:
            if f not in types:
                raise SystemExit(f'{where}: the form names {f}, which is no field')
        top = {x[1] for x in items if x[0] == 'field'}
        late = {f for f, _ in fields if f not in top}
        out = [f'{pad}let {f}: {ty} = {self.default(ty)}' for f, ty in fields if f in late and f in used]
        # The dump has no place but a node's own, so that stands for the others.
        rest = {f: 'span' if ty == 'Span' else self.default(ty) for f, ty in fields if f not in used}
        out += self.steps(items, types, late, pad)
        inits = ', '.join(f if f not in rest else f'{f}: {rest[f]}' for f, _ in fields)
        return out + [f'{pad}{make}' + (f' {{ {inits} }}' if fields else '')]

    def reader(self):
        out = [HEAD, 'namespace fhc.exact.core', '']
        for t in self.types.values():
            fn = self.fn(t.node or t.name)
            if t.node:
                a = accessor(t.node)
                none = ''.join(f' || r.none("{w}", {n.count("_")})' for w, n in re.findall(r'(\w{2,})((?: _)*)', t.none or ''))
                out += [f'pub fn Reading.{fn}(mut r: Reading) -> {t.node} {{', f'    if r.absent(){none} {{ return {t.node} {{}} }}',
                        '    let span = r.span()', f'    let node = r.{fn}_node({"span" if self.has_place(t) else ""})', f'    r.s.hs.add_{a.rstrip("_")}(span, node)', '}', '']
                name = f'priv fn Reading.{fn}_node'
            else:
                name = f'pub fn Reading.{fn}'
            out += [f'{name}(mut r: Reading{", span: Span" if t.node and self.has_place(t) else ""}) -> {t.name} {{']
            if not t.node:
                out += [f'    let {"span" if self.has_place(t) else "_"} = r.span()']
            if t.kind == 'struct':
                out += self.build(parse_form(t.form), t.fields, t.name, '    ', t.name)
            else:
                out += ['    let w = r.r.word().clone()', '    match w {']
                keys = {}
                for v, form, fs in t.variants:
                    if form is None:
                        continue
                    items = parse_form(form)
                    alts = items[0][1] if len(items) == 1 and items[0][0] == 'choice' else [items]
                    for alt in alts:
                        key, body = self.variant(alt, fs, v, t.name)
                        keys.setdefault(key, []).append((alt, body))
                for key, cases in keys.items():
                    out += [f'        "{key}" => {{'] + self.cases(key, cases, t.name) + ['        }']
                default = self.default_node(t)
                out += [f'        _ => {{', f'            r.r.unknown("{t.node or t.name}", w)', f'            {default}', '        }', '    }']
            out += ['}', '']
        seqs = sorted({m for t in self.types.values() for _, _, fs in ([(0, 0, t.fields)] + t.variants) for _, ty in fs
                       for m in re.findall(r'Seq<(\w+)>', ty)} | WHOLE)
        for x in seqs:
            out += [f'pub fn Reading.{snake(x)}_seq(mut r: Reading) -> Seq<{x}> {{', '    if r.absent() { return Seq {} }',
                    '    let _ = r.span()', '    let base = r.s.hs.stack.len()', '    let n = r.r.uint32()', '    for _ in 0..n {',
                    f'        let x = r.{self.fn(x)}()', '        r.s.hs.push(x)', '    }', '    r.s.hs.seq(base)', '}', '']
        return '\n'.join(out)

    def variant(self, items, fs, v, where):
        first, pad = items[0], '            '
        if first[0] == 'word' or first[0] == 'peek':
            key, rest = first[1], items[1:]
        else:
            raise SystemExit(f'{where}.{v}: the form must start with a constructor')
        body = [f'{pad}r.r.at -= {len(key)}'] if first[0] == 'peek' else []
        body += self.build(rest, fs, f'.{v}', pad, f'{where}.{v}')
        return key, body

    def cases(self, key, cases, where):
        """The variants that start with the constructor `key`. Several are told apart by the constructor that follows."""
        if len(cases) == 1:
            return cases[0][1]
        out = []
        for n, (items, body) in enumerate(cases):
            if items[1][0] != 'word':
                raise SystemExit(f'{where}: several variants start with {key} and nothing tells them apart')
            cond = f'if r.at("{items[1][1]}") ' if n < len(cases) - 1 else ''
            out += [' ' * 12 + ('} else ' if n else '') + cond + '{'] + ['    ' + line for line in body]
        return out + [' ' * 12 + '}']

    # ---- show.blood ----

    def shower(self):
        out = [HEAD, 'namespace fhc.exact.core', '']
        for t in self.types.values():
            fn = self.fn(t.node or t.name)
            if t.node:
                a = accessor(t.node)
                out += [f'pub fn Printer.{fn}(mut p: Printer, s: Store, x: {t.node}) {{', '    if x.id == 0 { return p.nothing() }',
                        f'    p.node(s, s.hs.{a}_span(x))', f'    let n = s.hs.{a}(x)']
            else:
                out += [f'pub fn Printer.{fn}(mut p: Printer, s: Store, n: {t.name}) {{']
            if t.kind == 'struct':
                out += [f'    p.open("{t.node or t.name}")'] + self.shows(t.fields, 'n.', '    ') + ['    p.close(s)']
            else:
                out += ['    match n {']
                for v, _, fs in t.variants:
                    pat = f'.{v}' + (' { ' + ', '.join([f for f, ty in fs if ty != 'Span'] + ['..'] * any(ty == 'Span' for _, ty in fs)) + ' }' if fs else '')
                    out += [f'        {pat} => {{', f'            p.open("{v}")'] + self.shows(fs, '', '            ') + ['            p.close(s)', '        }']
                out += ['    }']
            out += ['}', '']
        seqs = sorted({m for t in self.types.values() for _, _, fs in ([(0, 0, t.fields)] + t.variants) for _, ty in fs
                       for m in re.findall(r'Seq<(\w+)>', ty)} | WHOLE)
        for x in seqs:
            if x == 'ConLikeName': continue  # a set, in output.blood
            out += [f'pub fn Printer.{snake(x)}_seq(mut p: Printer, s: Store, l: Seq<{x}>) {{', '    p.list(l.len, l.given())',
                    f'    for i in 0..l.len {{', '        p.item()', f'        p.{self.fn(x)}(s, s.hs.at(l, i))', '    }', '    p.end()', '}', '']
        return '\n'.join(out)

    def shows(self, fields, base, pad):
        return [f'{pad}p.field(s, "{f}")\n{pad}p.{self.fn(ty)}(s, {base}{f})' for f, ty in fields if ty != 'Span']


HEAD = '// Made by tools/gen_tree.py from tree.blood; do not edit.'


def main():
    source, folder = Path(sys.argv[1]).read_text(), Path(sys.argv[2])
    gen = Gen(parse(source))
    (folder / 'ids.blood').write_text(gen.ids())
    (folder / 'read.blood').write_text(gen.reader())
    (folder / 'show.blood').write_text(gen.shower())


main()
