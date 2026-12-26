#!/usr/bin/env python3
"""ported.py Tc/Utils/Monad..: which top-level functions of these modules of GHC have no counterpart in src/exact.

A function counts as ported if some method or function has its name in snake_case, or a comment names it in backquotes.
$GHC_SOURCE is the folder of GHC's source."""
import os, re, sys
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.environ.get('GHC_SOURCE') or open('/tmp/fghc-research-path').read().strip() + '/src/ghc/ghc-9.8.4'
SRC += '/compiler/GHC/'

def snake(x):
    x = x.replace("'", '')
    x = re.sub(r'(.)([A-Z][a-z]+)', r'\1_\2', x)
    return re.sub(r'([a-z0-9])([A-Z])', r'\1_\2', x).lower()

names, quoted = set(), set()
for root, _, files in os.walk(here + '/src/exact'):
    for f in files:
        if f.endswith('.blood'):
            text = open(os.path.join(root, f)).read()
            names |= {m.split('.')[-1].rstrip('_') for m in re.findall(r'\bfn ([A-Za-z_.0-9]+)', text)}
            quoted |= set(re.findall(r'`([a-zA-Z_][A-Za-z0-9_\']*)', text))
flat = {n.replace('_', '') for n in names}
for mod in sys.argv[1:]:
    text = open(SRC + mod.removeprefix('GHC/').removesuffix('.hs') + '.hs').read()
    text = re.sub(r'\{-.*?-\}', '', text, flags=re.S)
    text = re.sub(r'--[^\n]*', '', text)
    funs = []
    for m in re.finditer(r'^([a-z][A-Za-z0-9_\']*(?:\s*,\s*[a-z][A-Za-z0-9_\']*)*)\s*\n?\s*::', text, flags=re.M):
        funs += [x.strip() for x in m.group(1).split(',')]
    funs = [f for f in dict.fromkeys(funs) if not f.startswith('ppr')]
    missing = [f for f in funs if snake(f) not in names and f not in quoted and snake(f).replace('_', '').removesuffix('maybe') not in flat]
    print(f'{mod}: {len(funs) - len(missing)} of {len(funs)} ported. Missing: {" ".join(missing)}')
