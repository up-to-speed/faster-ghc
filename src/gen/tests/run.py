#!/usr/bin/env python3
"""Compiles the .stg programs in this directory, links them with GHC's libraries and runs them.

usage: run.py [--tool out/gentool] [--ghc ghc] [--quick] [--far] [--static] [--keep DIR] [PROGRAM.stg ...]

A program says what it should do in comments at its top:
    -- expect: a line of output                 (one per line; compared exactly)
    -- exit: 1                                  (default 0)
    -- stderr: some text                        (has to occur in standard error)
    -- needs: containers                        (packages besides base)
    -- link: helper.c                           (C code in this directory)
    -- args: +RTS -K1m                          (always passed)

Every program runs with the ordinary runtime system, with a tiny nursery so that the garbage
collector runs all the time, with the compacting collector, and with the debugging runtime system,
which checks the heap and the stack at every collection. --quick runs only the first. Programs use
GHC's dynamic libraries, as fhc's do; --static has GHC link them with its archives instead.
"""
import argparse, concurrent.futures, glob, os, re, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))

VARIANTS = [
    ('plain', '', []),
    ('small', '', ['-A64k']),
    ('compact', '', ['-A64k', '-c']),
    ('sanity', '_debug', ['-A64k', '-DS']),
    ('threaded', '_thr', ['-A64k', '-N4']),
    ('threaded sanity', '_thr_debug', ['-A64k', '-N4', '-DS']),
]

class Linker:
    def __init__(self, ghc, work, static=False):
        self.ghc, self.static = ghc, static
        self.libdir = subprocess.run([ghc, '--print-libdir'], capture_output=True, text=True, check=True).stdout.strip()
        self.libs = glob.glob(self.libdir + '/../lib/*-osx-ghc-*')[0]
        self.sdk = subprocess.run(['xcrun', '--show-sdk-path'], capture_output=True, text=True, check=True).stdout.strip()
        self.work = work
        self.include = glob.glob(self.libs + '/rts-*/include')[0]
        self.main = self.compile_c(os.path.join(ROOT, 'rts/main.c'))

    def compile_c(self, path):
        out = os.path.join(self.work, os.path.basename(path) + '.o')
        subprocess.run(['clang', '-O1', '-c', '-mmacosx-version-min=14.0', '-I' + self.include, path, '-o', out], check=True)
        return out

    def library(self, name):
        for f in glob.glob(self.libs + '/libHS' + name + '-[0-9]*-ghc*.dylib'):
            return '-l' + os.path.basename(f)[3:-6]
        raise SystemExit('no library for ' + name)

    def rts(self, way):
        for f in glob.glob(self.libs + '/libHSrts-*-ghc*.dylib'):
            if re.search(r'libHSrts-[\d.]+(_\w+)?-ghc', f).group(1) == (way or None): return '-l' + os.path.basename(f)[3:-6]
        raise SystemExit('no runtime system for ' + way)

    def link(self, objects, out, way, packages):
        cmd = ['/usr/bin/ld', '-arch', 'arm64', '-platform_version', 'macos', '14.0', '14.0', '-syslibroot', self.sdk,
               '-o', out, *objects, '-L' + self.libs, *[self.library(p) for p in packages], self.rts(way), '-lSystem', '-rpath', self.libs]
        if self.static:
            ways = {'debug': '-debug', 'thr': '-threaded'}
            cmd = [self.ghc, '-v0', '-static', '-no-hs-main', '-o', out, *objects, *[ways[w] for w in way.split('_') if w]]
            for p in packages: cmd += ['-package', p]
        r = subprocess.run(cmd, capture_output=True, text=True)
        return r.stderr if r.returncode else None

def directives(path):
    d = {'expect': [], 'exit': 0, 'stderr': [], 'needs': [], 'link': [], 'args': []}
    for line in open(path):
        if not line.startswith('--'): break
        key, colon, value = line[2:].strip().partition(':')
        value = value[1:] if value.startswith(' ') else value
        value = value.rstrip('\n')
        if not colon: continue
        if key == 'expect': d['expect'].append(value)
        elif key == 'stderr': d['stderr'].append(value)
        elif key == 'exit': d['exit'] = int(value)
        elif key in ('needs', 'link', 'args'): d[key] += value.split()
    return d

def run_one(path, linker, tool, far, variants, work):
    name = os.path.splitext(os.path.basename(path))[0]
    d = directives(path)
    obj = os.path.join(work, name + '.o')
    r = subprocess.run([tool, path, obj] + (['--far'] if far else []), capture_output=True, text=True)
    if r.returncode: return name, ['compile: ' + (r.stdout + r.stderr).strip()[:2000]]
    objects = [linker.main, obj] + [linker.compile_c(os.path.join(HERE, c)) for c in d['link']]
    failures = []
    linked = {}
    for label, way, flags in variants:
        if way not in linked:
            exe = os.path.join(work, name + way)
            error = linker.link(objects, exe, way, ['base', 'ghc-prim', 'ghc-bignum'] + d['needs'])
            if error: return name, ['link: ' + error[:2000]]
            linked[way] = exe
        cmd = [linked[way]] + d['args'] + (['+RTS'] + flags + ['-RTS'] if flags else [])
        try: r = subprocess.run(cmd, capture_output=True, timeout=120)
        except subprocess.TimeoutExpired:
            failures.append(label + ': timed out')
            continue
        want = ''.join(l + '\n' for l in d['expect']).encode()
        why = []
        if r.returncode != d['exit']: why.append('exit code %d, not %d' % (r.returncode, d['exit']))
        if r.stdout != want: why.append('printed %r, not %r' % (r.stdout[:600], want[:600]))
        for s in d['stderr']:
            if s.encode() not in r.stderr: why.append('no %r in standard error' % s)
        if why: failures.append(label + ': ' + '; '.join(why) + '\n    stderr: ' + r.stderr.decode(errors='replace')[:1500])
    return name, failures

def main():
    p = argparse.ArgumentParser()
    p.add_argument('--tool', default=os.path.join(ROOT, 'out/gentool'))
    p.add_argument('--ghc', default=os.environ.get('GHC', 'ghc'))
    p.add_argument('--quick', action='store_true')
    p.add_argument('--far', action='store_true', help='use the code for very large functions')
    p.add_argument('--static', action='store_true', help='link with archives')
    p.add_argument('--keep')
    p.add_argument('programs', nargs='*')
    a = p.parse_args()
    programs = a.programs or sorted(glob.glob(HERE + '/*.stg'))
    work = a.keep or tempfile.mkdtemp(prefix='fhc-gen-tests.')
    os.makedirs(work, exist_ok=True)
    failed = 0
    try:
        linker = Linker(a.ghc, work, a.static)
        variants = VARIANTS[:1] if a.quick else VARIANTS
        with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
            for name, failures in pool.map(lambda x: run_one(x, linker, a.tool, a.far, variants, work), programs):
                if failures:
                    failed += 1
                    print('FAIL ' + name)
                    for f in failures: print('  ' + f)
                elif len(programs) <= 40: print('ok   ' + name)
    finally:
        if not a.keep: shutil.rmtree(work)
    print('%d of %d programs pass' % (len(programs) - failed, len(programs)))
    sys.exit(failed > 0)

if __name__ == '__main__': main()
