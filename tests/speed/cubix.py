#!/usr/bin/env python3
"""cubix.py PROJECT [OPTION..]: how long the commands take that Cubix's own instructions name, with nothing of the project built and after small changes.

PROJECT is a clone of Cubix that this may change and that has no `dist-newstyle` worth keeping. The packages it needs from Hackage must be built already:
in FHC_CACHE for fhc, in the store given with --store for the real cabal.

  --fhc FILE        the program to measure; default: out/fhc of this tree
  --home DIR        the tree with the folder `helper` that this program needs; default: this tree
  --cabal FILE      the real cabal, with --store DIR for its packages
  --ways LIST       who compiles: exact, fast, ghc (behind fhc), cabal (cabal and GHC alone); default: exact
  --commands LIST   build, sui, examples, bench, tests, all; default: the first five, which the instructions name. `all` builds everything with its tests and benchmarks
  --steps LIST      first, nothing, function, added, type, leaf; default: all. Without `first`, what is built already stays
  --rounds N        how often each change is made; default 3
  --out FILE        also writes each measurement there, a line of JSON

A change is one that people make: `function` changes the body of a function in Cubix.Language.Info, which most modules import directly or not; `added` adds a
function there and exports it; `type` changes a field of a type there; `leaf` adds a function to a module that few or none import. Each is another change every time, so nothing is found in a cache.

For each it prints the time, the processor time of all processes, and the most memory that they had at the same time, looked at ten times a second."""
import ctypes
import json
import os
import re
import shutil
import statistics
import subprocess
import sys
import threading
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
CORE = 'src/Cubix/Language/Info.hs'
# The words after `build`, and the file that `leaf` changes.
COMMANDS = {
    'build': ([], 'src/Cubix/Transformations/TestCoverage.hs'),
    'sui': (['cubix-sui-move'], 'cubix-sui-move/src/Cubix/Language/SuiMove/Pretty.hs'),
    'examples': (['cubix-examples'], 'cubix-examples/java-span-check/Main.hs'),
    'bench': (['cubix-benchmarks:mainbench'], 'cubix-benchmarks/benchmarks/Benchmarks.hs'),
    'tests': (['cubix:test:unit-tests', 'cubix:test:cfg-test', '--project-file=cabal.project', '--ghc-options=-O0 -j +RTS -A256m -n2m -RTS'], 'test/Cubix/Language/Java/ParseSpec.hs'),
    'all': (['all', '--enable-tests', '--enable-benchmarks'], 'cubix-sui-move/src/Cubix/Language/SuiMove/Pretty.hs'),
}
STEPS = ['first', 'nothing', 'function', 'added', 'type', 'leaf']

# ---- Processes ----

lib = ctypes.CDLL('/usr/lib/libproc.dylib')


class Usage(ctypes.Structure):
    _fields_ = [('uuid', ctypes.c_uint8 * 16)] + [(n, ctypes.c_uint64) for n in ('user', 'system', 'idle', 'interrupt', 'pageins', 'wired', 'resident', 'footprint', 'start', 'exit')]


class Timebase(ctypes.Structure):
    _fields_ = [('numer', ctypes.c_uint32), ('denom', ctypes.c_uint32)]


timebase = Timebase()
ctypes.CDLL('/usr/lib/libSystem.dylib').mach_timebase_info(ctypes.byref(timebase))


def usage(pid):
    u = Usage()
    return u if lib.proc_pid_rusage(pid, 0, ctypes.byref(u)) == 0 else None


def parent(pid):
    b = (ctypes.c_uint32 * 64)()
    return b[4] if lib.proc_pidinfo(pid, 3, ctypes.c_uint64(0), b, 256) > 0 else 0


def program(pid):
    b = ctypes.create_string_buffer(4096)
    return b.value.decode(errors='replace') if lib.proc_pidpath(pid, b, 4096) > 0 else ''


def everyone():
    pids = (ctypes.c_int * 8192)()
    return [p for p in pids[:lib.proc_listallpids(pids, ctypes.sizeof(pids))] if p > 1]


class Watch:
    """Looks at a command's processes while it runs. Servers that outlive it are known by their program, which is below `servers`."""

    def __init__(self, servers):
        self.servers = os.path.realpath(servers) + '/' if servers else None
        self.peak = self.biggest = 0
        self.known = {}
        self.over = threading.Event()
        # What servers did before doesn't count.
        self.before = {p: self.time_of(p) for p in everyone() if self.is_server(p)}
        self.after = {}

    def is_server(self, pid):
        return bool(self.servers) and program(pid).startswith(self.servers)

    def time_of(self, pid):
        u = usage(pid)
        return (u.user + u.system) * timebase.numer / timebase.denom / 1e9 if u else 0

    def belongs(self, pid, top):
        path = []
        while pid > 1 and pid not in self.known:
            path.append(pid)
            if pid == top or self.is_server(pid):
                self.known[pid] = True
                break
            pid = parent(pid)
        answer = self.known.get(pid, False)
        for p in path:
            self.known[p] = answer
        return answer

    def look(self, top):
        while not self.over.wait(0.1):
            sizes = []
            for p in everyone():
                if self.belongs(p, top):
                    u = usage(p)
                    if u:
                        sizes.append(u.footprint)
                        if p in self.before or self.is_server(p):
                            self.after[p] = (u.user + u.system) * timebase.numer / timebase.denom / 1e9
            self.peak = max(self.peak, sum(sizes))
            self.biggest = max([self.biggest] + sizes)

    def servers_time(self):
        return sum(t - self.before.get(p, 0) for p, t in self.after.items())


def measured(words, folder, env, servers):
    """Runs a command. Seconds, seconds of processors, the most memory of all its processes and of one in GB, whether it went well, and its output."""
    watch = Watch(servers)
    start = time.monotonic()
    child = subprocess.Popen(words, cwd=folder, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    looker = threading.Thread(target=watch.look, args=(child.pid,))
    looker.start()
    text = child.stdout.read().decode(errors='replace')
    _, status, used = os.wait4(child.pid, 0)
    wall = time.monotonic() - start
    child.returncode = os.waitstatus_to_exitcode(status)
    watch.over.set()
    looker.join()
    return {'wall': round(wall, 3), 'cpu': round(used.ru_utime + used.ru_stime + watch.servers_time(), 2), 'peak': round(watch.peak / 2**30, 2), 'biggest': round(watch.biggest / 2**30, 2), 'ok': child.returncode == 0}, text


# ---- Changes ----

class Sources:
    """The files that changes are made in, and what they were."""

    def __init__(self, project):
        self.project = project
        self.was = {}
        self.now = {}
        self.count = int(time.time()) % 100000

    def read(self, name):
        if name not in self.was:
            with open(os.path.join(self.project, name)) as f:
                self.was[name] = self.now[name] = f.read()
        return self.now[name]

    def write(self, name, text):
        self.now[name] = text
        with open(os.path.join(self.project, name), 'w') as f:
            f.write(text)

    def put_back(self):
        for name, text in self.was.items():
            if self.now[name] != text:
                self.write(name, text)

    def change(self, step, leaf):
        self.count += 1
        n = self.count
        if step == 'leaf':
            text = self.read(leaf).split('\n-- For cubix.py\n')[0].rstrip('\n')
            self.write(leaf, '%s\n\n-- For cubix.py\nforCubixPy :: Int -> Int\nforCubixPy n = n + %d\n' % (text, n))
            return
        text = self.read(CORE)
        if step == 'function':
            text, done = re.subn(r'(?m)^ppLabel \(Label n\) = .*$', 'ppLabel (Label n) = show (n + %d - %d)' % (n, n), text)
        elif step == 'added':
            text = re.sub(r'(?m)^ *, forCubixPy\d+\n', '', text).split('\n-- For cubix.py\n')[0].rstrip('\n')
            text, done = re.subn(r'(?m)^( *), ppLabel\b', lambda m: '%s, forCubixPy%d\n%s' % (m[1], n, m[0]), text)
            text += '\n\n-- For cubix.py\nforCubixPy%d :: Int -> Int\nforCubixPy%d n = n + 1\n' % (n, n)
        else:
            kind = 'Word' if '_attrTag   :: !Int' in text else 'Int'
            text = re.sub(r'(?m)^ *, _attrTag .*\n', '', text)
            text, done = re.subn(r'(?m)^( *), _attrSpan  :: .*$', lambda m: '%s\n%s, _attrTag   :: !%s' % (m[0], m[1], kind), text)
            text, also = re.subn(r'(?m)^labelToAttrs \(x :&: l\) = .*$', 'labelToAttrs (x :&: l) = x :&: Attrs l Nothing %d' % n, text)
            done = min(done, also)
        if done != 1:
            sys.exit('%s is not what I expected' % CORE)
        self.write(CORE, text)


def main():
    options = {'fhc': os.path.join(ROOT, 'out/fhc'), 'home': ROOT, 'cabal': None, 'store': None, 'ways': 'exact', 'commands': ','.join(c for c in COMMANDS if c != 'all'), 'steps': ','.join(STEPS), 'rounds': '3', 'out': None}
    args, rest = sys.argv[1:], []
    while args:
        word = args.pop(0)
        if word.startswith('--') and word[2:] in options and args:
            options[word[2:]] = args.pop(0)
        else:
            rest.append(word)
    if len(rest) != 1 or not os.path.isfile(os.path.join(rest[0], CORE)):
        sys.exit(__doc__)
    project = os.path.realpath(rest[0])
    cache = os.environ.get('FHC_CACHE')
    sources = Sources(project)
    out = open(options['out'], 'a') if options['out'] else None

    def run(way, command, step, n):
        words, leaf = COMMANDS[command]
        env = dict(os.environ)
        for name in [name for name in env if name.startswith('FHC_') and name != 'FHC_CACHE']:
            del env[name]
        env['FHC_HOME'] = os.path.abspath(options['home'])
        # Without the modules that builds in other folders have left.
        env['FHC_SHARE'] = 'off'
        if way == 'cabal':
            full = [options['cabal'], '--store-dir=' + options['store'], 'build', *words]
        else:
            env['FHC_COMPILER'] = {'exact': 'exact', 'fast': 'own', 'ghc': 'ghc'}[way]
            full = [options['fhc'], 'build', *words]
        if step == 'first':
            if cache:
                subprocess.run(['pkill', '-f', re.escape(os.path.realpath(cache).replace('/private/tmp', '/tmp')) + r'/.*/(Server/Server|Splice/Splice) '])
            for name in os.listdir(os.path.join(project, 'dist-newstyle')) if os.path.isdir(os.path.join(project, 'dist-newstyle')) else []:
                # The sources of packages from git stay.
                if name != 'src':
                    shutil.rmtree(os.path.join(project, 'dist-newstyle', name))
        elif step != 'nothing':
            sources.change(step, leaf)
        found, text = measured(full, project, env, None if way == 'cabal' else cache)
        found.update(way=way, command=command, step=step, round=n)
        by_ghc = re.findall(r'(?m)^GHC compiles .*', text)
        if way == 'exact' and by_ghc:
            found['ghc'] = len(by_ghc)
        found['compiled'] = len(set(re.findall(r'(?m)^\[ *\d+ of +\d+\] Compiling (\S+)', text)))
        if out:
            out.write(json.dumps(found) + '\n')
            out.flush()
        if not found['ok']:
            print('%s %s %s failed:\n%s' % (way, command, step, text[-3000:]), flush=True)
        for line in by_ghc[:5]:
            print('  ' + line[:200], flush=True)
        return found

    print('%-7s %-9s %-9s %21s %9s %10s %9s %8s' % ('who', 'command', 'after', 'seconds', 'processor', 'memory GB', 'biggest', 'modules'), flush=True)
    try:
        for way in options['ways'].split(','):
            for command in options['commands'].split(','):
                for step in options['steps'].split(','):
                    rounds = 1 if step in ('first', 'nothing') else int(options['rounds'])
                    all_ = [run(way, command, step, n) for n in range(rounds)]
                    walls = sorted(f['wall'] for f in all_)
                    middle = lambda key: statistics.median(f[key] for f in all_)
                    spread = '' if rounds == 1 else ' (%.2f to %.2f)' % (walls[0], walls[-1])
                    print('%-7s %-9s %-9s %21s %9.1f %10.2f %9.2f %8d' % (way, command, step, '%.2f%s' % (statistics.median(walls), spread), middle('cpu'), max(f['peak'] for f in all_), max(f['biggest'] for f in all_), middle('compiled')), flush=True)
                    if not all(f['ok'] for f in all_):
                        break
                sources.put_back()
    finally:
        sources.put_back()


main()
