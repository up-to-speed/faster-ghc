#!/usr/bin/env python3
"""programs.py [--show N] [--steps] FILE..: compiles programs one at a time with GHC, such as those of its test suite, and compares what our `tcDeriving`
makes of each group of declarations with what GHC's makes. `@FILE` reads the names of the programs from a file. Needs `out/stages`, `out/hi-tool`,
`out/hi/builtin.things` and `out/hi/index.txt` (docs/hi.md). Programs with nothing to derive, or with an error before that, are counted as such."""
import os, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../..'))
KINDS = ('the same', 'different', 'refused', 'not read')


def run(command, **more):
    """Runs a program with the largest stack that macOS gives."""
    return subprocess.run(['bash', '-c', 'ulimit -s 65520; exec "$@"', '-'] + command, capture_output=True, text=True, errors='replace', **more)


def compare(path, options):
    """The counts of groups, by kind, and what to say about the program."""
    path = os.path.abspath(path)
    with tempfile.TemporaryDirectory() as tmp:
        try:
            run([ROOT + '/out/stages', '--stage', 'deriving', '--dump', tmp + '/dump', '-O0', '-v0', '-w', '-no-link', '-outputdir', tmp + '/o', '-i' + os.path.dirname(path),
                 '--make', path, '+RTS', '-M3g', '-RTS'], timeout=90, cwd=os.path.dirname(path))
            dumps = sorted(f for f in os.listdir(tmp + '/dump') if f.endswith('.deriving')) if os.path.isdir(tmp + '/dump') else []
            if not dumps: return None, ''
            with open(tmp + '/homes', 'w') as homes:
                for at, _, files in os.walk(tmp + '/o'):
                    for f in files:
                        if f.endswith('.hi'): homes.write(os.path.relpath(os.path.join(at, f), tmp) + '\n')
            r = run([ROOT + '/out/hi-tool', ROOT + '/out/hi/builtin.things', 'deriving', ROOT + '/out/hi/index.txt', 'homes'] + options + ['dump/' + f for f in dumps],
                    timeout=300, cwd=tmp)
        except subprocess.TimeoutExpired: return None, 'too late\n'
    m = re.search(r'^derived: (\d+) the same, (\d+) different, (\d+) refused, (\d+) not read\n', r.stdout, re.M)
    n = re.search(r'^names: (\d+) new, (\d+) as far .*, (\d+) in another order; (\d+) with', r.stdout, re.M)
    if not m or not n: return None, 'the tool fails\n' + r.stdout[-1000:] + r.stderr[-1000:]
    return [int(x) for x in m.groups() + n.groups()], r.stdout[:m.start()]


def main():
    files, options, args = [], [], sys.argv[1:]
    while args:
        a = args.pop(0)
        if a == '--show': options += [a, args.pop(0)]
        elif a.startswith('--'): options.append(a)
        elif a[0] == '@': files += open(a[1:]).read().split()
        else: files.append(a)
    total, nothing, bad = [0] * 8, 0, 0
    with ThreadPoolExecutor(3) as pool:
        for path, (counts, text) in zip(files, pool.map(lambda f: compare(f, options), files)):
            if counts: total = [a + b for a, b in zip(total, counts)]
            elif text: bad += 1
            else: nothing += 1
            if text: print('%s:\n%s' % (path, text), end='', flush=True)
    print('%d programs, %d with nothing to derive; groups: %s' % (len(files), nothing, ', '.join('%d %s' % x for x in zip(total, KINDS))))
    print('names: %d new, %d as far from the one before as with GHC, %d in another order; %d groups with as many numbers' % tuple(total[4:]))
    sys.exit(1 if bad or any(total[1:4]) else 0)


main()
