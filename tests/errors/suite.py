#!/usr/bin/env python3
"""suite.py: compiles the programs of GHC's own test suite with fhc's `ghc` and with GHC 9.8.4, and compares all that they say and make, byte for byte: errors, warnings, the exit code,
the interface and object files.

suite.py run [OPTION..] [PART..]    a PART is a piece of a test's name (`rename/should_fail`, `/T12`). Without one it takes the programs that GHC has to refuse (`should_fail`).
    --part N/M      only every Mth test, beginning with the Nth
    --minutes M     begins nothing new after M minutes
    -j N            programs at once (default: 4)
    --again         also those whose result is known. GHC is only asked about what it hasn't seen
    --quiet         prints only what differs; --diff N shows up to N lines of each difference (default: 12)
suite.py show [WORD..]              the results that aren't GHC's words, or those whose name, state or reason has one of these words
suite.py report [--write]           the numbers; --write puts them into docs/errors.md

GHC's source has its tests in an archive of its own: https://downloads.haskell.org/ghc/9.8.4/ghc-9.8.4-testsuite.tar.xz. GHC_TESTS names the folder `testsuite/tests` in it.
The real GHC 9.8.4 is GHC=PROGRAM, or the `ghc` on PATH; TOOL=PROGRAM is another build of our `ghc` than bin/tools/ghc.

A test may have several modules. Each is compiled with the files that GHC has made of those before it. What only GHC's test driver could do is left out: scripts, GHCi, Backpack, plugins
(tests/rn/suite/list.py). Options that print GHC's inner code or optimize are taken away from the others."""
import collections, concurrent.futures, difflib, hashlib, json, os, re, shutil, subprocess, sys, time

HERE = os.path.dirname(os.path.realpath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = ROOT + '/out/errors/suite'
RESULTS = OUT + '/results.json'
LIMIT = 120  # seconds for one program
STATES = {'same': "the same", 'left': 'left to GHC', 'different': 'other words', 'files': 'other files', 'accepted': 'fhc accepts it', 'refused': 'only fhc refuses it'}


def digest(*parts):
    h = hashlib.sha256()
    for p in parts: h.update(p if isinstance(p, bytes) else repr(p).encode())
    return h.hexdigest()[:24]


def content(path):
    with open(path, 'rb') as f: return f.read()


def made(place):
    """The files that a compiler has made in PLACE/out, with their digests"""
    out = place + '/out'
    return {os.path.relpath(os.path.join(d, f), out): digest(content(os.path.join(d, f))) for d, _, names in os.walk(out) for f in names}


class Test:
    """Modules in the order in which they are compiled: (name, file, options)."""
    def __init__(self, name): self.name, self.modules = name, []

    def key(self, *more): return digest(*[x for name, file, options in self.modules for x in (name, options, content(file))], *more)


def tests(folder):
    listed = subprocess.run([sys.executable, '-I', ROOT + '/tests/rn/suite/list.py', folder, '/-'], capture_output=True, text=True)
    if listed.returncode: sys.exit(listed.stderr)
    out = {}
    for line in listed.stdout.splitlines():
        name, file, *options = line.split('\t')
        if '-hidir' in options:
            i = options.index('-hidir')
            del options[i:i + 2]
            # The folder of the test's `all.T` and its name; the module's name has no slash.
            name, module = os.path.dirname(name), os.path.basename(name)
        else: module = ''
        out.setdefault(name, Test(name)).modules.append((module, file, options))
    return out


class Compiler:
    def __init__(self, folder):
        real = os.environ.get('GHC') or shutil.which('ghc') or sys.exit('this needs GHC 9.8.4: put it on PATH, or its file name in GHC')
        self.folder, self.real = folder, os.path.realpath(real)
        self.ours = os.path.realpath(os.environ.get('TOOL') or ROOT + '/bin/tools/ghc')
        program = self.ours.removesuffix('/bin/tools/ghc') + '/out/fhc' if self.ours.endswith('/bin/tools/ghc') else self.ours
        if not os.path.exists(program): sys.exit(f'{program} is missing: build it with tools/build.sh')
        self.build = digest(content(program))
        env = {k: os.environ[k] for k in ('PATH', 'TMPDIR') if k in os.environ}
        self.env = dict(env, FHC_GHC=self.real, FHC_CACHE=os.environ.get('FHC_CACHE', OUT + '/cache'), HOME=OUT + '/home', TERM='dumb', LANG='en_US.UTF-8' if sys.platform == 'darwin' else 'C.UTF-8')
        os.makedirs(self.env['HOME'], exist_ok=True)

    def ask(self, tool, test, i, place, **env):
        """What a compiler says about the test's module I, and its exit code. The files go to PLACE/out, whichever compiler it is, because messages may name them."""
        _, file, options = test.modules[i]
        folder = os.path.join(self.folder, os.path.dirname(test.name))
        command = [tool, '-c', '-v0', '-fforce-recomp', '-package-env', '-', '-no-user-package-db', '-outputdir', place + '/out'] + options + [os.path.relpath(file, folder)]
        try:
            r = subprocess.run(command, cwd=folder, env=dict(self.env, **env), stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=LIMIT)
            return r.stdout.decode('utf-8', 'replace').replace(place, '@CASE@') + f'exit {r.returncode}\n'
        except subprocess.TimeoutExpired: return f'no answer after {LIMIT} seconds\n'

    def originals(self, test, place):
        """GHC's answers for the modules, up to the first that it refuses, with the files that were there after each, and the folder that has those that were there before: `before/I`.
        They belong to one test: the interfaces depend on the name of the folder that they go to."""
        at = f'{OUT}/ghc/{test.key(self.real, test.name)}'
        if os.path.exists(at + '/made.json'): return json.load(open(at + '/made.json')), at
        shutil.rmtree(at, ignore_errors=True)
        new, answers = f'{at}.{os.path.basename(place)}', []
        shutil.rmtree(new, ignore_errors=True)
        os.makedirs(new)
        for i in range(len(test.modules)):
            if i: shutil.copytree(place + '/out', f'{new}/before/{i}')
            answers.append((self.ask(self.real, test, i, place), made(place)))
            if not answers[-1][0].endswith('exit 0\n'): break
        with open(new + '/made.json', 'w') as f: json.dump(answers, f)
        try: os.rename(new, at)
        except OSError: shutil.rmtree(new)
        return answers, at


def compare(answer, ours):
    """The state, and what there is to say about it"""
    if ours == answer: return 'same', ''
    left = re.search(r'the real GHC does this: (.*)', ours)
    if left: return 'left', left[1]
    good, refused = answer.endswith('exit 0\n'), not ours.endswith('exit 0\n')
    lines = list(difflib.unified_diff(answer.splitlines(True), ours.splitlines(True), n=0))[2:]
    return 'refused' if good and refused else 'accepted' if not good and not refused else 'different', ''.join(x if x.endswith('\n') else x + '\n' for x in lines if not x.startswith('@@'))


def one(compiler, test, key):
    """The results for each module that GHC was asked about: [name, whether GHC accepts it, whether it says something, state, reason]"""
    place = f'{OUT}/work/{digest(test.name)}'
    shutil.rmtree(place, ignore_errors=True)
    os.makedirs(place + '/out')
    try:
        answers, at = compiler.originals(test, place)
        out = []
        for i, (answer, files) in enumerate(answers):
            shutil.rmtree(place + '/out', ignore_errors=True)
            if i: shutil.copytree(f'{at}/before/{i}', place + '/out')
            else: os.makedirs(place + '/out')
            ours = compiler.ask(compiler.ours, test, i, place, FHC_GHC_ONLY='1', FHC_GHC_WHY='1')
            state, why = compare(answer, ours)
            if state == 'same':
                mine = made(place)
                other = sorted(f for f in files.keys() | mine.keys() if files.get(f) != mine.get(f))
                if other: state, why = 'files', ', '.join(other)
            out.append([test.modules[i][0], answer.endswith('exit 0\n'), answer != 'exit 0\n', state, why])
        return test.name, {'key': key, 'files': True, 'modules': out}
    finally: shutil.rmtree(place, ignore_errors=True)


def results(): return json.load(open(RESULTS)) if os.path.exists(RESULTS) else {}


def save(some):
    """Adds results to the file. Another run may do the same."""
    import fcntl
    with open(RESULTS + '.lock', 'w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        every = dict(results(), **some)
        with open(RESULTS + '.new', 'w') as f: json.dump(every, f, indent=0, sort_keys=True)
        os.replace(RESULTS + '.new', RESULTS)


def run(words):
    o, parts, flags = {'--part': '1/1', '--minutes': '0', '-j': '4', '--diff': '12'}, [], set()
    while words:
        w = words.pop(0)
        if w in o and words: o[w] = words.pop(0)
        elif w in ('--again', '--quiet'): flags.add(w)
        elif w.startswith('-'): sys.exit(__doc__)
        else: parts.append(w)
    folder = os.environ.get('GHC_TESTS') or sys.exit('GHC_TESTS has to name the folder testsuite/tests of GHC 9.8.4')
    n, m = map(int, o['--part'].split('/'))
    compiler, before = Compiler(os.path.realpath(folder)), results()
    chosen = [t for t in tests(folder).values() if any(p in t.name for p in parts or ['should_fail'])][n - 1::m]
    keys = {t.name: t.key(compiler.real, compiler.build) for t in chosen}
    todo = [t for t in chosen if '--again' in flags or before.get(t.name, {}).get('key') != keys[t.name]]
    print(f'{len(chosen)} tests, {len(todo)} of them to run', flush=True)
    end = time.time() + 60 * float(o['--minutes']) if float(o['--minutes']) else None
    new, saved = {}, time.time()

    def step(t): return one(compiler, t, keys[t.name]) if not end or time.time() < end else None

    def differs(name): return any(state not in ('same', 'left') for _, _, _, state, _ in new[name]['modules'])

    def tell(name):
        for module, _, _, state, why in new[name]['modules']:
            if state == 'same' and '--quiet' in flags: continue
            print(f'{STATES[state]:20}{name}{"/" + module if module else ""}{": " + why if state in ("left", "files") else ""}')
            if state not in ('same', 'left', 'files'): print(''.join('    ' + x for x in why.splitlines(True)[:int(o['--diff'])]), end='')
        sys.stdout.flush()
    with concurrent.futures.ThreadPoolExecutor(int(o['-j'])) as pool:
        for r in pool.map(step, todo):
            if not r: continue
            name, new[r[0]] = r
            if not differs(name): tell(name)
            if time.time() - saved > 20:
                save(new)
                saved = time.time()
    # Splices of modules compiled at the same time run in one process, and what one prints can be told of another. So a test that differs gets another try alone.
    for t in todo:
        if t.name in new and differs(t.name):
            new[t.name] = (step(t) or (None, new[t.name]))[1]
            tell(t.name)
    save(new)
    if 'FHC_CACHE' not in os.environ: subprocess.run([sys.executable, '-I', ROOT + '/tests/ghc/servers.py', '--stop', OUT + '/cache'])   # those that ran splices
    every = results()
    print(summary([m for t in chosen if t.name in every for m in every[t.name]['modules']]))


def summary(modules):
    count = collections.Counter(state for _, _, _, state, _ in modules)
    return f'{len(modules)} modules: ' + ', '.join(f'{count[s]} {words}' for s, words in STATES.items() if count[s])


def show(words):
    for name, r in sorted(results().items()):
        for module, _, _, state, why in r['modules']:
            line = f'{STATES[state]:20}{name}{"/" + module if module else ""}: {why.splitlines()[0] if state in ("left", "files") and why else ""}'
            if state != 'same' and not words or any(w in line for w in words):
                print(line.rstrip(': '))
                if state not in ('same', 'left', 'files'): print(''.join('    ' + x for x in why.splitlines(True)[:12]), end='')


def report(words):
    """A line for each folder of the suite: what GHC refuses, and what it accepts with a warning. Above them stands how many files are the same."""
    rows, compiled = {}, collections.Counter()
    for name, r in results().items():
        for _, accepts, speaks, state, _ in r['modules']:
            if accepts and 'files' in r: compiled[state] += 1
            if state == 'files': state = 'same'
            if not accepts or speaks: rows.setdefault(name.split('/')[0], []).append((accepts, state))

    def cells(some):
        count = collections.Counter(state for _, state in some)
        other = len(some) - count['same'] - count['left']
        return [str(len(some) or ''), *(str(n or '') for n in (count['same'], count['left'], other))]
    lines = ['| Folder | Refused by GHC | In GHC\'s words | Left to GHC | Other words | With warnings | In GHC\'s words | Left to GHC | Other words |', '|' + '---|' * 9]
    every = [x for some in rows.values() for x in some]
    small = [name for name, some in rows.items() if len(some) < 20]
    merged = {name: some for name, some in rows.items() if name not in small}
    if small: merged[f'{len(small)} others'] = [x for name in small for x in rows[name]]
    for name, some in [*sorted(merged.items(), key=lambda x: (x[0].endswith(' others'), -len(x[1]))), ('**All**', every)]:
        lines.append('| ' + ' | '.join([name, *cells([x for x in some if not x[0]]), *cells([x for x in some if x[0]])]) + ' |')
    refused, warned = [x for x in every if not x[0]], [x for x in every if x[0]]
    same = lambda some: sum(state == 'same' for _, state in some)
    whole = sum(compiled.values())
    differ = whole - compiled['same'] - compiled['left']
    files = f'**Of the {whole:,} modules that GHC accepts, fhc compiles {compiled["same"]:,} to the same interface and object files, byte for byte.** It leaves {compiled["left"]:,} to GHC' if whole else ''
    if files: files += (f'; for {differ:,} something differs' if differ else '') + '.\n\n'
    text = f'{files}**fhc says the same as GHC about {same(refused):,} of the {len(refused):,} modules that GHC refuses, and about {same(warned):,} of the {len(warned):,} that it only warns of.**\n\n' + '\n'.join(lines) + '\n'
    if '--write' not in words: return print(text, end='')
    page = ROOT + '/docs/errors.md'
    old = open(page, encoding='utf-8').read()
    begin, end = '<!-- written by tests/errors/suite.py report --write -->\n', '<!-- end of suite.py -->'
    if begin not in old: sys.exit(f'{page} has no place for this table')
    before, rest = old.split(begin)
    with open(page, 'w', encoding='utf-8') as f: f.write(before + begin + text + end + rest.split(end, 1)[1])


commands = {'run': run, 'show': show, 'report': report}
if len(sys.argv) < 2 or sys.argv[1] not in commands: sys.exit(__doc__)
commands[sys.argv[1]](sys.argv[2:])
