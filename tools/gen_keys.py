#!/usr/bin/env python3
"""gen_keys.py GHC-SOURCE [GHC]: writes src/exact/builtin/keys.blood, the unique numbers GHC gives to the names it knows.

GHC-SOURCE is the directory `compiler/GHC` of GHC 9.8.4's source, GHC the program (default: the 9.8.4 the project targets).
`liftedTypeKindTyConKey` becomes `LIFTED_TYPE_KIND_TYCON_KEY`."""
import os, re, subprocess, sys, tempfile

TREE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
source = sys.argv[1]
ghc = sys.argv[2] if len(sys.argv) > 2 else '/nix/store/149bdvyldc5jg3wb1d6klmljn9wwab4i-ghc-9.8.4/bin/ghc'


def keys(path):
    text = open(path, encoding='utf-8').read()
    text = re.sub(r'--.*', '', re.sub(r'\{-(?!#).*?-\}', '', text, flags=re.S))
    for m in re.finditer(r'^((?:[a-z_]\w*\s*,\s*)*[a-z_]\w*)\s*::\s*Unique\s*$', text, re.M):
        yield from (n for n in re.split(r'[\s,]+', m.group(1)) if n.endswith('Key'))


def blood(name):
    name = re.sub(r'^[a-z](?=[A-Z]{2})', lambda m: m.group().upper(), name)
    name = name.replace('TyCon', '_tycon').replace('DataCon', '_datacon')
    name = re.sub(r'([a-z0-9])([A-Z])', r'\1_\2', name)
    name = re.sub(r'([A-Z]+)([A-Z][a-z])', r'\1_\2', name)
    return re.sub(r'_+', '_', name).strip('_').upper()


names = list(dict.fromkeys(n for f in ('Builtin/Names.hs', 'Builtin/Names/TH.hs') for n in keys(source + '/' + f)))
with tempfile.TemporaryDirectory() as d:
    with open(d + '/Keys.hs', 'w') as h:
        h.write('module Main where\nimport GHC.Builtin.Names\nimport GHC.Builtin.Names.TH\nimport GHC.Types.Unique\nmain :: IO ()\n'
                'main = mapM_ (\\(n, u) -> putStrLn (n ++ " " ++ show (getKey u))) l\nl :: [(String, Unique)]\nl = [ '
                + '\n  , '.join('("%s", %s)' % (n, n) for n in names) + ' ]\n')
    subprocess.run([ghc, '-v0', '-O0', '-dynamic', '-package', 'ghc', 'Keys.hs', '-o', 'keys'], cwd=d, check=True)
    values = [x.split() for x in subprocess.run([d + '/keys'], capture_output=True, text=True, check=True).stdout.splitlines()]
taken = {}
with open(TREE + '/src/exact/builtin/keys.blood', 'w') as h:
    h.write('/// The unique numbers of the names GHC knows. Generated from GHC 9.8.4 by tools/gen_keys.py; don\'t edit.\n'
            '///\n/// Ported from GHC.Builtin.Names, GHC.Builtin.Names.TH.\nnamespace fhc.exact.builtin\n\n')
    for name, value in values:
        b = blood(name)
        if b in taken: b = 'TH_' + b
        if b in taken: sys.exit('%s and %s are both %s' % (name, taken[b], b))
        taken[b] = name
        h.write('pub const %s: u64 = 0x%x\n' % (b, int(value)))
print('%d keys' % len(values))
