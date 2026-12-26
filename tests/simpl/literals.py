#!/usr/bin/env python3
"""literals.py PRIMOPS.TXT.PP > Literals.hs: a module that calls every primitive operation on numbers, characters and strings, and the functions on
big numbers that GHC has rules for, with literals and with variables, so that all the constant folding of GHC.Core.Opt.ConstantFold has to work."""
import itertools, re, sys

VALUES = {
    'Int#': ['0#', '1#', '-1#', '7#', '9223372036854775807#', '-9223372036854775808#'],
    'Word#': ['0##', '1##', '7##', '255##', '18446744073709551615##'],
    'Char#': ["'a'#", "'b'#", "'\\0'#"],
    'Double#': ['0.0##', '1.0##', '2.0##', '-1.5##', '0.1##'],
    'Float#': ['0.0#', '1.0#', '2.0#', '-1.5#', '0.1#'],
    'Addr#': ['"abc"#', '""#', 'nullAddr#'],
}
for n in (8, 16, 32, 64):
    VALUES['Int%d#' % n] = ['0#Int%d' % n, '1#Int%d' % n, '-1#Int%d' % n, '7#Int%d' % n, '%d#Int%d' % (2 ** (n - 1) - 1, n), '%d#Int%d' % (-2 ** (n - 1), n)]
    VALUES['Word%d#' % n] = ['0#Word%d' % n, '1#Word%d' % n, '7#Word%d' % n, '%d#Word%d' % (2 ** n - 1, n)]

BIG = {
    'Integer': ['0', '1', '(-1)', '7', '9223372036854775807', '9223372036854775808', '(-9223372036854775808)', '123456789012345678901234567890'],
    'Natural': ['0', '1', '7', '18446744073709551615', '18446744073709551616', '123456789012345678901234567890'],
    'Word#': ['0##', '1##', '7##', '64##', '18446744073709551615##'], 'Int#': ['0#', '1#', '-1#', '7#', '-9223372036854775808#'],
    'Int64#': VALUES['Int64#'], 'Word64#': VALUES['Word64#'], 'Double#': VALUES['Double#'], 'Float#': VALUES['Float#'],
}
# From `builtinBignumRules`.
INTEGER = '''integerToNatural integerToNaturalClamp integerToNaturalThrow integerToInt# integerToWord# integerToWord64# integerToInt64# integerFromNatural
integerFromWord# integerFromInt64# integerFromWord64# integerSignum integerNegate integerAbs integerPopCount# integerBit# integerComplement integerEncodeDouble#
integerEncodeFloat# integerToFloat# integerToDouble# integerAdd integerSub integerMul integerEq# integerNe# integerLe# integerGt# integerLt# integerGe# integerCompare
integerAnd integerOr integerXor integerTestBit# integerShiftL# integerShiftR# integerQuot integerRem integerDiv integerMod integerQuotRem# integerDivMod# integerGcd
integerLcm integerLog2# integerIsPowerOf2# integerSizeInBase#'''.split()
NATURAL = '''naturalToWord# naturalToWordClamp# naturalToWordMaybe# naturalPopCount# naturalQuot naturalRem naturalAnd naturalAndNot naturalOr naturalXor naturalTestBit#
naturalBit# naturalGcd naturalLcm naturalAdd naturalMul naturalSub naturalSubThrow naturalSubUnsafe naturalEq# naturalNe# naturalLe# naturalLt# naturalGe# naturalGt#
naturalCompare naturalQuotRem# naturalShiftL# naturalShiftR# naturalLog2# naturalPowMod naturalSizeInBase# naturalNegate naturalSignum'''.split()
TYPES = {
    'integerToNatural integerToNaturalClamp integerToNaturalThrow integerToInt# integerToWord# integerToWord64# integerToInt64# integerSignum integerNegate integerAbs integerPopCount# integerComplement integerToFloat# integerToDouble# integerLog2# integerIsPowerOf2#': ['Integer'],
    'integerFromNatural naturalToWord# naturalToWordClamp# naturalToWordMaybe# naturalPopCount# naturalLog2# naturalNegate naturalSignum': ['Natural'],
    'integerFromWord# integerBit# naturalBit#': ['Word#'], 'integerFromInt64#': ['Int64#'], 'integerFromWord64#': ['Word64#'],
    'integerEncodeDouble# integerEncodeFloat#': ['Integer', 'Int#'],
    'integerTestBit# integerShiftL# integerShiftR#': ['Integer', 'Word#'], 'naturalTestBit# naturalShiftL# naturalShiftR#': ['Natural', 'Word#'],
    'integerSizeInBase#': ['Word#', 'Integer'], 'naturalSizeInBase#': ['Word#', 'Natural'], 'naturalPowMod': ['Natural'] * 3,
}
ARGS = {f: t for fs, t in TYPES.items() for f in fs.split()}


def primops(path):
    """The names of the operations and their argument types, of those whose arguments can all be literals."""
    text = re.sub(r'\{[^{}]*\}', '', open(path).read())
    for m in re.finditer(r'^primop\s+\w+\s+"([^"]+)"\s+(?:GenPrimOp|Compare)\s+(.*?)(?=^\s*with\b|^primop|^pseudoop|^section|^-----|^#|\Z)', text, re.M | re.S):
        parts = [p.strip() for p in re.sub(r'\s+', ' ', m[2]).split('->')]
        if len(parts) > 1 and all(p in VALUES for p in parts[:-1]) and not re.search('VECTOR|VECTUPLE|SCALAR', m[2]): yield m[1], parts[:-1], parts[-1]


def call(f, args):
    return ('%s ' % f if re.match(r'\w', f) else '(%s) ' % f) + ' '.join(args)


out = []


def define(expr, params):
    out.append('f%d %s = %s' % (len(out), ' '.join('(%s :: %s)' % p for p in params) or '()', expr))


def combinations(f, types, values):
    for args in itertools.product(*(values[t][:4 if len(types) > 2 else 9] for t in types)): define(call(f, args), [])
    if len(types) == 1: return define(call(f, ['x']), [('x', types[0])])
    for i, t in enumerate(types):
        for v in values[t]: define(call(f, [v if j == i else 'xyz'[j] for j in range(len(types))]), [('xyz'[j], u) for j, u in enumerate(types) if j != i])
    if len(set(types)) == 1: define(call(f, ['x'] * len(types)), [('x', types[0])])


ops = sorted(set((n, tuple(a), r) for n, a, r in primops(sys.argv[1]) if n != 'tagToEnum#'))
for name, types, _ in ops: combinations(name, types, VALUES)
# One conversion after another
unary = [(n, a[0], r) for n, a, r in ops if len(a) == 1]
for f, a, r in unary:
    for g, b, _ in unary:
        if b == r: define(call(g, ['(%s)' % call(f, ['x'])]), [('x', a)])
# `x op 1 op 2`
for name, types, result in ops:
    if len(types) == 2 and types[0] == types[1] == result:
        for a, b in itertools.product(VALUES[result][1:4], repeat=2):
            define(call(name, ['(%s)' % call(name, ['x', a]), b]), [('x', result)])
            define(call(name, [a, '(%s)' % call(name, [b, 'x'])]), [('x', result)])
for name in INTEGER + NATURAL: combinations(name, ARGS.get(name) or ['Integer' if name.startswith('integer') else 'Natural'] * 2, BIG)

# Enumerations
for t, n in ('Bool', 2), ('Ordering', 3):
    for i in range(-1, n + 1): define('(tagToEnum# %d# :: %s)' % (i, t), [])
    define('(tagToEnum# x :: %s)' % t, [('x', 'Int#')])
    define('dataToTag# (tagToEnum# x :: %s)' % t, [('x', 'Int#')])
    define('(tagToEnum# (dataToTag# x) :: %s)' % t, [('x', t)])
for op in '==#', '/=#', '<#': define('(tagToEnum# (x %s y) :: Bool)' % op, [('x', 'Int#'), ('y', 'Int#')])
ODD = ['1', '(-1)', '3', '10', '16777217', '9007199254740993', '(-9223372036854775808)', '9223372036854775807', '18446744073709551617', '123456789012345678901234567890', str(2 ** 70 + 2 ** 16 + 1), str(2 ** 1024 - 2 ** 970), str(2 ** 1024 - 2 ** 970 - 1), str(3 ** 700)]
for f in 'integerEncodeDouble#', 'integerEncodeFloat#':
    for m in ODD:
        for e in 0, 1, -1, -40, -63, -126, -150, -1022, -1074, -1080, 60, 960, 1023, 4294967297, -4294967297: define(call(f, [m, '%d#' % e]), [])
for f in 'rationalToFloat', 'rationalToDouble':
    for n in ['0'] + ODD:
        for d in ['0'] + ODD + [str(2 ** 149), str(2 ** 1074), str(5 ** 400), str(3 * 2 ** 1073)]: define(call(f, [n, d]), [])
for f in 'integerToFloat#', 'integerToDouble#':
    for n in ODD: define(call(f, [n]), [])
for v in 'False', 'True', 'LT', 'GT', '(Just ())', '()', '[()]': define('dataToTag# %s' % v, [])

print('{-# LANGUAGE MagicHash, UnboxedTuples, ExtendedLiterals, NegativeLiterals #-}')
print('-- Made by literals.py: %d functions.' % len(out))
print('module Literals where\nimport GHC.Exts\nimport GHC.Num.Integer\nimport GHC.Num.Natural\nimport GHC.Float (rationalToFloat, rationalToDouble, integerToFloat#, integerToDouble#, naturalToFloat#, naturalToDouble#)')
print('\n'.join(out))
