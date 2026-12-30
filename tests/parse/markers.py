#!/usr/bin/env python3
"""markers.py [OPTIONS] [FOLDER..]: compares the places of GHC's parser and fhc's in files with line markers at random places.

A marker (`{-# LINE 12 "File.hs" #-}`) can go back to an earlier line, or to another file. The last part of a declaration then stands before the first one, and its
place shows from which parts the grammar's rules put places together. Every module below the folders (default: tests/compile) is read in COUNT variants. Files with
tabs or `CPP`, and files above 60 kB, are left out.

Needs the same programs as archives.py: `out/stages`, `out/parse` and `out/hi/builtin.things`.

  --seed N     another choice of places (default 1)
  --count N    variants of each module (default 1)
  -j N         processes at once (default 4)
  --show N     how many differences of each file (default 2)
  --out DIR    where the files go (default out/markers)
  --stages FILE, --parse FILE, --builtin FILE   other builds of what this needs"""
import collections, concurrent.futures, os, random, re, shutil, subprocess, sys
TREE = os.path.dirname(os.path.dirname(os.path.dirname(os.path.realpath(__file__))))
o = {'seed': '1', 'count': '1', 'j': '4', 'show': '2', 'out': TREE + '/out/markers', 'stages': TREE + '/out/stages', 'parse': TREE + '/out/parse', 'builtin': TREE + '/out/hi/builtin.things'}
places, args = [], sys.argv[1:]
while args:
    a = args.pop(0)
    if a.startswith('-'):
        if a.lstrip('-') not in o or not args: print(__doc__); sys.exit(2)
        o[a.lstrip('-')] = args.pop(0)
    else: places.append(a)
OUT, LANES = os.path.abspath(o['out']), int(o['j'])
shutil.rmtree(OUT, ignore_errors=True)
os.makedirs(OUT + '/src'); os.makedirs(OUT + '/trees')
random.seed(int(o['seed']))


def variant(lines, name):
    """The module with a marker before one line in 3 to 30. Some go to another file."""
    share, most, others = random.choice([3, 6, 12, 30]), random.choice([10, 60, len(lines) + 20]), random.choice([0, 0, 0.1, 0.3])
    out = lines[:1]
    for l in lines[1:]:
        if random.random() < 1 / share: out.append('{-# LINE %d "%s" #-}' % (random.randint(1, most), 'Other.hs' if random.random() < others else name))
        out.append(l)
    return '\n'.join(out)


files = []
for place in places or [TREE + '/tests/compile']:
    for folder, dirs, names in os.walk(place):
        dirs.sort()
        for name in sorted(names):
            if not name.endswith('.hs'): continue
            text = open(folder + '/' + name, encoding='utf-8', errors='replace').read()
            if '\t' in text or 'CPP' in text or len(text) > 60000: continue
            for _ in range(int(o['count'])):
                files.append('%s/src/%05d_%s' % (OUT, len(files), name))
                open(files[-1], 'w', encoding='utf-8').write(variant(text.split('\n'), name))


def compare(lane):
    mine = [(i, f) for i, f in enumerate(files) if i % LANES == lane]
    lists = ['%s/%s%d.txt' % (OUT, w, lane) for w in ('ghc', 'fhc')]
    open(lists[0], 'w').write(''.join('%d\t%s\n' % x for x in mine))
    open(lists[1], 'w').write(''.join('%s/trees/%d.ps\t%s\n' % (OUT, i, f) for i, f in mine))
    big_stack = ['/bin/bash', '-c', 'ulimit -s 65520; exec "$@"', 'bash']
    subprocess.run(big_stack + [o['stages'], '--parse', lists[0], OUT + '/trees', '-package-env=-', '-no-user-package-db'], stdin=subprocess.DEVNULL, capture_output=True, cwd=OUT)
    # GHC ends with an error of its own on some declarations whose parts come from two files.
    r = subprocess.run(big_stack + [o['parse'], o['builtin'], lists[1], '--name', '--show', o['show']], capture_output=True, text=True, errors='replace', cwd=OUT)
    return r.returncode, r.stdout + r.stderr


with concurrent.futures.ThreadPoolExecutor(LANES) as pool: results = list(pool.map(compare, range(LANES)))
total, ok = collections.Counter(), True
for code, text in results:
    counts = re.findall(r'(\d+) (modules the same|different|not ported|refused|accepted that GHC refuses|not compared)', text)
    if not counts: ok = False; print('no result (exit %d): %s' % (code, text[-500:])); continue
    print(re.sub(r'(?m)^(-- |\d+ modules the same,).*\n?', '', text), end='')
    for n, what in counts: total[what] += int(n)
print('%d files with random line markers: ' % len(files) + ', '.join('%d %s' % (n, w) for w, n in total.items() if n or w == 'modules the same'))
sys.exit(0 if ok and not total['different'] and not total['refused'] and not total['not ported'] else 1)
