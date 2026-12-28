#!/usr/bin/env python3
"""export.py [OPTIONS] PACKAGE.. [-- COMMAND ARG..]: writes the stage dumps of whole packages.

PACKAGE is a package such as `async-2.2.6`, unpacked in `hackage/PACKAGE` of the folder $FHC_WORK (default: out/work of this tree). Its dumps go to OUT/PACKAGE/dump/<Module>.<stage>,
its objects to OUT/PACKAGE/o. With a COMMAND, runs `COMMAND ARG.. FILE..` on the dumps of each module once its object is there too,
then deletes them, because a big package's take gigabytes. Lines of its output that differ only in numbers are added up.

  --args DIR       take the packages from DIR, where `ghc_source.py` puts the arguments for GHC's own
  --out DIR        where to write (default: out/export of this tree)
  --stage A,B      which stages (default: cmm,rawcmm)
  --dynamic        compile a second time for shared libraries, as cabal does (dumps `<Module>.dyn.<stage>`)
  --check          compile with the real GHC as well, and say which .o and .hi files differ
  --opt FLAGS      pass FLAGS to GHC (default: -O0)
  --warn FLAGS     which warnings GHC looks for (default: -w, which is none)
  --exporter FILE  the program that `build.sh` made (default: out/stages of this tree)
  -j N             packages at a time (default: 2)"""
import concurrent.futures, filecmp, glob, os, re, shutil, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
TREE = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
W = os.environ.get('FHC_WORK') or TREE + '/out/work'
GHC = os.environ.get('GHC') or shutil.which('ghc') or sys.exit('this needs GHC 9.8.4: put it on PATH, or its file name in GHC')
LIBRARIES = os.path.dirname(os.path.dirname(GHC)) + '/lib/ghc-9.8.4/lib/aarch64-osx-ghc-9.8.4'
STORE = os.path.expanduser('~/.local/state/cabal/store/ghc-9.8.4-inplace/package.db')
# Something that says when a job may run, if there is such a thing
SLOT = [sys.executable, '-I', W + '/share/slot.py'] if os.path.exists(W + '/share/slot.py') else []


def usage():
    print(__doc__, file=sys.stderr)
    sys.exit(2)


def made(path, make):
    """`path`, written by `make` if it isn't there yet. Several of us may do that at once."""
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open('%s.%d' % (path, os.getpid()), 'w') as f: f.write(make())
        os.replace(f.name, path)
    return path


def corpus_listing(package):
    """A file with GHC's flags for a package's library in the first line, then its modules in order of dependency."""
    cabal = glob.glob(W + '/hackage/' + package + '/*/*.cabal')
    if not cabal: return None
    order = [sys.executable, '-I', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'order.py'), cabal[0]]
    return made(W + '/corpus/flags/' + package + '.0.txt', lambda: subprocess.run(order, capture_output=True, text=True, check=True).stdout)


def macros():
    """The version macros of all installed packages, which cabal would make for those a package depends on."""
    def make():
        listed = [subprocess.run([os.path.dirname(GHC) + '/ghc-pkg', 'list', '--simple-output'] + w, capture_output=True, text=True).stdout.split()
                  for w in (['--global'], ['--package-db', STORE])]
        out, seen = [], set()
        for x in sorted(set(listed[0] + listed[1])):
            m = re.match(r'^(.*)-([0-9.]+)$', x)
            if not m or m[1] in seen: continue
            seen.add(m[1])
            n, (a, b, c) = m[1].replace('-', '_'), (m[2].split('.') + ['0', '0', '0'])[:3]
            out.append('#define VERSION_%s "%s"' % (n, m[2]))
            out.append('#define MIN_VERSION_%s(major1,major2,minor) ((major1)<%s||(major1)==%s&&(major2)<%s||(major1)==%s&&(major2)==%s&&(minor)<=%s)' % (n, a, a, b, a, b, c))
        return '\n'.join(out) + '\n'
    return made(W + '/corpus/cabal_macros.h', make)


def store_conf(package):
    """The package's registration in cabal's store, for the exact versions of what it depends on."""
    for c in sorted(glob.glob(STORE + '/*.conf')):
        f = {}
        for line in open(c):
            k, _, v = line.partition(':')
            if k in ('name', 'version', 'package-name'): f[k] = v.strip()
        if f.get('package-name', f.get('name')) + '-' + f.get('version', '') == package: return open(c).read()
    return None


def depends(conf):
    out, on = [], False
    for line in conf.split('\n'):
        if on and line and not line[0].isspace(): break
        if line.startswith('depends:'): on, line = True, line[8:]
        if on: out += line.split()
    return out


def command(package, args):
    """GHC's arguments for a package's library, without the program and the output directory."""
    if args:
        listing = os.path.join(args, package)
        return ['-w', '-v0', '-static', '-fPIC', '@' + listing] if os.path.exists(listing) else None
    listing = corpus_listing(package)
    if not listing: return None
    lines = open(listing).read().split('\n')
    flags, files = lines[0].split(), [x for x in lines[1:] if x.strip()]
    if not files: return None
    unit = ['-optP-include', '-optP' + macros()] + ['-I' + x for x in sorted(glob.glob(LIBRARIES + '/*/include'))]
    conf = store_conf(package)
    ids = depends(conf) if conf else []
    if ids: deps = ['-hide-all-packages'] + [y for x in ids for y in ('-package-id', x)]
    else: deps = ['-ignore-package', package.rsplit('-', 1)[0]]
    return ['-w', '-v0', '-static', '-fPIC', '-package-db', STORE] + deps + ['-this-unit-id', package] + unit + flags + files


def add_up(text):
    """Adds up the lines without paths that differ only in numbers."""
    out, sums = [], {}
    for line in text.split('\n'):
        kind = tuple(re.split(r'\d+', line))
        numbers = [int(x) for x in re.findall(r'\d+', line)]
        if '/' in line or not numbers: out.append(line)
        elif kind in sums: sums[kind] = [a + b for a, b in zip(sums[kind], numbers)]
        else:
            sums[kind] = numbers
            out.append(kind)
    return '\n'.join(x if isinstance(x, str) else ''.join(y for z in zip(x, [str(n) for n in sums[x]] + ['']) for y in z) for x in out).strip()


def run(package, o):
    d = os.path.join(o['out'], package)
    shutil.rmtree(d, ignore_errors=True)
    dump, objects = d + '/dump', d + '/o'
    os.makedirs(dump)
    args = command(package, o['args'])
    if args is None: return package + ': not there'
    if o['dynamic']: args = ['-dynamic-too', '-dynosuf', 'dyn_o', '-dynhisuf', 'dyn_hi'] + args
    args = ['--make'] + o['opt'].split() + o['warn'].split() + [a for a in args if a != '-w']
    env = dict(os.environ, HOME=o['home'])
    # The same object directory in both runs: its name is in some objects.
    def compile_(program):
        os.makedirs(objects)
        r = subprocess.run(SLOT + program + args + ['-outputdir', objects], capture_output=True, text=True, env=env, cwd=d)
        return r.returncode, r.stdout, r.stderr.strip()
    notes = []
    if o['check']:
        compile_([GHC])
        os.rename(objects, d + '/ghc')
    each = ['--each', ' '.join(o['then'])] if o['then'] else []
    code, out, err = compile_([o['exporter'], '--stage', o['stage'], '--dump', dump] + each)
    if each: notes.append(package + ':\n' + add_up(out))
    else:
        files = glob.glob(dump + '/*')
        notes.append('%s: %d dumps, %.1f MB' % (package, len(files), sum(os.path.getsize(f) for f in files) / 1e6))
    if code: notes.append('exit %d: %s' % (code, (err or out)[-600:]))
    if o['check']:
        same, differ = 0, []
        for base, _, names in os.walk(d + '/ghc'):
            for n in names:
                a = os.path.join(base, n)
                b = os.path.join(objects, os.path.relpath(a, d + '/ghc'))
                if os.path.exists(b) and filecmp.cmp(a, b, shallow=False): same += 1
                else: differ.append(os.path.relpath(a, d + '/ghc'))
        notes.append('%d of %d files as GHC\'s%s' % (same, same + len(differ), ''.join(' ' + x for x in differ[:5])))
        shutil.rmtree(d + '/ghc')
    if each: shutil.rmtree(d)
    return '\n'.join(notes)


def main():
    o = {'out': TREE + '/out/export', 'stage': 'cmm,rawcmm', 'args': None, 'dynamic': False, 'check': False, 'opt': '-O0', 'warn': '-w', 'then': None,
         'home': TREE + '/home', 'exporter': TREE + '/out/stages'}
    jobs, packages, args = 2, [], sys.argv[1:]
    while args:
        a = args.pop(0)
        if a == '--': o['then'], args = args, []
        elif a in ('--dynamic', '--check'): o[a[2:]] = True
        elif a in ('--out', '--stage', '--args', '--opt', '--warn', '--exporter') and args: o[a[2:]] = args.pop(0)
        elif a == '-j' and args: jobs = min(4, int(args.pop(0)))
        elif a.startswith('-'): usage()
        else: packages.append(a)
    if not packages: usage()
    o['out'] = os.path.abspath(o['out'])
    o['exporter'] = os.path.abspath(o['exporter'])
    if o['args']: o['args'] = os.path.abspath(o['args'])
    os.makedirs(o['home'], exist_ok=True)
    with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
        for text in pool.map(lambda p: run(p, o), packages): print(text, flush=True)


main()
