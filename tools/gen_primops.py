#!/usr/bin/env python3
"""gen_primops.py DIR: writes src/exact/builtin/primops.blood, GHC's primitive operations.

DIR has the files `primop-*.hs-incl` that GHC 9.8.4's build makes with genprimopcode
(`tools/oracle/stages/ghc_source.py` makes them too)."""
import os, re, sys

TREE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def table(name, function):
    text = open('%s/primop-%s.hs-incl' % (sys.argv[1], name), encoding='utf-8').read()
    return re.findall(r'^%s (\w+|\([^)]*\)) =\s*(.*(?:\n[ \t].*)*)' % function, text, re.M)


CATS = {'IntVec': 'Int', 'WordVec': 'Word', 'FloatVec': 'Float'}


def variant(op):
    m = re.fullmatch(r'\(Vec(\w+)Op (\w+) (\d+) (W\d+)\)', op)
    if m: return '.Vector { op: .%s, cat: .%s, lanes: %s, w: .%s }' % (m[1], CATS[m[2]], m[3], m[4])
    return '.' + op


def flagged(name, function):
    """The operations for which a function gives True. For the vector operations it doesn't depend on their type."""
    return {re.sub(r'^\((\w+) _ _ _\)$', r'\1', op) for op, value in table(name, function) if value.strip() == 'True'}


REPS = {'char': 'Word', 'int': 'Int', 'word': 'Word', 'addr': 'Addr', 'float': 'Float', 'double': 'Double',
        **{'%s%d' % (t, n): '%s%d' % (t.capitalize(), n) for t in ('int', 'word') for n in (8, 16, 32, 64)}}
ELEMS = ['int8', 'int16', 'int32', 'int64', 'word8', 'word16', 'word32', 'word64', 'float', 'double']


def result(info):
    if info.startswith('mkCompare'): return '.One { rep: .Int }'
    ty = re.search(r'\] \((.*)\)$', info.replace('\n', ' '))[1].strip()
    if ty.startswith('(mkTupleTy Unboxed'): return '.Tuple'
    if ty.startswith('mkStatePrimTy'): return '.Void'
    if ty.startswith('mkStablePtrPrimTy'): return '.One { rep: .Addr }'
    if re.match(r'mk\w*ArrayPrimTy', ty): return '.One { rep: .Unlifted }'
    m = re.fullmatch(r'(\w+?)(?:X(\d+))?PrimTy', ty)
    if not m: return '.Any'
    if m[2]: return '.One { rep: .Vec { lanes: %s, elem: %d } }' % (m[2], ELEMS.index(m[1]))
    return '.One { rep: .%s }' % REPS[m[1]]


tags = [op for op, _ in table('tag', 'primOpTag')]
infos = dict(table('primop-info', 'primOpInfo'))
sets = [('OUT_OF_LINE', flagged('out-of-line', 'primOpOutOfLine')), ('SIDE_EFFECTS', flagged('has-side-effects', 'primOpHasSideEffects')),
        ('CAN_FAIL', flagged('can-fail', 'primOpCanFail')), ('COMMUTABLE', flagged('commutable', 'commutableOp'))]
plain = [op for op in tags if op[0] != '(']
vector = list(dict.fromkeys(re.match(r'\(Vec(\w+)Op ', op)[1] for op in tags if op[0] == '('))
SIZES = {'primOpCodeSizeForeignCall': 4, 'primOpCodeSizeDefault': 1}
sizes = {re.sub(r'^\((\w+) _ _ _\)$', r'\1', op): sum(SIZES.get(x) or int(x) for x in v.split() if x != '+')
         for op, v in table('code-size', 'primOpCodeSize')}
rows = []
for op in tags:
    name = re.match(r'\(?(\w+)', op)[1]
    info = infos[op]
    text = re.search(r'fsLit "((?:[^"\\]|\\.)*)"', info)[1]
    flags = [f for f, ops in sets if name in ops] + ['COMPARE'] * info.startswith('mkCompare')
    size = ', size: %d' % sizes[name] if sizes.get(name, 1) != 1 else ''
    rows.append('    PrimInfo { op: %s, text: "%s", result: %s, flags: %s%s }' % (variant(op), text, result(info), ' | '.join(flags) or '0', size))

with open(TREE + '/src/exact/builtin/primops.blood', 'w') as h:
    h.write('''/// GHC's primitive operations. Generated from GHC 9.8.4 by tools/gen_primops.py; don't edit.
///
/// Ported from GHC.Builtin.PrimOps.
namespace fhc.exact.builtin

/// `PrimOp`, with GHC's names. The vector operations share one variant.
@derive(Copy, Eq, Show)
pub enum PrimOp {
%s
    /// `VecAddOp IntVec 16 W8` and the like
    Vector { op: VecOp, cat: VecCat, lanes: u8, w: fhc.exact.cmm.Width }
}

@derive(Copy, Eq, Show)
pub enum VecOp { %s }

/// `PrimOpVecCat`
@derive(Copy, Eq, Show)
pub enum VecCat { Int, Word, Float }

/// What an operation gives.
@derive(Copy)
pub enum PrimResult {
    /// Only a state token.
    Void
    One { rep: fhc.exact.stg.Rep }
    /// An unboxed tuple.
    Tuple
    /// A type variable.
    Any
}

/// What GHC knows about an operation.
pub struct PrimInfo {
    pub op: PrimOp
    /// Its name in programs, such as `+#`.
    pub text: str
    pub result: PrimResult
    /// `OUT_OF_LINE` and the others below.
    pub flags: u8
    /// `primOpCodeSize`
    pub size: u8 = 1
}

/// `primOpOutOfLine`
pub const OUT_OF_LINE: u8 = 1
/// `primOpHasSideEffects`
pub const SIDE_EFFECTS: u8 = 2
/// `primOpCanFail`
pub const CAN_FAIL: u8 = 4
/// `commutableOp`
pub const COMMUTABLE: u8 = 8
/// `isComparisonPrimOp`
pub const COMPARE: u8 = 16

/// By `primOpTag`.
pub const PRIM_OPS: [PrimInfo; %d] = [
%s
]
''' % ('\n'.join('    ' + op for op in plain), ', '.join(vector), len(rows), '\n'.join(rows)))
print('%d operations, %d of them on vectors' % (len(tags), len(tags) - len(plain)))
