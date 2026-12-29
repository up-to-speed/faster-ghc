"""The results of tests/platforms/run.sh: a file for each machine, GHC and cabal in tests/platforms/results, and the tables of docs/platforms.md that come from them.

    results.py left [--again] NAME..    those of these tests that have to run here: they haven't passed yet with this fhc
    results.py add NAME..               notes what out/all/NAME.txt says about each
    results.py table                    writes the tables
"""
import hashlib, json, os, re, subprocess, sys, time

HERE = os.path.dirname(os.path.realpath(__file__))
TREE = os.path.dirname(os.path.dirname(HERE))
RESULTS = os.path.join(HERE, 'results')
PAGE = os.path.join(TREE, 'docs/platforms.md')
BEGIN, END = '<!-- tests/platforms/run.sh writes this table -->', '<!-- end of the table -->'
VERSIONS, LAST = '<!-- and this one, for other versions -->', '<!-- end of the versions -->'
# The versions that all tests run with. For others there is one test, `driver`.
USUAL = '9.8.4', '3.14.1.0'
# The columns: what they are about, and the tests whose checks they count
COLUMNS = [('The example project', ['driver', 'driver-own', 'driver-exact', 'driver-shared', 'driver-ghc']), ('Kinds of builds', ['packages']), ('Plans', ['cabal']), ('Errors', ['errors']), ('Files', ['ghc']),
           ('Generators and tools', ['alex', 'happy', 'hsc2hs', 'ghc_pkg', 'shake', 'cpp', 'tools'])]
SYSTEMS = {'apple-darwin': 'macOS', 'linux': 'Linux', 'unknown-linux': 'Linux', 'mingw32': 'Windows', 'unknown-mingw32': 'Windows'}
PROCESSORS = {'aarch64': 'arm64', 'x86_64': 'x86-64'}


def said(*words): return subprocess.run(words, capture_output=True, text=True, check=True).stdout.strip()


def system():
    """The name and version of the system that runs here."""
    if sys.platform == 'darwin': return 'macOS ' + said('sw_vers', '-productVersion').split('.')[0]
    with open('/etc/os-release') as f: return re.search(r'^PRETTY_NAME="?([^"\n]*)', f.read(), re.M)[1].split(' (')[0]


def machine():
    """What is tested: the platform that GHC compiles for, GHC's version, and where."""
    processor, name = said('ghc', '--print-target-platform').split('-', 1)
    return {'platform': f'{SYSTEMS.get(name, name)} on {PROCESSORS.get(processor, processor)}', 'ghc': said('ghc', '--numeric-version'), 'cabal': said('cabal', '--numeric-version'), 'system': system()}


def commit():
    """The commit that is tested. COMMIT names it where the files are without their repository."""
    return os.environ.get('COMMIT') or subprocess.run(['git', 'rev-parse', '--short', 'HEAD'], cwd=TREE, capture_output=True, text=True).stdout.strip()


def file_of(m):
    cabal = '' if m['cabal'] == USUAL[1] else f"-cabal-{m['cabal']}"
    return os.path.join(RESULTS, f"{m['platform'].lower().replace(' on ', '-')}-ghc-{m['ghc']}{cabal}.json")


def read(path):
    try:
        with open(path) as f: return json.load(f)
    except FileNotFoundError: return None


def mark(name):
    """Stands for fhc and the files of a test."""
    folder = os.path.join(TREE, 'src/drive/tests' if name.startswith('driver') else f'tests/{name}')
    paths = [os.path.join(TREE, 'out/fhc')] + sorted(os.path.join(d, f) for d, _, files in os.walk(folder) if '__pycache__' not in d for f in files)
    total = hashlib.sha256()
    for p in paths:
        with open(p, 'rb') as f: total.update(hashlib.sha256(f.read()).digest())
    return total.hexdigest()[:16]


def count(text):
    """How many checks passed, how many there were, and the names of the others. The tests write a line for each check, or how many of how many are the same."""
    good = every = 0
    bad = []
    for line in text.split('\n'):
        if line.startswith('ok  '): good, every = good + 1, every + 1
        elif line.startswith('FAILED  '):
            every += 1
            bad.append(re.sub(r': exit status \d+, wanted.*', '', line[8:]))
        elif line.startswith('DIFFERS '): bad.append(line[8:].strip())
        # This line sums up those above it.
        elif m := re.match(r'(\d+) of (\d+) as they should be', line): good, every = int(m[1]), int(m[2])
        # The words are GHC's as well if fhc leaves the module to it.
        elif m := re.match(r"(\d+) tests: (\d+) with GHC's words, (\d+) left to GHC", line): good, every = good + int(m[2]) + int(m[3]), every + int(m[1])
        elif re.match(r'\S', line) and (m := re.search(r'\b(\d+) of (\d+)\b', line)): good, every = good + int(m[1]), every + int(m[2])
    return good, every, bad


def add(names):
    m, of = machine(), commit()
    result = read(file_of(m)) or {'tests': {}}
    result.update(m)
    for name in names:
        with open(os.path.join(TREE, f'out/all/{name}.txt'), errors='replace') as f:
            good, every, bad = count(f.read())
            day = time.strftime('%Y-%m-%d', time.localtime(os.fstat(f.fileno()).st_mtime))
        if every == 0: print(f'{name}: no result'); continue
        result['tests'][name] = {'good': good, 'all': every, 'failed': bad, 'day': day, 'commit': of, 'of': mark(name)}
    os.makedirs(RESULTS, exist_ok=True)
    with open(file_of(m), 'w') as f: f.write(json.dumps(result, indent=1, sort_keys=True) + '\n')


def left(names):
    known = (read(file_of(machine())) or {'tests': {}})['tests']
    for name in names:
        t = known.get(name)
        if not t or t['good'] < t['all'] or t['of'] != mark(name): print(name)


def cell(result, tests):
    have = [result['tests'][t] for t in tests if t in result['tests']]
    if not have: return '–'
    good, every = sum(t['good'] for t in have), sum(t['all'] for t in have)
    return f'{good:,} of {every:,}' if good < every else f'all {every:,}'


def tested(result, tests):
    """The day and the commit of these results. If a test ran later than others, with a newer fhc, there are several."""
    have = sorted((result['tests'][t] for t in tests if t in result['tests']), key=lambda t: t['day'])
    return ', '.join([have[-1]['day'], *dict.fromkeys(f"`{t['commit']}`" for t in have if t.get('commit'))])


def numbers(version): return [int(n) for n in version.split('.')]


def order(r):
    """arm64 before x86-64, macOS before Linux; for each, the GHC first that fhc has a port of, then the newest, and the same for cabal."""
    where = r['platform'].split(' on ')
    return (['arm64', 'x86-64'].index(where[1]), ['macOS', 'Linux', 'Windows'].index(where[0]), r['ghc'] != USUAL[0], [-n for n in numbers(r['ghc'])], r['cabal'] != USUAL[1],
            [-n for n in numbers(r['cabal'])])


def markdown(head, rows): return ''.join('| ' + ' | '.join(row) + ' |\n' for row in [head, ['---'] * len(head), *rows]).replace('| --- ', '|---').replace('|--- |', '|---|')


def put(page, begin, end, text):
    before, rest = page.split(begin, 1)
    return before + begin + '\n' + text + end + rest.split(end, 1)[1]


def table():
    """The first table has a row for each platform: the results that aren't only about the example project. The second has the example project with every GHC and cabal."""
    known = sorted((read(os.path.join(RESULTS, f)) for f in os.listdir(RESULTS) if f.endswith('.json')), key=order)
    whole = [r for r in known if set(r['tests']) - {'driver'}]
    first = markdown(['Platform', *(c for c, _ in COLUMNS), 'Tested, with commit'], [[f"{r['platform']} ({r['system']})", *(cell(r, tests) for _, tests in COLUMNS), tested(r, r['tests'])] for r in whole])
    second = markdown(['GHC', 'cabal', 'Where', 'Checks of the example project that pass', 'Tested, with commit'],
                      [[r['ghc'], r['cabal'], r['platform'], cell(r, ['driver']), tested(r, ['driver'])] for r in known if 'driver' in r['tests']])
    with open(PAGE) as f: page = f.read()
    new = put(put(page, BEGIN, END, first), VERSIONS, LAST, second)
    if new != page:
        with open(PAGE, 'w') as f: f.write(new)
    print(first + '\n' + second, end='')


if sys.argv[1] == 'add': add(sys.argv[2:])
elif sys.argv[1] == 'left': print('\n'.join(sys.argv[3:])) if sys.argv[2:3] == ['--again'] else left(sys.argv[2:])
else: table()
