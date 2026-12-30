"""times.py: how long fhc takes for a package, and how long the real cabal does with GHC (`--times` of `snapshot.py run` and `popular.py run`).

Both build the same components of the package three times: from nothing, with nothing to do, and after somebody has added a comment to a module. All packages that it needs are there before the clock
starts. cabal gets those that fhc has built, in a package database with nothing else, so that both read the same files. They are shared libraries without static ones. That's why cabal is told to
make only shared code, too: that is what fhc makes. By default cabal compiles each module for both ways and takes longer. Programs that make source files, such as happy, cabal builds with
optimization, as it does by default.

Both compile without optimization. `optimization: False` isn't enough for that: many packages have `-O2` among their `ghc-options`. fhc leaves it out, and cabal gets `-O0` after it.

A package with a `configure` script or a `Setup.hs` of its own is built by fhc's cabal, which does what the real one does, with fhc in the place of `ghc`. Both build it as cabal does by default then,
for static and shared code, with the options that the package asks for, and take what it needs from one store.

Both may use `JOBS` processors. cabal compiles components side by side if they don't need each other, but the modules of a component one after another: by default it gives `ghc --make` no `-j`."""
import fcntl, hashlib, itertools, json, os, re, shutil, statistics, subprocess, threading, time

import snapshot

# The lines of components that cabal builds side by side can be mixed, as in `[[27 of 31 of 48] Compiling34]`. The word itself stays whole.
COMPILED = re.compile(r'(?<![A-Za-z])Compiling(?![a-z])')
JOBS = 4
WITH_SEMAPHORE = 'cabal with a semaphore'
COMMENT = b'\n-- Somebody has added this comment.\n'
PROJECT = 'cabal-times.project'


def measure(p):
    """Notes the times for a package that fhc has built (`snapshot.Package`), but none if the Mac has run on battery meanwhile, where it is slower.
    With `TIMES_ON_BATTERY=1` it takes them there, too, and says so in the result."""
    if on_battery(): return
    r = p.result['times'] = {'jobs': JOBS, 'load': round(os.getloadavg()[0], 1)}
    if discharging(): r['battery'] = True
    edited = module_to_edit(p)
    if edited: r['edited'] = edited
    libraries = None if 'by cabal' in p.result else database(p)
    needs = libraries is None or needs_programs(p)
    written = written_sources(p, '/dist-newstyle')
    clock = Clock(p)
    delete_all(p)
    r['fhc'] = rounds(p, 'fhc', [snapshot.FHC, *p.store, 'build', 'all', f'-j{JOBS}'], edited)
    delete_all(p)
    r['cabal'] = by_cabal(p, edited, libraries, needs)
    if written: p.result['written'] = compared_sources(written, written_sources(p, '/dist-cabal'))
    # cabal 3.14 sometimes loses its semaphore (`semWait: invalid argument (Bad file descriptor)`) and waits forever.
    if p.options.semaphore: r[WITH_SEMAPHORE] = by_cabal(p, '', libraries, needs, ['--semaphore'], 60 + 5 * r['cabal'].get('first', {}).get('seconds', 240))
    if ghz := clock.end(): r['ghz'] = ghz
    if on_battery(): del p.result['times']
    elif discharging(): r['battery'] = True


# What the files are called from which `alex`, `happy`, `hsc2hs` and such programs write modules
WRITTEN_FROM = ('.x', '.y', '.ly', '.hsc', '.chs', '.gc', '.cpphs')


def written_sources(p, folder):
    """The modules that such programs have written in a build which has left its files in `folder`: their texts, by the names of the component and of the file.
    A text may name other files in that folder."""
    own, found = p.folder + '/' + p.id, {}
    sources = {os.path.join(root, f).rsplit('.', 1)[0] for root, _, files in os.walk(own) for f in files if f.endswith(WRITTEN_FROM)}
    if not sources: return found
    for root, _, files in os.walk(p.folder + folder):
        for f in files:
            if not f.endswith('.hs'): continue
            path = os.path.join(root, f)[len(p.folder + folder) + 1:]
            # fhc's folder for a component, or cabal's
            if m := re.fullmatch(r'fhc/o\d/%s-inplace(?:-([^/]+))?/gen/(.*)' % re.escape(p.id), path): component, file = m[1] or '', m[2]
            elif m := re.fullmatch(r'build/[^/]+/[^/]+/%s/(?:[a-z]/([^/]+)/)?(?:(?:no)?opt/)?build/(.*)' % re.escape(p.id), path):
                component, file = m[1] or '', m[2]
                if n := re.fullmatch(r'([^/]+)/\1-tmp/(.*)', file): component, file = n[1], n[2]
                elif component and file.startswith(component + '/'): file = file[len(component) + 1:]
            else: continue
            if any(s == own + '/' + file[:-3] or s.endswith('/' + file[:-3]) for s in sources): found[component, file] = snapshot.read(os.path.join(root, f)).replace(folder.encode() + b'/', b'/dist-newstyle/')
    return found


def compared_sources(ours, theirs):
    """How many of them cabal has, too, how many of those are the same, and the first line that differs in the others"""
    both, others = sorted(ours.keys() & theirs.keys()), {}
    for k in both:
        if ours[k] == theirs[k]: continue
        a, b = ours[k].split(b'\n'), theirs[k].split(b'\n')
        i = next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
        others['/'.join(filter(None, k))] = [f'{who} {i + 1}: ' + (l[i].decode(errors='replace')[:160] if i < len(l) else 'the end') for who, l in (('fhc', a), ('cabal', b))]
    return {'files': len(both), 'same': len(both) - len(others), 'others': others, 'only one has': len(ours.keys() ^ theirs.keys())}


class Clock(threading.Thread):
    """Notes the clock of the processor in GHz every two seconds (`clock.c`). A laptop slows down when many of its cores are busy, and more when it gets hot."""
    def __init__(self, p):
        super().__init__(daemon=True)
        self.seen, self.over, self.program = [], threading.Event(), clock_program(p)
        self.start()

    def run(self):
        while True:
            said = subprocess.run([self.program], capture_output=True, text=True).stdout
            if said: self.seen.append(float(said))
            if self.over.wait(2): break

    def end(self):
        """The lowest and the median one"""
        self.over.set()
        self.join()
        return [min(self.seen), round(statistics.median(self.seen), 2)] if self.seen else None


def clock_program(p):
    source = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'clock.c')
    program = f'{snapshot.CACHE}/clock-{hashlib.sha256(snapshot.read(source)).hexdigest()[:12]}'
    if not os.path.exists(program):
        d = f'{program}.{os.getpid()}'
        os.mkdir(d)
        # GHC knows a C compiler. It leaves the object file beside the source.
        shutil.copy(source, d)
        subprocess.run([snapshot.tool('ghc'), '-v0', '-no-hs-main', 'clock.c', '-o', 'clock'], cwd=d, env=snapshot.environment(p.folder, p.folder + '/home'), check=True)
        os.rename(d + '/clock', program)
        shutil.rmtree(d)
    return program


def on_battery():
    """Whether this runs on a laptop's battery, or on slow cores for another reason. What starts it may say so with `FHC_SLOW_CORES`."""
    return bool(os.environ.get('FHC_SLOW_CORES')) or not os.environ.get('TIMES_ON_BATTERY') and discharging()


def discharging():
    return snapshot.MAC and 'Battery Power' in subprocess.run(['pmset', '-g', 'batt'], capture_output=True, text=True).stdout


def delete_all(p):
    """Deletes the folder that a build leaves. `fhc clean` ends fhc's servers, but leaves what cabal has made of a package."""
    p.clean()
    shutil.rmtree(p.folder + '/dist-newstyle', ignore_errors=True)


def rounds(p, who, words, edited, limit=None):
    """What each of the three builds took: seconds, those of processors, and how many modules were compiled. A build that fails or takes longer than `limit` seconds is the last one."""
    done = {}
    for what in ('first', 'nothing', 'edit'):
        if what == 'edit':
            if not edited: break
            before = snapshot.read(f'{p.folder}/{edited}')
            with open(f'{p.folder}/{edited}', 'ab') as f: f.write(COMMENT)
        got = p.command(f'{who}-{what}', words, seconds=limit or snapshot.Limits.seconds * 4)
        if what == 'edit':
            with open(f'{p.folder}/{edited}', 'wb') as f: f.write(before)
        if got.code or got.why: return {**done, 'failed': f'{what}: {got.why or snapshot.message(got.text)}'}
        done[what] = {'seconds': round(got.seconds, 3), 'processor': round(got.processor, 2), 'modules': len(COMPILED.findall(got.text))}
    return done


def module_to_edit(p):
    """The file of a module of the library, chosen by chance but always the same one; if there is no library, of some other component."""
    plan = snapshot.read_json(p.folder + '/dist-newstyle/fhc/plan.json', {'units': []})
    order = snapshot.read_json(p.folder + '/dist-newstyle/fhc/exact/order.json', {'units': [], 'modules': []})
    libraries = {u['id'] for u in plan['units'] if u['about']['kind'] == 'library'}
    # Only a module's own source, not one that a program such as hsc2hs has written
    files = [(order['units'][m['unit']]['id'] in libraries, os.path.relpath(m['file'], p.folder)) for m in order['modules'] if not m['boot'] and m['text'] == m['file'] and m['file'].endswith('.hs')]
    # `ghc --make` puts the files of a program into a folder `NAME-tmp`.
    files += [('-tmp/' not in m.object, os.path.relpath(m.file, p.folder)) for m in p.called if not m.boot and m.file.endswith('.hs')]
    files = [(library, f) for library, f in files if f.startswith(p.id + '/')]
    return min(((not library, hashlib.sha256(f.encode()).hexdigest(), f) for library, f in files), default=(0, 0, ''))[2]


def database(p, confs=None):
    """Makes a package database of all packages that fhc has built for this one, or of those with these descriptions, and of all that they need. Their names."""
    to = p.folder + '/packages.db'
    shutil.rmtree(to, ignore_errors=True)
    os.mkdir(to)
    if confs is None:
        confs = [u['conf'] for u in snapshot.read_json(p.folder + '/dist-newstyle/fhc/plan.json', {'installed': []})['installed'] if u['conf'].startswith(snapshot.CACHE + '/store/')]
    names, seen, left = set(), set(), confs
    while left:
        conf = left.pop()
        if conf in seen: continue
        seen.add(conf)
        shutil.copy(conf, to)
        text = snapshot.read(conf).decode(errors='replace')
        # A library inside a package has a name of its own, and `package-name` is the package.
        names.add((field(text, 'package-name') or field(text, 'name'))[0])
        left += [f for d in field(text, 'depends') if os.path.exists(f := f'{os.path.dirname(conf)}/{d}.conf')]
    subprocess.run([snapshot.tool('ghc-pkg'), 'recache', f'--package-db={to}'], env=snapshot.environment(p.folder, p.folder + '/home'), check=True, capture_output=True)
    return sorted(names)


def named_place(p):
    """A link to the package database, with one of a few names. cabal builds a program again if the database that it has been built with has another name. Nobody else gets this one while the lock
    is held."""
    folder = snapshot.CACHE + '/original/databases'
    os.makedirs(folder, exist_ok=True)
    for n in itertools.count(1):
        link, p.name_of_database = f'{folder}/{n}', open(f'{folder}/{n}.lock', 'w')
        try: fcntl.flock(p.name_of_database, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError: continue
        if os.path.lexists(link): os.remove(link)
        os.symlink(p.folder + '/packages.db', link)
        return link


def field(description, name):
    """The words of a field in the description of an installed package"""
    found = re.search(rf'^{name}:((?:.*\n)(?:[ \t]+.*\n)*)', description + '\n', re.M)
    return found[1].split() if found else []


def needs_programs(p):
    """Whether a program has to be built for the package before, such as happy, by the plan that fhc has made"""
    plan = snapshot.read_json(p.folder + '/dist-newstyle/cache/plan.json', {'install-plan': []})['install-plan']
    return any(c.get('exe-depends') for u in plan if u.get('style') == 'local' for c in (u, *u.get('components', {}).values()))


def by_cabal(p, edited, libraries, needs, more=(), limit=None):
    """The times of cabal, with `more` options and `limit` seconds for each build. If it `needs` something of its own, such as programs that make source files, it builds that before. `libraries` are those of the database, or None if
    it takes all from its own store."""
    words = [snapshot.tool('cabal'), f'--store-dir={snapshot.CACHE}/original', 'build', 'all', f'-j{JOBS}', *more, f'--builddir={p.folder}/dist-cabal']
    if libraries is not None: words.append(f'--project-file={project(p, libraries)}')
    if needs:
        got = p.command('cabal-needs', [*words, '--only-dependencies'], seconds=snapshot.Limits.seconds * 4)
        if got.code or got.why: return {'failed': f'what it needs: {got.why or snapshot.message(got.text)}'}
    # What an earlier build with other options has left would spare this one its work.
    shutil.rmtree(p.folder + '/dist-cabal', ignore_errors=True)
    done = rounds(p, 'cabal' + ''.join(more), words, edited, limit)
    plan = snapshot.read_json(p.folder + '/dist-cabal/cache/plan.json', {'install-plan': []})['install-plan']
    # It has just put something into its store that fhc's plan doesn't have. The next time that is there.
    if not needs and any(u['type'] == 'configured' and u.get('style') == 'global' for u in plan):
        shutil.rmtree(p.folder + '/dist-cabal', ignore_errors=True)
        return by_cabal(p, edited, libraries, True, more, limit)
    built = [u for u in plan if u['type'] == 'configured' and u.get('style') == 'local']
    done['components'] = sorted({c for u in built if u['pkg-name'] == p.name for c in ([u['component-name']] if 'component-name' in u else u.get('components', {}))})
    # These it has built itself in the time that was measured, so the comparison isn't fair.
    others = sorted({u['pkg-name'] for u in built} - {p.name})
    if others: done['others'] = others
    return done


def project(p, libraries):
    """Writes a project file with which cabal takes these packages from the database."""
    shared = 'shared: True\n{0}library-vanilla: False\n{0}executable-dynamic: True\n'
    text = snapshot.read(p.folder + '/cabal.project').decode()
    text = text.replace('optimization: False\n', f'optimization: False\n{shared.format("")}package-dbs: {named_place(p)}\n', 1)
    text = text.replace('package *\n    optimization: False\n', f'package *\n    optimization: True\n    {shared.format("    ")}', 1)
    # The project names the archives of some packages (`Package.undo_changes`). For cabal, such a package would hide the one in the database.
    for archive in p.archives():
        if os.path.basename(archive).rsplit('-', 1)[0] in libraries: text = text.replace(' ' + archive, '', 1)
    # Without `any.`, this isn't about packages of which cabal needs a program while it builds.
    if libraries: text += 'constraints:\n    ' + ',\n    '.join(f'{n} installed' for n in libraries) + '\n'
    text += f'package {p.name}\n    ghc-options: -O0\n'
    snapshot.write(f'{p.folder}/{PROJECT}', text)
    return PROJECT


def is_complete(r):
    """Whether both have done all three builds, of the same components. The numbers of modules can differ a little: lines of components that cabal builds side by side get mixed."""
    t = r.get('times', {})
    ours, theirs = t.get('fhc', {}), t.get('cabal', {})
    if not all('first' in x and 'nothing' in x and 'failed' not in x for x in (ours, theirs)) or 'others' in theirs: return False
    return theirs['components'] == r['components'] if 'components' in theirs else ours['first']['modules'] == theirs['first']['modules']


def told(r):
    """In a few words"""
    t = r['times']
    parts = []
    for who in ('fhc', 'cabal'):
        x = t.get(who, {})
        parts.append(f'{who} ' + ' / '.join(f'{x[k]["seconds"]:.2f}' for k in ('first', 'nothing', 'edit') if k in x) + ' s' + (f' ({x["first"]["modules"]} modules)' if 'first' in x else '') +
                     (f' FAILED {" ".join(x["failed"].split())[:200]}' if 'failed' in x else ''))
    return ', '.join(parts)
