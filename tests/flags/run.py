#!/usr/bin/env python3
"""What each option of GHC 9.8.4 does, and whether ours does the same.

run.py [-j N] [--part K/N] [OPTION..]    tests all options of `ghc --show-options`, or those (names, or beginnings of names with a final `*`)
run.py --listed                          tests those that options.txt names
run.py --search [OPTION..]               looks for a module on which an option makes a difference for GHC
run.py --page                            writes docs/flags.md from what the last tests found

GHC=PROGRAM   the real GHC 9.8.4; without it the first `ghc` in the search path
OURS=PROGRAM  a program that takes GHC's command line; without it bin/tools/ghc

Each option is tested on a small module on which it matters, on the command line and in an OPTIONS_GHC pragma. Both compilers get the same command in a folder of its own. What they
print, their exit codes and all files that they write have to be the same. extensions.txt and warnings.txt have a module for each extension and each warning, samples.txt those for
the rest, and options.txt says which one an option needs, with which value and which other options. `-fno-this` is tested behind `-fthis`, and the other way round.

GHC's answers are kept in out/flags/ghc, ours in out/flags/ours, as long as nothing changes that they depend on, so a run that was stopped goes on where it was."""
import concurrent.futures, copy, functools, hashlib, importlib.util, json, os, re, shutil, subprocess, sys, tempfile, threading

sys.dont_write_bytecode = True

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = ROOT + '/out/flags'
GHC = os.path.realpath(os.environ.get('GHC') or shutil.which('ghc') or 'ghc')
OURS = os.path.realpath(os.environ.get('OURS') or ROOT + '/bin/tools/ghc')
LEFT = re.compile(r'(?:^|\n)ghc: the real GHC (?:does this|compiles [\w.]+): (.*)')


# ---- Samples ----

class Sample:
    """Files of which the last one is compiled and the others come first, and the options that they need."""

    def __init__(self, names, options):
        self.names, self.files = names, []
        self.options, self.mode = [o for o in options if o != '--make'], '--make' if '--make' in options else '-c'

    def main(self): return self.files[-1][0]


def samples(name):
    """The samples of a file: `== NAMES : OPTIONS` begins one, `-- File NAME` a file in it, `-- Take PATH` takes a file from elsewhere in the tests."""
    found = []
    for line in open(HERE + '/' + name):
        if line.startswith('== '):
            names, _, options = line[3:].partition(' : ')
            found.append(Sample(names.split(), options.split()))
        elif not found: continue
        elif line.startswith('-- File '): found[-1].files.append([line[8:].strip(), ''])
        elif line.startswith('-- Take '):
            path = os.path.normpath(HERE + '/' + line[8:].strip())
            found[-1].files.append([os.path.basename(path), open(path).read()])
        else:
            if not found[-1].files:
                if not line.strip(): continue
                found[-1].files.append(['M.hs', ''])
            found[-1].files[-1][1] += line
    for s in found:
        for f in s.files: f[1] = f[1].rstrip('\n') + '\n'
    return {n: s for s in found for n in s.names}


SAMPLES, EXTENSIONS, WARNINGS = samples('samples.txt'), samples('extensions.txt'), samples('warnings.txt')


# ---- Cases ----

class Case:
    """An option and where it is tested. `before` are options of both runs, the one with the option and the one without it. Those of the sample are among them."""

    def __init__(self, name, words, sample, before, mode='-c', pragma=False, first=[]):
        self.name, self.words, self.sample, self.before, self.mode, self.pragma = name, words, sample, first + sample.options + before, mode, pragma

    def key(self): return ' '.join([self.name, 'in a pragma of' if self.pragma else 'on the command line for', self.sample.names[0], self.mode, *self.before, '|', *self.words])

    def from_nothing(self):
        """Whether the compiler finds nothing but sources"""
        return self.mode in ('--make', '-M') or self.words[0] in ('--make', '-M')

    def first(self):
        """The options with which the module has been compiled before. None if it hasn't"""
        return self.mode.split()[1:] if self.mode.startswith('again') else None

    def line(self, with_option):
        """The command"""
        words = self.words if with_option and not self.pragma else []
        if self.first() is not None: return ['-c', self.sample.main()] + self.before + words
        if self.mode == '-': return words
        if self.mode == 'alone': return words + [self.sample.main()] + self.before
        return [self.mode, self.sample.main()] + self.before + words


@functools.cache
def shown_options():
    """`ghc --show-options`"""
    path = OUT + '/options'
    if not os.path.exists(path):
        os.makedirs(OUT, exist_ok=True)
        text = subprocess.run([GHC, '--show-options'], capture_output=True, text=True, check=True).stdout
        open(path, 'w').write(text)
    return open(path).read().split()


def listed():
    """options.txt: a line has the words of an option, and after ` | ` its sample, the options before it, and the mode. Several options can share a line, and several lines can be about
    the same option. What belongs to which option of `ghc --show-options`: the longest one that the first word begins with."""
    shown, found = set(shown_options()), {}
    for line in open(HERE + '/options.txt'):
        line = line.strip()
        if not line or line.startswith('#'): continue
        options, *rest = [x.strip() for x in re.split(r'(?<=\s)\|(?=\s|$)', line)]
        sample, before, mode = (rest + ['', '', ''])[:3]
        for words in options.split(', '):
            words = [w if w != "''" else '' for w in words.split()]
            name = next((words[0][:n] for n in range(len(words[0]), 0, -1) if words[0][:n] in shown), None)
            if not name: sys.exit('options.txt: GHC has no option %s' % words[0])
            found.setdefault(name, []).append((words, sample or 'Plain', before.split(), mode or '-c'))
    return found


WARNING_FORMS = [('-Wno-error=', ['-Werror=%s'], []), ('-Werror=', [], []), ('-Wwarn=', ['-Werror=%s'], []), ('-Wno-', ['-W%s'], []), ('-fno-warn-', ['-W%s'], []), ('-fwarn-', [], []), ('-W', [], [])]


def sample_called(name): return SAMPLES.get(name) or EXTENSIONS.get(name) or WARNINGS[name]


def opposites(option):
    """What the option takes back, or what takes it back"""
    for on, off in (('-f', '-fno-'), ('-d', '-dno-'), ('-', '-no-')):
        if option.startswith(off): return [on + option[len(off):]]
    return [off + option[len(on):] for on, off in (('-f', '-fno-'), ('-d', '-dno-'), ('-', '-no-')) if option.startswith(on)]


def cases_of(option, table):
    """The cases for one line of `ghc --show-options`"""
    # Some names have an American twin.
    name = option if option in table else option.replace('ization', 'isation').replace('specialize', 'specialise')
    if name in table: return [Case(option, [w[0].replace(name, option, 1)] + w[1:], sample_called(s), b, m) for w, s, b, m in table[name]]
    if option.startswith('-X'):
        on = option[2:] not in EXTENSIONS and option.startswith('-XNo')
        name = option[4:] if on else option[2:]
        sample = EXTENSIONS.get(name)
        if sample: return [Case(option, [option], sample, ['-XHaskell2010', ('-X' if on else '-XNo') + name] if name not in ONE_WAY else [LANGUAGES.get(name, '-XHaskell2010')])]
    for prefix, before, after in WARNING_FORMS:
        if option.startswith(prefix) and option[len(prefix):] in WARNINGS:
            name = option[len(prefix):]
            return [Case(option, [option], WARNINGS[name], [b % name for b in before], WARNINGS[name].mode, first=['-w'])]
    old = re.fullmatch('-f(no-)?(.*)', option)
    if old and old[2] in OLD_NAMES:
        name = OLD_NAMES[old[2]]
        return [Case(option, [option], EXTENSIONS[name], ['-XHaskell2010', ('-X' if old[1] else '-XNo') + name])]
    if old and old[2] == 'glasgow-exts': return [Case(option, [option], EXTENSIONS['MagicHash'], ['-XHaskell98'] + (['-fglasgow-exts'] if old[1] else []))]
    for other in opposites(name):
        if other in table: return [Case(option, [option], sample_called(s), b + w, m) for w, s, b, m in table[other]]
    return [Case(option, [option], SAMPLES['Plain'], [o for o in opposites(name) if o in shown_options()])]


# Extensions that can't be turned off
ONE_WAY = ['Haskell98', 'Haskell2010', 'GHC2021', 'Unsafe', 'Trustworthy', 'Safe']
LANGUAGES = {'Haskell98': '-XGHC2021', 'Haskell2010': '-XHaskell98', 'GHC2021': '-XHaskell98'}

# What options for extensions were called before there was `-X`
OLD_NAMES = {
    'th': 'TemplateHaskell', 'fi': 'ForeignFunctionInterface', 'ffi': 'ForeignFunctionInterface', 'arrows': 'Arrows', 'implicit-prelude': 'ImplicitPrelude', 'bang-patterns': 'BangPatterns',
    'monomorphism-restriction': 'MonomorphismRestriction', 'extended-default-rules': 'ExtendedDefaultRules', 'implicit-params': 'ImplicitParams',
    'scoped-type-variables': 'ScopedTypeVariables', 'allow-overlapping-instances': 'OverlappingInstances', 'allow-undecidable-instances': 'UndecidableInstances',
    'allow-incoherent-instances': 'IncoherentInstances',
}


def all_cases(only_listed=False):
    table = listed()
    found = []
    for o in shown_options():
        if only_listed and o not in table: continue
        for c in cases_of(o, table):
            found.append(c)
            # Modes and what only the command line can say aren't for a file.
            if (c.mode in ('-c', '--make') or c.first() is not None) and c.sample.main().endswith(('.hs', '.lhs')):
                found.append(copy.copy(c))
                found[-1].pragma = True
    return found


# ---- Running both compilers ----

def digest(*parts):
    h = hashlib.sha256()
    for p in parts:
        b = p if isinstance(p, bytes) else str(p).encode()
        h.update(b'%d:' % len(b) + b)
    return h.hexdigest()[:24]


def files_in(folder):
    found = {}
    for d, _, names in os.walk(folder):
        for n in names:
            p = os.path.join(d, n)
            found[os.path.relpath(p, folder)] = open(p, 'rb').read() if not os.path.islink(p) else b'link'
    return found


HOME = OUT + '/home'


def environment(ours):
    env = {'HOME': HOME, 'LC_ALL': 'en_US.UTF-8' if sys.platform == 'darwin' else 'C.UTF-8', 'PATH': os.path.dirname(GHC) + ':/usr/bin:/bin:/usr/sbin:/sbin', 'TMPDIR': os.environ.get('TMPDIR', '/tmp')}
    if ours: env.update(FHC_GHC=GHC, FHC_GHC_ONLY='1', FHC_GHC_WHY='1', FHC_CACHE=OUT + '/cache')
    return env


def start(program, words, folder):
    """Runs a program with the largest stack that macOS gives."""
    try:
        r = subprocess.run(['bash', '-c', 'ulimit -s 65520; exec "$@"', '-', program] + words, cwd=folder, env=environment(program == OURS), capture_output=True, stdin=subprocess.DEVNULL, timeout=120)
        return r.returncode, r.stdout.decode(errors='replace'), r.stderr.decode(errors='replace')
    except subprocess.TimeoutExpired: return -1, '', 'it took more than two minutes'


locks, guard = {}, threading.Lock()


def lock_of(key):
    with guard: return locks.setdefault(key, threading.Lock())


def prepared(sample, before, bare):
    """A folder with the sample's files, in which GHC has compiled all but the last one, if it isn't `bare`"""
    folder = OUT + '/ready/' + digest(GHC, sample.files, [] if bare else before, *(['bare'] if bare else []))
    with lock_of(folder):
        if os.path.exists(folder + '/.ready'): return folder
        shutil.rmtree(folder, ignore_errors=True)
        os.makedirs(folder)
        for name, text in sample.files:
            os.makedirs(os.path.dirname(os.path.join(folder, name)), exist_ok=True)
            open(os.path.join(folder, name), 'w').write(text)
            if text.startswith('#!'): os.chmod(os.path.join(folder, name), 0o755)
        for name, _ in sample.files[:-1]:
            if bare or not name.endswith(('.hs', '.lhs')): continue
            # Warnings about them would only be in the way.
            code, out, err = start(GHC, ['-c', name] + [o for o in before if not o.startswith(('-W', '-w', '-fwarn', '-fno-warn'))], folder)
            if code: sys.exit('%s of the sample %s: %s%s' % (name, sample.names, out, err))
        open(folder + '/.ready', 'w').close()
    return folder


def answer(program, case, with_option=True):
    """What a program does with a case: its exit code, what it prints and the files that it makes, by their digests"""
    ours = program == OURS
    stamp = [os.stat(program).st_mtime_ns, os.stat(program).st_size, os.stat(REAL_PROGRAM).st_mtime_ns] if ours else [program]
    words = case.words if with_option else []
    several = len(case.sample.files) > 1 and case.from_nothing()
    to_files = '-ddump-to-file' in case.before + words
    key = digest(*stamp, case.sample.files, case.before, words, case.mode, case.pragma and with_option, *(['several'] if several else []), *(['times'] if to_files else []))
    path = OUT + ('/ours/' if ours else '/ghc/') + key
    if os.path.exists(path): return without_places(json.load(open(path)))
    ready = prepared(case.sample, case.before, case.from_nothing())
    folder = tempfile.mkdtemp(prefix='flags-')
    try:
        place = folder + '/w'
        shutil.copytree(ready, place, symlinks=True)
        os.remove(place + '/.ready')
        main = case.sample.main()
        if case.pragma and with_option:
            text = open(place + '/' + main).read()
            open(place + '/' + main, 'w').write('{-# OPTIONS_GHC %s #-}\n%s' % (' '.join(words), text))
        if case.first() is not None:
            # What ours leaves to GHC, GHC does.
            _, _, err = start(program, ['-c', main] + case.first(), place)
            if LEFT.search(err): start(GHC, ['-c', main] + case.first(), place)
        old = files_in(place)
        code, out, err = start(program, case.line(with_option), place)
        new = files_in(place)
        if to_files: new = {n: TIME.sub(b'(a time)', b) if '.dump-' in n else b for n, b in new.items()}
        found = {'exit': code, 'out': out.replace(folder, '/W'), 'err': err.replace(folder, '/W'), 'files': {n: digest(b) + ' %d' % len(b) for n, b in sorted(new.items()) if old.get(n) != b}, 'gone': sorted(n for n in old if n not in new)}
        if several: found['loose'] = {n: digest(loose(n, new[n], {})) for n in found['files'] if n in CODE}
    finally: shutil.rmtree(folder, ignore_errors=True)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    temp = path + '.%d' % threading.get_ident()
    json.dump(found, open(temp, 'w'))
    os.replace(temp, path)
    return without_places(found)


def without_places(found):
    """GHC's folder for temporary files has another name each time, and a program after `-pgmF` can show it. Times differ, too."""
    found['err'] = re.sub(r'/[^\s:]*/ghc\d+_\d+/', '@TMP@/', found['err'])
    # `-Rghc-timing` tells how long it took.
    found['err'] = re.sub(r'<<ghc: .* :ghc>>', lambda m: re.sub(r'\d[\d.]*', 'N', m[0]), found['err'])
    return found


# When a dump was written
TIME = re.compile(rb'(?m)^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d(\.\d+)? UTC$')

# How tests/ghc compares objects of several modules: `ghc --make` goes on counting its local labels from one module to the next, ours counts as `ghc -c` does.
files = importlib.util.spec_from_file_location('files', ROOT + '/tests/ghc/files.py').loader.load_module()
CODE, loose = files.NAMES, files.loose


# bin/tools/ghc is a script that starts the program in out.
REAL_PROGRAM = OURS.removesuffix('/bin/tools/ghc') + '/out/fhc' if OURS.endswith('/bin/tools/ghc') else OURS


def differences(a, b):
    """What of two answers differs"""
    found = []
    if a['exit'] != b['exit']: found.append('exit code')
    if a['out'] != b['out'] or a['err'] != b['err']: found.append('words')
    names = [n for n in sorted(set(a['files']) | set(b['files'])) if a['files'].get(n) != b['files'].get(n) and not a.get('loose', {}).get(n, 1) == b.get('loose', {}).get(n, 2)]
    # Which kinds of files. A module's name says nothing.
    found += sorted({('no ' if n not in b['files'] else 'a new ' if n not in a['files'] else '') + (os.path.splitext(n)[1] or n) for n in names})
    if a['gone'] != b['gone']: found.append('files that are gone')
    return found


def judge(case):
    """What the option does for GHC, and what ours does"""
    real, ours = answer(GHC, case), answer(OURS, case)
    plain = answer(GHC, case, False) if case.mode not in ('-', 'alone') else {'exit': 0, 'out': '', 'err': '', 'files': {}, 'gone': []}
    # A pragma changes the source, so more is different than the option changes.
    effect = [] if case.pragma else differences(plain, real)
    left = LEFT.search(ours['err'])
    if left:
        why = left[1]
        what = 'refused' if real['exit'] and not plain['exit'] or REFUSED.search(real['err']) else 'left'
        return {'what': what, 'effect': effect, 'why': why}
    if "panic! (the 'impossible' happened)" in real['err'] and ours['exit'] == real['exit']: return {'what': 'refused', 'effect': effect, 'why': 'GHC itself stops with a panic'}
    wrong = differences(real, ours)
    return {'what': 'different' if wrong else 'same', 'effect': effect, 'why': ', '.join(wrong)}


REFUSED = re.compile(r'unrecognised flag|unknown flag|ghc(-9\.8\.4)?: on the commandline|Usage: For basic information')


def chosen(cases, wanted):
    if not wanted: return cases
    return [c for c in cases if any(c.name == w or w.endswith('*') and c.name.startswith(w[:-1]) for w in wanted)]


def show(case, result):
    where = 'pragma' if case.pragma else 'line'
    print('%-10s %-6s %s%s%s' % (result['what'], where, ' '.join(case.words), '   changes ' + ', '.join(result['effect']) if result['effect'] else '', '   | ' + result['why'] if result['why'] else ''), flush=True)


def details(case):
    """Prints both answers"""
    real, ours = answer(GHC, case), answer(OURS, case)
    for name, a in (('GHC', real), ('ours', ours)):
        print('---- %s: exit code %d\n%s%s' % (name, a['exit'], a['out'], a['err']) + ''.join('%s %s\n' % x for x in a['files'].items()))


def main():
    args = sys.argv[1:]
    if not os.path.isfile(GHC) or subprocess.run([GHC, '--numeric-version'], capture_output=True, text=True).stdout.strip() != '9.8.4': sys.exit('this needs GHC 9.8.4: put it on PATH, or its file name in GHC')
    jobs, part, detailed, search, quiet, some = 4, (1, 1), False, False, False, False
    while args and args[0] in ('-j', '--part', '--show', '--search', '--page', '--quiet', '--listed'):
        o = args.pop(0)
        if o == '-j': jobs = int(args.pop(0))
        elif o == '--part': part = tuple(int(x) for x in args.pop(0).split('/'))
        elif o == '--show': detailed = True
        elif o == '--search': search = True
        elif o == '--quiet': quiet = True
        elif o == '--listed': some = True
        else: return page()
    os.makedirs(HOME, exist_ok=True)
    if search: return look_for(args, jobs)
    cases = chosen(all_cases(some), args)
    cases = [c for i, c in enumerate(cases) if i % part[1] == part[0] - 1]
    results, count = load_results(), {}
    with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
        for case, result in zip(cases, pool.map(judge, cases)):
            results[case.key()] = dict(result, name=case.name, words=case.words, pragma=case.pragma, before=case.before, sample=case.sample.names[0], mode=case.mode)
            count[result['what']] = count.get(result['what'], 0) + 1
            if not quiet or result['what'] == 'different': show(case, result)
            if detailed: details(case)
    json.dump(results, open(OUT + '/results.json', 'w'), indent=0, sort_keys=True)
    print(', '.join('%d %s' % (n, w) for w, n in sorted(count.items())))
    sys.exit(1 if count.get('different') else 0)


def load_results():
    try: return json.load(open(OUT + '/results.json'))
    except (OSError, ValueError): return {}


def look_for(wanted, jobs):
    """For each option: on which samples and at which level it changes what GHC does"""
    table = listed()
    options = [o for o in shown_options() if any(o == w or w.endswith('*') and o.startswith(w[:-1]) for w in wanted)] if wanted else shown_options()
    tries = [(o, words, s, level) for o in options for words in ([l[0] for l in table[o]] if o in table else [[o]]) for s in dict.fromkeys(SAMPLES.values()) for level in ('-O0', '-O2')]

    def one(t):
        o, words, s, level = t
        c = Case(o, words, s, [level], s.mode)
        return differences(answer(GHC, c, False), answer(GHC, c))
    found = {}
    with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
        for (o, words, s, level), effect in zip(tries, pool.map(one, tries)):
            places = found.setdefault(' '.join(words), {})
            if effect: places.setdefault(', '.join(effect), []).append('%s %s' % (s.names[0], level))
    for words, places in found.items():
        print(words + ('' if places else ': nothing'))
        for effect, l in places.items(): print('    %s: %s%s' % (effect, ', '.join(l[:6]), ' and %d others' % (len(l) - 6) if len(l) > 6 else ''))


def page(): os.execv(sys.executable, [sys.executable, '-I', HERE + '/page.py'])


if __name__ == '__main__': main()
