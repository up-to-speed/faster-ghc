#!/usr/bin/env python3
"""edits.py OUT -n N [OPTIONS] SOURCE..: makes the mistakes that people make while they edit, in real modules, for a comparison of our messages with GHC's.

Writes N modules with one mistake each to OUT/src, and OUT/list.txt for `tests/rn/suite/run.py --list OUT/list.txt --refused`. A SOURCE is a folder with Haskell files, or a
file `.txt` with lines as in list.txt: a name, a source and GHC's flags, separated by tabs. What GHC says about a module without a mistake doesn't matter much for mistakes that
its parser finds; for the others, take modules that GHC accepts alone (`--plain` writes those of the SOURCEs without a mistake, to ask GHC).

  -n N         how many modules (default 300)
  --seed N     for other mistakes (default 1)
  --kinds K,.. only these kinds of mistakes, see `KINDS` below; `text` and `names` are those that the parser sees and the others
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

TEXT = {'drop': drop, 'double': double, 'insert': insert, 'swap': swap, 'indent': indent, 'outdent': outdent, 'no-line': no_line, 'two-lines': two_lines, 'joined': joined, 'cut': cut, 'quote': quote}
NAMES = {'misspell': misspell, 'capital': capital, 'unimport': unimport, 'unlisted': unlisted, 'unqualified': unqualified, 'no-argument': no_argument, 'more-arguments': more_arguments,
         'other-name': other_name, 'literal': literal, 'underived': underived, 'no-context': no_context, 'no-equation': no_equation}
KINDS = {**TEXT, **NAMES, 'wrong-import': wrong_import}

def main():
    o, sources, args, plain = {'n': '300', 'seed': '1', 'kinds': 'text,names', 'max': '250'}, [], sys.argv[1:], False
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
        kinds = [k for x in o['kinds'].split(',') for k in (TEXT if x == 'text' else NAMES if x == 'names' else [x])]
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
