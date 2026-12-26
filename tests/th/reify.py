#!/usr/bin/env python3
"""Compares what `reify` returns under fhc and under GHC.

    reify.py TEXT OUT [COUNT [SEED]] [-- FILTER..]

TEXT is a dependency database in text form (`dbdump text`). COUNT entities that packages export are
picked at random, or those whose name contains a FILTER. Two programs are written to OUT, half of
the entities each, and compiled with both compilers; each prints what its splices got. The numbers
in names differ from compiler to compiler, so they are replaced by the order they appear in.
COMPILE_FHC and COMPILE_GHC are commands that get a file and the program to write.
"""
import os, random, re, subprocess, sys

args = sys.argv[1:]
filters = []
if '--' in args:
    filters = args[args.index('--') + 1:]
    args = args[:args.index('--')]
text, out = args[0], args[1]
count = int(args[2]) if len(args) > 2 else 400
seed = int(args[3]) if len(args) > 3 else 1
flavours = {'v': 'mkNameG_v', 'd': 'mkNameG_d', 't': 'mkNameG_tc'}
wired = {}
names = set()
for line in open(text, encoding='utf-8'):
    if not line.startswith('export '): continue
    _, _, what = line.rstrip('\n').split(' ', 2)
    ns, rest = what.split('/', 1)
    if ns not in flavours: continue
    unit, rest = rest.split(':', 1)
    # The name may contain dots: the module ends at the last part that starts with a capital.
    m = re.match(r'((?:[A-Z][\w\']*\.)+)(.+)$', rest)
    if not m: continue
    names.add((ns, unit, m.group(1)[:-1], m.group(2)))
names = sorted(names)
if filters: names = [n for n in names if any(f in '%s.%s' % (n[2], n[3]) for f in filters)]
random.Random(seed).shuffle(names)
names = names[:count]
boot = re.compile(r'^(base|ghc-prim|ghc-bignum|template-haskell|integer-gmp)-[\d.]+(-inplace)?$')
os.makedirs(out, exist_ok=True)

def program(part, picks):
    lines = ['{-# LANGUAGE TemplateHaskell #-}', 'module Main (main) where', 'import Language.Haskell.TH', 'import Language.Haskell.TH.Syntax', '', 'main :: IO ()', 'main = do']
    for ns, unit, module, name in picks:
        m = boot.match(unit)
        n = '(%s "%s" "%s" %s)' % (flavours[ns], m.group(1) if m else unit, module, hs_string(name))
        # Which instances there are depends on what GHC happens to have loaded.
        lines.append('  putStrLn $(recover (stringE "failed") (reify %s >>= \\i -> stringE (case i of { ClassI d _ -> show d; FamilyI d _ -> show d; _ -> show i })))' % n)
    path = os.path.join(out, 'Reify%d.hs' % part)
    open(path, 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
    return path

def hs_string(s):
    return '"' + ''.join(c if ' ' <= c <= '~' and c not in '"\\' else '\\%d\\&' % ord(c) for c in s) + '"'

def plain(line):
    seen = {}
    return re.sub(r'(?<=_)\d{15,}', lambda m: seen.setdefault(m.group(), '#%d' % len(seen)), unsigned(line))

def closing(s, i):
    """The end of the argument that starts at i: a parenthesis, a list or a word."""
    depth = 0
    while i < len(s):
        c = s[i]
        if c == '"':
            i += 1
            while s[i] != '"': i += 2 if s[i] == '\\' else 1
        elif c in '([': depth += 1
        elif c in ')]':
            depth -= 1
            if depth < 0: return i
            if depth == 0: return i + 1
        elif c in ' ,' and depth == 0: return i
        i += 1
    return i

def unsigned(s):
    """Without kind signatures. GHC adds them where the kind of an application depends on kind
    arguments, which fhc's interfaces leave out."""
    while True:
        m = re.search(r'[(,\[]SigT ', s)
        if not m: return s
        a = m.end()
        b = closing(s, a)
        if m.group()[0] == '(': s = s[:m.start()] + s[a:b] + s[closing(s, m.start()):]
        else: s = s[:m.start() + 1] + (s[a + 1:b - 1] if s[a] == '(' else s[a:b]) + s[closing(s, b + 1):]

def run(command, path, exe):
    r = subprocess.run(command.split() + [path, exe], capture_output=True, text=True)
    if r.returncode: return ['%s failed: %s' % (command, (r.stdout + r.stderr)[:3000])]
    return [plain(l) for l in subprocess.run([exe], capture_output=True, text=True).stdout.split('\n')]

half = (len(names) + 1) // 2
same = differ = 0
for part, picks in enumerate([names[:half], names[half:]]):
    path = program(part, picks)
    ours = run(os.environ['COMPILE_FHC'], path, path[:-3] + '.fhc')
    theirs = run(os.environ['COMPILE_GHC'], path, path[:-3] + '.ghc')
    if len(ours) != len(theirs):
        print('\n'.join(ours[:1] + theirs[:1]))
        differ += len(picks)
        continue
    for pick, a, b in zip(picks, ours, theirs):
        if a == b: same += 1
        else:
            differ += 1
            if differ <= int(os.environ.get('SHOW', '6')):
                k = next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
                print('%s %s:%s.%s\n  fhc: ..%s\n  ghc: ..%s' % (*pick, a[max(0, k - 60):k + 200], b[max(0, k - 60):k + 200]))
print('%d the same, %d different' % (same, differ))
sys.exit(differ > 0)
