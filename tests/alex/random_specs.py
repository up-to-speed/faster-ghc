"""Random lexer specifications: most are valid, some are broken on purpose."""

UNICODE = 'äöüßéλωжщ日本語€😀𝔸\u07ff\u0800\uffff\U00010000\U0010ffff\x7f\x80\xff\u0100'
DOT = [(0, 9), (11, 0x10FFFF)]
WRAPPERS = ['basic', 'posn', 'monad', 'monadUserState', 'gscan', 'basic-bytestring', 'strict-bytestring', 'posn-bytestring',
            'monad-bytestring', 'monadUserState-bytestring', 'strict-text', 'posn-strict-text', 'monad-strict-text', 'monadUserState-strict-text']
ACTIONS = ['{ skip }', '{ \\p s -> T p s }', '{ f "}" \'}\' {- } -}', '{\n  do x\n     y }', '{ tok "a\\"b" }', "{ f' x' 'a' }", '{ }',
           '{ \\(AlexPn _ l c) -> T l }', '{x{y{z}}}', '{ λ → "é" }']


# A set of characters is a list of ranges, in order. The generator knows what its sets mean because
# alex refuses a rule with an empty one.

def union(ranges):
    out = []
    for a, b in sorted(ranges):
        if out and a <= out[-1][1] + 1: out[-1] = (out[-1][0], max(b, out[-1][1]))
        else: out.append((a, b))
    return out


def minus(ranges, others):
    out = []
    for a, b in ranges:
        for c, d in others:
            if d < a or c > b: continue
            if c > a: out.append((a, c - 1))
            a = d + 1
            if a > b: break
        if a <= b: out.append((a, b))
    return out


def value(char):
    """The number of a character as `Specs.char` writes it."""
    if len(char) == 1: return ord(char)
    rest = char[1:]
    if rest[0] == 'x' and len(rest) > 1: return int(rest[1:], 16)
    if rest[0] == 'o' and len(rest) > 1: return int(rest[1:], 8)
    if rest[0].isdigit(): return int(rest)
    return {'n': 10, 't': 9, 'a': 7, 'f': 12, 'v': 11, 'r': 13, 'b': 8}.get(rest, ord(rest))


class Specs:
    def __init__(self, rng):
        self.r = rng
        self.letters = rng.pick('ab', 'abc', 'abcd01', 'abcxyz019', 'abcdefghijklmnopqrstuvwxyz')
        self.unicode = rng.random() < 0.35
        self.codes = rng.sample(['foo', 'bar', 'Baz', 'a', "x'1", 'state_2', 'in_comment'], rng.randint(0, 4))
        self.sets = []      # macros: name, ranges
        self.exps = []      # macros: name, size
        self.room = 120     # how much larger the automaton may get

    def chance(self, p): return self.r.random() < p

    def char(self):
        r, k = self.r, self.r.random()
        if self.unicode and k < 0.25:
            c = r.choice(UNICODE)
            return r.pick(c, c, '\\x%x' % ord(c), '\\%d' % ord(c), '\\o%o' % ord(c))
        if k < 0.75: return r.choice(self.letters)
        if k < 0.85: return '\\' + r.choice('nt \\"-][.*\'afvrb$@e/')
        if k < 0.95: return '\\' + r.pick('x41', '65', 'o101', 'x7f', '0', '255', 'x100', '97', 'x7F', '48', '32', '160')
        return r.choice("'&_=:!A9") if self.chance(0.99) else '%'

    def range(self):
        a, b = self.char(), self.char()
        if value(a) > value(b) and self.chance(0.97): a, b = b, a
        return a + self.r.pick('-', '-', ' - ') + b, [(value(a), value(b))] if value(a) <= value(b) else []

    def simple_set(self, depth):
        r, k = self.r, self.r.random()
        if 0.35 <= k < 0.5: return self.range()
        if 0.5 <= k < 0.6 and self.sets: return r.choice(self.sets)
        if 0.6 <= k < 0.65: return r.pick(('.', DOT), ('$white ', [(9, 13), (32, 32)]), ('$printable ', [(32, 0x10FFFF)]))
        if depth <= 0 or k < 0.6:
            c = self.char()
            return c, [(value(c), value(c))]
        if k < 0.92:
            parts = [self.simple_set(depth - 1) for _ in range(r.randint(1 if self.chance(0.99) else 0, 4))]
            members, negated = union([x for _, m in parts for x in m]), self.chance(0.3)
            text = '[' + ('^' if negated else '') + ''.join(t + r.pick('', ' ') for t, _ in parts) + ']'
            return text, minus(DOT, members) if negated else members
        text, members = self.simple_set(depth - 1)
        return '~' + text, minus(DOT, members)

    def set(self, depth):
        while True:
            text, members = self.simple_set(depth)
            while self.chance(0.12):
                t, m = self.simple_set(depth)
                text += self.r.pick(' # ', '#') + t
                members = minus(members, m)
            if members or self.chance(0.005): return text, members

    def string(self):
        n = self.r.pick(0, 1, 1, 2, 2, 3, 5)
        return '"' + ''.join(self.r.choices(self.letters + (UNICODE if self.unicode else '') + " '.", n)) + '"'

    def atom(self, depth):
        r, k = self.r, self.r.random()
        if k < 0.12:
            text = self.string()
            return text, len(text)
        if k < 0.22 and self.exps: return r.choice(self.exps)
        if k < 0.42 and depth > 0:
            text, size = self.alternatives(depth - 1)
            return '(' + text + ')', size
        if k < 0.43: return '()', 1
        text, members = self.set(2)
        return text, 1 + sum(1 if b < 128 else 6 for a, b in members) if self.unicode or len(members) > 3 else 1

    def alternatives(self, depth):
        r, alts, size = self.r, [], 0
        for _ in range(r.pick(1, 1, 1, 2, 2, 3)):
            parts = []
            for _ in range(r.pick(1, 1, 2, 2, 3, 4)):
                text, n = self.atom(depth)
                k = r.random()
                if k < 0.12: text += '*'
                elif k < 0.22: text += '+'
                elif k < 0.32: text += '?'
                elif k < 0.40:
                    least = r.randint(0, 3) if self.chance(0.95) else 11
                    most = least + r.randint(0, 3)
                    times, count = r.pick(('{%d}' % least, least), ('{%d,}' % least, least + 1), ('{%d,%d}' % (least, most), most))
                    text += times
                    n *= count
                parts.append(text)
                size += n
            alts.append(r.pick(' ', ' ', '').join(parts))
        return r.pick(' | ', '|').join(alts), size

    def regex(self, depth):
        while True:
            text, size = self.alternatives(depth)
            if size <= self.room:
                self.room -= size
                return text
            depth = max(0, depth - 1)
            if self.room < 8: return self.r.choice(self.letters)

    def rule(self):
        r, text = self.r, ''
        if self.chance(0.12): text = r.pick(self.set(1)[0] + r.pick('^', ' ^ '), '^')
        text += self.regex(2)
        k = r.random()
        if k < 0.08: text += r.pick('$', ' $')
        elif k < 0.2: text += r.pick('/', ' / ') + self.regex(1)
        elif k < 0.26: text += ' / { pred ' + r.pick('x', '"a"', '') + ' }'
        return text + ' ' + (r.choice(ACTIONS) if self.chance(0.7) else ';')

    def starts(self): return '<' + self.r.pick(',', ', ').join(self.r.choices(self.codes + ['0'], self.r.randint(1, 3))) + '>'

    def directives(self):
        r = self.r
        wrapper, token, classes, action = '%wrapper "' + r.choice(WRAPPERS) + '"', '%token "Tok a"', '%typeclass "Read a, Show a"', '%action "String -> X"'
        encoding = '%encoding "' + r.pick('latin1', 'utf8', 'UTF-8', 'iso-8859-1', 'Latin1') + '"'
        some = r.pick([], [], [wrapper], [wrapper, token], [wrapper, token, classes], [action], [action, classes])
        if self.chance(0.2): some = some + [encoding]
        if self.chance(0.05): some = r.choices([wrapper, token, classes, action, encoding], r.randint(1, 4))
        return ''.join(x + '\n' for x in r.shuffled(some))

    def macro(self, name):
        r, braces = self.r, self.chance(0.3)
        if braces: name = '{%s}' % name
        end = '' if braces else ' '
        if self.chance(0.5):
            text, members = self.set(2)
            self.sets.append(('$' + name + end, members))
            return '$' + name + r.pick(' = ', '=') + text + '\n'
        room, self.room = self.room, 20
        text = self.regex(2)
        size, self.room = 20 - self.room, room
        self.exps.append(('@' + name + end, size + 1))
        return '@' + name + r.pick(' = ', '=') + text + '\n'

    def spec(self):
        r, text = self.r, ''
        if self.chance(0.5): text = r.pick('{\nmodule Main where\n}\n', '{ module Main (main) where\nimport X }', '{}', '\n\n\t{ x }\n')
        text += self.directives()
        for name in r.sample(['a', 'b', 'digit', "x'", 'A_1', 'white', 'id'], r.randint(0, 4)): text += self.macro(name)
        text += r.pick('lexer :-\n', ':-\n', 'tokens:-', 'l :- -- text\n')
        for _ in range(r.pick(1, 2, 2, 3, 3, 4, 6, 9)):
            k = r.random()
            if k < 0.65 or not self.codes: text += self.rule()
            elif k < 0.85: text += self.starts() + r.pick('', '', '', ' ', '  ', '\t', '\n  ', ' -- note\n ') + self.rule()
            else: text += self.starts() + ' {\n' + ''.join('  ' + self.rule() + '\n' for _ in range(r.randint(0, 3))) + '}'
            text += r.pick('\n', '\n', ' ', ' -- c\n')
        if self.chance(0.5): text += r.pick('{\nmain = return ()\n}\n', '{ x = 1 }', '{}')
        return self.broken(text) if self.chance(0.08) else text

    def broken(self, text):
        r = self.r
        scraps = list('{}[]()<>,;:|*+?#~^$/@%"\'\\-.=0a \n\x01') + ['--', ':-', '%wrapper', '${', '\\x', '{2', '{,', '\\1114112', '𝔸']
        for _ in range(r.randint(1, 3)):
            i, k = r.randrange(len(text) + 1), r.random()
            if k < 0.35: text = text[:i] + text[i + r.randint(1, 4):]
            elif k < 0.75: text = text[:i] + r.choice(scraps) + text[i:]
            elif k < 0.85: text = text[:i]
            else:
                j = r.randrange(len(text) + 1)
                text = text[:i] + text[j:j + 10] + text[i:]
        return text


def random_spec(rng):
    data = Specs(rng).spec().encode()
    if rng.random() < 0.01:
        i = rng.randrange(len(data) + 1)
        data = data[:i] + rng.pick(b'\xff', b'\xc3', b'\xe2\x82', b'\x80', b'\xed\xa0\x80') + data[i:]
    return data
