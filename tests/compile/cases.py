#!/usr/bin/env python3
"""cases.py TOOL [CASE..]: see run.sh. For each case prints `same`, how many objects differ in the numbers of local labels only, or what is different: of the
interfaces, the objects, or the messages that GHC printed.

out/compile/CASE has the sources (`src`), the interface dumps of our exporter (`dump`), what `--make` wrote (`make`: the interfaces that the next step reads), and
what `ghc -c` wrote for each module in a process of its own (`o`, with the messages in `A/B.messages`). Only that is a function of the module: with `--make` the
numbers of imported names, and so the order of reference tables, depend on the modules compiled before."""
import difflib, glob, hashlib, os, re, shutil, subprocess, sys, types
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = ROOT + '/out/compile'
EXPORTER = ROOT + '/out/stages'
GHC = os.environ['GHC']
SOURCE = re.compile(r'\.l?hs(-boot)?$')


def run(command, **more):
    """Runs a program with the largest stack that macOS gives."""
    return subprocess.run(['bash', '-c', 'ulimit -s 65520; exec "$@"', '-'] + command, capture_output=True, text=True, errors='replace', **more)


whole = types.ModuleType('whole')
exec(compile(open(ROOT + '/tools/whole.py').read(), 'whole.py', 'exec'), whole.__dict__)


def units(asked):
    """What `--units` of the tool wants: the packages that GHC has loaded before it runs an annotation. And where these packages have headers."""
    known = whole.packages([subprocess.run([GHC, '--print-global-package-db'], capture_output=True, text=True).stdout.strip()])
    ids = {d['name']: i for i, d in known.items()}
    loads = whole.loads(known, [ids[n] for n in asked])
    headers = [h for u in loads for h in known[ids[u['id']] if u['id'] in ids else u['id']].get('include-dirs', '').split()]
    return ''.join('\t'.join([u['id'], u['library']] + u['depends']) + '\n' for u in loads), headers


class Case:
    def __init__(self, name):
        self.name, self.folder, self.out = name, HERE + '/' + name, OUT + '/' + name
        # Where each file of the case comes from
        self.files = {}
        for folder, _, names in os.walk(self.folder):
            for n in names:
                if n not in ('options', 'sources'): self.files[os.path.relpath(folder + '/' + n, self.folder)] = folder + '/' + n
        for line in self.lines('sources'): self.files[os.path.basename(line)] = os.path.normpath(self.folder + '/' + line)
        self.options = ' '.join(self.lines('options')).split()

    def lines(self, name):
        path = self.folder + '/' + name
        return open(path).read().split('\n')[:-1] if os.path.exists(path) else []

    def flags(self):
        return ['-O0', '-w'] + self.options + ['-i.', '-outputdir', self.out + '/make']

    def stamp(self):
        """What GHC's files depend on"""
        h = hashlib.sha256(repr(('messages', 'boot files first', GHC, os.stat(EXPORTER).st_mtime_ns, self.options, sorted(self.files))).encode())
        for path in sorted(self.files.values()): h.update(open(path, 'rb').read())
        return h.hexdigest()

    def prepare(self):
        """Makes GHC's files, unless they are there. Returns what went wrong."""
        stamp, mark = self.out + '/stamp', self.stamp()
        if os.path.exists(stamp) and open(stamp).read() == mark: return ''
        shutil.rmtree(self.out, ignore_errors=True)
        for name, path in self.files.items():
            os.makedirs(os.path.dirname(self.out + '/src/' + name), exist_ok=True)
            shutil.copy(path, self.out + '/src/' + name)
        os.makedirs(self.out + '/home')
        modules = [n for n in sorted(self.files) if SOURCE.search(n) and not n.endswith('-boot')]
        r = run([EXPORTER, '--stage', 'iface', '--dump', self.out + '/dump', '-v1', '-no-link'] + self.flags() + ['--make'] + modules, cwd=self.out + '/src')
        # `[1 of 4] Compiling Data.Foo ( Data/Foo.hs, .. )`
        order = re.findall(r'^\[ *\d+ of \d+\] Compiling (\S+) +\( (\S+),', r.stdout + r.stderr, re.M)
        if r.returncode or not order: return "GHC doesn't compile it:\n" + (r.stderr or r.stdout)
        order = [(m.replace('[boot]', ''), os.path.normpath(s)) for m, s in order]
        # A module looks for the interface of its own hs-boot file, so those come first.
        wrong = []
        for boot in (True, False):
            with ThreadPoolExecutor(int(os.environ.get('J', '3'))) as pool: wrong += [x for x in pool.map(self.one, [o for o in order if o[1].endswith('-boot') == boot]) if x]
        if wrong: return wrong[0]
        with open(self.out + '/list', 'w') as f:
            for m, s in order: f.write('\t'.join(['%s/dump/%s%s.ps' % (self.out, m, '.hi-boot' if s.endswith('-boot') else ''), s] + self.flags()) + '\n')
        packages, headers = units([b for a, b in zip(self.options, self.options[1:]) if a == '-package'])
        for file, text in (('units', packages), ('tools', ''.join(x + '\n' for x in whole.tools(GHC))), ('headers', ''.join(h + '\n' for h in headers))):
            with open(self.out + '/' + file, 'w') as f: f.write(text)
        with open(self.out + '/homes', 'w') as f:
            for m, s in order: f.write('%s/o/%s.hi%s\n' % (self.out, m.replace('.', '/'), '-boot' if s.endswith('-boot') else ''))
        open(stamp, 'w').write(mark)
        return ''

    def one(self, module):
        """`ghc -c` for one file. Returns the messages if it fails."""
        name, source = module
        boot, to = '-boot' if source.endswith('-boot') else '', '%s/o/%s' % (self.out, name.replace('.', '/'))
        os.makedirs(os.path.dirname(to), exist_ok=True)
        r = run([GHC, '-c', '-v0'] + self.flags() + ['-o', to + '.o' + boot, '-ohi', to + '.hi' + boot, source], cwd=self.out + '/src', env=dict(os.environ, HOME=self.out + '/home', LC_ALL='en_US.UTF-8'))
        with open(to + '.messages' + boot, 'w') as f: f.write(r.stderr)
        return "ghc -c doesn't compile %s:\n%s" % (source, r.stderr) if r.returncode else ''

    def messages(self, text):
        """Takes the messages out of what the tool printed. Returns the rest, and how they differ from GHC's."""
        rest, module, ours, inside, wrong = [], '', {}, False, ''
        for line in text.split('\n'):
            if line in ('<<<', '>>>'): inside = line == '<<<'
            elif inside: ours[module] = ours.get(module, '') + line + '\n'
            else:
                if line.startswith('== '): module = os.path.relpath(line[3:], self.out + '/dump')
                rest.append(line)
        for path in sorted(glob.glob(self.out + '/o/**/*.messages*', recursive=True)):
            name, boot = re.fullmatch(r'(.*)\.messages(-boot)?', os.path.relpath(path, self.out + '/o')).groups()
            a, b = open(path).read(), ours.get(name.replace('/', '.') + ('.hi-boot' if boot else ''), '')
            wrong += ''.join(difflib.unified_diff(a.splitlines(True), b.splitlines(True), "GHC's messages for " + name, 'ours', n=1))
        return '\n'.join(rest), wrong

    def compare(self, tool):
        """Whether all is well, and what to say."""
        wrong = self.prepare()
        if wrong: return False, wrong
        libdir = subprocess.run([GHC, '--print-libdir'], capture_output=True, text=True).stdout.strip()
        header = glob.glob(libdir + '/../lib/*/rts-*/include/ghcversion.h')[0]
        dumps = sorted(glob.glob(self.out + '/dump/*.iface'))
        r = run([tool, ROOT + '/out/hi/builtin.things', ROOT + '/out/hi/index.txt', self.out + '/homes', '--header', header, '--source', self.out + '/list', '--units', self.out + '/units', '--tools', self.out + '/tools', '--keep', '--texts', '--show', '1']
                + [x for h in open(self.out + '/headers').read().split() for x in ('--include', h)] + dumps, cwd=self.out + '/src')
        said, wrong = self.messages(r.stdout)
        t = re.search(r'(\d+) interfaces the same.*\n(\d+) objects the same, (\d+) but for numbers', said)
        if wrong: said += wrong
        elif r.returncode == 0 and t and int(t.group(1)) == len(dumps):
            numbers = int(t.group(3))
            objects = int(t.group(2)) + numbers
            return True, 'same' if numbers == 0 else 'same but for numbers in local labels, %d of %d objects' % (numbers, objects)
        # The first of each kind is enough: a wrong hash changes others.
        return False, 'different\n' + ''.join(x + '\n' for x in (said + r.stderr).replace(self.out + '/', '').split('\n') if x)


def main():
    tool = os.path.abspath(sys.argv[1])
    there = sorted(n for n in os.listdir(HERE) if os.path.isdir(HERE + '/' + n) and n != '__pycache__')
    names = [os.path.basename(os.path.normpath(a)) for a in sys.argv[2:]] or there
    good = True
    for name in names:
        ok, text = Case(name).compare(tool) if name in there else (False, 'no such case')
        print('%s: %s' % (name, text.rstrip()), flush=True)
        good = good and ok
    sys.exit(0 if good else 1)


main()
