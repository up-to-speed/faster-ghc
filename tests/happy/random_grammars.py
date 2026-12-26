"""Random grammars: most are valid, some are broken on purpose."""

TOKENS = ['a', 'b', 'c', 'd', "'x'", 'num', 'TOK_1', "'+'", "'-'", "'*'", "'('", "')'", '"if"', '"then"', '"else"', "';'", "'\\''", '"é"', "':'", '"a\\"b"', "'λ'"]
NAMES = ['E', 'T', 'F', 'Stmt', 'Stmts', 'list', 'opt', 'Q9', 'A_1', 'Exp', 'z', 'Unit', 'decl', 'B']
MACROS = ['many', 'sep', 'p2', 'Either', 'tuple']
PARAMETERS = ['x', 'y', 'zz', 'E', 'a', 'p1']
TOKEN_CODES = ['{ T }', '{ TInt $$ }', '{ (T $$ _) }', "{ '+' }", '{ Tok _ (Id "x$" $$) }', '{ T{} }', '{T}', '{ 1 }', '{\n  Foo\n    $$ }', '{ T "é" }', '{ $$ }', '{ A.T $$ }']
TYPES = ['{ Int }', '{ [a] }', '{ (Int, Maybe b) }', '{ forall a. a -> a }', '{}', '{ T { x } }', '{ Int }', "{ [Foo.Bar x'] }", '{ -- c\n  Exp }']
# In code, `#` is the number of a symbol to the left.
CODES = ['{ $# }', '{ () }', '{}', '{ f $# $# }', '{ $# }', '{ g $> $# }', '{ "$1 }" }', "{ '}' }", '{ $# {- $# -} }', '{ \\x -> h x $# }', '{ [$#] ++ $# }', '{ Foo { a = $#, b = $# } }',
         '{\n    do x <- $#\n       y }', '{ $$ }', '{ é $# "é" }', '{ $#`op`$# }', "{ x' $# 'a' }", '{ $x $ 1 }', '{ (  ) }', '{ \\$1 -> 2 }', '{ let { y = $# } in y }']
MONADIC = ['{% return $# }', '{%% f $# }', '{%^ g }', '{% f $# $# }', '{%}', '{ $# }', '{ () }', '{%%\n  \\t -> h $# t }']
NO_SYMBOLS = ['{ [] }', '{ () }', '{}', '{ Nothing }', '{ 0 }', "{ '}' }"]
VALUES = ['1', 'f', '$#', '$#.len', '$$.env', '$#.env', '$#', '"$1"', '(x)', '+', '$$', '$#.value', '{ y }', "'a'", '[]', 'x']
TARGETS = ['$$', '$$', 'len', 'value', '$$.len', '$#.env', '$#.env', '$#.len']


class Grammars:
    def __init__(self, rng):
        self.r = rng
        self.tokens = rng.sample(TOKENS, rng.pick(1, 2, 3, 3, 4, 5, 6, 8, 12))
        self.names = rng.sample(NAMES, rng.pick(1, 1, 2, 2, 3, 4, 5, 7))
        self.macros = [(name, rng.pick(1, 1, 2, 3)) for name in rng.sample(MACROS, rng.pick(0, 0, 0, 1, 2, 3))]
        self.monad = self.chance(0.3)
        self.attributes = self.chance(0.12)
        self.levels = rng.sample(self.tokens, rng.randint(0, len(self.tokens))) if self.chance(0.6) else []
        if self.chance(0.2): self.levels = self.levels + ['NEG']
        self.empty = rng.pick(0, 0.1, 0.1, 0.3)     # how many right-hand sides have no symbols

    def chance(self, p): return self.r.random() < p

    # Right-hand sides

    def plain(self, own):
        r, k = self.r, self.r.random()
        if own and k < 0.5: return r.choice(own)
        if k < 0.55: return r.choice(self.tokens)
        return r.choice(self.names)

    def symbol(self, own, depth):
        r, k = self.r, self.r.random()
        if k < 0.02: return 'error'
        if k < 0.023: return 'catch'
        if k < 0.024: return 'nope'
        if self.macros and depth and k < 0.25:
            name, n = r.choice(self.macros)
            if self.chance(0.01): n += 1
            return name + r.pick('(', '( ') + r.pick(',', ', ').join(self.plain(own) if own else self.symbol(own, depth - 1) for _ in range(n)) + ')'
        return self.plain(own)

    def numbered(self, code, count):
        """The code with the numbers of `count` symbols, or one too large now and then."""
        while '#' in code: code = code.replace('#', str(self.r.randint(1, max(count, 1)) if self.chance(0.997) else count + 1), 1)
        return code

    def code(self, count):
        r = self.r
        if self.attributes: return self.attribute_code(count)
        if count == 0 and self.chance(0.99): return r.choice(NO_SYMBOLS)
        return self.numbered(r.choice(MONADIC if self.monad and self.chance(0.5) else CODES), count)

    def attribute_code(self, count):
        r = self.r
        def value(): return ' '.join(r.choice([x for x in VALUES if count or '#' not in x]) for _ in range(r.randint(1, 4)))
        def target(): return r.choice([x for x in TARGETS if count or '#' not in x])
        parts = [target() + r.pick(' = ', '=') + value() if self.chance(0.85) else 'where ' + value() for _ in range(r.randint(0, 4))]
        return '{ ' + self.numbered(r.pick('; ', ';', ' ;\n   ').join(parts), count) + r.pick('', '', ';') + ' }'

    def alternative(self, own):
        r = self.r
        count = 0 if self.chance(self.empty) else r.pick(1, 1, 1, 2, 2, 3, 3, 4, 6)
        text = ' '.join(self.symbol(own, 2) for _ in range(count))
        if count == 0: text = r.pick('', '', '{- empty -}', '-- nothing\n    ')
        if self.levels and self.chance(0.08): text += ' %prec ' + r.choice(self.levels)
        elif self.chance(0.04): text += ' %shift'
        elif self.chance(0.003): text += ' %prec NONE'
        return text + ' ' + self.code(count)

    def operators(self, name):
        """An expression with binary operators, ambiguous unless the grammar gives them a precedence."""
        r = self.r
        alts = [f'{name} {t} {name} ' + self.code(3) for t in r.sample(self.tokens, r.randint(1, 4))]
        if self.chance(0.4): alts.append(f'{r.choice(self.tokens)} {name}' + (' %prec NEG ' if 'NEG' in self.levels else ' ') + self.code(2))
        alts.append(r.choice(self.tokens) + ' ' + self.code(1))
        return r.shuffled(alts)

    def rule(self, name, own=()):
        r = self.r
        head = name + (r.pick('(', '( ') + r.pick(',', ', ').join(own) + ')' if own else '')
        if self.chance(0.3): head += r.pick(' :: ', '::') + r.choice(TYPES)
        if not own and self.chance(0.25): alts = self.operators(name)
        else:
            alts = [self.alternative(own) for _ in range(r.pick(1, 1, 2, 2, 2, 3, 4, 6))]
            if self.chance(0.75): alts.append((self.plain(own) if self.chance(0.2) else r.choice(self.tokens)) + ' ' + self.code(1))
        return head + r.pick(' : ', '\n  : ', ':') + r.pick('\n  | ', ' | ', '\n  |').join(alts) + r.pick('\n', '\n', ';\n', ' ;\n\n', '\n\n')

    # Directives

    def token_lines(self):
        r = self.r
        lines = [t + r.pick(' ', '  ', '\t') + r.choice(TOKEN_CODES) for t in self.tokens]
        if self.chance(0.02): lines.append(r.choice(self.tokens) + ' { T }')
        if self.chance(0.2) and len(lines) > 1:
            cut = r.randint(1, len(lines) - 1) if self.chance(0.95) else 0
            return ['%token ' + r.pick('\n  ', ' ').join(part) for part in (lines[:cut], lines[cut:])]
        return ['%token\n  ' + '\n  '.join(lines)]

    def precedences(self):
        r, rest, lines = self.r, list(self.levels), []
        while rest:
            n = r.pick(1, 1, 2, 3)
            lines.append(r.pick('%left ', '%right ', '%nonassoc ', '%left ') + ' '.join(rest[:n]))
            rest = rest[n:]
        if lines and self.chance(0.02): lines.append('%left ' + r.choice(self.levels))
        return lines

    def directives(self):
        r = self.r
        lines = []
        for i in range(r.pick(0, 1, 1, 1, 1, 2, 3)):
            start = r.pick('', ' ' + r.choice(self.names), ' ' + r.choice(self.names)) if self.chance(0.99) else ' ' + r.choice(self.tokens + ['nope'])
            lines.append(r.pick('%name ', '%name ', '%name ', '%partial ') + r.pick('parse', 'p', 'q', 'main_', 'parse') + (str(i) if i else '') + start)
        if self.chance(0.98): lines.append('%tokentype ' + r.pick('{ T }', '{ T }', '{ (Loc, T a) }', '{ [T] }', '{ T\n  x }'))
        if self.monad: lines.append('%monad ' + r.pick('{ P }', '{ P } { bindP } { returnP }', '{ P } { >>= } { return }', '{ Monad m } { P m } { (>>=) } { return }', '{ (MonadError e m, Show a) } { m }'))
        if self.chance(0.6 if self.monad else 0.03): lines.append('%lexer ' + r.pick('{ lexer } { EOF }', '{ (lex . f) } { T TEof _ }', '{ lexer } { $$ }'))
        if self.chance(0.5): lines.append('%error ' + (r.pick('{ err }', '{ (\\x -> e x) }') if self.chance(0.92) else '{ abort } { report }'))
        if self.chance(0.12): lines.append('%errorhandlertype ' + r.pick('explist', 'default'))
        if self.chance(0.04): lines.append('%error.expected')
        if self.chance(0.12): lines.append('%expect ' + r.pick('0', '0', '1', '2', '7'))
        if self.chance(0.04): lines.append('%importedidentity')
        if self.attributes:
            lines.append('%attributetype ' + r.pick('{ Attrs a }', '{ Attrs }'))
            lines += ['%attribute value { a }', '%attribute len { Int }', '%attribute env { [(String, a)] }'][:3 if self.chance(0.9) else 1]
        if self.chance(0.01): lines.append(r.choice(lines) if lines else '%nope')
        first, second = lines + self.token_lines(), self.precedences()
        if self.chance(0.3): first = r.shuffled(first)
        return ''.join(x + r.pick('\n', '\n', '\n\n', ' -- c\n') for x in first + second)

    def grammar(self):
        r = self.r
        text = ''
        if self.chance(0.05): text += r.pick('{-# OPTIONS_HAPPY -a #-}\n', '{-# OPTIONS_HAPPY --ghc #-}\n', '{-# OPTIONS_HAPPY -g -c #-}\n', '-- c\n{- d -}\n')
        if self.chance(0.8):
            text += r.pick('{\nmodule Main where\n}\n', '{ module M.N (x) where\nimport X }', '{}', '\n{\n{-# LANGUAGE CPP #-}\nmodule Q where\nimport Y\n  }\n', '{\n-- é\nimport Z\n}\n')
        text += self.directives() + r.pick('%%\n', '%%\n\n', ' %% ')
        rules = [self.rule(name) for name in self.names]
        for name, n in self.macros:
            own = r.sample(PARAMETERS, n)
            if self.chance(0.4):
                again = f'{name}({",".join(own)})'
                rules.append(f'{again} : {again} {own[0]} {self.code(2)} | {r.pick(own[0] + " " + self.code(1), self.code(0))}\n')
            else: rules.append(self.rule(name, own))
        if self.chance(0.02): rules.append(self.rule(r.choice(self.names)))
        if self.chance(0.02): rules.append(self.rule(r.choice(self.tokens)))
        if self.chance(0.2): rules = r.shuffled(rules)
        text += ''.join(rules)
        if self.chance(0.6): text += r.pick('{\nmain = return ()\n}\n', '{ x = 1 }', '{}')
        return self.broken(text) if self.chance(0.08) else text

    def broken(self, text):
        r = self.r
        scraps = list('{}()<>,;:|*%"\'\\-.=0a$ \n\x01') + ['--', '::', '%%', '%left', '${', '$1', '{-', '{%', '%prec', '%name', '$$', '𝔸', '%expect', '%token']
        for _ in range(r.randint(1, 3)):
            i, k = r.randrange(len(text) + 1), r.random()
            if k < 0.35: text = text[:i] + text[i + r.randint(1, 4):]
            elif k < 0.75: text = text[:i] + r.choice(scraps) + text[i:]
            elif k < 0.85: text = text[:i]
            else:
                j = r.randrange(len(text) + 1)
                text = text[:i] + text[j:j + 10] + text[i:]
        return text


def literate(rng, text):
    """The grammar as a literate file."""
    out = 'Some text.\n\n'
    for line in text.split('\n')[:-1 if text.endswith('\n') else None]:
        if line == '' and rng.random() < 0.5: out += rng.pick('\n', '\ntext\n\n')
        else: out += '> ' + line + '\n'
    return out + rng.pick('', '\n', '\nmore\n', 'more\n' if rng.random() < 0.1 else '\n')


def random_grammar(rng):
    """Returns the name of the file and its bytes."""
    text, name = Grammars(rng).grammar(), 'R.y'
    if rng.random() < 0.08: text, name = literate(rng, text), 'R.ly'
    data = text.encode()
    if rng.random() < 0.01:
        i = rng.randrange(len(data) + 1)
        data = data[:i] + rng.pick(b'\xff', b'\xc3', b'\xe2\x82', b'\x80', b'\xed\xa0\x80') + data[i:]
    return name, data
