#!/usr/bin/env python3
"""suite.py [--desugar|--patterns] TOOL EXPORTER FILE..: compiles programs one at a time with GHC, such as those of its test suite, and compares what
we make of each module with what GHC makes. EXPORTER is out/stages. `@FILE` reads the names of the programs from a file. Programs that don't compile
are counted as refused, modules that need something we don't have as lacking. TOOL is

  fhc.exact.core.simpltool.main  for our Core passes, unique numbers included
  fhc.exact.core.dstool.main     for the desugarer with --desugar, or with --patterns for the desugarer with the pattern-match checker, unique
                                 numbers included, and for the places of the checker's warnings. FLAGS in the environment says which are on."""
import os, re, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

MODE = sys.argv.pop(1) if sys.argv[1:2] in (['--desugar'], ['--patterns']) else ''
DESUGAR = MODE != ''
PATTERNS = MODE == '--patterns'
STAGES = ('tc', 'iface', 'dsraw') if PATTERNS else ('tc', 'dsraw') if DESUGAR else ('dsraw', 'ds', 'simpl', 'tidy')
OPTIONS = {'': ['--uniques'], '--desugar': [], '--patterns': ['--uniques', '--warnings']}[MODE] + ['--show', '2']
CHECKS = ['incomplete-patterns', 'incomplete-uni-patterns', 'incomplete-record-updates', 'overlapping-patterns', 'redundant-bang-patterns']
WARNINGS = os.environ.get('FLAGS', ' '.join('-W' + x for x in CHECKS)).split() if PATTERNS else ['-w']


def run(command, **more):
    """Runs a program with the largest stack that macOS gives."""
    return subprocess.run(['bash', '-c', 'ulimit -s 65520; exec "$@"', '-'] + command, capture_output=True, text=True, errors='replace', **more)


def options(path):
    """What GHC's test suite says for all programs of a folder (`all.T`)."""
    return ['-XTemplateHaskell'] if '/tests/th/' in path else []


def interfaces(tmp):
    """With --patterns: where our tool finds the interface files of other modules, those of the program's own among them."""
    if not PATTERNS: return []
    with open(tmp + '/homes', 'w') as f:
        for d, _, names in os.walk(tmp + '/o'): f.writelines(d + '/' + n + '\n' for n in names if n.endswith(('.hi', '.hi-boot')))
    return ['--files', 'out/hi/builtin.things', 'out/hi/index.txt', tmp + '/homes']


def warned(text, where):
    """The places in GHC's messages or in our tool's that the checker warns about, with the flags."""
    found = re.findall(where, text, re.M)
    return sorted('%s:%s: %s' % (line, col, flag) for line, col, flag in found if flag in CHECKS)


def compare(tool, exporter, path):
    """How it went with one program, and what to say about it: the number of modules, or the differences."""
    path = os.path.abspath(path)
    with tempfile.TemporaryDirectory() as tmp:
        try:
            ghc = run([exporter, '--stage', ','.join(STAGES), '--dump', tmp + '/dump', '-O0', '-v0'] + WARNINGS + ['-no-link', '-outputdir', tmp + '/o', '-i' + os.path.dirname(path)] + options(path) + ['--make', path,
                 '+RTS', '-M3g', '-RTS'], timeout=90, cwd=os.path.dirname(path), env=dict(os.environ, WARM='1') if PATTERNS else None)
            there = set(os.listdir(tmp + '/dump')) if os.path.isdir(tmp + '/dump') else set()
            modules = [f[:f.rindex('.')] for f in sorted(there) if f.endswith('.' + STAGES[0])]
            modules = [m for m in modules if not m.endswith('.hi-boot') and '%s.%s' % (m, STAGES[-1]) in there]
            if not modules: return 'refused', ''
            r = run([tool] + OPTIONS + interfaces(tmp) + ['%s/dump/%s.%s' % (tmp, m, s) for m in modules for s in STAGES], timeout=300)
        except subprocess.TimeoutExpired: return 'late', ''
        said = [l for l in r.stdout.split('\n') if l.startswith('== ')]
        if PATTERNS:
            theirs = warned(ghc.stderr, r'^\S+\.l?hs:(\d+):(\d+): (?:warning|error): \[GHC-\d+\] \[-W(?:error=)?([\w-]+)')
            ours = warned(r.stdout, r'^\S+:(\d+):(\d+): ([\w-]+)$')
            if ours != theirs:
                return 'different', 'GHC warns at %s\nwe warn at %s\n%s' % (', '.join(theirs), ', '.join(ours), '\n'.join(said)[:2000])
        if r.returncode == 0: return 'same', str(len(modules))
        if said and all('not ported' in l for l in said): return 'lacking', '\n'.join(l[l.rindex('/') + 1:] for l in said) if DESUGAR else ''
        return 'different', (r.stdout + r.stderr).replace(tmp + '/dump/', '')[:3000]


def main():
    tool, exporter, files = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]), []
    for a in sys.argv[3:]: files += open(a[1:]).read().split() if a[0] == '@' else [a]
    count, modules = {}, 0
    with ThreadPoolExecutor(int(os.environ.get('J', '3'))) as pool:
        for path, (how, text) in zip(files, pool.map(lambda f: compare(tool, exporter, f), files)):
            count[how] = count.get(how, 0) + 1
            if how == 'same': modules += int(text)
            elif how in ('different', 'late') or text: print('%s: %s\n%s' % (path, how, text), flush=True)
    print('programs: %s; %d modules are GHC\'s' % (', '.join('%d %s' % (n, how) for how, n in sorted(count.items())), modules))
    sys.exit(1 if 'different' in count or 'late' in count else 0)


main()
