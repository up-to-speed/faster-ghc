#!/usr/bin/env python3
"""options.py: tries every option that `cabal build --help` lists, once with the original cabal and once with fhc. Both have to end in the same way, say the same and leave the same
files, and so has the program that they build: it prints what options can change.

options.py [OPTION..]         tries these (`--flags`), or all of them, and prints a line about each that fhc doesn't do like cabal
    --again                   asks the original cabal again, too: otherwise its answers from the last time count
    --table [--write]         prints a table of the latest results, or puts it into docs/packages.md
    -j N                      options at once (default: 2)

Needs GHC 9.8.4 and cabal 3.14.1.0 on PATH, and a C compiler. $FHC_PROGRAM names the fhc to test (default: out/fhc), $FHC_OPTIONS_RESULTS the folder for results (default: out/options)."""
import collections, hashlib, importlib.util, os, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('kinds', HERE + '/kinds.py')
kinds = importlib.util.module_from_spec(spec)
spec.loader.exec_module(kinds)
RESULTS = os.environ.get('FHC_OPTIONS_RESULTS') or kinds.ROOT + '/out/options'

FILES = {
    'cabal.project': 'packages: p\noptimization: False\n',
    'other.project': 'packages: p\noptimization: False\npackage p\n  flags: +extra\n',
    'p/p.cabal': '''cabal-version: 3.0
name: p
version: 1.0
flag extra
  default: False
  manual: True
common all
  build-depends: base
  default-language: Haskell2010
library
  import: all
  exposed-modules: P
  other-modules: Lexer, Paths_p, Size
  autogen-modules: Paths_p
  if flag(extra)
    cpp-options: -DEXTRA
executable p
  import: all
  main-is: Main.hs
  hs-source-dirs: app
  build-depends: p
test-suite t
  import: all
  type: exitcode-stdio-1.0
  main-is: Words.hs
  hs-source-dirs: app
benchmark b
  import: all
  type: exitcode-stdio-1.0
  main-is: Words.hs
  hs-source-dirs: app
''',
    'p/P.hs': '''{-# LANGUAGE CPP #-}
module P (about) where
import Lexer (told)
import Paths_p
import Size (size)
#if __has_include("told.h")
#include "told.h"
#else
#define HEADER 0
#endif
about :: IO [String]
about = do
  dirs <- sequence [getBinDir, getLibDir, getDynLibDir, getDataDir, getLibexecDir, getSysconfDir]
  pure (("alex:" ++ told) : unwords (["size " ++ show size, "header " ++ show (HEADER :: Int)] ++ more) : dirs)
more :: [String]
more = concat [
#ifdef EXTRA
  ["with the flag"],
#endif
#ifdef TOLD
  ["with -DTOLD"],
#endif
#ifdef __OPTIMIZE__
  ["optimized"],
#endif
  []]
''',
    'p/Lexer.x': '-- for alex, which is a script here\n',
    'p/Size.hsc': '#ifndef SIZE\n#define SIZE 1\n#endif\nmodule Size where\nsize :: Int\nsize = #{const SIZE}\n',
    'p/inc/told.h': '#define HEADER 7\n',
    'p/app/Main.hs': 'module Main (main) where\nimport P\nmain :: IO ()\nmain = about >>= mapM_ putStrLn\n',
    'p/app/Words.hs': 'module Main (main) where\nimport System.Environment\nmain :: IO ()\nmain = getArgs >>= putStrLn . ("told " ++) . show\n',
}
# Two stand-ins for alex: they make a module that says which of them it was and what it was told.
ALEX = '''#!/bin/sh
[ "$1" = --version ] && { echo "Alex version 3.5.1, (c) 2003 Chris Dornan and Simon Marlow"; exit; }
words=" from ${0%/*}"
while [ $# -gt 0 ]; do case "$1" in -o) out=$2; shift ;; -*) words="$words $1" ;; esac; shift; done
printf 'module Lexer where\\ntold :: String\\ntold = "%s"\\n' "$words" >"$out"
'''
WRAPPER = '#!/bin/sh\necho "wrapped: ${1##*/}"; exec "$@"\n'

# What options are given that need something. Those with `=` or a value of their own stand as they are; DIR is a folder of the test's own.
SAMPLES = {
    '--verbose': ['--verbose', '--verbose=0'], '-v': ['-v0', '-v1'], '--builddir': ['--builddir=elsewhere'], '-w': ['-w GHC'], '--with-compiler': ['--with-compiler=GHC'],
    '--with-hc-pkg': ['--with-hc-pkg=GHC-pkg'], **{f'--{d}': [f'--{d}=/told/{d}'] for d in 'prefix bindir libdir dynlibdir libexecdir datadir docdir htmldir haddockdir sysconfdir'.split()},
    **{f'--{d}': [f'--{d}=told/{d}'] for d in 'libsubdir libexecsubdir datasubdir'.split()}, '--program-prefix': ['--program-prefix=x-'], '--program-suffix': ['--program-suffix=-x'],
    '--profiling-detail': ['--profiling-detail=all-functions', '--profiling-detail=all-functions --enable-profiling'], '--library-profiling-detail': ['--library-profiling-detail=all-functions'],
    '-O': ['-O', '-O0', '-O2'], '--enable-optimization': ['--enable-optimization', '--enable-optimization=0', '--enable-optimization=2'],
    '--enable-debug-info': ['--enable-debug-info', '--enable-debug-info=0', '--enable-debug-info=1', '--enable-debug-info=3'], '--configure-option': ['--configure-option=--told'],
    '--package-db': ['--package-db=global', '--package-db=clear'], '-f': ['-f extra', '-fextra', '-f-extra'], '--flags': ['--flags=extra', '--flags -extra', '--flags=nonsense'],
    '--extra-include-dirs': ['--extra-include-dirs=inc', '--extra-include-dirs inc', '--extra-include-dirs=DIR/nowhere'], '--ipid': ['--ipid=told-id'], '--cid': ['--cid=told-id'],
    '--extra-lib-dirs': ['--extra-lib-dirs=/usr/lib'], '--extra-lib-dirs-static': ['--extra-lib-dirs-static=/usr/lib'], '--extra-framework-dirs': ['--extra-framework-dirs=/System/Library/Frameworks'],
    '--extra-prog-path': ['--extra-prog-path=DIR/other'], '--instantiate-with': ['--instantiate-with=Told=Prelude'], '--coverage-for': ['--coverage-for=told'],
    '--with-PROG': ['--with-alex=DIR/other/alex', '--with-alex=DIR/nowhere/alex', '--with-gcc=/usr/bin/cc', '--with-hsc2hs=DIR/nowhere/hsc2hs', '--with-strip=/usr/bin/strip'],
    '--PROG-option': ['--alex-option=--one two', '--ghc-option=-DTOLD', '--hsc2hs-option=--define=SIZE=2', '--gcc-option=-DSIZE=3'],
    '--PROG-options': ['--alex-options=--one --two', '--ghc-options=-DTOLD -Wall', '--ghc-options=-DTOLD -UTOLD', '--ghc-options=-nonsense', '--hsc2hs-options=--define=SIZE=2 --define=MORE',
                       '--gcc-options=-DSIZE=3', '--gcc-options=-DSIZE=(', '--ld-options=-Wl,-rpath,/told', '--ld-options=-Wl,-nonsense', '--haddock-options=--nonsense', '--strip-options=--nonsense'],
    '--cabal-lib-version': ['--cabal-lib-version=3.10.3.0'], '-c': ['-c p+extra', '-cp+extra'], '--constraint': ['--constraint=p +extra', '--constraint=base > 99'], '--preference': ['--preference=base >= 4'],
    '--solver': ['--solver=modular', '--solver=nonsense'], '--allow-older': ['--allow-older', '--allow-older=base'], '--allow-newer': ['--allow-newer', '--allow-newer=base'],
    '--write-ghc-environment-files': ['--write-ghc-environment-files=always', '--write-ghc-environment-files=never', '--write-ghc-environment-files=ghc8.4.4+'],
    '--doc-index-file': ['--doc-index-file=DIR/told.html'], '--max-backjumps': ['--max-backjumps=7', '--max-backjumps=nonsense'],
    '--reject-unconstrained-dependencies': ['--reject-unconstrained-dependencies=none', '--reject-unconstrained-dependencies=all'], '--index-state': ['--index-state=HEAD'], '--root-cmd': ['--root-cmd=true'],
    '--build-summary': ['--build-summary=DIR/told-$pkgid.log'], '--build-log': ['--build-log=DIR/told-$pkgid.log'], '--remote-build-reporting': ['--remote-build-reporting=none'],
    '-j': ['-j', '-j2'], '--jobs': ['--jobs', '--jobs=2', '--jobs=$ncpus', '--jobs=nonsense'], '--haddock-html-location': ['--haddock-html-location=http://localhost/$pkg'],
    '--haddock-css': ['--haddock-css=told.css'], '--haddock-hscolour-css': ['--haddock-hscolour-css=told.css'], '--haddock-contents-location': ['--haddock-contents-location=http://localhost'],
    '--haddock-base-url': ['--haddock-base-url=http://localhost'], '--haddock-resources-dir': ['--haddock-resources-dir=told'], '--haddock-output-dir': ['--haddock-output-dir=told'],
    '--test-log': ['--test-log=told-$test-suite-$result.log'], '--test-machine-log': ['--test-machine-log=told-$pkgid.log'],
    '--test-show-details': [f'--test-show-details={w}' for w in ('always', 'never', 'failures', 'streaming', 'direct', 'nonsense')], '--test-wrapper': ['--test-wrapper=DIR/other/wrapper --test-show-details=direct'],
    '--test-options': ['--test-options=--a=$test-suite "b c" --test-show-details=direct'], '--test-option': ['--test-option=b $pkgid c --test-show-details=direct'],
    '--benchmark-options': ['--benchmark-options=--a=$benchmark "b c"'], '--benchmark-option': ['--benchmark-option=b $pkgid c'], '--project-dir': ['--project-dir=.', '--project-dir=DIR/nowhere'],
    '--project-file': ['--project-file=other.project'], '-h': ['-h'], '-g': ['-g'], '-p': ['-p'],
}
# Samples where fhc does something else on purpose
MEANT = {'--disable-library-vanilla': 'cabal then links programs with a static library that it has not made; fhc makes none in any case',
         '--ghc-options=-nonsense': 'cabal notices while it configures that GHC has no such option, as its last line says; fhc notices when it compiles',
         '--gcc-options=-DSIZE=(': 'hsc2hs repeats the command that has failed, and fhc calls the C compiler with fewer options'}
DIFFERS = {'code': 'another exit code', 'says': 'another message', 'files': 'other files'}
ONLY_BUILT = ('--dry-run', '--only-download', '--only-configure', '--only-dependencies', '--dependencies-only', '--help', '-h', '--write-ghc-environment-files')


def options():
    """The options in cabal's help, with short names of their own. One that needs something has a sample above."""
    text = subprocess.run(['cabal', 'build', '--help'], capture_output=True, text=True).stdout
    found = collections.OrderedDict()
    for line in text.splitlines():
        entry = re.match(r' (-.*?)(  |$)', line)
        if not entry: continue
        for name, value in re.findall(r'(?:^|, | or )(-[a-zA-Z]\b|--[A-Za-z][\w-]*)(=?)', entry[1]):
            if value and name not in SAMPLES: sys.exit(f'options.py: {name} needs a sample')
            found.setdefault(name, SAMPLES.get(name) or [name])
    return found


def words_of(sample):
    """A sample as words: a space belongs to a word that has begun with `--NAME=` unless another option follows."""
    return re.findall(r'-(?:-[\w-]+=(?:(?! --?[a-z]+-).)*|\S*)|\S+', sample)


def command(sample):
    """The command that shows what an option does"""
    name = re.match(r'--?[\w-]+', sample)[0]
    if name.startswith('--test-'): return ['test', 'all']
    if name.startswith('--benchmark-'): return ['bench', 'all']
    if name in ONLY_BUILT: return ['build', 'all']
    return ['run', 'exe:p'] if re.match(r'-v|--verbose', name) else ['run', '-v0', 'exe:p']


class Place(kinds.Place):
    def __init__(self, name):
        super().__init__('options ' + name, [], '')
        for path, text in FILES.items():
            os.makedirs(os.path.dirname(f'{self.project}/{path}'), exist_ok=True)
            with open(f'{self.project}/{path}', 'w') as f: f.write(text)
        for path, text in {'usual/alex': ALEX, 'other/alex': ALEX, 'other/wrapper': WRAPPER}.items():
            os.makedirs(os.path.dirname(f'{self.folder}/{path}'), exist_ok=True)
            with open(f'{self.folder}/{path}', 'w') as f: f.write(text)
            os.chmod(f'{self.folder}/{path}', 0o755)
        self.environment['PATH'] = self.folder + '/usual:' + self.environment['PATH']


GHC = shutil.which('ghc') or 'ghc'
NOISE = re.compile(kinds.NOISE.pattern + r'|fhc: |rm: |Installing|\s+- |In order')


def tried(sample, program):
    """What a command with this option does: how it ends, what it says, and which files are there afterwards"""
    place = Place(sample)
    try:
        words = [w.replace('DIR/', place.folder + '/').replace('GHC', GHC) for w in (words_of(sample) if sample else [])]
        code, out, err = place.run([program, *command(sample or '-x'), *words])
        left = re.search(r'^fhc: leaving (?:this|the rest) to cabal: (.*?)\.?$', err + out, re.M)
        lines = [re.sub(r'^(fhc|cabal|p)(-3[.\d]*)?: ', '', l) for l in (out + '\n' + err).splitlines() if not NOISE.match(l)]
        if re.match(r'(-v|--verbose)', sample) or not code and 'Usage:' in out: lines = []
        return {'code': code, 'says': lines[-14:] if code else lines, 'files': kinds.files(place)['files'], 'left': left[1] if left else ''}
    finally:
        if program == kinds.FHC: place.run([program, 'clean'])
        shutil.rmtree(place.folder, ignore_errors=True)


def name_of(sample): return hashlib.sha256(repr((sample, sorted(FILES.items()), ALEX)).encode()).hexdigest()[:16] + '.json'


def compare(sample, again):
    """The two results of an option"""
    kept = f'{RESULTS}/cabal/{name_of(sample)}'
    theirs = None if again else kinds.read_json(kept)
    if theirs is None:
        theirs = tried(sample, shutil.which('cabal'))
        kinds.write_json(kept, theirs)
    ours = tried(sample, kinds.FHC)
    r = {'option': sample, 'left': ours['left'], 'differs': [k for k in ('code', 'says', 'files') if ours[k] != theirs[k]], 'ours': ours, 'theirs': theirs}
    kinds.write_json(f'{RESULTS}/{name_of(sample)}', r)
    return r


def line(r):
    out = [f'{r["option"]}:' + (f' left to cabal ({r["left"]})' if r['left'] else '')]
    for k in r['differs']:
        a, b = r['ours'][k], r['theirs'][k]
        if k == 'code': out.append(f'    ends with {a}, not with {b}'); continue
        out += [f'    {k}: only {who}: {x[:200]}' for who, one, other in (('fhc', a, b), ('cabal', b, a)) for x in [x for x in one if x not in other][:4]] or [f'    {k}: in another order']
    return '\n'.join(out)


BEGIN, END = '<!-- written by tests/packages/options.py --table --write -->', '<!-- end of options -->'


def table(write):
    """How many options fhc follows, which ones it leaves to cabal, and what differs"""
    did, left, wrong, meant = [], collections.defaultdict(list), [], []
    for name, samples in options().items():
        found = [r for r in (kinds.read_json(f'{RESULTS}/{name_of(s)}') for s in samples) if r]
        if not found: continue
        wrong += [r for r in found if r['differs'] and r['option'] not in MEANT]
        meant += [f'- `{r["option"]}`: {MEANT[r["option"]]}.' for r in found if r['differs'] and r['option'] in MEANT]
        if any(r['left'] for r in found): left[re.sub(r"fhc doesn't know the option .*", 'an option that fhc lacks', next(r['left'] for r in found if r['left']))].append(name)
        else: did.append(name)
    count = len(did) + sum(map(len, left.values()))
    lines = [f'**fhc builds with {len(did)} of the {count} options that `cabal build --help` lists**, and leaves the command to cabal if one of the others is given. The result is the same '
             + ('in each case.' if not wrong and not meant else f'but for {len(wrong) + len(meant)} of the samples, which are named below.'), '', '| Left to cabal | Why |', '|---|---|']
    lines += [f'| {", ".join(f"`{n}`" for n in names)} | {why} |' for why, names in sorted(left.items(), key=lambda x: -len(x[1]))]
    lines += ['', *(f'- `{r["option"]}`: ' + ', '.join(DIFFERS[k] for k in r['differs']) + '.' for r in wrong)] if wrong else []
    lines += ['', 'Different on purpose:', '', *meant] if meant else []
    text = '\n'.join(lines) + '\n'
    if not write: print(text, end=''); return
    with open(kinds.PAGE) as f: page = f.read()
    with open(kinds.PAGE, 'w') as f: f.write(page[:page.index(BEGIN) + len(BEGIN)] + '\n' + text + page[page.index(END):])


def main():
    words, wanted, again, jobs = sys.argv[1:], [], False, 2
    if words[:1] == ['--table']: table('--write' in words); return
    while words:
        w = words.pop(0)
        if w == '--again': again = True
        elif w == '-j': jobs = int(words.pop(0))
        elif w in ('--usage', '-?'): sys.exit(__doc__)
        else: wanted.append(w)
    known = options()
    samples = [s for name, list_ in known.items() for s in list_ if not wanted or name in wanted or re.match(r'--?[\w-]+', s)[0] in wanted]
    if not samples: sys.exit('options.py: `cabal build` has no such option')
    count = collections.Counter()
    kinds.compile_helpers()
    with ThreadPoolExecutor(jobs) as pool:
        for r in pool.map(lambda s: compare(s, again), samples):
            count['different on purpose' if r['differs'] and r['option'] in MEANT else 'different' if r['differs'] else 'left to cabal' if r['left'] else 'the same'] += 1
            if r['differs'] and r['option'] not in MEANT: print(line(r), flush=True)
    for f in kinds.FOLDERS: shutil.rmtree(f, ignore_errors=True)
    print(f'{len(samples)} samples: ' + ', '.join(f'{n} {what}' for what, n in count.items()))
    sys.exit(1 if count['different'] else 0)


if __name__ == '__main__': main()
