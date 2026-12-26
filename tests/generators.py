#!/usr/bin/env python3
"""Compares alex or happy with the originals: exit status, output, messages, and every byte of every file.

  generators.py check  TOOL PROGRAM [ORIGINALS]        the cases in tests/TOOL against the recorded results; with
                                                       ORIGINALS, shows what is different
  generators.py record TOOL ORIGINALS                  records the results of the originals again
  generators.py random TOOL PROGRAM ORIGINALS [COUNT] [SEED]
                                                       random inputs, against the originals directly

ORIGINALS/VERSION/TOOL is the original program of that version, with its data files in ORIGINALS/VERSION/data."""
import difflib, hashlib, importlib.util, json, os, random, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
WORKERS = 4
LIMIT = 2       # seconds that an original may take for a random input


class Rng:
    """Random choices that are the same for a seed in every version of Python."""
    def __init__(self, seed): self.random = random.Random(seed).random
    def randrange(self, n): return int(self.random() * n)
    def randint(self, a, b): return a + self.randrange(b - a + 1)
    def choice(self, xs): return xs[self.randrange(len(xs))]
    def choices(self, xs, k): return [self.choice(xs) for _ in range(k)]
    def shuffled(self, xs):
        xs, out = list(xs), []
        while xs: out.append(xs.pop(self.randrange(len(xs))))
        return out
    def sample(self, xs, k): return self.shuffled(xs)[:k]
    def pick(self, *xs): return self.choice(xs)


def load(tool):
    """tests/TOOL/cases.py, which lists the tool's versions and cases."""
    spec = importlib.util.spec_from_file_location(tool, os.path.join(HERE, tool, 'cases.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def run(program, args, files, env, limit=120):
    """What the program does in a new directory with these files: status, output, messages, changed files."""
    d = tempfile.mkdtemp()
    try:
        for name, data in files.items():
            os.makedirs(os.path.dirname(os.path.join(d, name)), exist_ok=True)
            with open(os.path.join(d, name), 'wb') as f: f.write(data)
        base = {'PATH': '/usr/bin:/bin', 'LANG': 'en_US.UTF-8', 'LC_ALL': 'en_US.UTF-8'}
        try:
            p = subprocess.run([program] + args, cwd=d, env={**base, **env}, stdin=subprocess.DEVNULL, capture_output=True, timeout=limit)
        except subprocess.TimeoutExpired:
            return None
        after = {}
        for top, _, names in os.walk(d):
            for name in names:
                path = os.path.join(top, name)
                with open(path, 'rb') as f: data = f.read()
                key = os.path.relpath(path, d)
                if files.get(key) != data: after[key] = data
        for name in files:
            if not os.path.exists(os.path.join(d, name)): after[name] = b'(removed)'
        return p.returncode, p.stdout, p.stderr, after
    finally:
        shutil.rmtree(d, ignore_errors=True)


def run_original(tool, originals, version, args, files, limit=120):
    here = os.path.join(originals, version)
    data = os.path.join(here, 'data')
    result = run(os.path.join(here, tool.NAME), args, files, {v: data for v in tool.DATA_VARIABLES}, limit)
    return result and tool.normal(result)


def run_port(tool, program, version, args, files):
    # The program's name is part of its messages, so it must be the tool's.
    return tool.normal(run(program, [f'--{tool.NAME}-version={version}'] + args, files, {}))


def digest(result):
    status, out, err, files = result
    h = hashlib.sha1(repr((status, out, err, sorted(files.items()))).encode())
    return h.hexdigest()[:8]


def show(want, got):
    """Prints the first differences between two results."""
    for what, a, b in zip(['status', 'output', 'messages'], want, got):
        if a != b: print(f'    {what}: {a!r:.300}\n    but now {b!r:.300}')
    for name in sorted(set(want[3]) | set(got[3])):
        a, b = want[3].get(name), got[3].get(name)
        if a == b: continue
        if a is None or b is None:
            print(f'    {name}: only the {"original" if b is None else "port"} writes it')
            continue
        lines = [x.decode('utf-8', 'replace').split('\n') for x in (a, b)]
        for i, line in enumerate(difflib.unified_diff(*lines, f'original/{name}', f'port/{name}', lineterm='', n=0)):
            if i < 8: print('    ' + line[:200])


def results_file(tool): return os.path.join(HERE, tool.NAME, 'expected.txt')


def record(tool, originals):
    cases = tool.cases()
    def one(case):
        label, args, files = case
        return [digest(run_original(tool, originals, v, args, files)) for v in tool.VERSIONS]
    with ThreadPoolExecutor(WORKERS) as pool: rows = list(pool.map(one, cases))
    with open(results_file(tool), 'w') as f:
        f.write('# What the originals do, made by tests/generators.py: a digest for each of the versions\n')
        f.write(' '.join(tool.VERSIONS) + '\n')
        for (label, _, _), row in zip(cases, rows): f.write(' '.join(row) + ' ' + label + '\n')
    print(f'{len(cases)} cases for {len(tool.VERSIONS)} versions recorded')
    return 0


def check(tool, program, originals=None):
    with open(results_file(tool)) as f: lines = f.read().split('\n')[1:]
    versions = lines[0].split()
    n = len(versions)
    expected = {}
    for line in lines[1:]:
        if line:
            words = line.split(' ', n)
            expected[words[n]] = words[:n]
    cases = tool.cases()
    if set(expected) != {c[0] for c in cases}: print('expected.txt is for other cases: record it again'); return 1
    def one(case):
        label, args, files = case
        return [i for i, v in enumerate(versions) if digest(run_port(tool, program, v, args, files)) != expected[label][i]]
    with ThreadPoolExecutor(WORKERS) as pool: bad = list(pool.map(one, cases))
    wrong = sum(map(len, bad))
    shown = 0
    for (label, args, files), versions_bad in zip(cases, bad):
        if not versions_bad: continue
        shown += 1
        if shown > 10: continue
        v = versions[versions_bad[0]]
        print(f'different: {label} ({len(versions_bad)} versions, first {v})')
        if originals: show(run_original(tool, originals, v, args, files), run_port(tool, program, v, args, files))
    total = len(cases) * n
    print(f'{tool.NAME}: {total - wrong} of {total} runs match ({len(cases)} cases, {n} versions)')
    return 1 if wrong else 0


def compare_random(tool, program, originals, count, seed):
    def one(s):
        rng = Rng(s)
        args, files = tool.random_case(rng)
        v = rng.choice(tool.VERSIONS)
        want = run_original(tool, originals, v, args, files, LIMIT)
        if want is None: return s, v, args, files, None, None
        return s, v, args, files, want, run_port(tool, program, v, args, files)
    wrong = slow = failing = 0
    with ThreadPoolExecutor(WORKERS) as pool:
        for s, v, args, files, want, got in pool.map(one, range(seed, seed + count)):
            if want is None: slow += 1; continue
            if want[0] != 0: failing += 1
            if want == got: continue
            wrong += 1
            if wrong <= 10:
                print(f'different: seed {s}, version {v}, {" ".join(args)}')
                show(want, got)
    print(f'{tool.NAME}: {count - slow - wrong} of {count - slow} random inputs match; the originals refuse {failing} of them '
          f'and take over {LIMIT} s for {slow} more')
    return 1 if wrong else 0


if __name__ == '__main__':
    a = sys.argv[1:]
    if len(a) < 3 or a[0] not in ('check', 'record', 'random'): sys.exit(__doc__)
    tool = load(a[1])
    if a[0] == 'record': sys.exit(record(tool, a[2]))
    if a[0] == 'check': sys.exit(check(tool, *a[2:4]))
    sys.exit(compare_random(tool, a[2], a[3], int(a[4]) if len(a) > 4 else 500, int(a[5]) if len(a) > 5 else 0))
