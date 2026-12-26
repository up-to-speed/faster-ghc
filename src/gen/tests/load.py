#!/usr/bin/env python3
"""Runs the test programs inside a process that GHC built, as Template Haskell does: once loaded as
object files by the runtime system's linker, and once as a dynamic library.

usage: load.py [--tool out/gentool] [--ghc ghc] [--keep DIR] [PROGRAM.stg ...]
"""
import argparse, concurrent.futures, glob, os, shutil, subprocess, sys, tempfile
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run

ROUNDS = 3

def dylib(linker, objects, out, packages):
    cmd = ['/usr/bin/ld', '-dylib', '-arch', 'arm64', '-platform_version', 'macos', '14.0', '14.0', '-syslibroot', linker.sdk,
           '-install_name', out, '-o', out, *objects, '-L' + linker.libs, *[linker.library(p) for p in packages],
           # The runtime system is whichever one the process has.
           '-undefined', 'dynamic_lookup', '-lSystem', '-rpath', linker.libs]
    return subprocess.run(cmd, capture_output=True, text=True)

def check(path, linker, tool, work, hosts):
    name = os.path.splitext(os.path.basename(path))[0]
    d = run.directives(path)
    obj = os.path.join(work, name + '.o')
    r = subprocess.run([tool, path, obj], capture_output=True, text=True)
    if r.returncode: return name, ['compile: ' + (r.stdout + r.stderr)[:1000]]
    objects = [obj] + [linker.compile_c(os.path.join(run.HERE, c)) for c in d['link']]
    lib = os.path.join(work, 'lib' + name + '.dylib')
    r = dylib(linker, objects, lib, ['base', 'ghc-prim', 'ghc-bignum'] + d['needs'])
    if r.returncode or r.stderr: return name, ['ld: ' + r.stderr[:1000]]
    if len(objects) > 1:
        # `loadObj` takes one file at a time.
        one = os.path.join(work, name + '.all.o')
        subprocess.run(['/usr/bin/ld', '-r', '-arch', 'arm64', '-platform_version', 'macos', '14.0', '14.0', *objects, '-o', one], check=True)
        obj = one
    failures = []
    want = ''.join(l + '\n' for l in d['expect'] * ROUNDS + ['done'])
    for host in hosts:
        for how, file in [('object', obj), ('dylib', lib)]:
            for flags in ([], ['-A64k'], ['-A64k', '-DS']):
                if '-DS' in flags and not host.endswith('debug'): continue
                r = subprocess.run([host, how, file, 'ZCMain_main_closure', str(ROUNDS)] + d['args'] + ['+RTS'] + flags, capture_output=True, text=True, timeout=120)
                if r.returncode or r.stdout != want:
                    failures.append('%s %s %s: exit code %d, printed %r\n    %s' % (os.path.basename(host), how, ' '.join(flags), r.returncode, r.stdout[-300:], r.stderr[:1000]))
    return name, failures

def main():
    p = argparse.ArgumentParser()
    p.add_argument('--tool', default=os.path.join(run.ROOT, 'out/gentool'))
    p.add_argument('--ghc', default=os.environ.get('GHC', 'ghc'))
    p.add_argument('--keep')
    p.add_argument('programs', nargs='*')
    a = p.parse_args()
    work = a.keep or tempfile.mkdtemp(prefix='fhc-load.')
    os.makedirs(work, exist_ok=True)
    failed = 0
    try:
        linker = run.Linker(a.ghc, work)
        hosts = []
        for name, flags in [('host', []), ('host-threaded', ['-threaded']), ('host-debug', ['-debug'])]:
            out = os.path.join(work, name)
            subprocess.run([a.ghc, '-v0', '-dynamic', '-rtsopts', '-outputdir', out + '.build', '-package', 'containers', *flags,
                            os.path.join(run.HERE, 'Host.hs'), '-o', out], check=True)
            hosts.append(out)
        programs = a.programs or sorted(glob.glob(run.HERE + '/*.stg'))
        with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
            for name, failures in pool.map(lambda x: check(x, linker, a.tool, work, hosts), programs):
                print(('FAIL ' if failures else 'ok   ') + name)
                for f in failures: print('  ' + f)
                failed += bool(failures)
    finally:
        if not a.keep: shutil.rmtree(work)
    sys.exit(failed > 0)

if __name__ == '__main__': main()
