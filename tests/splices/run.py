#!/usr/bin/env python3
"""run.py [OPTIONS] [TEST..]: compiles the modules of GHC's test suite that have splices with fhc's exact compiler and compares the files with those of `ghc -c`. If both refuse a
module, it compares what they say about it. What a module prints while it is compiled is compared, too, and so are the files with dumps that a flag of --flags asks for.

A TEST is a piece of a test's name (`th/T59`); without one all are run that name TemplateHaskell or QuasiQuotes. Those in the folder `own` aren't GHC's: each is one
module, `own/NAME`. Prints a line for each module that isn't as GHC has it, and a summary. GHC's answers stay in out/splices/ghc; the first run needs some minutes for them, the next ones half a minute.

  -j N        processes at once (default 4). They share one process that runs splices, so what splices of two tests print at the same time can be told of the wrong one: a test that
              differs gets another try alone
  --fhc FILE  the compiler (default out/fhc)
  --command FILE
              calls fhc's `ghc`, FILE, for each module instead of the compiler, as make and Shake do
  --lacks     also names what fhc leaves to GHC, errors that it can't word included, and the objects with other numbers in local labels
  --flags F   more options for GHC and fhc, such as "-haddock" or "-ddump-splices -dth-dec-file"
  --keep      leaves the files of both in out/splices/files/TEST (MODULE.dyn_hi and MODULE.dyn_o: fhc's, MODULE.ghc.dyn_hi and MODULE.ghc.dyn_o: GHC's)
  --lines N   lines of messages and differences for each module (default 4)
  --tests DIR `testsuite/tests` of GHC's source (default: GHC_TESTS). Without it only the tests in `own` run"""
import collections, difflib, fcntl, glob, hashlib, importlib.util, json, os, re, shutil, subprocess, sys, threading
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.realpath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = ROOT + '/out/splices'
WRONG = ('different', 'with something else printed', 'refused in other words', 'fhc refuses what GHC accepts', 'fhc accepts what GHC refuses')
GHC = os.environ.get('GHC') or shutil.which('ghc') or sys.exit('this needs GHC 9.8.4: put it on PATH, or its file name in GHC')


def beside(path):
    """Another file of the tests, as a module."""
    spec = importlib.util.spec_from_file_location(os.path.basename(path)[:-3], ROOT + '/tests/' + path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


each = beside('packages/each.py')

# fhc's and cabal's caches and logs belong there and not in the user's folders.
HERE_ONLY = {'HOME': OUT + '/home', 'FHC_CACHE': OUT + '/cache', 'FHC_HOME': ROOT}

o = {'j': '4', 'fhc': ROOT + '/out/fhc', 'command': '', 'lines': '4', 'flags': '', 'tests': os.environ.get('GHC_TESTS', '')}
lacks, keep, wanted, args = False, False, [], sys.argv[1:]
while args:
    a = args.pop(0)
    if a == '--lacks': lacks = True
    elif a == '--keep': keep = True
    elif a.startswith('-'):
        if a.lstrip('-') not in o or not args: print(__doc__); sys.exit(2)
        o[a.lstrip('-')] = args.pop(0)
    else: wanted.append(a)
FHC, LINES, COMMAND = os.path.abspath(o['fhc']), int(o['lines']), o['command'] and os.path.abspath(o['command'])
for name in ('ghc', 'home', 'tmp'): os.makedirs(OUT + '/' + name, exist_ok=True)

IMPORT = re.compile(r'^>?[ \t]*import\s+(\{-#\s*SOURCE\s*#-\}\s*)?(?:safe\s+)?(?:qualified\s+)?(?:"[^"]*"\s*)?([A-Z][\w.\']*)', re.M)
# Those that every module sees; others when a module of the test imports from them.
USUAL = ['base', 'ghc-prim', 'template-haskell']
PACKAGES = USUAL + ['array', 'binary', 'bytestring', 'containers', 'deepseq', 'directory', 'filepath', 'ghc', 'ghc-bignum', 'ghc-boot-th', 'mtl', 'process', 'text', 'transformers']


def quiet(command, **more):
    return subprocess.run(['bash', '-c', 'ulimit -s 65520; exec "$@"', '-'] + command, capture_output=True, text=True, errors='replace', **more)


def base_order():
    """What fhc tells its compiler about GHC's packages: the driver writes it for a project that uses them."""
    folder = OUT + '/base'
    os.makedirs(folder, exist_ok=True)
    for name, text in [('cabal.project', 'packages: .\n'), ('Base.hs', 'module Base where\n'),
                       ('base.cabal', 'cabal-version: 2.4\nname: base-of-tests\nversion: 0\nlibrary\n  default-language: Haskell2010\n  exposed-modules: Base\n  build-depends: %s\n' % ', '.join(PACKAGES))]:
        if not os.path.exists(folder + '/' + name) or open(folder + '/' + name).read() != text: open(folder + '/' + name, 'w').write(text)
    shutil.rmtree(folder + '/dist-newstyle', ignore_errors=True)
    r = quiet([FHC, 'build', 'all'], cwd=folder, env=dict(os.environ, **HERE_ONLY, FHC_COMPILER='exact', PATH=os.path.dirname(GHC) + ':' + os.environ['PATH']))
    if r.returncode: sys.exit('fhc fails on an empty project:\n' + r.stdout + r.stderr)
    return json.load(open(folder + '/dist-newstyle/fhc/exact/order.json'))


class Module:
    def __init__(self, name, file, boot):
        self.name, self.file, self.boot, self.imports, self.number = name, file, boot, [], 0
        self.text = open(file, encoding='utf-8', errors='replace').read()


class Test:
    def __init__(self, name):
        self.name, self.modules, self.flags, self.unit = name, [], [], 'test-' + re.sub(r'\W', '-', name)
        self.out = OUT + '/files/' + self.unit

    def file(self, m):
        """How a command that starts in the test's folder names a module's file."""
        return os.path.relpath(m.file, self.dir)

    def boot_of(self, m):
        """A module's own hs-boot file."""
        return next((n for n in self.modules if n.name == m.name and n.boot and not m.boot), None)

    def close(self):
        """Finds out which modules each imports, itself or through others."""
        for i, m in enumerate(self.modules):
            for boot, name in IMPORT.findall(m.text):
                for n in self.modules[:i]:
                    if n.name == name and n.boot == bool(boot): m.imports += [x for x in n.imports + [n] if x not in m.imports]


def tests():
    listed = quiet([sys.executable, '-I', ROOT + '/tests/rn/suite/list.py', o['tests'], '/-']).stdout if o['tests'] else ''
    out = {}
    for line in listed.split('\n'):
        words = line.split('\t')
        if len(words) < 2: continue
        name, file, flags = words[0], words[1], words[2:]
        header = re.search(r'^>?\s*module\s+([A-Z][\w.\']*)', open(file, encoding='utf-8', errors='replace').read(), re.M)
        if '-hidir' in flags:
            i = flags.index('-hidir')
            del flags[i:i + 2]
            name = os.path.dirname(name)
        t = out.setdefault(name, Test(name))
        t.flags = flags
        t.modules.append(Module(header.group(1) if header else 'Main', file, file.endswith('-boot')))
    for file in sorted(glob.glob(HERE + '/own/*.hs')):
        t = out['own/' + os.path.basename(file)[:-3]] = Test('own/' + os.path.basename(file)[:-3])
        t.modules.append(Module(os.path.basename(file)[:-3], file, False))
    for t in out.values():
        if t.name.startswith('th/'): t.flags = ['-XTemplateHaskell'] + t.flags
        if t.name.startswith('quotes/'): t.flags = ['-XTemplateHaskellQuotes'] + t.flags
        t.flags = t.flags + o['flags'].split()
        t.dir = os.path.commonpath([os.path.dirname(m.file) for m in t.modules])
        t.close()
    chosen = [t for t in out.values() if any(w in t.name for w in wanted) or not wanted and any(re.search(r'TemplateHaskell\b|QuasiQuotes|\{-# *ANN\b', m.text + ' '.join(t.flags)) for m in t.modules)]
    # Two modules of one name need two folders.
    return [t for t in chosen if len({(m.name, m.boot) for m in t.modules}) == len(t.modules)]


def exposed():
    """Which package each module is from."""
    out, key, name = {}, '', ''
    for line in quiet([os.path.dirname(GHC) + '/ghc-pkg', 'dump', '--global']).stdout.split('\n'):
        m = re.match(r'([a-z-]+):(.*)', line)
        if m: key, line = m[1], m[2]
        if key == 'name' and line.strip(): name = line.strip()
        if key == 'version' and line.strip(): version = line.strip()
        if key == 'id' and line.strip(): out['id ' + name], out['version ' + name] = line.strip(), version
        if key == 'exposed-modules':
            for w in re.findall(r'[A-Z][\w.]*', line): out.setdefault(w, name)
    return out


def macros(name, version):
    """What GHC defines for a package that the options name."""
    a, b, c = (version.split('.') + ['0', '0'])[:3]
    return ('#define VERSION_{0} "{1}"\n#define MIN_VERSION_{0}(major1,major2,minor) ((major1) < {2} || (major1) == {2} && (major2) < {3} || '
            '(major1) == {2} && (major2) == {3} && (minor) <= {4})\n').format(name.replace('-', '_'), version, a, b, c)


def digest(path):
    return hashlib.sha256(open(path, 'rb').read()).hexdigest() if os.path.exists(path) else '-'


def dumped(folder, file):
    """The files with dumps that a module has left in a folder, and their texts."""
    start = os.path.join(folder, os.path.splitext(file)[0]) + '.'
    return {p[len(start):]: open(p, encoding='utf-8', errors='replace').read() for p in sorted(glob.glob(glob.escape(start) + '*')) if p.endswith(('.dump-splices', '.th.hs'))}


def printed(at, bad=''):
    """What GHC printed and dumped, if it is known."""
    return json.load(open(at + bad + '.said')) if os.path.exists(at + bad + '.said') else None


def ghc_answer(test, m, words):
    """GHC's files for a module: the start of their names, or its message. Then what it printed and dumped (`printed`)."""
    inputs = [digest(p) for n in m.imports for p in (n.iface, n.object)]
    own_boot = test.boot_of(m)
    if own_boot: inputs.append(digest(own_boot.iface))
    key = hashlib.sha256(repr((GHC, words, test.dir, m.file, digest(m.file), inputs, 'splices')).encode()).hexdigest()[:32]
    at = '%s/ghc/%s' % (OUT, key)
    if os.path.exists(at + '.bad'): return None, open(at + '.bad').read(), printed(at, '.bad')
    if not os.path.exists(at + '.dyn_hi'):
        tmp = m.iface.replace('.dyn_hi', '.ghc')
        os.makedirs(os.path.dirname(tmp), exist_ok=True)
        # GHC looks for the interface of the module's hs-boot file beside the one that it writes, and goes on without if there is none.
        if own_boot: shutil.copy(own_boot.iface, tmp + '.dyn_hi-boot')
        r = quiet([GHC, '-c', '-v0', '-w', '@%s/words' % test.out, test.file(m), '-o', tmp + '.dyn_o', '-ohi', tmp + '.dyn_hi'], cwd=test.dir, env=dict(os.environ, HOME=OUT, TMPDIR=OUT + '/tmp'))
        said = {'printed': r.stdout, 'splices': r.stderr, 'dumps': dumped(test.dumps, test.file(m))}
        json.dump(said, open(at + ('.bad' if r.returncode else '') + '.said', 'w'))
        if r.returncode:
            open(at + '.bad', 'w').write(r.stderr or r.stdout or 'no message')
            return None, r.stderr or r.stdout, said
        if os.path.exists(tmp + '.dyn_o'): os.replace(tmp + '.dyn_o', at + '.dyn_o')
        os.replace(tmp + '.dyn_hi', at + '.dyn_hi')
    return at, '', printed(at)


class Worker:
    def __init__(self, order):
        self.order, self.child = order, None

    def ask(self, test, m):
        own_boot = test.boot_of(m)
        task = {'number': m.number, 'imports': [{'number': n.number, 'object': digest(n.object)} for n in m.imports], 'boot': own_boot.number if own_boot else 0, 'units': [], 'homes': []}
        if self.child is None:
            self.log = open(OUT + '/log', 'ab')
            self.child = subprocess.Popen(['bash', '-c', 'ulimit -s 65520; exec "$@"', '-', FHC, '--exact-compiler', self.order, '6000'], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=self.log, env=dict(os.environ, **HERE_ONLY))
        self.child.stdin.write(json.dumps(task).encode() + b'\n')
        self.child.stdin.flush()
        early = None
        while line := self.child.stdout.readline():
            answer = json.loads(line)
            if not answer.get('more'):
                if early and answer['ok'] and early['iface'] != answer['iface']: return {'ok': False, 'lacks': '', 'messages': ['other modules saw another interface']}
                return answer
            # The interface is there, and other modules could go on with it. The object file is still being made.
            early = answer
        self.child.wait()
        code, self.child = self.child.returncode, None
        return {'ok': False, 'lacks': '', 'messages': ['fhc stopped with exit code %d' % code]}


class Command:
    """fhc's `ghc`, which starts anew for each module."""
    def ask(self, test, m):
        os.makedirs(os.path.dirname(m.object), exist_ok=True)
        r = quiet([COMMAND, '-c', '-v0', '-w', '@%s/own' % test.out, test.file(m), '-o', m.object, '-ohi', m.iface], cwd=test.dir, env=dict(os.environ, **HERE_ONLY, FHC_GHC=GHC, FHC_GHC_ONLY='1', FHC_GHC_WHY='1'))
        if not r.returncode: return {'ok': True, 'printed': r.stdout}
        left = re.search(r'^ghc: the real GHC does this: (.*)', r.stderr, re.M)
        return {'ok': False, 'lacks': left[1] if left else '', 'messages': [r.stderr], 'final': True, 'printed': r.stdout}


def run(test, worker):
    """Lines to print, and what to count."""
    lines, count = [], collections.Counter()
    words = [w for w in open(test.out + '/words').read().split('\n') if w]
    for m in test.modules:
        a = worker.ask(test, m)
        at, why, said = ghc_answer(test, m, words)
        name = test.name + ('/' + m.name + ('-boot' if m.boot else '') if len(test.modules) > 1 else '')
        first = lambda text: [l for l in text.split('\n') if l.strip()][:LINES]
        if said and (a['ok'] or a.get('final') and at is None and not a['lacks']):
            ours = dumped(test.out, test.file(m))
            # The driver's compiler names them as if the code weren't dynamic, because that is what cabal has GHC make first.
            theirs = said['dumps'] if COMMAND else {k.removeprefix('dyn.'): v for k, v in said['dumps'].items()}
            # The driver's compiler gives in one text what GHC and the splices print. What splices write to the error stream comes at another place there.
            if at and not COMMAND and said['splices'] and sorted((said['printed'] + said['splices']).split('\n')) == sorted(a.get('printed', '').split('\n')): said['printed'] = a['printed']
            for what, x, y in [('prints', said['printed'], a.get('printed', ''))] + [(k, theirs.get(k, ''), ours.get(k, '')) for k in sorted({*theirs, *ours})]:
                if x == y: continue
                count['with something else printed'] += 1
                lines.append("%s: %s (-: GHC's)" % (name, 'prints something else' if what == 'prints' else 'another .' + what))
                lines += ['      ' + l for l in list(difflib.unified_diff(x.split('\n'), y.split('\n'), lineterm='', n=0))[2:] if not l.startswith('@@')][:LINES]
        if a['ok']:
            if at is None:
                count['fhc accepts what GHC refuses'] += 1
                lines += ["%s: GHC doesn't compile it" % name] + ['      ' + l for l in first(why)]
                return lines, count
            mine, theirs = each.read(m.iface), each.read(at + '.dyn_hi')
            same = mine == theirs
            object_ = 'same'
            if not m.boot:
                x, y = each.read(m.object), each.read(at + '.dyn_o')
                object_ = 'same' if x == y else 'numbers' if each.shape(x) == each.shape(y) else 'different'
            if same and object_ != 'different':
                count['the same' if object_ == 'same' else 'the same but for numbers in local labels'] += 1
                if lacks and object_ != 'same': lines.append('%s: other numbers in local labels' % name)
            else:
                count['different'] += 1
                lines.append('%s: interface %s, object %s' % (name, 'same' if same else 'different', object_))
                if not same: lines += each.lines_that_differ(at + '.dyn_hi', m.iface, LINES)
            if keep:
                to = m.iface.replace('.dyn_hi', '.ghc')
                shutil.copy(at + '.dyn_hi', to + '.dyn_hi')
                if not m.boot: shutil.copy(at + '.dyn_o', to + '.dyn_o')
            continue
        if a['lacks']:
            count['left to GHC'] += 1
            if lacks: lines.append('%s: lacks %s%s' % (name, a['lacks'], '' if at else ' (GHC refuses it)'))
        elif at is None:
            mine, theirs = '\n\n'.join(a['messages']).strip().split('\n'), why.strip().split('\n')
            if not a.get('final'):
                count['refused by both, worded by GHC'] += 1
                if lacks: lines.append('%s: GHC has to word %s' % (name, ' '.join(a['messages'])))
            elif mine == theirs: count["refused in GHC's words"] += 1
            else:
                count['refused in other words'] += 1
                lines.append("%s: refused in other words (-: GHC's)" % name)
                lines += ['      ' + l for l in list(difflib.unified_diff(theirs, mine, lineterm='', n=0))[2:] if not l.startswith('@@')][:LINES]
        else:
            count['fhc refuses what GHC accepts'] += 1
            lines += ['%s: fhc refuses it' % name] + ['      ' + l for l in first('\n'.join(a['messages']))]
        if at is None: return lines, count
        os.makedirs(os.path.dirname(m.iface), exist_ok=True)
        shutil.copy(at + '.dyn_hi', m.iface)
        if not m.boot: shutil.copy(at + '.dyn_o', m.object)
    return lines, count


def main():
    # Until this process ends. A second run would delete the files of the first.
    alone = open(OUT + '/lock', 'w')
    try: fcntl.flock(alone, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError: sys.exit('another run is at work in ' + OUT)
    order = base_order()
    # The C headers of GHC's packages: the C code of a static pointer includes `Rts.h`.
    headers = order['units'][0]['how']['headers']
    all_, of = tests(), exposed()
    order['units'], order['modules'] = [], []
    shutil.rmtree(OUT + '/files', ignore_errors=True)
    known = [os.path.basename(c)[:-5] for c in order['splices']['confs']]
    for u, t in enumerate(all_):
        os.makedirs(t.out)
        used = set(USUAL)
        flags = []
        i = 0
        while i < len(t.flags):
            if t.flags[i] == '-package':
                used.add(t.flags[i + 1])
                i += 2
                continue
            flags.append(t.flags[i])
            i += 1
        for m in t.modules:
            for _, name in IMPORT.findall(m.text):
                if name in of and name not in [n.name for n in t.modules]: used.add(of[name])
        used = [p for p in sorted(used) if 'id ' + p in of and of['id ' + p] in known]
        ids = [of['id ' + p] for p in used]
        options = ['-dynamic', '-this-unit-id', t.unit, '-hide-all-packages', '-package-env', '-', '-no-user-package-db', '-i', '-odir', t.out, '-hidir', t.out, '-stubdir', t.out, '-dumpdir', t.out, '-hisuf', 'dyn_hi', '-osuf', 'dyn_o']
        for p in ids: options += ['-package-id', p]
        options += flags + ['-O0']
        # GHC's files with dumps need a folder of their own.
        t.dumps = t.out + '/ghc-dumps' if '-dth-dec-file' in flags or '-ddump-to-file' in flags else t.out
        for name, more in [('own', []), ('words', ['-pgma', FHC, '-opta--assemble'] + (['-dumpdir', t.dumps] if t.dumps != t.out else []))]:
            open(t.out + '/' + name, 'w').write('\n'.join(options + ['-fforce-recomp'] + more) + '\n')
        for m in t.modules:
            m.number = len(order['modules']) + 1
            end = '-boot' if m.boot else ''
            m.iface, m.object = ('%s/%s.dyn_%s%s' % (t.out, m.name.replace('.', '/'), x, end) for x in ('hi', 'o'))
            order['modules'].append({'number': m.number, 'unit': u, 'name': m.name, 'file': m.file, 'named': t.file(m), 'text': m.file, 'boot': m.boot, 'iface': m.iface, 'object': m.object})
        order['units'].append({'id': t.unit, 'package': t.unit, 'dir': t.dir, 'how': {'options': options + ['-w'], 'headers': headers, 'warn': False, 'macros': ''.join(macros(p, of['version ' + p]) for p in used)}, 'how_file': '', 'modules': [m.name for m in t.modules if not m.boot],
                               'offers': [{'name': m.name, 'unit': '', 'module_': m.name} for m in t.modules if not m.boot], 'depends': ids})
    json.dump(order, open(OUT + '/order.json', 'w'))
    open(OUT + '/log', 'w').close()
    local, total = threading.local(), collections.Counter()

    def one(test):
        if not hasattr(local, 'worker'): local.worker = Command() if COMMAND else Worker(OUT + '/order.json')
        return run(test, local.worker)

    def show(lines, count):
        if lines: print('\n'.join(l[:400] for l in lines), flush=True)
        total.update(count)
    again = []
    with ThreadPoolExecutor(int(o['j'])) as pool:
        for test, (lines, count) in zip(all_, pool.map(one, all_)):
            if int(o['j']) > 1 and any(count[k] for k in WRONG): again.append(test)
            else: show(lines, count)
    for test in again:
        for m in test.modules:
            for made in (m.iface, m.object):
                if os.path.exists(made): os.unlink(made)
        show(*one(test))
    if COMMAND: beside('ghc/servers.py').stop(OUT + '/cache')
    print('%d modules of %d tests: %s' % (sum(n for k, n in total.items() if k != 'with something else printed'), len(all_), ', '.join('%d %s' % (n, k) for k, n in total.most_common())))
    if not keep: shutil.rmtree(OUT + '/files', ignore_errors=True)
    sys.exit(1 if any(total[k] for k in WRONG) else 0)


if __name__ == '__main__': main()
