#!/usr/bin/env python3
"""edits.py OUT -n N [OPTIONS] SOURCE..: makes the mistakes that people make while they edit, in real modules, for a comparison of our messages with GHC's.

Writes N modules with one mistake each to OUT/src, and OUT/list.txt for `tests/rn/suite/run.py --list OUT/list.txt --refused`. A SOURCE is a folder with Haskell files, or a
file `.txt` with lines as in list.txt: a name, a source and GHC's flags, separated by tabs. What GHC says about a module without a mistake doesn't matter much for mistakes that
its parser finds; for the others, take modules that GHC accepts alone (`--plain` writes those of the SOURCEs without a mistake, to ask GHC).

  -n N         how many modules (default 300)
  --seed N     for other mistakes (default 1)
  --kinds K,.. only these kinds of mistakes, see `KINDS` below; `text` are those that the parser sees, `names` those with names, `decls` those in declarations, types and patterns,
               `actions` those in actions and expressions, `common` the seven that are made most often
  --max N      only modules of at most N lines (default 250)
  --plain      no mistakes: every module that imports only modules of GHC's own packages (needs `out/suite/packages.txt` of a run of run.py)"""
import os, random, re, sys
HERE = os.path.dirname(os.path.realpath(__file__))
TREE = os.path.dirname(os.path.dirname(HERE))

TOKEN = re.compile(r'''(?P<space>[ \t]+)|(?P<line>\n)|(?P<comment>--+(?![!#$%&*+./<=>?@\\^|~:-])[^\n]*)|(?P<string>"(?:[^"\\\n]|\\[^\n]|\\\s*\n\s*\\)*")|(?P<char>'(?:[^'\\\n]|\\[^'\n]+|\\')')
|(?P<number>\d[\w.]*(?<![.]))|(?P<name>(?:[A-Z][\w']*\.)*[A-Za-z_][\w']*\#?)|(?P<symbol>[!#$%&*+./<=>?@\\^|~:-]+)|(?P<special>[()\[\]{},;`])|(?P<other>.)''', re.X)
KEYWORDS = set('case class data default deriving do else foreign if import in infix infixl infixr instance let module newtype of then type where _ forall family qualified as hiding'.split())
RESERVED = {'..', ':', '::', '=', '\\', '|', '<-', '->', '@', '~', '=>'}

def tokens(text):
    """The tokens as (kind, text, start). Block comments and pragmas are one token of the kind `comment`."""
    out, i = [], 0
    while i < len(text):
        if text.startswith('{-', i):
            depth, j = 1, i + 2
            while depth and j < len(text):
                if text.startswith('{-', j): depth, j = depth + 1, j + 2
                elif text.startswith('-}', j): depth, j = depth - 1, j + 2
                else: j += 1
            out.append(('comment', text[i:j], i))
            i = j
            continue
        m = TOKEN.match(text, i)
        kind = m.lastgroup
        if kind == 'name' and m[0] in KEYWORDS: kind = 'keyword'
        if kind == 'symbol' and m[0] in RESERVED: kind = 'reserved'
        out.append((kind, m[0], i))
        i = m.end()
    return out

class Module:
    def __init__(self, text, rnd):
        self.text, self.rnd = text, rnd
        self.all = tokens(text)
        self.solid = [t for t in self.all if t[0] not in ('space', 'line', 'comment')]
        # Where the body begins: after the last import
        ends = [m.end() for m in re.finditer(r'^import\b[^\n]*\n(?:[ \t]+[^\n]*\n)*', text, re.M)]
        self.body = [t for t in self.solid if t[2] >= (ends[-1] if ends else 0)]
        self.lines = text.split('\n')

    def pick(self, where, test=lambda t: True):
        found = [t for t in where if test(t)]
        return self.rnd.choice(found) if found else None

    def put(self, t, new): return self.text[:t[2]] + new + self.text[t[2] + len(t[1]):]

    def line(self, test=lambda l: True):
        found = [i for i, l in enumerate(self.lines) if l.strip() and not l.strip().startswith('--') and test(l)]
        return self.rnd.choice(found) if found else None

    def with_lines(self, lines): return '\n'.join(lines)

def drop(m):
    t = m.pick(m.solid)
    return t and m.put(t, '')
def double(m):
    t = m.pick(m.solid)
    return t and m.put(t, t[1] + ' ' + t[1])
def insert(m):
    t = m.pick(m.solid)
    return t and m.put(t, m.rnd.choice(['(', ')', '[', ']', '=', '->', '<-', ',', '|', '::', 'then', 'else', 'of', 'in', 'do', 'where', 'let', '$', '.', ';', '{', '}', '`', '\\', '"', "'", '@', '!', '~', '-', 'x', '1', ':']) + ' ' + t[1])
SIMILAR = {'=': ['->', '<-', '==', ':='], '->': ['=', '<-', '=>', '-'], '<-': ['=', '->', '<'], '::': [':', '='], ':': ['::', ','], ',': ['', ';'], '|': ['', '||'], '(': ['[', '{', ''], ')': [']', '}', ''], '[': ['('],
           ']': [')'], '=>': ['->', ''], '\\': ['', '/'], 'then': [''], 'else': ['', 'then'], 'of': ['', 'in'], 'in': ['', 'of'], 'where': ['', 'when'], 'do': ['', 'of'], 'let': [''], 'if': ['', 'when'], 'case': ['', 'if'],
           '..': ['.', '...'], '@': ['', ' @ '], '`': ["'", '']}
def swap(m):
    t = m.pick(m.solid, lambda t: t[1] in SIMILAR)
    return t and m.put(t, m.rnd.choice(SIMILAR[t[1]]))
def indent(m):
    i = m.line()
    if i is None: return None
    l, by = m.lines[i], m.rnd.choice([-4, -2, -1, 1, 2, 4])
    old = len(l) - len(l.lstrip(' '))
    return m.with_lines(m.lines[:i] + [' ' * max(0, old + by) + l.lstrip(' ')] + m.lines[i + 1:])
def outdent(m):
    i = m.line(lambda l: l.startswith(' '))
    return None if i is None else m.with_lines(m.lines[:i] + [m.lines[i].lstrip(' ')] + m.lines[i + 1:])
def no_line(m):
    i = m.line()
    return None if i is None else m.with_lines(m.lines[:i] + m.lines[i + 1:])
def two_lines(m):
    i = m.line()
    return None if i is None else m.with_lines(m.lines[:i + 1] + m.lines[i:])
def joined(m):
    i = m.line()
    return None if i is None or i + 1 >= len(m.lines) else m.with_lines(m.lines[:i] + [m.lines[i] + ' ' + m.lines[i + 1].strip()] + m.lines[i + 2:])
def cut(m):
    t = m.pick(m.body)
    return t and m.text[:t[2]] + '\n'
def quote(m):
    t = m.pick(m.solid, lambda t: t[0] in ('string', 'char'))
    return t and m.put(t, t[1][:-1] if m.rnd.random() < 0.5 else t[1][1:])

def misspell(m):
    t = m.pick(m.body, lambda t: t[0] == 'name' and len(t[1].split('.')[-1]) > 2)
    if not t: return None
    name = t[1].split('.')[-1]
    i = m.rnd.randrange(1, len(name) - 1)
    new = m.rnd.choice([name[:i] + name[i + 1:], name[:i] + name[i] + name[i:], name[:i] + name[i + 1] + name[i] + name[i + 2:], name[:i] + 'x' + name[i + 1:]])
    return m.put(t, t[1][:len(t[1]) - len(name)] + new)
def capital(m):
    t = m.pick(m.body, lambda t: t[0] == 'name')
    return t and m.put(t, t[1][0].swapcase() + t[1][1:])
def unimport(m):
    i = m.line(lambda l: l.startswith('import '))
    return None if i is None else m.with_lines(m.lines[:i] + m.lines[i + 1:])
def unlisted(m):
    """Takes an item out of an import list."""
    i = m.line(lambda l: re.match(r'import .*\(.+\)', l) and 'hiding' not in l)
    if i is None: return None
    head, _, items = m.lines[i].partition('(')
    parts = re.split(r',(?![^(]*\))', items.rstrip()[:-1])
    del parts[m.rnd.randrange(len(parts))]
    return m.with_lines(m.lines[:i] + [head + '(' + ','.join(parts) + ')'] + m.lines[i + 1:])
def wrong_import(m):
    i = m.line(lambda l: l.startswith('import '))
    if i is None: return None
    t = [t for t in tokens(m.lines[i]) if t[0] == 'name'][0]
    new = m.rnd.choice([t[1] + 's', t[1][:-1], t[1] + '.Lazy', t[1].replace('.', '.X', 1)])
    return m.with_lines(m.lines[:i] + [m.lines[i][:t[2]] + new + m.lines[i][t[2] + len(t[1]):]] + m.lines[i + 1:])
def unqualified(m):
    t = m.pick(m.body, lambda t: t[0] == 'name' and '.' in t[1])
    return t and m.put(t, m.rnd.choice([t[1].split('.')[-1], 'X.' + t[1].split('.')[-1], t[1] + "'"]))
def no_argument(m):
    t = m.pick(m.body, lambda t: t[0] in ('name', 'number', 'string', 'char') and t[2] and m.text[t[2] - 1] == ' ')
    return t and m.put(t, '')
def more_arguments(m):
    t = m.pick(m.body, lambda t: t[0] in ('name', 'number', 'string', 'char'))
    return t and m.put(t, t[1] + ' ' + m.rnd.choice([x[1] for x in m.body if x[0] in ('name', 'number')] or ['1']))
def other_name(m):
    t = m.pick(m.body, lambda t: t[0] == 'name')
    others = t and [x[1] for x in m.body if x[0] == 'name' and x[1] != t[1] and x[1].split('.')[-1][0].isupper() == t[1].split('.')[-1][0].isupper()]
    return others and m.put(t, m.rnd.choice(others))
def literal(m):
    t = m.pick(m.body, lambda t: t[0] in ('string', 'char', 'number') or t[0] == 'name' and t[1][0].islower())
    return t and m.put(t, '1' if t[0] in ('string', 'char') else '"x"')
def underived(m):
    i = m.line(lambda l: re.search(r'\bderiving\b', l))
    if i is None: return None
    l = m.lines[i]
    at = l.index('deriving')
    names = [t for t in tokens(l) if t[0] == 'name' and t[2] > at and t[1][0].isupper()]
    if not names: return None
    t = m.rnd.choice(names)
    rest = l[t[2] + len(t[1]):]
    return m.with_lines(m.lines[:i] + [re.sub(r',\s*(?=\))|(?<=\()\s*,|,(?=\s*,)', '', l[:t[2]] + rest)] + m.lines[i + 1:])
def no_context(m):
    found = list(re.finditer(r'(?:\([^()\n]*\)|[A-Z][\w.]* [\w\']+) =>', m.text))
    x = m.rnd.choice(found) if found else None
    return x and m.text[:x.start()] + m.text[x.end():]
def no_equation(m):
    """Takes a whole declaration away."""
    starts = [i for i, l in enumerate(m.lines) if re.match(r'[a-z(]', l) and not re.match(r'(import|module)\b', l)]
    if not starts: return None
    i = m.rnd.choice(starts)
    j = i + 1
    while j < len(m.lines) and (m.lines[j][:1] in (' ', '\t') or not m.lines[j]): j += 1
    return m.with_lines(m.lines[:i] + m.lines[j:])

def block(m, start):
    """The lines of one of the top-level declarations that begin with `start`: from, to."""
    starts = [i for i, l in enumerate(m.lines) if re.match(start, l)]
    if not starts: return None
    i = m.rnd.choice(starts)
    j = i + 1
    while j < len(m.lines) and (m.lines[j][:1] in (' ', '\t') or not m.lines[j]): j += 1
    return i, j
def without(m, start):
    at = block(m, start)
    return at and m.with_lines(m.lines[:at[0]] + m.lines[at[1]:])
def no_instance(m): return without(m, r'(deriving .*)?instance\b')
def no_type(m): return without(m, r'(data|newtype|type|class)\b')
def in_text(m, pattern, new, comments=False):
    """Puts `new(match)` in the place of one match of the pattern, outside of comments unless they are asked for."""
    hidden = [] if comments else [(t[2], t[2] + len(t[1])) for t in m.all if t[0] == 'comment']
    found = [x for x in re.finditer(pattern, m.text, re.M) if not any(a <= x.start() < b for a, b in hidden)]
    x = m.rnd.choice(found) if found else None
    made = x and new(x)
    return None if made is None else m.text[:x.start()] + made + m.text[x.end():]
def retyped(m):
    """Another type in a signature."""
    names = sorted({x[1] for x in m.body if x[0] == 'name' and x[1].split('.')[-1][0].isupper()})
    if not names: return None
    def other(x):
        found = [t for t in tokens(x[0]) if t[0] == 'name' and t[2] > x[0].index('::') and t[1].split('.')[-1][0].isupper()]
        if not found: return None
        t = m.rnd.choice(found)
        return x[0][:t[2]] + m.rnd.choice(names + ['Int', 'String', 'Bool', '()']) + x[0][t[2] + len(t[1]):]
    return in_text(m, r"^[ \t]*[a-z_][\w']* *::.*(\n[ \t]+->.*)*", other)
def no_type_argument(m):
    """A type with an argument less."""
    def less(x):
        found = [t for t in tokens(x[0]) if t[0] == 'name' and t[2] > x[0].index('::') and x[0][t[2] - 1] == ' ' and x[0][:t[2] - 1].rstrip()[-1:].isalnum()]
        if not found: return None
        t = m.rnd.choice(found)
        return x[0][:t[2] - 1] + x[0][t[2] + len(t[1]):]
    return in_text(m, r"^[ \t]*[a-z_][\w']* *::.*", less)
def pattern_arguments(m):
    """A constructor pattern with an argument less or more."""
    return in_text(m, r"\(([A-Z][\w']*)((?: [a-z_][\w']*)+)\)(?=.*(=|->))", lambda x: '(' + x[1] + (x[2] + ' _' if m.rnd.random() < 0.5 else ' '.join(x[2].split(' ')[:-1])) + ')')
def method(m):
    """Another name for a method in an instance."""
    at = block(m, r'instance\b')
    found = at and [i for i in range(at[0] + 1, at[1]) if re.match(r"[ \t]+[a-z][\w']*\b.*=", m.lines[i])]
    if not found: return None
    i = m.rnd.choice(found)
    return m.with_lines(m.lines[:i] + [re.sub(r"^([ \t]+[a-z][\w']*)", r'\1s', m.lines[i])] + m.lines[i + 1:])
def no_constructor(m): return in_text(m, r"^[ \t]*[|=] *[A-Z][\w']*\b[^|=\n]*(?=\n[ \t]*\|)|(?<= )\| *[A-Z][\w']*[^|=\n]*", lambda x: ('=' if x[0].lstrip().startswith('=') else ''))
def no_field(m): return in_text(m, r"(?<=[{,] )[a-z][\w']* *:: *[^,{}\n]*(, *|(?=\n))", lambda x: '')
def header(m): return in_text(m, r'^module +[\w.]+', lambda x: x[0] + m.rnd.choice(['s', '.New', "'"]))
def export(m):
    end = m.text.find('where')
    found = [t for t in m.solid if t[0] == 'name' and t[2] < end and t[1] != 'module' and len(t[1]) > 2]
    if m.text.find('module') < 0 or len(found) < 2: return None
    t = m.rnd.choice(found[1:])
    return m.put(t, t[1][:-1])
def swapped(m):
    """Two arguments in the wrong order."""
    return in_text(m, r"(?<=[\w'] )([a-z][\w']*|\([^()\n]*\)) ([a-z][\w']*|\([^()\n]*\)|\d+)(?=[ )\n,])", lambda x: x[2] + ' ' + x[1] if x[1] not in KEYWORDS and x[2] not in KEYWORDS and x[1] != x[2] else None)
def more_deriving(m): return in_text(m, r'\bderiving *\(([^()\n]*)\)', lambda x: 'deriving (%s%s)' % (x[1] + ', ' if x[1].strip() else '', m.rnd.choice(['Functor', 'Num', 'Ix', 'Enum', 'Bounded', 'Generic', 'NFData', 'Monoid', 'Traversable', 'Lift'])))
def no_extension(m):
    def less(x):
        names = [n.strip() for n in x[1].split(',')]
        del names[m.rnd.randrange(len(names))]
        return '{-# LANGUAGE ' + ', '.join(names) + ' #-}' if names else ''
    return in_text(m, r'\{-# *LANGUAGE +([\w, \n]*?) *#-\}', less, comments=True)
def field(m): return in_text(m, r"(?<=[{,]) *[a-z][\w']* *(?== )", lambda x: x[0].rstrip() + 's ')
def no_alternative(m): return in_text(m, r'^[ \t]+[^\n=]*->[^\n]*\n', lambda x: '')
def two_declarations(m):
    at = block(m, r"[a-zA-Z][\w']*\b(?! *::)(?!.*\bimport\b)")
    return at and not re.match(r'(import|module)\b', m.lines[at[0]]) and m.with_lines(m.lines[:at[1]] + m.lines[at[0]:at[1]] + m.lines[at[1]:]) or None

def no_clause(m):
    """A function with one of its equations less."""
    names = [(re.match(r"[a-z_][\w']*(?![\w']* *(?:::|,))", l) or [''])[0] for l in m.lines]
    found = [i for i in range(len(names)) if names[i] and (names[i] not in KEYWORDS) and names.count(names[i]) > 1]
    if not found: return None
    i = j = m.rnd.choice(found)
    j += 1
    while j < len(m.lines) and m.lines[j][:1] in (' ', '\t'): j += 1
    return m.with_lines(m.lines[:i] + m.lines[j:])
def bound(m):
    """`x = e` or `let x = e` where `x <- e` belongs, and the other way round"""
    if m.rnd.random() < 0.5: return in_text(m, r"^([ \t]+)([a-z_][\w']*|\([^()\n]*\)) <- ", lambda x: x[1] + m.rnd.choice(['let ', '']) + x[2] + ' = ')
    return in_text(m, r"^([ \t]+)let ([a-z_][\w']*) = ", lambda x: x[1] + m.rnd.choice(['let ', '']) + x[2] + ' <- ')
def not_lifted(m):
    """An action without `return`, `lift` or the like"""
    return in_text(m, r"\b(return|pure|lift|liftIO|liftBase|void) *(\$ *)?(?=[\w(\[\"])", lambda x: '')
def other_operator(m):
    same = [['$', '.', '<$>'], ['<$>', '<*>', '$', '=<<'], ['>>=', '=<<', '>>'], ['++', '<>', ':', '+'], ['==', '=', '/='], ['&&', '||', '&'], ['->', '=', '=>'], ['<-', '=', '->'], ['+', '-', '*', '/', '++'], ['.', '$']]
    t = m.pick(m.body, lambda t: t[0] == 'symbol' and any(t[1] == g[0] for g in same))
    return t and m.put(t, m.rnd.choice([x for g in same if g[0] == t[1] for x in g[1:]]))
def hole(m):
    """Something that isn't written yet"""
    t = m.pick(m.body, lambda t: t[0] in ('string', 'char', 'number') or t[0] == 'name' and t[1].split('.')[-1][0].islower())
    return t and m.put(t, m.rnd.choice(['_', '_todo']))
def no_signature(m): return in_text(m, r"^[ \t]*[a-z_][\w']* *::.*\n([ \t]+(->|=>|::).*\n)*", lambda x: '')
def wrapped(m):
    """A value with `Just`, `Right` or brackets too many or too few"""
    if m.rnd.random() < 0.5: return in_text(m, r"\b(Just|Right|Left) (?=[a-z(])", lambda x: '')
    t = m.pick(m.body, lambda t: t[0] == 'name' and t[1][0].islower() and t[1] not in KEYWORDS)
    return t and m.put(t, m.rnd.choice(['(Just %s)', '[%s]', '(return %s)', '(show %s)']) % t[1])
def one_of(*kinds):
    def make(m):
        for k in m.rnd.sample(kinds, len(kinds)):
            new = k(m)
            if new and new != m.text: return new
        return None
    return make

TEXT = {'drop': drop, 'double': double, 'insert': insert, 'swap': swap, 'indent': indent, 'outdent': outdent, 'no-line': no_line, 'two-lines': two_lines, 'joined': joined, 'cut': cut, 'quote': quote}
NAMES = {'misspell': misspell, 'capital': capital, 'unimport': unimport, 'unlisted': unlisted, 'unqualified': unqualified, 'no-argument': no_argument, 'more-arguments': more_arguments,
         'other-name': other_name, 'literal': literal, 'underived': underived, 'no-context': no_context, 'no-equation': no_equation}
DECLS = {'no-instance': no_instance, 'no-type': no_type, 'retyped': retyped, 'no-type-argument': no_type_argument, 'pattern-arguments': pattern_arguments, 'method': method, 'no-constructor': no_constructor,
         'no-field': no_field, 'header': header, 'export': export, 'swapped': swapped, 'more-deriving': more_deriving, 'no-extension': no_extension, 'field': field, 'no-alternative': no_alternative,
         'two-declarations': two_declarations}
COMMON = {'wrong-type': one_of(retyped, literal, swapped), 'missing-import': one_of(unimport, unlisted), 'missing-instance': one_of(no_instance, underived, no_context),
          'missing-case': one_of(no_alternative, no_clause), 'number-of-arguments': one_of(no_argument, more_arguments, pattern_arguments), 'wrong-name': one_of(misspell, other_name, method, field),
          'indentation': one_of(indent, outdent)}
ACTIONS = {'bound': bound, 'not-lifted': not_lifted, 'other-operator': other_operator, 'hole': hole, 'no-signature': no_signature, 'wrapped': wrapped}
KINDS = {**TEXT, **NAMES, **DECLS, **ACTIONS, **COMMON, 'no-clause': no_clause, 'wrong-import': wrong_import}
GROUPS = {'text': TEXT, 'names': NAMES, 'decls': DECLS, 'actions': ACTIONS, 'common': COMMON}
def kinds_of(words): return [k for x in words.split(',') for k in GROUPS.get(x, [x])]

def main():
    o, sources, args, plain = {'n': '300', 'seed': '1', 'kinds': 'text,names,decls', 'max': '250'}, [], sys.argv[1:], False
    while args:
        a = args.pop(0)
        if a == '--plain': plain = True
        elif a.startswith('-'):
            if a.lstrip('-') not in o or not args: print(__doc__); sys.exit(2)
            o[a.lstrip('-')] = args.pop(0)
        else: sources.append(a)
    if len(sources) < 2: print(__doc__); sys.exit(2)
    out, *sources = [os.path.abspath(x) for x in sources]
    modules = []
    for s in sources:
        if s.endswith('.txt'): modules += [x.split('\t') for x in open(s).read().split('\n') if x]
        else:
            flags = flags_of(s)
            for d, below, files in os.walk(s):
                below[:] = sorted(x for x in below if not x.startswith('.') and x not in ('dist', 'dist-newstyle', 'tests', 'test', 'examples', 'benchmarks', 'bench'))
                modules += [[re.sub(r'\W+', '_', os.path.relpath(d + '/' + f, os.path.dirname(s))), d + '/' + f] + flags for f in sorted(files) if f.endswith('.hs') and f != 'Setup.hs']
    if plain:
        known = {x.split()[1] for x in open(TREE + '/out/suite/packages.txt') if x.startswith('module ')}
        modules = [m for m in modules if all(x in known for x in re.findall(r'^import\s+(?:safe\s+)?(?:qualified\s+)?(?:"[^"]*"\s+)?([\w.]+)', open(m[1], errors='replace').read(), re.M))]
    modules = [m for m in modules if os.path.getsize(m[1]) < 40 * int(o['max']) and open(m[1], errors='replace').read().count('\n') <= int(o['max'])]
    os.makedirs(out + '/src', exist_ok=True)
    lines = []
    if plain:
        lines = ['\t'.join(m) for m in modules[:int(o['n'])]]
    else:
        kinds = kinds_of(o['kinds'])
        rnd, tries = random.Random(int(o['seed'])), 0
        while len(lines) < int(o['n']) and tries < 20 * int(o['n']):
            tries += 1
            name, source, *flags = rnd.choice(modules)
            kind = kinds[tries % len(kinds)]
            text = open(source, encoding='utf-8', errors='replace', newline='').read()
            new = KINDS[kind](Module(text, rnd))
            if not new or new == text: continue
            here = '%04d_%s' % (len(lines), kind)
            with open('%s/src/%s.hs' % (out, here), 'w', encoding='utf-8', newline='') as f: f.write(new)
            lines.append('\t'.join([here, '%s/src/%s.hs' % (out, here)] + flags))
            with open(out + '/origin.txt', 'a') as f: f.write('%s\t%s\n' % (here, source))
    with open(out + '/list.txt', 'w') as f: f.write('\n'.join(lines) + '\n')
    print('%d modules of %d in %s/list.txt' % (len(lines), len(modules), out))

def flags_of(folder):
    """The language and the extensions that a package's cabal file asks for, for all its modules."""
    text = ''.join(open(folder + '/' + f, errors='replace').read() for f in os.listdir(folder) if f.endswith('.cabal'))
    library = re.split(r'^(?:executable|test-suite|benchmark)\b', text, flags=re.M | re.I)[0]
    flags = ['-X' + x for x in re.findall(r'^\s*default-language:\s*(\w+)', library, re.M | re.I)[:1]] or (['-XHaskell98'] if text else [])
    for m in re.finditer(r'^([ \t]*)(?:default-)?extensions:(.*(?:\n\1[ \t]+[^:\n]*$)*)', library, re.M | re.I): flags += ['-X' + x for x in re.findall(r'[A-Z]\w+', re.sub(r'--.*', '', m[2]))]
    return flags

if __name__ == '__main__': main()
