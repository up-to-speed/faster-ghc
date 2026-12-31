#!/usr/bin/env python3
"""snapshot.py: builds the packages of a Stackage snapshot with fhc, compares each module with what GHC makes of it, and runs the packages' tests.

snapshot.py fetch                       gets the snapshot's lists, its packages and the index of Hackage: 1.5 GB
snapshot.py order [N]                   the packages in the order of their turns, with how many others need each
snapshot.py run [OPTION..] [NAME..]     builds those packages, or the next ones that nobody has built, and prints a line about each
    --compare           compiles every module that fhc compiled with `ghc -c`, too, and compares the files
    --most N            compares at most N modules of each package: always the same ones, chosen by chance
    --tests             runs the test suites; what fails runs again as GHC builds it
    --plan              has the real cabal plan each package, too, and compares the plans
    --times             has fhc and the real cabal build each package again and measures how long both take (times.py)
    --semaphore         with --times: also how long cabal takes with its option of this name, which lets GHC compile the modules of a component side by side
    --keep-times        keeps the times of the result before, even if they were taken with another fhc, and notes with which. For comparing files again after a repair
    --fhc-times         with --times: only fhc builds again, and cabal's times stay those of the result before. For a later version of fhc
    --keep-files        with --compare: doesn't compare again what has been compared with this fhc already, and keeps the result. For taking the times of such packages
    --with OPTION       gives GHC this option, too, for the modules of the package. The results go into a folder of their own beside results/ and don't count for the report.
                        With `--with -ddump-splices --with -ddump-to-file` and --compare the files with dumps are compared, too
    --optimized         has fhc build the package with `-O1`, which also obeys what the package itself says about optimization. The packages that it needs stay as they are.
                        These results go into a folder of their own, too
    --minutes M         begins nothing new after M minutes (default: 1)
    --first N           only the first N packages of the order
    --again [STATE..]   those that another fhc has left in one of these states, such as `failed`; without a state all that it has built. With --compare, `uncompared` are
                        those of which not so many modules have been compared yet, also if this fhc has built them: in turn the one that the most others need
                        and the one with the most modules. With --times, they are those without times, too
    -j N                processes at once for each package (default: 2)
    --limit S           seconds that one command may take (default: 900)
    --suite S           seconds that a test suite may take (default: 60)
    --memory GB         memory that all processes of one command may take together (default: 8)
    --keep              leaves a package's folder in work/, with all logs
snapshot.py show [STATE|NAME..]         the results: a line for each package, or all about those named
snapshot.py in NAME COMMAND..           runs a command in the folder of a package that `run --keep` has left, in its sandbox and with its environment; `fhc` is the fhc to test
snapshot.py report [--write]            the numbers and tables. --write puts them into docs/packages.md: this platform's numbers beside those of the others, and the tables if it's a Mac

`plans.py` compares the plans for all packages of the snapshot, without building any.

Several `run` can work side by side; each package is one's own. A result is a file in results/, so a run that is stopped goes on where it was.

Everything is in $FHC_SNAPSHOT_PLACE (default: /tmp/fhc-snapshot): list/ (what Stackage says), home/ (a home folder with the index and the packages),
cache/ (fhc's own files with the packages that others need, about 3 MB for each package in the snapshot), work/ and results/.
$FHC_SNAPSHOT names the snapshot (default: lts-23, the last one for GHC 9.8.4), $FHC_PROGRAM the fhc to test (default: out/fhc), $FHC_SNAPSHOT_PATH folders for PATH, such
as those of pkg-config and other programs that packages look for. GHC 9.8.4 and cabal 3.14.1.0 have to be on PATH or there.

The packages are other people's programs. On a Mac, all that happens with one of them happens in one sandbox, which `run` starts for it: without network except for servers that it
starts itself, with write access only to the package's folder and the cache, without a look at your home folder, and with signals only for processes in the same sandbox."""
import calendar, ctypes, errno, glob, hashlib, json, mmap, os, platform, re, shutil, signal, socket, subprocess, sys, tempfile, threading, time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
MORE_PATH = os.environ.get('FHC_SNAPSHOT_PATH') or ''
os.environ['PATH'] = f'{MORE_PATH}:{os.environ["PATH"]}'.strip(':')
sys.path.insert(0, HERE)
import calls, each, times

PLACE = os.path.realpath(os.environ.get('FHC_SNAPSHOT_PLACE') or '/tmp/fhc-snapshot')
SNAPSHOT = os.environ.get('FHC_SNAPSHOT') or 'lts-23'
FHC = os.path.realpath(os.environ.get('FHC_PROGRAM') or ROOT + '/out/fhc')
LIST, HOME, CACHE, WORK, RESULTS, PLANS = (os.path.join(PLACE, x) for x in ('list', 'home', 'cache', 'work', 'results', 'plans.json'))
HACKAGE = HOME + '/.cache/cabal/packages/hackage.haskell.org'
INDEX = HACKAGE + '/01-index.tar'
MAC = sys.platform == 'darwin'
LOCALE = 'en_US.UTF-8' if MAC else 'C.UTF-8'


# The snapshot: what is in it, and in which order.

# What the package's description says to switch on if the C library is as Homebrew has it: its GTK 2 knows no X11.
FLAGS_ON_A_MAC = {'gtk': {'have-quartz-gtk': True}}

# A test of theirs looks at what GHC's optimizer makes of the code, so they need optimized packages. For all others fhc is told to build plain ones only, which saves space.
WITH_OPTIMIZED = {'fast-xml'}


def flags_here():
    """The same for a project whose versions the solver chooses. A constraint for a package that it doesn't need does nothing."""
    return ''.join(f'constraints: any.{n} {"+" if on else "-"}{flag}\n' for n, flags in FLAGS_ON_A_MAC.items() for flag, on in flags.items()) if MAC else ''


class Snapshot:
    """What Stackage says about its packages (`list/snapshot.json`)."""
    def __init__(self):
        try: about = json.loads(read(LIST + '/snapshot.json'))
        except OSError: sys.exit(f'{LIST} has no list of packages. `snapshot.py fetch` gets it.')
        self.name, self.ghc, self.time = about['name'], about['ghc'], about['time']
        self.packages = about['packages']          # NAME: {version, depends, needed_by, build_type, kinds}
        self.pinned = self.packages                # those whose versions every project has to take
        self.flags, self.skipped = {**about['flags'], **(FLAGS_ON_A_MAC if MAC else {})}, about['skipped']
        self.installed = about['installed']
        self.order = sorted(self.packages, key=lambda n: (-self.packages[n]['needed_by'], n.lower()))

    def pins(self, name):
        """Constraints for a project with the package `name`: the versions and flags that Stackage has chosen, for programs that packages use while they are built, too. The package itself is
        built also if GHC has it."""
        lines = [f'any.{n} =={p["version"]}' for n, p in self.pinned.items()] + [f'any.{n} installed' for n in self.installed if n != name]
        lines += [f'any.{n} {"+" if on else "-"}{flag}' for n, flags in self.flags.items() if n in self.pinned for flag, on in flags.items()]
        return 'constraints:\n    ' + ',\n    '.join(lines) + '\n'

    def seen(self, name):
        """The time whose Hackage a project with the package `name` sees."""
        return self.time

    def widest_first(self, order):
        """Packages in turn from two lists, so that the numbers mean something if the comparison stops early: those that the most others need, and those with the most modules."""
        known = results()
        largest = sorted(order, key=lambda n: -known.get(n, {}).get('modules', 0))
        return list(dict.fromkeys(n for pair in zip(order, largest) for n in pair))


def fetch():
    """Gets what isn't there yet."""
    for d in (LIST, HACKAGE, CACHE, WORK, RESULTS): os.makedirs(d, exist_ok=True)
    def get(url, name):
        to = os.path.join(LIST, name)
        if not os.path.exists(to): subprocess.run(['curl', '-fsSL', '--retry', '3', '-o', to + '.part', url], check=True); os.rename(to + '.part', to)
        return read(to).decode()
    newest = json.loads(get('https://www.stackage.org/download/lts-snapshots.json', 'lts-snapshots.json')).get(SNAPSHOT, SNAPSHOT)
    major, minor = re.fullmatch(r'lts-(\d+)\.(\d+)', newest).groups()
    raw = 'https://raw.githubusercontent.com/commercialhaskell/'
    snapshot = get(f'{raw}stackage-snapshots/master/lts/{major}/{minor}.yaml', newest + '.yaml')
    pins = get(f'https://www.stackage.org/{newest}/cabal.config', 'cabal.config')
    curated = get(f'{raw}lts-haskell/master/build-constraints/lts-{major}-build-constraints.yaml', 'build-constraints.yaml')
    packages = dict(re.fullmatch(r'(.+)-([0-9.]+)', p).groups() for p in re.findall(r'^- hackage: ([^@\s]+)', snapshot, re.M))
    wanted = [(n, v) for n, v in packages.items() if not os.path.exists(archive(n, v))]
    if wanted:
        print(f'{len(wanted)} packages to fetch', flush=True)
        for n, v in wanted: os.makedirs(os.path.dirname(archive(n, v)), exist_ok=True)
        with tempfile.NamedTemporaryFile('w', suffix='.curl') as f:
            for n, v in wanted: f.write(f'url = "https://hackage.haskell.org/package/{n}-{v}/{n}-{v}.tar.gz"\noutput = "{archive(n, v)}"\n')
            f.flush()
            subprocess.run(['curl', '-fsSL', '--retry', '3', '--parallel', '--parallel-max', '8', '--config', f.name], check=True)
    if not os.path.exists(INDEX): subprocess.run([FHC, 'update'], env=environment(PLACE, HOME, **{k: v for k, v in os.environ.items() if k in ('https_proxy', 'http_proxy')}), check=True)
    published = re.search(r'^publish-time: (\S+?)(?:\.\d+)?Z', snapshot, re.M)[1] + 'Z'
    descriptions = Descriptions(packages, published)
    wrong = [f'{n}-{v}' for n, v in packages.items() if hashlib.sha256(read(archive(n, v))).hexdigest() != descriptions.archive_hash.get(n)]
    if wrong: sys.exit('These archives are not what the index of Hackage says; delete them and fetch again: ' + ' '.join(wrong))
    about = {n: description(descriptions.text[n]) for n in packages}
    count_dependents(about)
    skipped = {what: yaml_list(curated, key) for what, key in {
        'packages': 'skipped-builds', 'tests': 'skipped-tests', 'benchmarks': 'skipped-benchmarks', 'failing tests': 'expected-test-failures', 'failing benchmarks': 'expected-benchmark-failures'}.items()}
    write(LIST + '/snapshot.json', json.dumps({
        'name': newest, 'ghc': re.search(r'^  compiler: ghc-(\S+)', snapshot, re.M)[1], 'time': published, 'flags': yaml_flags(snapshot), 'skipped': skipped,
        'installed': re.findall(r'^[\w: ]*?([\w-]+) installed', pins, re.M), 'packages': {n: dict(version=v, **about[n]) for n, v in packages.items()}}, indent=1))
    print(f'{newest}: {len(packages)} packages')


def archive(name, version): return f'{HACKAGE}/{name}/{version}/{name}-{version}.tar.gz'


def yaml_flags(text):
    """`flags:` of a snapshot: package, flag, whether it is on."""
    found, name = {}, ''
    for line in re.search(r'^flags:\n((?: .*\n)*)', text, re.M)[1].splitlines():
        if m := re.fullmatch(r'  (\S+):', line): name = m[1]
        elif m := re.fullmatch(r'    (\S+): (true|false)', line): found.setdefault(name, {})[m[1]] = m[2] == 'true'
    return found


def yaml_list(text, key):
    """The names below `key:`, one in each line, with remarks between them."""
    part = re.search(rf'^{key}:\n((?:(?: .*|#.*|)\n)*)', text, re.M)
    return re.findall(r'^ +- "?([\w-]+)', part[1], re.M) if part else []


class Descriptions:
    """The `.cabal` files that the packages had at a time, from the index, with the hashes of their archives."""
    def __init__(self, packages, until):
        self.text, self.archive_hash, self.newest = {}, {}, 0
        latest = calendar.timegm(time.strptime(until, '%Y-%m-%dT%H:%M:%SZ'))
        with open(INDEX, 'rb') as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as data:
            at = 0
            while at + 512 <= len(data):
                head = data[at:at + 512]
                if head[0] == 0: break
                size = int(head[124:135], 8)
                self.newest = max(self.newest, int(head[136:147], 8))
                parts = b'/'.join(p for p in (head[345:500].rstrip(b'\0'), head[:100].rstrip(b'\0')) if p).decode(errors='replace').split('/')
                if len(parts) == 3 and packages.get(parts[0]) == parts[1]:
                    if parts[2] == 'package.json':
                        self.archive_hash[parts[0]] = json.loads(data[at + 512:at + 512 + size])['signed']['targets'][f'<repo>/package/{parts[0]}-{parts[1]}.tar.gz']['hashes']['sha256']
                    elif int(head[136:147], 8) <= latest: self.text[parts[0]] = data[at + 512:at + 512 + size].decode(errors='replace')
                at += 512 + (size + 511) // 512 * 512


def description(text):
    """What a `.cabal` file says, as far as this needs it: which packages its library and programs depend on in some case, and what kinds of components it has."""
    kinds, depends, build_type = {}, set(), 'Simple'
    part, field, depth = '', '', 0
    for line in text.replace('\t', '        ').splitlines():
        words = line.strip()
        if not words or words.startswith('--'): continue
        indent = len(line) - len(line.lstrip())
        if m := re.fullmatch(r'(library|executable|test-suite|benchmark|foreign-library|common|flag|source-repository|custom-setup)\b *(.*?) *\{?', words, re.I) if indent == 0 else None:
            part, field = m[1].lower(), ''
            kind = 'sublibrary' if part == 'library' and m[2] else part
            if part not in ('common', 'flag', 'source-repository'): kinds[kind] = kinds.get(kind, 0) + 1
            continue
        if m := re.match(r'([A-Za-z][\w-]*) *: *(.*)', words) if not field or indent <= depth else None: field, depth, words = m[1].lower(), indent, m[2]
        elif field and indent <= depth: field = ''
        if field == 'build-type': build_type = words.capitalize() or build_type
        if field == 'type' and part == 'test-suite' and words.startswith('detailed'): kinds['detailed test-suite'] = kinds.get('detailed test-suite', 0) + 1
        if field in ('build-depends', 'build-tool-depends') and part in ('library', 'executable', 'foreign-library', 'common', ''):
            depends.update(re.findall(r'(?:^|,) *([A-Za-z0-9][\w-]*)', re.sub(r'\{[^}]*\}?', '', words)))
    return {'depends': sorted(depends), 'kinds': kinds, 'build_type': build_type}


def count_dependents(about):
    """How many packages need each one, directly or through others."""
    above = {n: set() for n in about}
    for n, a in about.items():
        for d in a['depends']:
            if d in above and d != n: above[d].add(n)
    for n in about:
        seen, rest = set(), [n]
        while rest:
            for x in above[rest.pop()]:
                if x not in seen: seen.add(x); rest.append(x)
        about[n]['needed_by'] = len(seen - {n})


# Commands: what they may do, how long, and with how much memory.

def environment(folder, home, **more):
    """What a command that starts in `folder` sees of ours: a home folder, and nothing that says who we are. `USER` names the folder of fhc's sockets. A shell would set `PWD`; some splices read it."""
    path = [os.path.dirname(tool('ghc')), *filter(None, MORE_PATH.split(':')), os.path.dirname(tool('cabal')), '/usr/bin', '/bin', '/usr/sbin', '/sbin']
    kept = {k: os.environ[k] for k in ('PKG_CONFIG_PATH', 'C_INCLUDE_PATH', 'CPLUS_INCLUDE_PATH', 'LIBRARY_PATH', 'HASKELL_GI_GIR_SEARCH_PATH', 'HASKELL_GI_TYPELIB_SEARCH_PATH', 'DEVELOPER_DIR', 'SDKROOT') if k in os.environ}
    # The typelibs of GTK and others name their libraries without a folder.
    if MAC and 'LIBRARY_PATH' in kept: kept['DYLD_FALLBACK_LIBRARY_PATH'] = kept['LIBRARY_PATH'] + ':/usr/local/lib:/usr/lib'
    return {**kept, 'PATH': ':'.join(dict.fromkeys(path)), 'PWD': folder, 'HOME': home, 'USER': user(folder), 'LOGNAME': user(folder), 'TMPDIR': folder + '/tmp', 'LANG': LOCALE, 'LC_ALL': LOCALE,
            'TERM': 'dumb', 'FHC_CACHE': CACHE, 'FHC_SHARE': 'off', 'FHC_BUNDLE': 'off', 'FHC_PACKAGES': 'plain', 'HSPEC_SEED': '1', 'TASTY_QUICKCHECK_REPLAY': '1', **more}


def user(folder): return 'snapshot-' + hashlib.sha256(folder.encode()).hexdigest()[:8]


def tool(name):
    """The real program of this name. A folder of fhc's own stand-ins doesn't count."""
    for d in filter(None, os.environ['PATH'].split(':')):
        p = os.path.join(d, name)
        if os.access(p, os.X_OK) and not os.path.realpath(d).startswith(ROOT + '/bin') and not os.path.exists(os.path.join(d, 'fhc')): return p
    sys.exit(f'{name} is not on PATH.')


def services():
    """Those ports of databases and the like where something listens on this machine. Tests of clients delete what they find, and on Linux no sandbox keeps them from it."""
    taken = []
    for port in (1433, 1521, 2181, 2379, 3306, 4222, 5432, 5672, 6379, 6432, 7687, 8086, 8123, 9042, 9092, 9200, 11211, 15672, 27017, 28015):
        for family, host in ((socket.AF_INET, '127.0.0.1'), (socket.AF_INET6, '::1')):
            with socket.socket(family) as s:
                try: s.bind((host, port))
                except OSError as e:
                    if e.errno == errno.EADDRINUSE and port not in taken: taken.append(port)
    return taken


def taken():
    """The ports where something listens on this Mac now: a program of this user, or a database at its usual port. A package's own servers aren't there yet, so all of these are none of
    its business. (From Python, macOS's `netstat` prints nothing.)"""
    text = subprocess.run(['/usr/sbin/lsof', '-nP', '-iTCP', '-sTCP:LISTEN', '-Fn'], capture_output=True, text=True).stdout
    return sorted({int(port) for port in re.findall(r'^n.*:(\d+)$', text, re.M)} | set(services()))


def profile(folder):
    """The rules of macOS's sandbox for all that happens with a package. The last one that fits counts, but one for `file-read-data` or `network-outbound` before one with a star.
    Apple's `git` and `cc` keep a small file `xcrun_db`. Without it `git` says so, with a random name in it, and some packages have what it says in their programs."""
    home = os.path.realpath(os.path.expanduser('~'))
    ours = [p for p in (ROOT, os.path.dirname(os.path.dirname(FHC)), PLACE, os.path.realpath(sys.base_prefix)) if p.startswith(home + '/')]
    places = lambda paths: ' '.join(f'(subpath "{p}")' for p in paths)
    own = places([folder, CACHE, '/private/tmp/fhc-' + user(folder)])
    others = ' '.join(f'(remote ip "localhost:{port}")' for port in taken())
    return f"""(version 1)
(allow default)
(deny network*)
(allow network-bind network-inbound (local ip "localhost:*"))
(allow network-outbound (remote ip "localhost:*"))
{f"(deny network-outbound {others})" if others else ''}
(allow network-bind network-inbound network-outbound {own})
(allow network-outbound (literal "/private/var/run/mDNSResponder"))
(deny file-write*)
(allow file-write* {own} (regex #"^/dev/") (regex #"^/private/var/folders/.*/xcrun_db[^/]*$"))
(deny file-read-data {places([home])})
{f"(allow file-read-data {places(ours)})" if ours else ''}
(deny signal)
(allow signal (target same-sandbox))
(deny appleevent-send)
(deny mach-lookup (global-name "com.apple.pasteboard.1") (global-name "com.apple.windowserver.active") (global-name "com.apple.coreservices.launchservicesd")
    (global-name "com.apple.audio.audiohald") (global-name "com.apple.speech.synthesis.console") (global-name "com.apple.usernoted.client"))
(deny process-exec {' '.join(f'(literal "{p}")' for p in ('/bin/launchctl', *('/usr/bin/' + n for n in ('open', 'osascript', 'pbcopy', 'pbpaste', 'say', 'security', 'pkill', 'killall'))))})
"""


class Ran:
    """How a command went. `why` says what ended it if it didn't end itself."""
    def __init__(self, code, seconds, processor, text, why): self.code, self.seconds, self.processor, self.text, self.why = code, seconds, processor, text, why


class Limits:
    seconds, suite, memory = 900, 60, 8 << 30


def run(words, cwd, env, log, seconds=None):
    """Runs a command in a process group of its own, which ends as a whole when the command takes too long, when its processes take too much memory, or when nobody waits for this
    program any more."""
    began, before, why = time.time(), os.times(), ''
    with open(log, 'wb') as out:
        child = subprocess.Popen(words, cwd=cwd, env=env, stdin=subprocess.DEVNULL, stdout=out, stderr=subprocess.STDOUT, start_new_session=True)
        group = Group(child.pid)
        # `child.wait(0.5)` would look only every 50 ms whether the command has ended.
        waiting = threading.Thread(target=child.wait, daemon=True)
        waiting.start()
        while True:
            waiting.join(0.5)
            if not waiting.is_alive(): break
            if time.time() - began > (seconds or Limits.seconds): why = f'took more than {seconds or Limits.seconds} s'
            elif (taken := group.memory()) > Limits.memory: why = f'took {taken / 2**30:.1f} GB of memory'
            if os.getppid() == 1: group.end(); sys.exit('Whoever started this is gone.')
            if why: group.end(); waiting.join(); break
        took = time.time() - began
        group.end()
    after = os.times()
    text = read(log).decode(errors='replace')
    return Ran(child.returncode, took, after.children_user + after.children_system - before.children_user - before.children_system, text, why)


class Usage(ctypes.Structure):
    """`rusage_info_v0`"""
    _fields_ = [('uuid', ctypes.c_uint8 * 16)] + [(n, ctypes.c_uint64) for n in ('user', 'system', 'idle', 'interrupt', 'pageins', 'wired', 'resident', 'footprint', 'start', 'exit')]


class Group:
    """The processes of a command."""
    def __init__(self, leader): self.leader, self.seen = leader, {}

    def memory(self):
        """What they take together. macOS makes everybody wait who asks about a process that is just starting, so each is left alone for its first two seconds."""
        now, total = time.time(), 0
        for pid in self.members():
            if now - self.seen.setdefault(pid, now) > 2: total += footprint(pid)
        return total

    def members(self):
        if MAC:
            pids = (ctypes.c_int * 4096)()
            return [p for p in pids[:max(libproc.proc_listpgrppids(self.leader, pids, ctypes.sizeof(pids)), 0)] if p > 1]
        return [int(p) for p in os.listdir('/proc') if p.isdigit() and group_of(p) == self.leader]

    def end(self):
        # To the system, 0 is this program's own group, and with 1 it would be all processes of the user.
        if self.leader <= 1: return
        for _ in range(3):
            try: os.killpg(self.leader, signal.SIGKILL)
            except OSError: return
            time.sleep(0.05)


libproc = ctypes.CDLL('/usr/lib/libproc.dylib') if MAC else None


def programs():
    """All processes, with the files of their programs as far as that is known."""
    if not MAC:
        for p in filter(str.isdigit, os.listdir('/proc')):
            try: yield int(p), os.readlink(f'/proc/{p}/exe')
            except OSError: pass
        return
    pids, name = (ctypes.c_int * 16384)(), ctypes.create_string_buffer(4096)
    for p in pids[:max(libproc.proc_listallpids(pids, ctypes.sizeof(pids)), 0)]:
        if p > 1 and libproc.proc_pidpath(p, name, 4096) > 0: yield p, name.value.decode(errors='replace')


def group_of(pid):
    try: return int(read(f'/proc/{pid}/stat').rsplit(b')', 1)[1].split()[2])
    except (OSError, ValueError): return 0


def footprint(pid):
    if MAC:
        u = Usage()
        return u.footprint if libproc.proc_pid_rusage(pid, 0, ctypes.byref(u)) == 0 else 0
    try: return int(read(f'/proc/{pid}/statm').split()[1]) * 4096
    except (OSError, ValueError): return 0


# One package.

class Turn:
    """A package's turn: a folder for it alone, and a sandbox around all that happens there."""
    def __init__(self, snapshot, name):
        self.name, self.id = name, f'{name}-{snapshot.packages[name]["version"]}'
        self.folder = os.path.join(WORK, self.id)

    def claim(self):
        """Makes the folder. False if another run works there."""
        while True:
            try: os.mkdir(self.folder); break
            except FileExistsError:
                try: owner = int(read(self.folder + '/owner'))
                except (OSError, ValueError): owner = 0 if time.time() - os.path.getmtime(self.folder) > 60 else -1
                if owner < 0 or owner and is_alive(owner): return False
                shutil.rmtree(self.folder)
        write(self.folder + '/owner', str(os.getpid()))
        return True

    def take(self, words, keep, program=os.path.abspath(__file__)):
        """Has a program work on the package in the sandbox, with these options. What it has written into result.json."""
        f = self.folder
        write(f + '/sandbox', profile(f))
        os.mkdir(f + '/home')
        env = environment(f, f + '/home', FHC_SNAPSHOT=SNAPSHOT, FHC_SNAPSHOT_PLACE=PLACE, FHC_SNAPSHOT_PATH=MORE_PATH, FHC_PROGRAM=FHC,
                          **{k: v for k, v in os.environ.items() if k in ('FHC_SLOW_CORES', 'TIMES_ON_BATTERY')})
        began, enter = time.strftime('%Y-%m-%d %H:%M:%S'), ['/usr/bin/sandbox-exec', '-f', f + '/sandbox'] if MAC else []
        done = subprocess.run([*enter, sys.executable, '-I', program, 'work', self.name, *words], cwd=f, env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, errors='replace')
        result = read_json(f + '/result.json', None) or {'package': self.id, 'fhc': program_hash(), 'began': began, 'state': 'lost', 'why': (done.stdout + done.stderr)[-2000:]}
        if not keep:
            for d in ('/private/tmp/fhc-' + user(f), f): shutil.rmtree(d, ignore_errors=True)
        return result


# What the solver says about a version that it can't take because of what another package asks for, whichever of the two it has chosen first
CONFLICT = re.compile(r'(?:rejecting: |conflict: )([A-Za-z][\w-]*?)(?:-|; |==)(\d[\d., ]*?)(?:/installed\S*?)?(?: \(conflict: |, )([A-Za-z][\w-]*) => ([A-Za-z][\w-]*)')


class Package:
    """Works on one package, inside of its sandbox, and notes in `result` what comes of it."""
    def __init__(self, snapshot, name, options):
        self.snapshot, self.name, self.options = snapshot, name, options
        self.about = snapshot.packages[name]
        self.id = f'{name}-{self.about["version"]}'
        self.folder = os.path.join(WORK, self.id)
        self.first, self.loose = [], set()
        # fhc leaves a package with another build type to its own cabal. What such packages need is built only once for all of them, in this store.
        self.store = [] if self.about['build_type'] == 'Simple' else [f'--store-dir={CACHE}/original']
        self.level = ['-O1'] if options.optimized else []
        # The calls of `ghc` by cabal, and the modules that these have compiled
        self.calls, self.called = self.folder + '/log/calls', []
        self.result = {'package': self.id, 'fhc': program_hash(), 'began': time.strftime('%Y-%m-%d %H:%M:%S'), 'state': ''}

    def work(self):
        try:
            if self.prepare() and self.build(): self.look_closer()
        finally:
            if not self.options.keep: self.clean()
            self.end_programs()
        write(self.folder + '/result.json', json.dumps(self.result, indent=1))

    def prepare(self):
        """Unpacks the package. Not even cabal can do that with a few that have symbolic links to folders."""
        f = self.folder
        for d in ('tmp', 'log', 'home/.cache/cabal', 'home/.config', '/private/tmp/fhc-' + user(f) if MAC else 'sockets'): os.makedirs(os.path.join(f, d), exist_ok=True)
        os.symlink(HOME + '/.cache/cabal/packages', f + '/home/.cache/cabal/packages')
        # The `Setup.hs` of madlang adds a line to it.
        write(f + '/home/.bashrc', '')
        got = self.command('unpack', [FHC, 'get', self.id, '--index-state=' + self.snapshot.seen(self.name)])
        if got.code: self.result.update({'state': 'no plan', 'why': 'cabal cannot unpack it:\n' + message(got.text)})
        return not got.code

    def archives(self):
        """The archives of other packages that the project names, so that their descriptions are those that were first published"""
        return [f'home/.cache/cabal/packages/hackage.haskell.org/{n}/{v}/{n}-{v}.tar.gz' for n in self.first if n != self.name for v in [self.snapshot.packages[n]['version']]]

    def project(self, tests, benchmarks):
        """The project is the package alone. All that it needs comes from the snapshot, and nothing is optimized."""
        more = f'package {self.name}\n    ghc-options: {" ".join(self.options.more)}\n' if self.options.more else ''
        if self.loose: more += ''.join(f'{field}: {", ".join(f"{user}:{used}" for user, used in sorted(self.loose))}\n' for field in ('allow-newer', 'allow-older'))
        write(self.folder + '/cabal.project', f'packages: {" ".join([self.id, *self.archives()])}\nindex-state: {self.snapshot.seen(self.name)}\noptimization: False\ntests: {tests}\nbenchmarks: {benchmarks}\n'
              f'package *\n    optimization: False\n{more}{self.snapshot.pins(self.name)}')

    def command(self, name, words, seconds=None, **more):
        if self.name in WITH_OPTIMIZED: more = {'FHC_PACKAGES': 'fast', **more}
        return run(words, self.folder, environment(self.folder, self.folder + '/home', **more), f'{self.folder}/log/{name}', seconds)

    def clean(self):
        """Deletes what fhc has built, and ends its servers."""
        if os.path.isdir(self.folder + '/dist-newstyle'): self.command('clean', [FHC, 'clean'], seconds=60)

    def end_programs(self):
        """Ends programs of the package that have left their process group and still run, and fhc's servers, as far as they are in this sandbox."""
        for pid, file in programs():
            if pid > 1 and file.startswith((self.folder + '/', CACHE + '/') if MAC else self.folder + '/'):
                try: os.kill(pid, signal.SIGKILL)
                except OSError: pass

    def undo_changes(self):
        """Finds the packages whose version bounds leave the library without a plan although Stackage has built these versions together: on Hackage, those who maintain a package can change its
        bounds later. Takes their descriptions as they were first published, and if that isn't enough ignores the bounds. True if there is a plan then."""
        about = self.snapshot.packages
        for _ in range(12):
            self.project(False, False)
            got = self.command('changes', [FHC, 'build', 'all', '--dry-run'], seconds=60)
            if not got.code: return bool(self.first)
            found = {(user, used) for name, versions, user, used in CONFLICT.findall(got.text)
                     if name == used and user in about and (used in self.snapshot.installed or used in about and about[used]['version'] in re.split('[, ]+', versions))} - self.loose
            if not found:
                # What is left is the real reason.
                if self.first: self.result['why'] = message(got.text)
                break
            for user, used in sorted(found):
                if user in self.first: self.loose.add((user, used)); continue
                self.first.append(user)
                if user == self.name:
                    shutil.rmtree(f'{self.folder}/{self.id}')
                    self.command('unpack-first', [FHC, 'get', self.id, '--pristine'])
        self.first, self.loose = [], set()
        return False

    def build(self):
        """Builds all components. If there is no plan even for the library, it undoes changes to version bounds and tries again."""
        done = self.build_most()
        if self.result['state'] == 'no plan' and self.undo_changes():
            for key in ('why', 'original', 'without'): self.result.pop(key, None)
            self.result.update({'state': '', 'first': self.first, 'loose': [f'{user}:{used}' for user, used in sorted(self.loose)]})
            done = self.build_most()
        return done

    def build_most(self):
        """Builds all components. Without the benchmarks if there is no plan with them, or if cabal and GHC can't build them either, and then without the tests. True if that went well."""
        r = self.result
        for tests, benchmarks in ((True, True), (True, False), (False, False)):
            self.project(tests, benchmarks)
            if os.path.exists(self.calls): os.remove(self.calls)
            built = self.command('build', [FHC, *self.store, 'build', 'all', *self.level, '-v2', f'-j{self.options.jobs}'], FHC_GHC_LOG=self.calls, FHC_GHC_WHY='1')
            if not built.code and not built.why: break
            planless = built.code and re.search(r'Could not resolve dependencies|\[Cabal-7107\]', built.text)
            # Without a network here, an archive that `fetch` hasn't got can't be had.
            archive = re.search(r'https?://\S+/([^/\s]+)\.tar\.gz', built.text) if re.search(r'Failed to connect|Could not (?:connect|resolve host)', built.text) else None
            stopped = built.why or archive and f'the archive of {archive[1]} is not there'
            state, why = 'no plan' if planless else 'stopped' if stopped else 'failed', stopped or message(built.text)
            # What stopped fhc says nothing about cabal, which would take longer still.
            original = None if stopped else self.original(['build', 'all', '--dry-run']) if planless else \
                self.lacking(built) or self.with_ours(built) or self.original(['build', 'all', f'-j{self.options.jobs}'])
            if stopped or original and not original['code'] or not benchmarks and not tests: r.update({'state': state, 'why': why, 'original': original}); break
            r.setdefault('without', []).append({'tests': tests, 'benchmarks': benchmarks, 'why': why})
        r.update({'tests': tests, 'benchmarks': benchmarks, 'seconds': round(built.seconds, 2), 'processor': round(built.processor, 2), **told(built.text)})
        # A module that failed in an earlier try, with the benchmarks, has a note, too, but no object.
        notes = [n for n in read_json(self.folder + '/dist-newstyle/fhc/exact/notes.json', {'modules': []})['modules'] if n['object'] or n['boot'] or n['refused']]
        # Those of components that fhc has left to its own cabal
        called = calls.modules_of(self.calls, built.text, self.folder + '/compared') if 'by cabal' in r else []
        self.called = [m for m in called if not m.left]
        r['modules'] = len(notes) + len(called)
        r['by_ghc'] = {f'{n["unit"]} {n["name"]}{" (boot)" if n["boot"] else ""}': re.sub(r'^\S+: ', '', n['why']) or 'fhc sees an error where GHC sees none' for n in notes if n['refused']}
        if called: r['by_ghc'].update({f'{self.id} {name}': why for name, why in calls.BY_GHC.findall(built.text)})
        # Those of a component that has a plugin, for instance. Another component can have a module of the same name.
        r['by_ghc'].update({f'{self.id} {m.name} in {os.path.basename(os.path.dirname(m.object)).removesuffix("-tmp")}': f'it is compiled with {m.left}' for m in called if m.left})
        # What fhc's own compiler said as it stopped
        log = self.folder + '/dist-newstyle/fhc/exact/log'
        if any('crashes' in why for why in r['by_ghc'].values()) and os.path.exists(log): r['crash'] = read(log).decode(errors='replace')[-1500:]
        if r['state']: return False
        r['state'] = 'built'
        r['components'] = self.components()
        return True

    def lacking(self, built):
        """What stands in the way if a module needs a program that isn't there, such as `hspec-discover`, and the package's description doesn't say so. Then cabal needn't be asked: it would first
        compile everything that comes before that module, which can be thousands of others."""
        program = re.search(r'^could not execute: (\S+)', built.text, re.M)
        if not program or shutil.which(program[1], path=environment(self.folder, '')['PATH']): return None
        said = re.findall(r'(?mi)^([ \t]*)build-tool(?:s|-depends)[ \t]*:(.*\n(?:\1[ \t]+.*\n|[ \t]*\n)*)', read(f'{self.folder}/{self.id}/{self.name}.cabal').decode(errors='replace') + '\n')
        if any(program[1] in names for _, names in said): return None
        return {'code': 1, 'seconds': 0, 'why': message(built.text), 'by': f'without {program[1]}, cabal'}

    def with_ours(self, built):
        """What the real cabal says if it gets those packages that fhc has built, provided that it stumbles over the same thing. That takes seconds; from nothing, cabal takes minutes."""
        if self.store: return None
        needed = read_json(self.folder + '/dist-newstyle/fhc/plan.json', {'installed': []})['installed']
        confs = [f for u in needed for f in glob.glob(f'{glob.escape(CACHE)}/store/*/package.db/{glob.escape(u["id"])}.conf')]
        project = times.project(self, times.database(self, confs))
        # Only the package that failed, not others that fhc hadn't built yet
        failed = set(re.findall(r'^Failed to build (\S+?)\.?$', built.text, re.M))
        names = sorted({u['name'] for u in needed if u['id'] in failed}) or ['all']
        got = self.command('original-with', [tool('cabal'), f'--store-dir={CACHE}/original', 'build', *names, *self.level, f'-j{self.options.jobs}', f'--builddir={self.folder}/dist-original', f'--project-file={project}'],
                           seconds=Limits.seconds * 2)
        shutil.rmtree(self.folder + '/dist-original', ignore_errors=True)
        if not got.code or not signs(built.text) & signs(got.text): return None
        return {'code': got.code, 'seconds': round(got.seconds, 2), 'why': message(got.text), 'by': 'cabal, with the packages that fhc has built,'}

    def components(self):
        """The components that the plan has for this package."""
        plan = read_json(self.folder + '/dist-newstyle/cache/plan.json', {'install-plan': []})['install-plan']
        return sorted({c for p in plan if p.get('style') == 'local' and p['pkg-name'] == self.name for c in ([p['component-name']] if 'component-name' in p else p.get('components', {}))})

    def original(self, words):
        """Whether the real cabal, with GHC, can do what fhc can't."""
        got = self.command('original', [tool('cabal'), f'--store-dir={CACHE}/original', *words, *self.level, f'--builddir={self.folder}/dist-original'], seconds=Limits.seconds * 4)
        return {'code': got.code, 'seconds': round(got.seconds, 2), **({'why': got.why or message(got.text)} if got.code or got.why else {})}

    def look_closer(self):
        if self.options.plan: self.compare_plans()
        if self.options.compare: self.compare_modules()
        if self.options.tests and self.result['tests']: self.run_tests()
        if self.options.times: times.measure(self)

    def compare_plans(self):
        """Has cabal plan the same project, and compares both files. Only names and hashes of its own store may differ."""
        r = self.original(['build', 'all', '--dry-run'])
        if r['code']: self.result['plan'] = r; return
        self.result['plan'] = compared_plans(self.folder)

    def compare_modules(self):
        """Compiles every module that fhc compiled itself with `ghc -c`, with the interfaces that fhc wrote for the others: so one difference doesn't bring others."""
        out, began, given = self.folder + '/compared', time.time(), set(self.result['by_ghc'])
        each.GHC = tool('ghc')
        each.ENVIRONMENT = environment(self.folder, self.folder + '/home')
        plan = read_json(self.folder + '/dist-newstyle/fhc/plan.json', {'units': []})
        # Modules can go through programs of other packages and of this one.
        own = glob.glob(self.folder + '/dist-newstyle/build/*/*/*/x/*/noopt/build/*/')
        dirs = [d for u in plan['units'] for d in u['tool_dirs']]
        if self.called: dirs += [os.path.dirname(u['bin-file']) for u in read_json(self.folder + '/dist-newstyle/cache/plan.json', {'install-plan': []})['install-plan'] if 'bin-file' in u]
        each.ENVIRONMENT['PATH'] = ':'.join([*dict.fromkeys(dirs), *own, each.ENVIRONMENT['PATH']])
        every = each.modules_of(self.folder, out) if os.path.exists(self.folder + '/dist-newstyle/fhc/exact/order.json') else []
        modules = [m for m in every if f'{m.unit["id"]} {m.name}{" (boot)" if m.boot else ""}' not in given] + [m for m in self.called if f'{self.id} {m.name}' not in given]
        every += self.called
        all_ = len(modules)
        if self.options.most:
            by_chance = sorted(modules, key=lambda m: hashlib.sha256(f'{m.unit["id"]} {m.name} {m.boot}'.encode()).digest())
            modules = [m for m in modules if m in by_chance[:self.options.most]]
        each.Forks.prepare(CACHE)
        same, others, optimized = 0, {}, [0, 0]
        # GHC compiles a module again only if a later fhc writes other files than those that were GHC's, too.
        kept = f'{CACHE}/files-of-ghc/{self.id}.json'
        known = None if '-ddump-to-file' in self.options.more else read_json(kept, {})
        compared = each.compare_all(modules, self.options.jobs, every, known)
        if known:
            os.makedirs(os.path.dirname(kept), exist_ok=True)
            write(kept, json.dumps(known))
        for m, (iface, object_, notes) in zip(modules, compared):
            is_same = (iface, object_, m.dumps) == ('same', 'same', 'same')
            if m.is_optimized(): optimized = [optimized[0] + 1, optimized[1] + is_same]
            if is_same: same += 1
            else: others[os.path.relpath(m.out, out)] = {'interface': iface, 'object': object_, **({} if m.dumps == 'same' else {'dumps': m.dumps}), 'lines': [l[:300] for l in notes + m.in_dumps[:40]]}
        self.result['compared'] = {'modules': len(modules), 'of': all_, 'same': same, 'names files': sum(m.names_files for m in modules), 'optimized': optimized[0], 'optimized_same': optimized[1], 'others': others,
                                   'seconds': round(time.time() - began, 2)}

    def run_tests(self):
        """Runs each suite. One that fails or doesn't end in time runs again as GHC builds it: it is fhc's failure only if it passes then, or other tests fail."""
        suites = [c[5:] for c in self.result['components'] if c.startswith('test:')]
        found = self.result['suites'] = {s: {'fhc': self.run_suite(s, 'fhc')} for s in suites}
        # A suite that only takes too long needs no second look if GHC makes the same files of all modules: then it takes as long.
        compared = self.result.get('compared', {'of': 0, 'same': -1})
        if compared['same'] == compared.get('of') and not self.result['by_ghc']:
            for s in suites:
                if 'stopped' in found[s]['fhc']: found[s]['ghc'] = {**found[s]['fhc'], 'by': 'the same modules'}
        failed = [s for s in suites if found[s]['fhc']['code'] and 'ghc' not in found[s]]
        if not failed: return
        self.clean()
        built = self.command('build-ghc', [FHC, 'build', 'all', *self.level, '-v2', f'-j{self.options.jobs}'], seconds=Limits.seconds * 4, FHC_COMPILER='ghc-modules')
        for s in failed: found[s]['ghc'] = self.run_suite(s, 'ghc', FHC_COMPILER='ghc-modules') if not built.code else {'code': -1, 'why': 'GHC cannot build it: ' + (built.why or message(built.text))}

    def run_suite(self, suite, who, **more):
        got = self.command(f'test-{who}-{suite}', [FHC, 'test', f'{self.name}:test:{suite}', *self.level, '--test-show-details=direct', f'-j{self.options.jobs}'], seconds=Limits.suite, **more)
        r = {'code': got.code, 'seconds': round(got.seconds, 2)}
        if got.why: r['stopped'] = got.why
        elif got.code: r['failures'] = failures(got.text); r['why'] = '\n'.join(got.text.strip().splitlines()[-12:])[-1500:]
        return r


def failures(text):
    """What a test program says about tests that failed, without times."""
    # A database that isn't there refuses connections in other words each time.
    text = re.sub(r'connection to server at .*', 'no connection', text)
    lines = [re.sub(r'\(?\b\d+(\.\d+)?\s*(ms|s|sec|seconds)\b\)?', '', l).strip() for l in text.splitlines() if re.search(r'FAIL|✘|\b[Ff]ailed\b|\d+ failures?\b|Failures: |ERROR|uncaught exception', l)]
    return sorted({l[:300] for l in lines if not l.startswith(('Tests failed for', 'Test suite '))})[:60]


def is_open(suite):
    """Whether tests fail as fhc builds them, and nobody knows what they do as GHC builds them: that took too long, or GHC can't build them."""
    ours, theirs = suite['fhc'], suite.get('ghc')
    return bool(ours['code'] and 'stopped' not in ours and (not theirs or theirs['code'] == -1 or 'stopped' in theirs))


def is_worse(suite):
    """Whether a test suite does something else as fhc builds it than as GHC does."""
    ours, theirs = suite['fhc'], suite.get('ghc')
    return bool(ours['code'] and theirs and not is_open(suite) and (not theirs['code'] or set(ours.get('failures', [])) - set(theirs.get('failures', [])) or 'stopped' in ours and 'stopped' not in theirs))


def told(text):
    """What fhc's words say about who did what."""
    found = {}
    if whole := re.search(r'^GHC compiles (?:this project|everything): (.*?)\.?$', text, re.M): found['all by GHC'] = whole[1]
    if cabal := re.search(r'^fhc: leaving (?:this|the rest) to cabal: (.*?)\.?$', text, re.M): found['by cabal'] = cabal[1]
    if packages := re.search(r'^fhc compiled (\d+) of (\d+) modules, and GHC the others', text, re.M):
        found['dependencies'] = {'modules': int(packages[2]), 'by fhc': int(packages[1]), 'by_ghc': sorted(set(re.findall(r'^GHC compiles (\S+): (?!.*\.$)(.*)$', text, re.M)))[:40]}
    times = {name: int(ms) for name, ms in re.findall(r'^\[time\] (planned by fhc|prepared|compiled|linked) in (\d+) ms', text, re.M)}
    if times: found['times'] = times
    return found


def message(text):
    """The first lines of what went wrong, without what a build says all the time. A line that begins with 200 other characters is a program's command line."""
    lines = [l.rstrip() for l in text.splitlines() if not re.match(r'\[time\]|Running: |\[ *\d+ of \d+\]|Compiling |Linking |ld: warning|In order|Build profile| - |Configuring|Preprocessing|Building|Installing', l)]
    starts = [l[:200] for l in lines]
    # First what calls itself an error, then what only sounds like one.
    at = next((i for words in (r'\b[eE]rror:(?! \[Cabal-7125\])|\bfatal\b|^could not execute: ', r'\berror\b|\bError\b|Could not|cannot|can\'t|Missing|not found') for i, l in enumerate(starts) if re.search(words, l)),
        max(len(lines) - 8, 0))
    # The linker says what is wrong before the C compiler says that it has failed.
    if at < len(lines) and 'linker command failed' in lines[at]: at = next((i for i in range(max(at - 12, 0), at) if re.match(r'ld: |Undefined symbols|duplicate symbol', lines[i])), at)
    return '\n'.join(l[:300] for l in lines[at:at + 14])


def signs(text):
    """What a build stumbled over, in words that don't depend on who built and where: places of errors in files, programs, headers and symbols that aren't there"""
    places = {(os.path.basename(f), at) for f, at in re.findall(r'^\s*(?:GHC compiles module \S+ \S+: )?(\S+?):(\d+:\d+): (?:fatal )?error', text, re.M)}
    return places | set(re.findall(r"could not execute: \S+|'\S+' file not found|The program '\S+' is required|^\s+\"\S+\", referenced from|library '\S+' not found|Missing \(or bad\) [^\n]*|"
                                   r"Duplicate modules in [^\n]*", text, re.M))


def compared_plans(folder):
    """The plan of a project by fhc beside that by cabal. Only names and hashes of their own stores may differ."""
    def shape(path):
        plan = read_json(path, {'install-plan': []})['install-plan']
        return sorted(json.dumps([p.get(k) for k in ('type', 'pkg-name', 'pkg-version', 'style', 'flags', 'component-name', 'pkg-cabal-sha256', 'pkg-src-sha256')], sort_keys=True) for p in plan)
    ours, theirs = shape(folder + '/dist-newstyle/cache/plan.json'), shape(folder + '/dist-original/cache/plan.json')
    return {'same': ours == theirs != [], 'packages': len(theirs), 'only ours': [x for x in ours if x not in theirs][:5], 'only theirs': [x for x in theirs if x not in ours][:5]}


def is_alive(pid):
    try: os.kill(pid, 0)
    except ProcessLookupError: return False
    except PermissionError: pass
    return True


def read(path):
    with open(path, 'rb') as f: return f.read()


def read_json(path, otherwise):
    try: return json.loads(read(path))
    except (OSError, ValueError): return otherwise


def write(path, text):
    with open(f'{path}.{os.getpid()}', 'w') as f: f.write(text)
    os.rename(f'{path}.{os.getpid()}', path)


known_hash = ''
def program_hash():
    global known_hash
    if not known_hash: known_hash = hashlib.sha256(read(FHC)).hexdigest()[:12]
    return known_hash


# What came of it.

# On a Mac `hset.json` and `HSet.json` are one file. So the package with the capital letters gets this in its file's name, if there is another one without them.
CAPITAL = '.capital'

def results():
    return {f[:-5].removesuffix(CAPITAL): read_json(os.path.join(RESULTS, f), {}) for f in sorted(os.listdir(RESULTS)) if f.endswith('.json')} if os.path.isdir(RESULTS) else {}


def with_popular(all_):
    """The results, with that of `popular.py` for each package whose modules only it has compared. For a package of the snapshot it takes the same versions."""
    for n, r in all_.items():
        other = {} if 'compared' in r else read_json(f'{PLACE}/popular/{n}.json', {})
        if other.get('package') == r['package'] and 'compared' in other: all_[n] = {**other, **{k: r[k] for k in ('first', 'suites', 'plan') if k in r}}
    return all_


def plans(all_):
    """How each plan compares with cabal's, whether the package was built, too, or only planned (`plans.py`): {package: plan}"""
    return {n: r['plan'] for n, r in [*read_json(PLANS, {}).items(), *all_.items()] if 'same' in (r.get('plan') or {})}


def states(r):
    """All words that `--again` and `show` know for a result, the most important one last."""
    found = [r.get('state', '')]
    if r.get('by_ghc') or 'all by GHC' in r: found.append('ghc')
    if 'by cabal' in r: found.append('cabal')
    if any(s['fhc']['code'] for s in r.get('suites', {}).values()): found.append('test')
    if any(is_worse(s) for s in r.get('suites', {}).values()): found.append('wrong')
    if any(not is_left_out(m) and (m['interface'] != 'same' or m['object'] == 'different' or 'dumps' in m) for m in r.get('compared', {}).get('others', {}).values()): found.append('different')
    if r.get('plan', {}).get('same') is False: found.append('plan')
    if (r.get('original') or {'code': 1})['code'] == 0: found.append('ours')
    if lacks_modules(r, 0): found.insert(0, 'uncompared')
    return found


def lacks_modules(r, most):
    """Whether modules of a package are still to be compared, if `most` of each are enough. 0 stands for all."""
    if r.get('state') != 'built' or not r.get('modules'): return False
    c = r.get('compared')
    return not c or c['modules'] < min(most or c.get('of', 0), c.get('of', 0))


def lacks_times(r):
    """Whether nobody has measured yet how long a package takes."""
    return r.get('state') == 'built' and not {'fhc', 'cabal'} <= r.get('times', {}).keys()


def line(r):
    """A result in a line."""
    parts = []
    if r.get('modules'): parts.append(f'{r["modules"]} modules' + (f', {len(r["by_ghc"])} by GHC' if r['by_ghc'] else ''))
    if 'all by GHC' in r: parts.append('all by GHC: ' + r['all by GHC'])
    if 'by cabal' in r: parts.append('left to cabal: ' + r['by cabal'])
    if 'seconds' in r: parts.append(f'{r["seconds"]:.1f} s')
    if c := r.get('compared'): parts.append(f'{c["same"]} of {c["modules"]} the same' + ''.join(f', {k}: {v["interface"]}/{v["object"]}' + (', other dumps' if 'dumps' in v else '') for k, v in list(c['others'].items())[:3]))
    if s := r.get('suites'): parts.append(f'{sum(not x["fhc"]["code"] for x in s.values())} of {len(s)} suites pass' + ''.join(f', {n}: ' + ("other than GHC's" if is_worse(x) else "not compared" if is_open(x) else "as GHC's") for n, x in s.items() if 'ghc' in x))
    if 'times' in r: parts.append(times.told(r))
    if 'plan' in r: parts.append('the same plan' if r['plan'].get('same') else 'another plan')
    if r['state'] in ('failed', 'stopped', 'lost', 'no plan'):
        if r.get('original'): parts.append('cabal builds it' if not r['original']['code'] else f'{r["original"].get("by", "cabal")} cannot either')
        parts.append(' | '.join(r['why'].splitlines()[:3])[:300])
    return f'{states(r)[-1]:9} {r["package"]}: ' + '; '.join(parts)


PAGE = ROOT + '/docs/packages.md'
BEGIN, END = '<!-- written by tests/packages/snapshot.py report --write -->', '<!-- end -->'
FIRST, LAST = '<!-- the platforms, written by tests/packages/snapshot.py report --write -->', '<!-- end of the platforms -->'
# A file with the numbers of each platform that `report --write` has run on
NUMBERS = HERE + '/results'
PLATFORM = ('macOS' if MAC else 'Linux') + ' on ' + {'aarch64': 'arm64', 'x86_64': 'x86-64'}.get(platform.machine(), platform.machine())


def report(words):
    s, all_ = Snapshot(), with_popular(results())
    own = numbers(all_)
    if words != ['--write']: print('\n'.join(platforms([own])) + '\n\n' + tables(s, all_)); return
    os.makedirs(NUMBERS, exist_ok=True)
    write(f'{NUMBERS}/{PLATFORM.lower().replace(" on ", "-")}.json', json.dumps(own, indent=1) + '\n')
    known = [read_json(os.path.join(NUMBERS, f), {}) for f in sorted(os.listdir(NUMBERS)) if f.endswith('.json')]
    page = put(read(PAGE).decode(), FIRST, LAST, '\n'.join(platforms(sorted(known, key=lambda n: -n['packages tried']))) + '\n')
    write(PAGE, put(page, BEGIN, END, tables(s, all_)) if MAC else page)


def put(page, begin, end, text): return page[:page.index(begin) + len(begin)] + '\n' + text + page[page.index(end):]


def is_refused(m):
    """Whether only `ghc --make` compiles a module: `ghc -c` has a mistake with some that import each other in a circle (docs/ghc.md)."""
    return m['interface'] == 'GHC fails'


def is_random(m):
    """Whether GHC itself writes other files each time: a splice can ask for the time or for random numbers."""
    return m['object'] == 'random'


def is_left_out(m): return is_refused(m) or is_random(m)


def comparable(c): return c['modules'] - sum(map(is_left_out, c['others'].values()))


SUITES_WORSE = 'that did something else than when GHC builds them'


def numbers(all_):
    """What the results of this platform come to."""
    built = [r for r in all_.values() if r['state'] == 'built']
    compared = [r['compared'] for r in built if r.get('compared')]
    others = [(v['interface'], v['object']) for c in compared for v in c['others'].values() if not is_left_out(v)]
    suites = [x for r in built for x in r.get('suites', {}).values()]
    planned = plans(all_).values()
    return {'platform': PLATFORM, 'packages tried': len(all_), 'built with fhc': len(built), 'that only cabal with GHC builds': sum('ours' in states(r) for r in all_.values()),
            'modules compared with `ghc -c`': sum(map(comparable, compared)), 'both files the same, byte for byte': sum(c['same'] for c in compared),
            'the same but for numbers in names that nobody sees': others.count(('same', 'numbers')), 'different': sum(o != ('same', 'numbers') for o in others),
            'test suites run': len(suites), SUITES_WORSE: sum(map(is_worse, suites)),
            'plans compared with cabal\'s': len(planned), 'other plans than cabal\'s': sum(not p['same'] for p in planned)}


def platforms(known):
    """A table with a column for each platform."""
    suites = any(n['test suites run'] for n in known)
    return ['| | ' + ' | '.join(n['platform'] for n in known) + ' |', '|' + '---|' * (len(known) + 1),
            *(f'| {k} | ' + ' | '.join(f'{n[k]:,}' for n in known) + ' |' for k in known[0] if k != 'platform' and (suites or k not in ('test suites run', SUITES_WORSE)))]


def tables(s, all_):
    """The results in tables, for docs/packages.md."""
    rs = list(all_.values())
    built = [r for r in rs if r['state'] == 'built']
    count = lambda test, of=rs: f'{sum(1 for r in of if test(r)):,}'
    total = lambda f, of=built: sum(f(r) for r in of)
    compared = [r['compared'] for r in built if r.get('compared')]
    suites = [x for r in built for x in r.get('suites', {}).values()]
    by_ghc = [(r['package'], in_package(why)) for r in built for why in r['by_ghc'].values()] + [(r['package'], r['all by GHC']) for r in built if 'all by GHC' in r]
    differ = [(r['package'], m.split('/', 1)[1], v) for r in built for m, v in r.get('compared', {}).get('others', {}).items() if not is_left_out(v)]
    refused, by_chance = (sum(f(v) for c in compared for v in c['others'].values()) for f in (is_refused, is_random))
    seconds = sorted(r.get('best', r['seconds']) for r in built)
    at = lambda share: f'{seconds[int(share * (len(seconds) - 1))]:.1f} s' if seconds else '-'
    kinds = {}
    for r in built:
        for c in r['components']: kinds[c.split(':')[0] if c != 'lib' else 'library'] = kinds.get(c.split(':')[0] if c != 'lib' else 'library', 0) + 1
    first = sum(1 for r in rs if r.get('first'))
    words = {'library': 'libraries', 'lib': 'sublibraries', 'flib': 'foreign libraries', 'exe': 'programs', 'test': 'test suites', 'bench': 'benchmarks', 'setup': ''}
    whole = len(rs) == len(s.packages)
    out = [(f'fhc has tried all {len(rs):,} packages in {s.name}.' if whole else f'fhc has tried {len(rs):,} of the {len(s.packages):,} packages in {s.name}, those first that the most others need.')
           + (f' For {first:,} of them it takes the description of a package as it was first published, because on Hackage somebody has changed its version bounds since Stackage built these versions together.' if first else ''), '', '| Packages | |', '|---|---|',
           f'| built with fhc | {len(built):,} |',
           f'| .. where GHC compiled nothing | {count(lambda r: not r["by_ghc"] and "all by GHC" not in r and "by cabal" not in r, built)} |',
           f'| .. which fhc left to cabal | {count(lambda r: "by cabal" in r, built)} |',
           f'| .. with these components | {", ".join(f"{kinds[k]:,} {w}" for k, w in words.items() if w and k in kinds)} |',
           f'| built by cabal with GHC, but not by fhc | {count(lambda r: "ours" in states(r))} |',
           f'| that nobody can build here | {count(lambda r: r["state"] != "built" and "ours" not in states(r))} |',
           f'| time for all components of one: half of them take less than | {at(0.5)} |', f'| 19 of 20 take less than | {at(0.95)} |', '',
           '| Modules of these packages | |', '|---|---|',
           f'| all, with tests and benchmarks | {total(lambda r: r["modules"]):,} |', f'| compiled by GHC | {total(lambda r: len(r["by_ghc"])):,} |',
           f'| compared with `ghc -c` | {sum(map(comparable, compared)):,}, from {sum(comparable(c) > 0 for c in compared):,} packages |',
           *([f'| .. that `ghc -c` refuses, though `ghc --make` compiles them, so there is nothing to compare | {refused} |'] if refused else []),
           *([f'| .. for which GHC itself writes other files each time, because a splice asks for the time or for random numbers | {by_chance} |'] if by_chance else []), f'| both files the same, byte for byte | {sum(c["same"] for c in compared):,} |',
           f'| the same but for numbers in names that nobody sees | {sum(1 for _, _, v in differ if (v["interface"], v["object"]) == ("same", "numbers")):,} |',
           f'| different | {sum(1 for _, _, v in differ if (v["interface"], v["object"]) != ("same", "numbers")):,} |', '',
           *(['| Test suites of these packages | |', '|---|---|', f'| run | {len(suites):,} |', f'| passed | {count(lambda x: not x["fhc"]["code"], suites)} |',
              f'| failed or took too long, as they do when GHC builds them | {count(lambda x: x["fhc"]["code"] and not is_worse(x) and not is_open(x), suites)} |', f'| did something else than when GHC builds them | {count(is_worse, suites)} |',
              *([f'| failed, and we have no run with GHC to compare with | {count(is_open, suites)} |'] if count(is_open, suites) else []), ''] if suites else []),
           '| Plans | |', '|---|---|', f'| compared with cabal\'s | {len(plans(all_)):,} |', f'| the same | {sum(p["same"] for p in plans(all_).values()):,} |', '']
    out += table('Modules that GHC compiled', ('Reason', 'Modules', 'Packages', 'For example'), grouped(by_ghc))
    once = lambda pairs: [(why, n, example) for why, n, _, example in grouped(pairs)]
    out += table('What fhc left to cabal', ('Reason', 'Packages', 'For example'), once([(r['package'], in_package(r['by cabal']).replace(re.sub(r'-[0-9.]+$', '', r['package']) + ' ', '', 1)) for r in built if 'by cabal' in r]))
    out += table('What only cabal with GHC builds', ('Package', 'Why'), [(r['package'], short(r['why'])) for r in rs if 'ours' in states(r)])
    out += table('Modules that differ', ('Package', 'Module', 'Interface', 'Object file'), [(p, m, v['interface'], v['object']) for p, m, v in differ])
    out += table('Test suites that did something else', ('Package', 'Suite', 'With fhc'), [(r['package'], n, short('; '.join(x['fhc'].get('failures', [])) or x['fhc'].get('stopped', ''))) for r in built for n, x in r.get('suites', {}).items() if is_worse(x)])
    out += table('What nobody can build here', ('Reason', 'Packages', 'For example'), once([(r['package'], obstacle(r['why'] + (r.get('original') or {}).get('why', ''))) for r in rs if r['state'] != 'built' and 'ours' not in states(r)]))
    return '\n'.join(out)


def table(title, head, rows):
    """A table with a title, or nothing if it has no rows."""
    if not rows: return []
    return ['### ' + title, '', '| ' + ' | '.join(head) + ' |', '|' + '---|' * len(head), *('| ' + ' | '.join(str(x).replace('|', '\\|') for x in row) + ' |' for row in rows), '']


def grouped(pairs):
    """Pairs of a package and a reason: each reason, how often it occurs, in how many packages, and one of these. The most frequent one comes first."""
    groups = {}
    for package, why in pairs: groups.setdefault(re.sub(r'\s+', ' ', re.sub(r'‘[^’]*’|"[^"]*"|(?<=: )\S+/\S+', '..', why)).strip()[:200], []).append(package)
    return [(why, len(ps), len(set(ps)), sorted(ps)[0]) for why, ps in sorted(groups.items(), key=lambda g: (-len(g[1]), g[0]))]


def short(why): return re.sub(r'\s+', ' ', why).strip()[:240]


def in_package(why):
    """A reason that names a file only by its place in the package, or among the compiled modules of a component."""
    return re.sub(r'(?:/[^\s/]+)*/work/[^\s/]+/(?:dist-newstyle/fhc/exact/)?[^\s/]+/', '', why)


# Other versions of what a package needs can help against these.
OF_VERSIONS = NOT_HASKELL, NEEDS_OTHERS, NEEDS_HASKELL = "its Haskell code doesn't compile", "a package that it needs can't be built here", "the Haskell code of a package that it needs doesn't compile"


def obstacle(why):
    """What keeps cabal from building a package, in a few words."""
    for pattern, words in ((r'cabal cannot unpack it', "cabal can't unpack it"), (r'pkg-config package|The pkg-config|not found in the pkg-config', 'a library for `pkg-config` is missing'), (r'Missing \(or bad\) (?:header file|C librar)|Missing dependency on a foreign library|library not found for', 'a C library is missing'),
                           (r'configure: error: .*(?:not found|cannot be built|is required)', 'a C library is missing'), (r"requires '[^']*' but version of", 'its C libraries want another version of each other'), (r"file not found|\.h' file", 'a C header is missing'),
                           (r"The program '\S+' is required but it could not be found|couldn't find the executable|locate your CUDA", 'a program is missing, such as `mysql_config`'),
                           (r'could not execute: \S+', "its description doesn't name a program that it runs, such as `hspec-discover`"),
                           (r'Could not resolve dependencies|Cabal-7107', 'no plan fits this Mac'), (r'buildable: False', "it isn't for macOS"),
                           (r"it can't be built", NEEDS_OTHERS),
                           (r'#error Unsupported GHC', 'it refuses this GHC with `#error`'), (r'Duplicate modules', 'cabal refuses its description, which names a module twice'),
                           (r'\.(?:c|h|hsc):\d+:\d+: error', "its C code doesn't compile on a Mac"), (r'GHC compiles module \S+-[0-9a-f]{8} [\s\S]*error: ', NEEDS_HASKELL), (r'error: \[GHC-\d+\]', NOT_HASKELL), (r'linker command failed', "a program of it can't be linked"),
                           (r'permission denied \(Operation not permitted\)', "it writes outside of its folder, which the tests don't allow"),
                           (r'during the configure step', 'its `configure` step fails')):
        if re.search(pattern, why): return words
    return short(in_package(why))[:160]


class Options:
    compare = tests = plan = times = semaphore = keep = keep_times = keep_files = fhc_times = optimized = False
    minutes, first, jobs, again, most = 1.0, 0, 2, None, 0
    more = ()


def options(words):
    """The options, the names of packages, and those words that say how to work on a package."""
    o, names, how, words = Options(), [], [], list(words)
    while words:
        w = words.pop(0)
        if w in ('--compare', '--tests', '--plan', '--times', '--semaphore', '--keep', '--keep-times', '--keep-files', '--fhc-times', '--optimized'): setattr(o, w[2:].replace('-', '_'), True); how.append(w); continue
        value = words.pop(0) if w in ('--minutes', '--first', '-j', '--limit', '--suite', '--memory', '--with', '--most') else ''
        if w in ('-j', '--limit', '--suite', '--memory', '--with', '--most'): how += [w, value]
        if w == '--minutes': o.minutes = float(value)
        elif w == '--first': o.first = int(value)
        elif w == '-j': o.jobs = int(value)
        elif w == '--most': o.most = int(value)
        elif w == '--limit': Limits.seconds = int(value)
        elif w == '--suite': Limits.suite = int(value)
        elif w == '--memory': Limits.memory = int(value) << 30
        elif w == '--with': o.more += (value,)
        elif w == '--again': o.again = []
        elif w.startswith('-'): sys.exit(f'snapshot.py has no option {w}.')
        elif o.again is not None and w in STATES: o.again.append(w)
        else: names.append(re.sub(r'-[0-9.]+$', '', w))
    return o, names, how


def run_packages(words, s, results_in, program=os.path.abspath(__file__)):
    """Has packages of the list `s` built. `program work NAME ..` works on one of them in its sandbox."""
    o, names, how = options(words)
    began = time.time()
    unknown = [n for n in names if n not in s.packages]
    if unknown: sys.exit(f'{s.name} has no ' + ', '.join(unknown))
    if o.tests and not MAC and services(): sys.exit(f'Something listens on the ports {services()}. Tests of packages could change data there: stop it, or leave out --tests.')
    folder = results_in + ('-O1' if o.optimized else '') + re.sub(r'[^\w-]+', '_', ''.join(o.more))
    os.makedirs(folder, exist_ok=True)
    this = program_hash()
    order = s.order[:o.first or None]
    for name in names or (s.widest_first(order) if o.again and 'uncompared' in o.again else order):
        if time.time() - began > o.minutes * 60: break
        file = os.path.join(folder, name + (CAPITAL if name != name.lower() and name.lower() in s.packages else '') + '.json')
        before = read_json(file, None)
        # The list may have another version by now.
        if before and before['package'] != f'{name}-{s.packages[name]["version"]}': before = None
        if before and not names:
            lacks = o.compare and lacks_modules(before, o.most) or o.times and lacks_times(before)
            in_these = o.again is not None and (not o.again or set(o.again) - {'uncompared'} & set(states(before)) or 'uncompared' in o.again and lacks)
            if not in_these or before.get('fhc') == this and not ('uncompared' in o.again and lacks): continue
        turn = Turn(s, name)
        if not turn.claim(): continue
        kept = o.keep_files and before and before.get('state') == 'built' and before.get('fhc') == this and 'compared' in before and not lacks_modules(before, o.most)
        r = turn.take([w for w in how if w != '--compare'] if kept else how, o.keep, program)
        # The best time so far: a Mac on battery gives such a long run only slow cores.
        if r['state'] == 'built': r['best'] = min([r['seconds'], *(before[k] for k in ('seconds', 'best') if before and before.get('state') == 'built' and k in before)])
        # What else is known about the package from a run with other options, as long as fhc is the same
        if before and before.get('package') == r['package'] and before.get('state') == r['state'] == 'built':
            same = before.get('fhc') == r['fhc']
            for k in ('compared', 'suites', 'plan') if same else ():
                if k in before and k not in r: r[k] = before[k]
            if o.fhc_times and 'times' in r: r['times'] = times.with_cabals(r['times'], before.get('times', {})) or r['times']
            # Sources that `alex` and such programs write are compared where cabal builds, too.
            if (o.keep_times or o.fhc_times) and 'written' in before and 'written' not in r: r['written'] = before['written']
            if (same or o.keep_times) and lacks_times(r) and not lacks_times(before): r['times'] = {**({} if same else {'with': before.get('fhc')}), **before['times']}
        write(file, json.dumps(r, indent=1))
        print(line(r), flush=True)


def work(words):
    """What `run` starts in the sandbox of a package."""
    o, names, _ = options(words)
    Package(Snapshot(), names[0], o).work()


STATES = ('uncompared', 'built', 'failed', 'stopped', 'lost', 'no plan', 'ghc', 'cabal', 'test', 'wrong', 'different', 'plan', 'ours')


def show(words):
    all_ = results()
    wanted = [w for w in words if w in STATES]
    names = [re.sub(r'-[0-9.]+$', '', w) for w in words if w not in STATES]
    for n in names: print(json.dumps(all_.get(n, 'nothing yet'), indent=1))
    if wanted or not names:
        for r in all_.values():
            if not wanted or set(wanted) & set(states(r)): print(line(r))


def main():
    words = sys.argv[1:]
    if not words or words[0] in ('-h', '--help', 'help'): print(__doc__); return
    what = words.pop(0)
    if what == 'fetch': fetch()
    elif what == 'order':
        s = Snapshot()
        for n in s.order[:int(words[0]) if words else None]: print(f'{s.packages[n]["needed_by"]:5} {n}-{s.packages[n]["version"]}')
    elif what == 'run': run_packages(words, Snapshot(), RESULTS)
    elif what == 'work': work(words)
    elif what == 'show': show(words)
    elif what == 'report': report(words)
    elif what == 'in':
        p = Turn(Snapshot(), words[0])
        words = [FHC if w == 'fhc' and i == 0 else w for i, w in enumerate(words[1:])]
        if MAC and not os.environ.get('FREE'): words = ['/usr/bin/sandbox-exec', '-f', p.folder + '/sandbox', *words]
        more = {k: v for k, v in os.environ.items() if k in ('FHC_COMPILER', 'FHC_PLANNER', 'FHC_PACKAGES', 'FHC_SERVER')}
        sys.exit(subprocess.run(words, cwd=p.folder, env=environment(p.folder, p.folder + '/home', **more)).returncode)
    else: sys.exit(f'snapshot.py has no command {what}. `snapshot.py help` lists them.')


if __name__ == '__main__': main()
