#!/usr/bin/env python3
"""The measurements of run.sh, which builds the tools into the directory that is the first argument."""
import gzip
import os
import re
import shutil
import statistics
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import servers

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
EXPECTED = os.path.join(HERE, 'expected.txt')
STAGES = ['header', 'cpp', 'lex', 'parse', 'rename', 'check', 'lower', 'gen']

tools = sys.argv[1]
rest = [a for a in sys.argv[2:] if a != '--save']
deps = os.path.abspath(rest[0]) if rest else None
expected = {}
if os.path.exists(EXPECTED):
    for line in open(EXPECTED):
        if not line.startswith('#'):
            name, *numbers = line.rstrip('\n').split('\t')
            expected[name] = [float(n) if n != '-' else None for n in numbers]
results = []
LOOP = 'this machine, a fixed loop'


def loop():
    """How long a fixed piece of work takes, to tell a slow machine from slow code."""
    def once():
        start = time.monotonic()
        total = 0
        for i in range(2_000_000):
            total += i
        return 1000 * (time.monotonic() - start)
    return statistics.median(once() for _ in range(9))


def result(name, ms, instructions=None):
    """Prints a measurement: milliseconds, and millions of instructions if they were counted."""
    results.append((name, ms, instructions))
    was = expected.get(name)
    change = ''
    if was:
        old, new = (was[1], instructions) if instructions and was[1] else (was[0], ms)
        percent = 100 * (new - old) / old
        change = '%+7.1f%%' % percent
        # Below these limits a change is likely to be chance.
        if percent > (3 if instructions else 30) and (instructions or not slow_machine):
            change += '  slower'
    count = '%9.1f' % instructions if instructions else '        -'
    print('%-46s %9.3f %s %s' % (name, ms, count, change), flush=True)


def run(*args, **more):
    done = subprocess.run(args, capture_output=True, text=True, **more)
    if done.returncode:
        sys.exit('%s failed:\n%s%s' % (' '.join(args)[:200], done.stdout[-2000:], done.stderr[-2000:]))
    return done.stdout


def driver(project):
    """What building with the driver takes: `project` is a project nothing has been built in."""
    # Without the modules that builds in other folders have left.
    env = dict(os.environ, FHC_HOME=ROOT, FHC_CACHE=os.path.join(tools, 'cache'), FHC_SHARE='off')
    env.pop('FHC_COMPILER', None)
    changes = iter(range(1000))

    def fhc(*args):
        """Runs fhc and gives the milliseconds that took, and what it printed."""
        start = time.monotonic()
        out = run(os.path.join(tools, 'fhc'), *args, cwd=project, env=env)
        return 1000 * (time.monotonic() - start), out

    def build():
        return fhc('build', 'all', '-v0')[0]

    def first():
        fhc('clean')
        return build()

    def edited():
        i = next(changes)
        with open(os.path.join(project, 'src/Speed/M30.hs'), 'a') as f:
            f.write('\nadded%d :: Int\nadded%d = %d\n' % (i, i, i))
        return build()

    def replanned():
        """After a change of what the package depends on."""
        path = os.path.join(project, 'speed.cabal')
        with open(path) as f:
            text = f.read()
        with open(path, 'w') as f:
            f.write(re.sub(r'mtl.*', 'mtl >= 0.%d' % next(changes), text, count=1))
        return build()

    def median(count, step):
        return statistics.median(step() for _ in range(count))

    def type_error():
        """A build with a type error: fhc's own compiler hands the module to GHC, which words the message."""
        path = os.path.join(project, 'src/Speed/M30.hs')
        with open(path) as f:
            text = f.read()
        i = next(changes)
        with open(path, 'a') as f:
            f.write('\nwrong%d :: Int\nwrong%d = \'x\'\n' % (i, i))
        start = time.monotonic()
        done = subprocess.run([os.path.join(tools, 'fhc'), 'build', 'all', '-v0'], cwd=project, env=env, capture_output=True, text=True)
        ms = 1000 * (time.monotonic() - start)
        with open(path, 'w') as f:
            f.write(text)
        if not done.returncode or 'wrong%d' % i not in done.stderr + done.stdout:
            sys.exit('a type error without a message:\n' + done.stdout + done.stderr)
        return ms

    def first_type_error():
        """The same without a GHC server that waits, but with what earlier ones left on disk."""
        servers.end(os.path.join(tools, 'cache'))
        time.sleep(0.5)
        return type_error()

    def program_starts():
        """How long the project's program takes to start, print a number and end. First with a library for each package, then
        with one for all, which another process makes."""
        program = fhc('list-bin', 'speed')[1].strip()

        def start():
            begin = time.monotonic()
            run(program)
            return 1000 * (time.monotonic() - begin)
        start()
        result('a program\'s start, 12 libraries', median(15, start))
        env['FHC_BUNDLE'] = 'always'
        for _ in range(60):
            edited()
            if 'packages.dylib' in run('otool', '-L', program):
                start()
                result('a program\'s start, one library', median(15, start))
                break
            time.sleep(1)
        del env['FHC_BUNDLE']

    def link():
        """Links the project's program again and again, with the words that Apple's linker would get."""
        fhc('clean')
        words = re.search(r'The same as: \S+ .*? -w (.*)', fhc('build', 'all', '-v2')[1])
        if not words:
            return None
        out = run(os.path.join(tools, 'linktool'), '-again', '50', *words.group(1).split())
        return int(re.search(r'all (\d+)', out).group(1)) / 1000

    try:
        result('driver: first build ever', build())
        result('driver: first build of 66 modules', median(5, first))
        result('driver: edit of one module', median(9, edited))
        result('driver: another dependency', median(5, replanned))
        result('driver: nothing changed', median(30, build))
        type_error()
        result('driver: a type error, GHC not running', median(3, first_type_error))
        result('driver: a type error, GHC running', median(5, type_error))
        program_starts()
        ms = link()
        if ms:
            result('linker, a program of 66 modules', ms)
        fhc('clean')
        env['FHC_COMPILER'] = 'exact'
        build()
        result('driver with the exact compiler: first build', median(3, first))
        result('driver with the exact compiler: edit', median(5, edited))
        fhc('clean')
        env['FHC_COMPILER'] = 'ghc'
        build()
        result('driver with GHC: first build of 66 modules', median(3, first))
        result('driver with GHC: edit of one module', median(5, edited))
    finally:
        fhc('clean')


def stages(project):
    """fhc's own compiler on the project's ordinary modules."""
    out = run(os.path.join(tools, 'stages'), deps, '-r', '25', os.path.join(project, 'modules'))
    if ' 0 bad, 0 skipped' not in out:
        sys.exit('fhc\'s own compiler rejects some modules:\n' + out[:300])
    for line in out.splitlines()[3:]:
        words = line.split()
        if words[0] in STAGES:
            result('own compiler, 12,800 lines: ' + words[0], int(words[1]) / 1000, int(words[3]) / 1000)


def exact():
    """The exact compiler's back end on stored examples, each of them many times."""
    def stored(name, suffix, copies):
        paths = []
        with gzip.open(os.path.join(ROOT, name)) as f:
            data = f.read()
        for i in range(copies):
            paths.append(os.path.join(tools, '%d%s' % (i, suffix)))
            with open(paths[-1], 'wb') as f:
                f.write(data)
        return paths

    def fastest(pattern, *args):
        """The least number that `pattern` finds in the output of a few runs."""
        return min(float(re.search(pattern, run(*args)).group(1)) for _ in range(7))

    cmm = stored('tests/cmm/Forms.cmm.gz', '.cmm', 8)
    result('exact Cmm passes, 257,000 statements', fastest(r'([\d.]+) us', os.path.join(tools, 'cmm'), 'time', *cmm) / 1000)
    raw = stored('tests/ncg/Forms.rawcmm.gz', '.rawcmm', 10)
    result('exact code generator, 1.4 MB of objects', fastest(r'([\d.]+) us', os.path.join(tools, 'ncg'), '--time', *raw) / 1000)
    programs = []
    for name in ['Forms', 'Rare', 'Sums']:
        for kind in ['tidy', 'stg']:
            path = os.path.join(tools, name + '.' + kind)
            with gzip.open(os.path.join(ROOT, 'tests/tostg', name + '.' + kind + '.gz')) as f, open(path, 'wb') as g:
                g.write(f.read())
        programs.append(os.path.join(tools, name + '.tidy'))
    out = run(os.path.join(tools, 'backend'), '-r', '20', *programs)
    us, instructions = re.search(r'(\d+) us, (\d+) thousand', out).groups()
    result('exact back end, Core to 0.5 MB of objects', int(us) / 1000, int(instructions) / 1000)
    out = run(os.path.join(tools, 'asm'), '--time', *[os.path.join(ROOT, 'tests/asm/module.s')] * 40)
    for name, what in [('assemble', 'assembler, 2.7 MB of text'), ('calls', 'assembler, the builder\'s calls'), ('finish', 'assembler, the builder\'s finish')]:
        us, instructions = re.search(name + r' +(\d+) us, (\d+) thousand', out).groups()
        result(what, int(us) / 1000, int(instructions) / 1000)


slow_machine = False
print('%-46s %9s %9s %8s' % ('', 'ms', 'M instr.', 'change'))
now = loop()
result(LOOP, now)
if LOOP in expected and now > 1.3 * expected[LOOP][0]:
    slow_machine = True
    print('(something slows the machine down, so only the instructions can be compared)')
project = os.path.join(tools, 'project')
run(sys.executable, '-I', os.path.join(HERE, 'project.py'), project)
exact()
if deps:
    stages(project)
else:
    print('(fhc\'s own compiler: not measured without a database of interfaces)')
if shutil.which('ghc') and shutil.which('cabal'):
    driver(project)
else:
    print('(driver: not measured, ghc and cabal aren\'t both on PATH)')
if '--save' in sys.argv:
    for name, *_ in results:
        expected.pop(name, None)
    kept = [(name, *numbers) for name, numbers in expected.items()]
    with open(EXPECTED, 'w') as f:
        f.write('# What run.sh measured when these numbers were saved: milliseconds and millions of instructions, on an M4 Max.\n')
        for name, ms, instructions in results + kept:
            f.write('%s\t%.3f\t%s\n' % (name, ms, '%.1f' % instructions if instructions else '-'))
