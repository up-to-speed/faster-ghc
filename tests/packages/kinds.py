#!/usr/bin/env python3
"""kinds.py: builds each kind of component in all the ways that cabal knows, with fhc, and compares that with what cabal and GHC do.

kinds.py [WORD..]             runs the cases whose names contain one of these words (all of them without a word), and prints a line about each
    --record                  runs them with the real cabal instead, and notes in kinds/recorded/ what it does
    --list                    only prints the names of the cases
    --table [--write]         prints a table of the latest results of all cases, or puts it into docs/packages.md
    --keep DIR                leaves the projects in DIR
    -j N                      cases at once (default: 2)

A case is some packages of kinds/project and a few commands of cabal. For each command, the exit code and its errors have to be the same, for the first one also the components that it builds; and
afterwards the files that people use have to be at the same places: programs, foreign libraries, logs, reports, archives. Each program runs, and has to say the same and to be
linked in the same way, but that fhc links with GHC's shared libraries where cabal links with the others (docs/using.md). Libraries for other Haskell packages don't count: fhc makes
them only if it needs them.

Needs GHC 9.8.4 and cabal 3.14.1.0 on PATH, and a C compiler. $FHC_PROGRAM names the fhc to test (default: out/fhc), $FHC_KINDS_RESULTS the folder for results (default: out/kinds)."""
import glob, json, os, re, shutil, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
# What cabal does is recorded for Macs with Apple silicon. For another machine STEPS_ANSWERS names a folder that keeps what it does there: it is asked about each case that isn't there yet.
OWN = os.environ.get('STEPS_ANSWERS')
PROJECT, RECORDED = HERE + '/kinds/project', OWN + '/kinds' if OWN else HERE + '/kinds/recorded'
RESULTS = os.environ.get('FHC_KINDS_RESULTS') or ROOT + '/out/kinds'
FHC = os.path.realpath(os.environ.get('FHC_PROGRAM') or ROOT + '/out/fhc')
LOCALE = 'en_US.UTF-8' if sys.platform == 'darwin' else 'C.UTF-8'

SHAPES = ['shapes']
ALL_TARGETS = '''all shapes shapes:lib:shapes lib:shapes shapes:shapes corners lib:colors colors draw exe:draw shapes:exe:draw hidden spec test:spec shapes:test:spec listed
    speed bench:speed flib:cshapes cshapes shapes:libs shapes:exes shapes:tests shapes:benches shapes:flibs all:libs all:exes all:tests all:benches ./shapes shapes/shapes.cabal
    Shapes shapes:Shapes shapes:lib:shapes:module:Shapes shapes/src/Shapes.hs draw:Main shapes:draw:Main shapes/app/Main.hs shapes/app/Hidden.hs shapes:lib:corners :pkg:shapes :pkg:shapes:lib:shapes:module:Shapes'''.split()
WRONG_TARGETS = '''nothing lib:nothing exe:corners shapes:exe:nothing shapes:nothing nothing:exe:draw all:nothing test:draw Nothing shapes/src/Nothing.hs ./nothing base'''.split()

VERBS = [f'{verb} {t}' for verb in ('test', 'bench', 'run', 'list-bin') for t in ('all', 'lib:shapes', 'draw', 'spec', 'speed', 'listed', 'cshapes', 'corners', 'shapes', 'Shapes', 'nothing')]

# Name: packages, commands. For those of `PLANNED` cabal only says what it would build, and fhc builds that from nothing.
CASES = {
    'components': (SHAPES, ['build all --enable-tests --enable-benchmarks', 'run draw', 'run draw -- 3 -v', 'test all', 'bench all', 'list-bin draw', 'list-bin spec']),
    'test suites': (SHAPES, ['test spec', 'test spec --test-show-details=direct', 'test listed --test-show-details=always', 'test shapes', 'test spec --test-options="--fail"', 'test listed corners']),
    'benchmarks': (SHAPES, ['bench speed', 'bench speed --benchmark-options="4 5"', 'bench shapes']),
    'run': (SHAPES, ['run hidden', 'run shapes', 'run', 'run exe:draw', 'run spec', 'run speed', 'run colors', 'run nothing', 'run draw -- --fail']),
    'other languages': (['mixed'], ['build all', 'run mixer', 'run plain-c']),
    'build type Configure': (['configured'], ['build all', 'run show-configured', 'build all --configure-option=--with-word=other', 'run show-configured --configure-option=--with-word=other']),
    'build type Make': (['made'], ['build all']),
    'build type Custom': (['custom'], ['build all', 'run show-custom']),
    'bundled libraries': (['bundled'], ['build all', 'run show-bundled']),
    'pkg-config': (['tiny'], ['build all', 'run show-tiny', 'build all -f large', 'build all --constraint="tiny +large"']),
    'Backpack': (['backpack/pattern', 'backpack/plain', 'backpack/user'], ['build all', 'run pattern-user']),
    'modules under other names': (['passed/low', 'passed/high', 'passed/renamed'], ['build all', 'run renamed', 'run exe:renamed', 'run passed', 'run by-name']),
    'tools of the project': (['tools/digits', 'tools/counted'], ['build all --enable-tests', 'run show-counted', 'test all']),
    'several packages': (['shapes', 'mixed', 'configured'], ['build all', 'build mixed', 'build all:exes', 'run mixer', 'test all']),
    'coverage': (SHAPES, ['test spec --enable-coverage', 'test all --enable-coverage']),
    'source archives': (SHAPES, ['sdist shapes', 'sdist all', 'sdist --list-only shapes']),
    'installed programs': (SHAPES, ['install draw --install-method=copy --installdir=INSTALL', 'install exe:draw hidden --overwrite-policy=always --install-method=copy --installdir=INSTALL']),
    'documentation': (SHAPES, ['haddock shapes']),
    **{f'way {way}': (SHAPES + ['mixed'], [f'build all --enable-tests {way}', f'run draw {way}', f'run mixer {way}', f'test spec {way}']) for way in (
        '--enable-shared', '--enable-static', '--enable-executable-dynamic', '--enable-executable-static', '--enable-relocatable', '--enable-profiling', '--enable-library-profiling',
        '--disable-library-vanilla', '--enable-library-for-ghci', '--enable-split-sections', '--enable-split-objs', '--enable-debug-info', '--disable-executable-stripping', '--disable-optimization', '-O2',
        '--ghc-options=-prof', '--ghc-options=-debug', '--ghc-options=-dynamic', '--ghc-options=-fPIC', '--disable-shared', '--enable-profiling --enable-shared', '--profiling-detail=all-functions')},
    'targets of build': (SHAPES, [f'build {t}' for t in ALL_TARGETS]),
    'wrong targets': (SHAPES, [f'build {t}' for t in WRONG_TARGETS]),
    'targets of other commands': (SHAPES, ['build all --enable-tests --enable-benchmarks', *VERBS]),
}
PLANNED = ('targets of build', 'wrong targets')
# What fhc does otherwise on purpose
MEANT = {
    'way --enable-executable-dynamic': "the program without Haskell code runs. cabal's doesn't start: GHC links it without the runtime system, whose names the other libraries need",
    'way --disable-library-vanilla': "fhc builds the programs. cabal doesn't: GHC looks for the static libraries that this option leaves out",
    'way --ghc-options=-dynamic': "fhc builds the programs. cabal doesn't: it looks for object files under a name that GHC doesn't give them with this option",
}


def environment(home):
    keep = {k: os.environ[k] for k in ('PATH', 'DEVELOPER_DIR', 'SDKROOT', 'TMPDIR') if k in os.environ}
    return {**keep, 'HOME': home, 'USER': 'kinds-' + str(os.getpid()), 'LANG': LOCALE, 'LC_ALL': LOCALE, 'TERM': 'dumb', 'FHC_CACHE': home + '/fhc', 'FHC_SHARE': 'off', 'FHC_BUNDLE': 'off', 'FHC_PACKAGES': 'plain'}


FOLDERS = []  # those of all cases
HELPERS = []  # folders with fhc's helper programs, for the caches of all cases


class Place:
    """A folder with a home, a project and what the commands of a case need."""
    def __init__(self, name, packages, keep):
        self.folder = os.path.realpath(os.path.join(keep, re.sub(r'\W+', '-', name))) if keep else os.path.realpath(tempfile.mkdtemp(prefix='fhc-kinds-'))
        shutil.rmtree(self.folder, ignore_errors=True)
        if not keep: FOLDERS.append(self.folder)
        self.project, self.home = self.folder + '/project', self.folder + '/home'
        for d in ('/.config/cabal', '/none', '/fhc'): os.makedirs(self.home + d)
        os.makedirs(self.project)
        # All that the packages need comes with GHC. The real cabal finds a `configure` script for a Makefile only in the project's folder.
        with open(self.home + '/.config/cabal/config', 'w') as f: f.write(f'repository none\n  url: file+noindex://{self.home}/none\n')
        for p in packages: shutil.copytree(f'{PROJECT}/{p}', f'{self.project}/{p}' if len(packages) > 1 or p != 'made' else self.project, dirs_exist_ok=True)
        with open(self.project + '/cabal.project', 'w') as f: f.write('packages: ' + ('.' if packages == ['made'] else ' '.join(packages)) + '\n')
        for f in HELPERS: subprocess.run(['cp', '-cR' if sys.platform == 'darwin' else '-R', f, self.home + '/fhc/'], check=True)
        self.environment = environment(self.home)
        self.environment['PKG_CONFIG_PATH'] = self.project + '/tiny/pc'
        self.environment['FHC_GHC_LOG'] = self.folder + '/calls'

    def run(self, words, at=''):
        r = subprocess.run(words, cwd=at or self.project, env=self.environment, stdin=subprocess.DEVNULL, capture_output=True, text=True, errors='replace', timeout=1200)
        return r.returncode, self.plain(r.stdout), self.plain(r.stderr)

    def plain(self, text):
        """Without what differs from run to run."""
        text = re.sub(r'/incoming/new-\d+', '/incoming/new-N', text.replace(self.project, 'PROJECT').replace(self.home, 'HOME').replace(self.folder, 'FOLDER'))
        return re.sub(r'\b\d+\.\d+ ?(s|ms|seconds)\b', 'TIME', text)


def compile_helpers():
    """Has fhc compile its helper programs once for all cases. It does so behind the first build with a cache, where each takes a gigabyte of memory: too much if all cases do it."""
    place = Place('helpers', SHAPES, '')
    place.run([FHC, 'build', 'shapes:lib:shapes'])
    until = time.time() + 120
    while time.time() < until and not all(glob.glob(f'{place.home}/fhc/*/{name}/{name}') for name in ('Export', 'Splice')): time.sleep(0.2)
    place.run([FHC, 'clean'])
    HELPERS.extend(sorted({os.path.dirname(os.path.dirname(f)) for name in ('Export', 'Splice') for f in glob.glob(f'{place.home}/fhc/*/{name}/{name}')}))


REST = 'the rest: '  # before the reason if fhc has built most of it


def do_case(name, program, keep):
    """What happens in a case: about each command, about the files that it leaves, and who did it."""
    packages, commands = CASES[name]
    place, done, left = Place(name, packages, keep), [], []
    try:
        for c in commands:
            words = [w.strip('"') for w in re.findall(r'(?:[^\s"]|"[^"]*")+', c.replace('INSTALL', place.folder + '/bin'))]
            words = [w.replace('="', '=') for w in words]
            if name in PLANNED:
                if program[0] != FHC: words.append('--dry-run')
                else: shutil.rmtree(place.project + '/dist-newstyle', ignore_errors=True)
            code, out, err = place.run([*program, *words])
            left += [(REST if rest else '') + (a or b) for rest, a, b in re.findall(r'^fhc: leaving (?:this|(the rest)) to cabal: (.*?)\.?$|^GHC compiles this project: (.*?)\.?$', err + out, re.M)]
            done.append({'command': c, 'code': code, 'builds': sorted(set(BUILT.findall(out))), 'says': said(out, err, code, words[0])})
        result = {'commands': done, **(files(place) if name not in PLANNED else {'files': [], 'programs': {}})}
        if name in ('build type Configure', 'build type Custom') and program[0] == FHC: result['by_ghc'] = by_ghc(place)
        return result, sorted(set(left))
    finally:
        if program[0] == FHC: place.run([FHC, 'clean'])
        if not keep: shutil.rmtree(place.folder, ignore_errors=True)


def by_ghc(place):
    """Why GHC has compiled modules of a package that brings its own `Setup.hs` or `configure` script. fhc should stand in the place of `ghc` for these. (A Makefile calls whatever it wants to.)"""
    with open(place.folder + '/calls') as f: calls = [json.loads(l) for l in f]
    if not any('--make' in c['words'] for c in calls): return ['fhc has got nothing to compile']
    return sorted({c['why'] for c in calls if '--make' in c['words'] and not c['us']})


# A line such as ` - shapes-0.1.2 (exe:draw) (file app/Main.hs changed)`, without the reason
BUILT = re.compile(r'^ - (.*?)(?: \((?:first run|configuration changed|additional components to build|ephemeral targets|requires build[^()]*|requires download[^()]*|dependency rebuilt|[^()]* changed)\))?$', re.M)


NOISE = re.compile(r'\s*$|\s+\||fhc: leaving |GHC compiles|\[ *\d+ of|\[link\]|ld: |clang: warning|Warning: |Build profile|In order| - |- cabal\.project|Configuration is affected|HOME/none/|openBinaryFile: |exist \(No such file or directory\)$'
                   r'|Configuring|Preprocessing|Building|Up to date|Loaded|Linking|Wrote |Resolving|Test suite logged|HTML|Creating|Haddock|Documentation|Running \d|Package cov|Test cov|In file|Symlink'
                   r'|Copying|Installing|Starting|Completed|Downlo')


# Where Rosetta translates them, GHC's programs say this now and then, in the middle of a line.
TICKER = re.compile(r'\S{1,200}: Ticker: poll failed: Interrupted system call: Interrupted system call(\s|$)')


def said(out, err, code, verb):
    """The words of a command that matter: its errors, and for `run` what the program says."""
    lines = [l for l in TICKER.sub('', out + '\n' + err).splitlines() if not NOISE.match(l)]
    if code: return [re.sub(r'^(fhc|cabal)(-3[.\d]*)?: ', '', l) for l in lines][-12:]
    return lines if verb in ('run', 'list-bin', 'test') else []


def files(place):
    """What people use of what is there: names, what programs say, and how they are linked."""
    found, programs = [], {}
    for top in (place.project + '/dist-newstyle', place.folder + '/bin'):
        for d, ds, fs in os.walk(top, followlinks=False):
            ds.sort()
            rel = os.path.relpath(d, place.folder)
            if re.search(r'dist-newstyle/(cache|tmp|packagedb|fhc)$|/setup$|-tmp$|/autogen$|/build/global-autogen', rel): ds[:] = []; continue
            for f in sorted(fs):
                path = os.path.join(d, f)
                if not wanted(rel, f, path): continue
                name = re.sub(r'-ghc9\.8\.4|/noopt|/opt', '', f'{rel}/{f}')
                found.append(name)
                if is_program(path) and not f.endswith(('.dylib', '.so', '.0', '.2')): programs[name] = program(place, path)
    return {'files': sorted(set(found)), 'programs': programs}


def wanted(rel, name, path):
    if re.search(r'\.(hi|o|dyn_hi|dyn_o|p_hi|p_o|mix|tix|conf|cache|json|a|h|c|hs|css|js|png|gif|haddock|plist|hie)$|^(setup-config|build|register)$', name) or name.startswith('libHS'): return False
    return is_program(path) or bool(re.search(r'\.(dylib|so|log|html|tar\.gz|prof|txt)(\.\d+)*$', name))


def is_program(path):
    try:
        with open(path, 'rb') as f: return f.read(4) in (b'\xcf\xfa\xed\xfe', b'\x7fELF')
    except OSError: return False


def program(place, path):
    """What a program says, which of the ways to run it has, and what it loads."""
    code, out, _ = place.run([path], at=place.folder)
    _, about, _ = place.run([path, '+RTS', '--info'], at=place.folder)
    way = re.search(r'"RTS way", "(\w+)"', about)
    loads = subprocess.run(['otool', '-L', path] if sys.platform == 'darwin' else ['ldd', path], capture_output=True, text=True).stdout.splitlines()
    # The first line of `otool` is the program's name. What Linux puts into every process is no file.
    loads = loads[1:] if sys.platform == 'darwin' else [l for l in loads if 'linux-vdso' not in l]
    return {'code': code, 'says': out.splitlines()[:12], 'way': way[1] if way else '', 'loads': sorted({re.sub(r'-ghc9\.8\.4|-[0-9a-f]{4,64}(?=\.|-)|-inplace', '', os.path.basename(l.split()[0])) for l in loads})}


def loaded(program):
    """The shared libraries that a program loads, but not those of the project: fhc puts their modules into the program."""
    return [l for l in program['loads'] if not re.match('libHS(' + '|'.join(p for ps, _ in CASES.values() for p in map(os.path.basename, ps)) + r')-|libc\+\+', l)]


def differences(ours, theirs):
    """What fhc does otherwise, in words."""
    out = []
    # Also in answers that are kept from before
    for x in ours['commands'] + theirs['commands']: x['says'] = [TICKER.sub('', l) for l in x['says'] if not TICKER.fullmatch(l)]
    for a, b in zip(ours['commands'], theirs['commands']):
        c = a['command']
        if a['code'] != b['code']: out.append(f'`{c}` ends with {a["code"]}, not with {b["code"]}: ' + ' | '.join((a if a['code'] else b)['says'][:4])[:300])
        # What fhc leaves to cabal comes after what it does itself, so suites can come in another order.
        elif sorted(a['says']) != sorted(b['says']): out.append(f'`{c}` says {" | ".join(x for x in a["says"] if x not in b["says"])[:300]!r}, not {" | ".join(x for x in b["says"] if x not in a["says"])[:300]!r}')
        # Later commands meet what the first one has left. cabal then lists components whose options have changed back and forth, though GHC has nothing to do.
        if a['builds'] != b['builds'] and a is ours['commands'][0]: out.append(f'`{c}` builds {", ".join(x for x in a["builds"] if x not in b["builds"]) or "less"}, not {", ".join(x for x in b["builds"] if x not in a["builds"]) or "less"}')
    out += [f'GHC compiled modules: {why}' for why in ours.get('by_ghc', [])]
    missing, more = [f for f in theirs['files'] if f not in ours['files']], [f for f in ours['files'] if f not in theirs['files']]
    if missing: out.append(f'{len(missing)} files are missing: ' + ', '.join(missing[:4]))
    if more: out.append(f'{len(more)} files are only there with fhc: ' + ', '.join(more[:4]))
    for p, b in theirs['programs'].items():
        a = ours['programs'].get(p)
        # fhc's programs load GHC's shared libraries. One without Haskell code can't say so itself.
        shared = a and (a['way'] == b['way'].removesuffix('_v') + '_dyn' or not a['way'] and not b['way'] and any(l.startswith('libHSrts') for l in a['loads']))
        if shared: a, b = ({k: v for k, v in x.items() if k not in ('way', 'loads')} for x in (a, b))
        if a and 'loads' in a: a, b = ({**x, 'loads': loaded(x)} for x in (a, b))
        # On Linux GHC also has a program without Haskell code load what only its runtime system needs.
        if a and 'loads' in a and not a['way']: b = {**b, 'loads': [l for l in b['loads'] if l in a['loads'] or not re.match(r'lib(gmp|m)\.so', l)]}
        if a and a != b: out.append(f'{p}: ' + ', '.join(f'{k} {a[k]!r}, not {b[k]!r}' for k in b if a[k] != b[k])[:400])
    return out


def file_of(folder, case): return f"{folder}/{re.sub(r'[^A-Za-z0-9]+', '-', case).strip('-')}.json"


def read_json(path):
    try:
        with open(path) as f: return json.load(f)
    except OSError: return None


def write_json(path, value):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(f'{path}.{os.getpid()}', 'w') as f: json.dump(value, f, indent=1, ensure_ascii=False); f.write('\n')
    os.replace(f'{path}.{os.getpid()}', path)


PAGE = ROOT + '/docs/packages.md'
BEGIN, END = '<!-- written by tests/packages/kinds.py --table --write -->', '<!-- end of kinds -->'


def table(write):
    """The latest results of all cases as a table, for docs/packages.md."""
    lines = ['| Case | Commands | The same as cabal and GHC | Who did it |', '|---|---|---|---|']
    for name, (_, commands) in CASES.items():
        r = read_json(file_of(RESULTS, name))
        if r is None: continue
        title = f'`{name[4:]}`' if name.startswith('way ') else name
        differs = '; '.join(r['differs']).replace('|', ' ')
        whole, rest = ('; '.join(x.removeprefix(REST) for x in r['left'] if x.startswith(REST) == part) for part in (False, True))
        who = '; '.join(w + x for w, x in (('by cabal: ', whole), ('fhc, and cabal the rest: ', rest)) if x) or 'fhc'
        same = 'yes' if not differs else 'no, on purpose: ' + MEANT[name] if name in MEANT else 'no: ' + differs[:400]
        lines.append(f'| {title} | {len(commands)} | {same} | {who} |')
    text = '\n'.join(lines) + '\n'
    if not write: print(text, end=''); return
    with open(PAGE) as f: page = f.read()
    with open(PAGE, 'w') as f: f.write(page[:page.index(BEGIN) + len(BEGIN)] + '\n' + text + page[page.index(END):])


def main():
    words, names, record, keep, jobs = sys.argv[1:], [], False, '', 2
    if words[:1] == ['--table']: table('--write' in words); return
    while words:
        w = words.pop(0)
        if w == '--record': record = True
        elif w == '--list': print('\n'.join(CASES)); return
        elif w == '--keep': keep = os.path.abspath(words.pop(0))
        elif w == '-j': jobs = int(words.pop(0))
        elif w.startswith('-') and w != '-': sys.exit(__doc__)
        else: names.append(w)
    chosen = [c for c in CASES if not names or any(n in c for n in names)]
    wrong = left = 0
    if not record: compile_helpers()
    with ThreadPoolExecutor(jobs) as pool:
        for name, result in zip(chosen, pool.map(lambda c: do_case(c, ['cabal'] if record else [FHC], keep), chosen)):
            got, reasons = result
            if record: write_json(file_of(RECORDED, name), got); print(f'{name}: ' + ', '.join(str(c['code']) for c in got['commands']), flush=True); continue
            known = read_json(file_of(RECORDED, name))
            if not known and OWN:
                known = do_case(name, ['cabal'], keep)[0]
                write_json(file_of(RECORDED, name), known)
            if not known: print(f'nobody has recorded {name}'); continue
            d = differences(got, known)
            write_json(file_of(RESULTS, name), {'case': name, 'differs': d, 'left': reasons})
            meant = d and name in MEANT
            wrong += bool(d) and not meant; left += bool(reasons)
            print(('meant   ' if meant else 'DIFFERS ' if d else 'ok      ') + name + (f' (left to cabal: {"; ".join(reasons)})' if reasons else ''), *('        ' + x for x in ([MEANT[name]] if meant else d)), sep='\n', flush=True)
    # A process that prepares something for the next build may have written after its case was over.
    for f in FOLDERS: shutil.rmtree(f, ignore_errors=True)
    if record: return
    print(f'{len(chosen) - wrong} of {len(chosen)} as they should be; fhc left {left} to cabal')
    sys.exit(bool(wrong))


if __name__ == '__main__': main()
