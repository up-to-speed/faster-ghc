#!/usr/bin/env python3
"""popular.py: builds the packages that the most people download from Hackage, compares each module with what GHC makes of it, and measures how long fhc and cabal with GHC take.

popular.py fetch N              takes Hackage's list of downloads, finds a version for each of the first N packages, and gets what they need
popular.py run [OPTION..] [NAME..]      as `snapshot.py run`, but for these packages, those first that have the most downloads. --compare and --times are of use here
popular.py show [STATE|NAME..]  the results, as `snapshot.py show`
popular.py in NAME COMMAND..    as `snapshot.py in`
popular.py report [--write]     the numbers and tables. --write puts them into docs/popular.md, and a line about each package into docs/popular.csv

The list is that at https://hackage.haskell.org/packages/top, once and for all: `fetch` asks for it only if list/top.json isn't there.

For a package of the Stackage snapshot (`snapshot.py help`) the version is the snapshot's, and so are those of all that it needs. For one that comes with GHC it is the version there. For all
others it is the version that cabal's solver chooses for GHC 9.8.4 from what was on Hackage at the time of the snapshot, as `cabal build NAME` does. If it chooses the same one
when all other packages have the snapshot's versions, those are used, because they are there already. If it finds none, it may choose from what is on Hackage now, or more precisely
in the index that `fhc update` got last. If that doesn't help either, it may ignore all upper bounds (`allow-newer: all`). If the version that it chose turns out not to compile, which often
is an old one without bounds, the next call of `fetch` takes the next of these ways that leads to other versions. One more is mtl 2.2.2, the last one whose modules also export `Control.Monad`,
if that is what it misses.

Needs what `snapshot.py fetch` gets. The list and the results are in list/popular.json and popular/ in $FHC_SNAPSHOT_PLACE. With FHC_POPULAR_RESULTS=other-ghc in the environment, `run` puts them into
other-ghc/ there: for times with the GHC and cabal that ghcup installs, if others are first on PATH otherwise. The report compares both."""
import csv, functools, hashlib, io, json, os, re, shutil, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import picture, snapshot, times

LIST, CHOOSING = snapshot.LIST + '/popular.json', snapshot.PLACE + '/choosing'
RESULTS, OTHER, ALONE = f'{snapshot.PLACE}/{os.environ.get("FHC_POPULAR_RESULTS") or "popular"}', snapshot.PLACE + '/other-ghc', snapshot.PLACE + '/alone'
TOP = snapshot.LIST + '/top.json'
PAGE, LINES, PICTURE = (f'{snapshot.ROOT}/docs/popular.{end}' for end in ('md', 'csv', 'svg'))
PICTURED = (('first', 'From nothing'), ('edit', 'After a change in one module'))
BEGIN, END = '<!-- written by tests/packages/popular.py report --write -->', '<!-- end -->'
# How a package got its version
STACKAGE, WITH_GHC, PINNED, FREE, NEW, NONE = 'as in the snapshot', 'as with GHC', 'chosen beside the snapshot', 'chosen alone', 'chosen from the newest', 'none for GHC 9.8.4'
LOOSE = ('chosen beside the snapshot without upper bounds', 'chosen alone without upper bounds', 'chosen from the newest without upper bounds')
WITH_BOUNDS = (PINNED, FREE, NEW)
OLD_MTL = 'chosen alone without upper bounds, with mtl 2.2.2'
WITHOUT_BOUNDS = 'allow-newer: all\n'
# What GHC says about a module that takes one of these names from an mtl which doesn't export them any more
MISSED = re.compile(r'not in scope: (type constructor or class )?‘?(ap|filterM|fix|foldM_?|forever|forM_?|guard|join|lift|liftA2|liftIO|liftM\d?|mapAndUnzipM|mapM_?|mfix|mplus|msum|mzero|replicateM_?|'
                    r'unless|void|when|zipWithM_?|MonadFix|MonadIO|MonadPlus|MonadTrans)\b|Module ‘Control\.Monad\.[^’]*’ does not export|Could not find module ‘Control\.Monad\.(Error|List)’', re.I)


@functools.cache
def with_ghc():
    """The versions of the packages that came with GHC"""
    return dict(p.rsplit('-', 1) for p in subprocess.run([snapshot.tool('ghc-pkg'), '--global', 'list', '--simple-output'], capture_output=True, text=True, check=True).stdout.split())


def old_mtl():
    """What a project file says for a package that needs an old mtl. Those that came with GHC need the new one, so the solver has some of them built again. Without upper bounds it would put together
    versions that can't go together, such as Cabal 3.14 and Cabal-syntax 3.16. So it has to take those that came with GHC, also for a `Setup.hs` and for programs (`any.`)."""
    return 'constraints: mtl < 2.3, transformers < 0.6, ' + ', '.join(f'any.{n} =={v}' for n, v in with_ghc().items() if n not in ('mtl', 'transformers')) + '\n'


class Popular(snapshot.Snapshot):
    """These packages, as if they were a snapshot. `ranking` has a line about each that was asked for."""
    def __init__(self, ranking=None, now=''):
        super().__init__()
        known = {'packages': ranking, 'now': now} if ranking else snapshot.read_json(LIST, {'packages': []})
        self.ranking, self.now = known['packages'], known.get('now', '')
        if not self.ranking: sys.exit('There is no list yet. `popular.py fetch N` makes it.')
        there = {p['name']: p for p in self.ranking if p['version']}
        self.packages, self.order = {**self.packages, **there}, list(there)

    def pins(self, name):
        how = self.packages[name].get('how')
        return (snapshot.flags_here() if how in (FREE, NEW, *LOOSE[1:], OLD_MTL) else super().pins(name)) + (WITHOUT_BOUNDS if how in (*LOOSE, OLD_MTL) else '') + (old_mtl() if how == OLD_MTL else '')

    def seen(self, name): return self.now if self.packages[name].get('how') in (NEW, LOOSE[2]) else self.time
    def widest_first(self, order): return order


# Which packages, and which versions

def fetch(count):
    """Chooses a version for each of the first `count` packages that hasn't one yet, and gets all archives that are missing."""
    if not os.path.exists(TOP):
        subprocess.run(['curl', '-fsSL', '--retry', '3', '-H', 'Accept: application/json', '-o', TOP + '.part', 'https://hackage.haskell.org/packages/top'], check=True)
        os.rename(TOP + '.part', TOP)
    s, top = snapshot.Snapshot(), snapshot.read_json(TOP, [])[:count]
    known = {p['name']: p for p in snapshot.read_json(LIST, {'packages': []})['packages']}
    new = []
    for rank, p in enumerate(top, 1):
        name = p['packageName']
        if name in known: known[name].update({'rank': rank, 'downloads': p['downloads']}); continue
        known[name] = {'name': name, 'rank': rank, 'downloads': p['downloads'], 'how': '', 'version': ''}
        if name in s.packages: known[name].update({'how': STACKAGE, **s.packages[name]})
        elif name in with_ghc(): known[name].update({'how': WITH_GHC, 'version': with_ghc()[name]})
        new.append(known[name])
    shutil.rmtree(CHOOSING, ignore_errors=True)
    now = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(snapshot.Descriptions({}, s.time).newest))
    # Those without a version get another chance: the index may be a newer one.
    unknown = [p for p in known.values() if p['how'] in ('', NONE)]
    # A version that doesn't compile with either is of no use.
    made = results()
    broken = [p for p in known.values() if p['how'] in (*WITH_BOUNDS, *LOOSE, OLD_MTL) and (r := made.get(p['name'], {})) and Line(p, r).became in (NOBODY, NO_VERSION)]
    for p in broken:
        p.setdefault('before', f'{p["version"]}, {p["how"]}')
        p['failed'] = [how for how in p.get('failed', []) if how != p['how']] + [p['how']]
        p['missed'] = p.get('missed', False) or bool(MISSED.search(made[p['name']]['why']))
    print(f'{len(top)} packages, {len(new)} of them new; versions are to be found for {len(unknown)}, on Hackage as it was at {s.time} or {now}, and others for {len(broken)}', flush=True)
    changed = []
    def choose(p):
        # Other versions of what it needs are of use only if it's their fault or that of its own Haskell code.
        same = p not in broken or snapshot.obstacle(made[p['name']]['why']) in snapshot.OF_VERSIONS
        found = chosen(s, p['name'], now, p.get('failed', ()), p.get('missed', False), same)
        # Better one that doesn't compile than none
        if found['version'] or p not in broken: p.update(found); changed.append(p)
    with ThreadPoolExecutor(4) as pool: list(pool.map(choose, unknown + broken))
    new += [p for p in changed if p not in new and p['version']]
    wanted, texts = {}, {}
    for until, some in ((s.time, [p for p in new if p['how'] not in (STACKAGE, NEW, LOOSE[2])]), (now, [p for p in new if p['how'] in (NEW, LOOSE[2])])):
        found = snapshot.Descriptions({p['name']: p['version'] for p in some if p['version']}, until)
        for p in some:
            # Some that come with GHC aren't on Hackage.
            if p['name'] not in found.text: p['version'] = ''; continue
            texts[p['name']] = found.text[p['name']]
            p.update({'needed_by': 0, **snapshot.description(found.text[p['name']])})
            wanted[p['name'], p['version']] = found.archive_hash[p['name']]
    ranking = sorted(known.values(), key=lambda p: p['rank'])
    popular = Popular(ranking, now)
    with ThreadPoolExecutor(4) as pool:
        for found in pool.map(lambda name: needs(popular, name, texts[name]), texts): wanted.update(found)
    get({k: v for k, v in wanted.items() if not os.path.exists(snapshot.archive(*k))})
    shutil.rmtree(CHOOSING, ignore_errors=True)
    snapshot.write(LIST, json.dumps({'now': now, 'packages': ranking}, indent=1))
    count_of = {}
    for p in ranking: count_of[p['how']] = count_of.get(p['how'], 0) + 1
    print('\n'.join(f'{n:6} {how}' for how, n in count_of.items()))


class Folder:
    """A project in a folder of its own, for a question to the solver. Nothing is built there."""
    def __init__(self, name):
        self.path = f'{CHOOSING}/{name}'
        for d in ('tmp', 'log', 'home/.cache/cabal', 'home/.config'): os.makedirs(f'{self.path}/{d}', exist_ok=True)
        if not os.path.lexists(self.path + '/home/.cache/cabal/packages'): os.symlink(snapshot.HOME + '/.cache/cabal/packages', self.path + '/home/.cache/cabal/packages')

    def plan(self, target, project):
        """The plan for a project, or nothing with the solver's words."""
        snapshot.write(self.path + '/cabal.project', project)
        shutil.rmtree(self.path + '/dist-newstyle', ignore_errors=True)
        got = snapshot.run([snapshot.FHC, 'build', target, '--dry-run'], self.path, snapshot.environment(self.path, self.path + '/home'), self.path + '/log/plan', 120)
        if got.code or got.why: return [], got.why or got.text
        return snapshot.read_json(self.path + '/dist-newstyle/cache/plan.json', {'install-plan': []})['install-plan'], ''


def chosen(s, name, now, failed=(), missed=False, same=True):
    """The version that the solver chooses, and how. `failed` are the ways that led to versions which can't be built, `missed` says whether one of them lacked what mtl exported before 2.3, and
    `same` whether the same version may do together with others of what it needs."""
    folder, plans, why = Folder(name), {}, ''
    ways = {PINNED: (s.time, s.pins(name)), FREE: (s.time, ''), NEW: (now, ''), OLD_MTL: (s.time, WITHOUT_BOUNDS + old_mtl()), LOOSE[0]: (s.time, s.pins(name) + WITHOUT_BOUNDS),
            LOOSE[1]: (s.time, WITHOUT_BOUNDS), LOOSE[2]: (now, WITHOUT_BOUNDS)}
    def ask(how):
        """The plan that the solver makes in this way: the version of each package"""
        nonlocal why
        if how not in plans:
            time_, pins = ways[how]
            plan, words = folder.plan(name, f'extra-packages: {name}\nindex-state: {time_}\noptimization: False\npackage *\n    optimization: False\n{pins}')
            plans[how] = {u['pkg-name']: u['pkg-version'] for u in plan}
            if name not in plans[how]: plans[how], why = {}, words
        return plans[how]
    tried = [ask(how) for how in failed if how in ways]
    versions = {plan[name] for plan in tried if plan}
    # Another version of the package itself comes first.
    for fits in (lambda plan: plan[name] not in versions, lambda plan: same and plan not in tried):
        for some in ((PINNED, FREE), (NEW,), (OLD_MTL,) * missed, LOOSE[:2], LOOSE[2:]):
            found = [how for how in some if how not in failed and ask(how) and fits(ask(how))]
            # What stands beside the snapshot is used if that doesn't make a difference: the snapshot's packages are there already.
            if len({ask(how)[name] for how in found}) > 1: found.reverse()
            if found: break
        if found: break
    shutil.rmtree(folder.path, ignore_errors=True)
    return {'how': found[0], 'version': plans[found[0]][name]} if found else {'how': NONE, 'version': '', 'why': snapshot.message(why)}


def needs(s, name, text):
    """The archives that a package needs with tests and benchmarks, with tests, or without: {(name, version): hash}."""
    folder, found, p = Folder(name), {}, s.packages[name]
    own = f'{name}-{p["version"]}'
    os.makedirs(f'{folder.path}/{own}', exist_ok=True)
    with open(f'{folder.path}/{own}/{name}.cabal', 'w') as f: f.write(text)
    for tests, benchmarks in ((True, True), (True, False), (False, False)):
        plan, _ = folder.plan('all', f'packages: {own}\nindex-state: {s.seen(name)}\noptimization: False\ntests: {tests}\nbenchmarks: {benchmarks}\npackage *\n    optimization: False\n{s.pins(name)}')
        for u in plan:
            if u['type'] == 'configured' and u['pkg-src'].get('type') == 'repo-tar': found[u['pkg-name'], u['pkg-version']] = u['pkg-src-sha256']
    shutil.rmtree(folder.path, ignore_errors=True)
    return found


def get(wanted):
    """Gets archives from Hackage: {(name, version): hash}."""
    print(f'{len(wanted)} archives to fetch', flush=True)
    if not wanted: return
    for n, v in wanted: os.makedirs(os.path.dirname(snapshot.archive(n, v)), exist_ok=True)
    with tempfile.NamedTemporaryFile('w', suffix='.curl') as f:
        for n, v in wanted: f.write(f'url = "https://hackage.haskell.org/package/{n}-{v}/{n}-{v}.tar.gz"\noutput = "{snapshot.archive(n, v)}"\n')
        f.flush()
        subprocess.run(['curl', '-fsSL', '--retry', '3', '--parallel', '--parallel-max', '8', '--config', f.name], check=True)
    wrong = [f'{n}-{v}' for (n, v), of in wanted.items() if hashlib.sha256(snapshot.read(snapshot.archive(n, v))).hexdigest() != of]
    if wrong: sys.exit('These archives are not what the index of Hackage says; delete them and fetch again: ' + ' '.join(wrong))


# What came of it

def results(): return {os.path.basename(f)[:-5].removesuffix(snapshot.CAPITAL): snapshot.read_json(os.path.join(RESULTS, f), {}) for f in sorted(os.listdir(RESULTS)) if f.endswith('.json')}


BUILT, OWN, PART, NO_VERSION, NOBODY, ONLY_CABAL, OPEN = 'built with fhc', 'built with fhc by its cabal, because of a `configure` script or a `Setup.hs`', 'part of GHC, compared with GHC itself', 'no version for GHC 9.8.4', \
    'neither fhc nor cabal with GHC can build it on this Mac', 'only cabal with GHC builds it', 'not tried yet'
LEFT = 'built by the real cabal with GHC, because fhc leaves packages with signatures (Backpack) to them'
WHOLE = 'compiled by GHC, because fhc leaves the whole package to it'


class Line:
    """What is known about a package of the list."""
    def __init__(self, p, r):
        if r.get('package') != f'{p["name"]}-{p["version"]}': r = {}
        self.name, self.rank, self.downloads, self.version, self.result, self.how = p['name'], p['rank'], p['downloads'], p['version'], r, p['how']
        left = 'Backpack' in r.get('by cabal', '')
        whole = 'all by GHC' in r
        built = r.get('state') == 'built' and not left and not whole
        self.became = LEFT if left and r['state'] == 'built' else WHOLE if whole and r['state'] == 'built' else OWN if built and 'by cabal' in r else BUILT if built else PART if p['how'] == WITH_GHC else NO_VERSION if p['how'] == NONE else OPEN if not r or r['state'] in ('lost', 'stopped') else ONLY_CABAL if 'ours' in snapshot.states(r) else \
            NO_VERSION if p['how'] in (*LOOSE, OLD_MTL) and not p.get('before', '').endswith(WITH_BOUNDS) else NOBODY
        self.is_built = built
        self.compared = r.get('compared', {'modules': 0, 'same': 0, 'others': {}}) if built else {'modules': 0, 'same': 0, 'others': {}}
        self.differ = [(m, v) for m, v in self.compared['others'].items() if not snapshot.is_left_out(v)]
        self.times = r['times'] if built and times.is_complete(r) else None

    def seconds(self, who, what):
        """Nothing about a change after which neither compiled a module: then the `Setup` of the package writes that one, and both look only at files that belong to the package."""
        if not self.times or what not in self.times[who]: return None
        if what == 'edit' and not any(self.times[x].get('edit', {}).get('modules') for x in ('fhc', 'cabal')): return None
        return self.times[who][what]['seconds']

    def clock(self): return self.times['ghz'][1] if self.times and 'ghz' in self.times else None

    def cells(self):
        r, c = self.result, self.compared
        shown = lambda x: '' if x is None else f'{x:.3f}'
        return [self.rank, self.name, self.version, self.how, self.downloads, self.became, r.get('modules', '') if self.is_built else '', len(r.get('by_ghc', {})) if self.is_built else '', snapshot.comparable(c), c['same'], c.get('optimized', 0),
                *(shown(self.seconds(who, what)) for what in ('first', 'edit', 'nothing') for who in ('fhc', 'cabal')), self.clock() or '']


COLUMNS = ['rank', 'package', 'version', 'how the version was found', 'downloads', 'result', 'modules', 'modules compiled by GHC', 'modules compared', 'modules with the same files', 'modules compared with -O or -O2', *(f'{who}: {what}, s' for what in (
    'first build', 'after a change in one module', 'nothing to do') for who in ('fhc', 'cabal')), 'clock of the processor meanwhile, GHz']


def at(share, values):
    values = sorted(values)
    return values[int(share * (len(values) - 1))] if values else 0


def said(seconds): return f'{seconds / 3600:.1f} h' if seconds >= 36000 else f'{seconds / 60:.0f} min' if seconds >= 600 else f'{seconds:.0f} s' if seconds >= 20 else f'{seconds:.1f} s' if seconds >= 1 else f'{seconds:.2f} s'


def timed_twice(lines, folder):
    """The times of the packages that were also timed in another way, whose results are in `folder`: the usual ones and those"""
    pairs = [(l.times, r['times']) for l in lines if l.times and times.is_complete(r := snapshot.read_json(f'{folder}/{l.name}.json', {}))]
    return [(a, b) for a, b in pairs if all('edit' in t[who] for t in (a, b) for who in ('fhc', 'cabal'))]


def with_nothing_beside(lines):
    """What the packages say that were timed once more with the Mac to themselves: medians"""
    pairs = timed_twice(lines, ALONE)
    if len(pairs) < 10: return []
    half = lambda which, who, what: said(at(0.5, [p[which][who][what]['seconds'] for p in pairs]))
    both = lambda what: f'fhc less than {half(1, "fhc", what)}, instead of {half(0, "fhc", what)}, and cabal less than {half(1, "cabal", what)}, instead of {half(0, "cabal", what)}'
    return ['', f'Seven packages at a time were built like this. {len(pairs)} of them, chosen by chance, were timed again one after another, with nothing else running: from nothing half of them then take {both("first")}; '
            f'after a change they take {both("edit")}.']


def with_other_ghc(lines):
    """What the packages say that were also timed with ghcup's GHC and cabal: medians, and how many times as fast fhc is"""
    pairs = timed_twice(lines, OTHER)
    if len(pairs) < 10: return []
    half = lambda which, what: said(at(0.5, [p[which]['cabal'][what]['seconds'] for p in pairs]))
    faster = lambda which, what: at(0.5, [p[which]['cabal'][what]['seconds'] / p[which]['fhc'][what]['seconds'] for p in pairs])
    return ['', f'GHC and cabal come from Nix on this Mac, whose GHC starts the C compiler and the linker through slower scripts. {len(pairs)} packages, chosen by chance, were also timed with those that ghcup installs: '
            f'from nothing half of them then take cabal less than {half(1, "first")}, instead of {half(0, "first")}, and after a change less than {half(1, "edit")}, instead of {half(0, "edit")}. '
            f'So fhc is {faster(1, "first"):.0f} and {faster(1, "edit"):.0f} times as fast there, instead of {faster(0, "first"):.0f} and {faster(0, "edit"):.0f} times.']


def report(words):
    known = results()
    lines = [Line(p, known.get(p['name'], {})) for p in snapshot.read_json(LIST, {'packages': []})['packages']]
    if words != ['--write']: print(tables(lines)); return
    timed = [l for l in lines if l.times]
    if timed: snapshot.write(PICTURE, picture.picture(f'Build times of {len(timed):,} packages', [(title, [[x for l in timed if (x := l.seconds(who, what)) is not None] for who in ('cabal', 'fhc')]) for what, title in PICTURED], said))
    snapshot.write(PAGE, snapshot.put(snapshot.read(PAGE).decode(), BEGIN, END, tables(lines)))
    out = io.StringIO()
    csv.writer(out, lineterminator='\n').writerows([COLUMNS, *(l.cells() for l in lines)])
    snapshot.write(LINES, out.getvalue())


def opening(lines):
    """What the tables say about these packages, in a few sentences."""
    built, timed = [l for l in lines if l.is_built], [l for l in lines if l.times]
    count = lambda *became: sum(l.became in became for l in lines)
    same, compared = sum(l.compared['same'] for l in built), sum(snapshot.comparable(l.compared) for l in built)
    optimized = sum(l.compared.get('optimized', 0) for l in built)
    ratio = lambda what: at(0.5, [b / a for l in timed if (a := l.seconds('fhc', what)) and (b := l.seconds('cabal', what))])
    text = [f'**fhc builds {len(built):,} of the {len(lines):,} most popular packages' + (f', half of them more than {ratio("first"):.0f} times as fast as cabal with GHC**, and after a change in one module more '
            f'than {ratio("edit"):.0f} times as fast.' if timed else '.**') + f' **{same:,} of the {compared:,} modules that were compared have the same files as from GHC, byte for byte**: {optimized:,} of them '
            f'with `-O` or `-O2`, all others with `-O0`.']
    others = [(count(PART), 'are parts of GHC'), (count(NO_VERSION), 'have no version for GHC 9.8.4'), (count(NOBODY), 'can\'t be built with cabal and GHC on this Mac either'),
              (count(ONLY_CABAL), 'are built by cabal with GHC only'), (count(LEFT), 'are left to the real cabal and GHC because of their signatures (Backpack)'), (count(WHOLE), 'are compiled by GHC as a whole'), (count(OPEN), 'have not been tried yet')]
    if said := listed(others): text.append(f'Of the other {len(lines) - len(built):,}, {said}.')
    return ' '.join(text)


def listed(numbers):
    """`12 are red, 3 are blue and 1 is green` from [(12, 'are red'), (3, 'are blue'), (1, 'are green')], without those that are 0"""
    one = lambda what: re.sub(r'^are parts', 'is a part', re.sub(r'^have\b', 'has', re.sub(r'^are\b(?! parts)', 'is', what))).replace('of their', 'of its')
    said = [f'{n:,} {what if n > 1 else one(what)}' for n, what in numbers if n]
    return (', '.join(said[:-1]) + ' and ' if len(said) > 1 else '') + said[-1] if said else ''


def farther(lines):
    """The same about the packages behind those of `opening`, as far as they have been tried"""
    tried = [l for l in lines if l.became != OPEN]
    built, count = [l for l in tried if l.is_built], lambda became: sum(l.became == became for l in tried)
    if not built: return []
    said = listed([(count(NO_VERSION), 'have no version for GHC 9.8.4'), (count(NOBODY), 'can\'t be built with cabal and GHC on this Mac either'), (count(ONLY_CABAL), 'are built by cabal with GHC only'),
                   (count(LEFT) + count(WHOLE), 'are left to GHC as a whole'), (count(PART), 'are parts of GHC')])
    return ['', f'**Of the next {len(tried):,} packages that were tried, fhc builds {len(built):,}**, and {sum(l.compared["same"] for l in built):,} of their {sum(snapshot.comparable(l.compared) for l in built):,} modules have '
                f'the same files as from GHC.' + (f' {said[0].upper()}{said[1:]}.' if said else '')]


def with_optimization():
    """What came of the packages that fhc has built once more with `-O1`"""
    place = RESULTS + '-O1'
    found = [snapshot.read_json(os.path.join(place, f), {}) for f in sorted(os.listdir(place)) if f.endswith('.json')] if os.path.isdir(place) else []
    built = [r for r in found if r.get('state') == 'built' and r.get('compared', {}).get('modules')]
    if not built: return []
    compared, same = sum(snapshot.comparable(r['compared']) for r in built), sum(r['compared']['same'] for r in built)
    return ['', f'**With `-O1`, {same:,} of {compared:,} modules have the same files as from GHC.** They are those of {len(built):,} of these packages, which fhc has built once more with optimization (`fhc build -O1`).']


def tables(lines):
    parts = [n for n in (100, 500, 1000, 2000, 5000, 10000) if n < len(lines)] + [len(lines)]
    firsts = [[l for l in lines if l.rank <= n] for n in parts]
    head = lambda title: ['| ' + title + ' | ' + ' | '.join(f'the first {n:,}' for n in parts) + ' |', '|---|' + '---|' * len(parts)]
    row = lambda name, f: f'| {name} | ' + ' | '.join(f(part) for part in firsts) + ' |'
    total = lambda f: lambda part: f'{sum(f(l) for l in part):,}'
    waits = lambda l: l.result['modules'] - len(l.result['by_ghc']) if l.is_built and not l.compared['modules'] else 0
    out = [opening([l for l in lines if l.rank <= 2000]), *farther([l for l in lines if l.rank > 2000]), *with_optimization(), '', '### Files', '', *head('Packages'), *(row(b, total(lambda l, b=b: l.became == b)) for b in (BUILT, OWN, WHOLE, LEFT, PART, NO_VERSION, NOBODY, ONLY_CABAL, OPEN) if any(l.became == b for l in lines)),
           *(row(f'of the first two, built {title}', total(lambda l, ways=ways: l.is_built and l.how in ways)) for ways, title in ((LOOSE, 'without upper bounds'), ([OLD_MTL], 'without upper bounds and with mtl 2.2.2')) if any(l.is_built and l.how in ways for l in lines)), '',
           *head('Modules of those built with fhc'), row('all, with tests and benchmarks', total(lambda l: l.result['modules'] if l.is_built else 0)),
           row('compiled by GHC, because fhc leaves them to it', total(lambda l: len(l.result['by_ghc']) if l.is_built else 0)),
           *(row(title, total(lambda l, f=f: sum(map(f, l.compared['others'].values())))) for f, title in ((snapshot.is_refused, 'that `ghc -c` refuses by mistake, though `ghc --make` compiles them'),
               (snapshot.is_random, 'for which GHC itself writes other files each time, because a splice asks for the time or for random numbers')) if any(f(v) for l in lines for v in l.compared['others'].values())),
           *([row('to be compared again, because the comparison itself has changed since', total(waits))] if any(map(waits, lines)) else ()),
           row('compared with `ghc -c`', total(lambda l: snapshot.comparable(l.compared))), row('both files the same, byte for byte', total(lambda l: l.compared['same'])),
           *([row('of those, the interface also names files of fhc with code that a splice ran (see below)', total(lambda l: l.compared.get('names files', 0)))] if any(l.compared.get('names files') for l in lines) else ()),
           row('compared with `-O` or `-O2`', total(lambda l: l.compared.get('optimized', 0))), row('of those both files the same', total(lambda l: l.compared.get('optimized_same', 0))),
           *([row('source files written by `alex`, `happy`, `hsc2hs` and such programs, compared where times were taken', total(lambda l: l.result.get('written', {}).get('files', 0))),
              row('of those the same as from the original programs', total(lambda l: l.result.get('written', {}).get('same', 0)))] if any('written' in l.result for l in lines) else ()),
           row('the same but for numbers in names that nobody sees', total(lambda l: sum((v['interface'], v['object']) == ('same', 'numbers') for _, v in l.differ))),
           row('different', total(lambda l: sum((v['interface'], v['object']) != ('same', 'numbers') for _, v in l.differ))), '']
    timed = [l for l in lines if l.times]
    kinds = (('first', 'from nothing'), ('edit', 'after a change in one module'), ('nothing', 'nothing to do'))
    if timed: out += ['### Times', '', f'| {len(timed):,} packages | fhc: half take less than | cabal: half take less than | fhc: 19 of 20 | cabal: 19 of 20 | fhc: all together | cabal: all together | times as fast, half of them more than |',
            '|---|' + '---|' * 7]
    for what, title in kinds if timed else ():
        of = [(l.seconds('fhc', what), l.seconds('cabal', what)) for l in timed if l.seconds('fhc', what) is not None and l.seconds('cabal', what) is not None]
        ours, theirs = [a for a, _ in of], [b for _, b in of]
        out.append(f'| {title} | {said(at(0.5, ours))} | {said(at(0.5, theirs))} | {said(at(0.95, ours))} | {said(at(0.95, theirs))} | {said(sum(ours))} | {said(sum(theirs))} | {at(0.5, [b / a for a, b in of]):.0f} |')
    if timed:
        half = lambda who, what: said(at(0.5, [x for l in timed if (x := l.seconds(who, what)) is not None]))
        words = '; '.join(f'{title[0].lower() + title[1:]}, half take cabal less than {half("cabal", what)} and fhc less than {half("fhc", what)}' for what, title in PICTURED)
        out += ['', f'![Build times of {len(timed):,} packages: {words}.]({os.path.basename(PICTURE)})']
    all_built = sum(l.is_built for l in lines if l.rank <= 2000)
    if timed and len(timed) < all_built:
        out += ['', f'So far times have been taken of {len(timed):,} of the {all_built:,} packages that fhc builds: first of one in eight, chosen by chance, then of the rest of the 200 most popular ones, then of the others.']
    clocks = [g for l in timed if (g := l.clock())]
    unplugged = [g for l in timed if l.times.get('battery') and (g := l.clock())]
    if clocks: out += ['', f'The processor ran at {at(0.5, clocks):.1f} GHz or less for half of these packages and at {at(0.1, clocks):.1f} GHz or less for one in ten. A single build on a cool Mac gets up to 4.5 GHz.'
                       + (f' {len(unplugged):,} packages were measured on battery, half of them at {at(0.5, unplugged):.1f} GHz or less.' if len(unplugged) > 1 else ' One package was measured on battery.' if unplugged else '')]
    out += with_nothing_beside(lines) + with_other_ghc(lines)
    earlier = sum('with' in l.result['times'] for l in timed)
    if earlier: out += ['', f'The times of {earlier:,} packages were taken before the last repairs of fhc; the files were compared with the last version.']
    if timed: out += ['', 'From nothing, by size:', '', '| Modules | Packages | fhc: half take less than | cabal: half take less than | times as fast: 9 of 10 more than | half more than | 1 of 10 more than |', '|---|' + '---|' * 6]
    for low, high in ((1, 1), (2, 3), (4, 10), (11, 30), (31, 100), (101, 10**6)):
        of = [(l.seconds('fhc', 'first'), l.seconds('cabal', 'first')) for l in timed if low <= l.times['fhc']['first']['modules'] <= high]
        if not of: continue
        ratios = [b / a for a, b in of]
        out.append(f'| {low if low == high else f"{low} to {high}" if high < 10**6 else f"more than {low - 1}"} | {len(of):,} | {said(at(0.5, [a for a, _ in of]))} | {said(at(0.5, [b for _, b in of]))} | {at(0.1, ratios):.0f} | {at(0.5, ratios):.0f} | {at(0.9, ratios):.0f} |')
    side = [(l.seconds('fhc', 'first'), l.seconds('cabal', 'first'), x['seconds']) for l in timed if (x := l.result['times'].get(times.WITH_SEMAPHORE, {}).get('first'))]
    if len(side) > 9:
        halves = [said(at(0.5, [s[i] for s in side])) for i in range(3)]
        out += ['', f'With `--semaphore`, GHC compiles the modules of a component side by side, too. From nothing, half of {len(side):,} packages then take cabal less than {halves[2]}, instead of {halves[1]} '
                    f'without it and {halves[0]} with fhc.']
    out += ['', '### The first 50', '', '| | Package | Downloads | Modules | From nothing: fhc | cabal | After a change: fhc | cabal | Modules with the same files |', '|---|---|---|---|---|---|---|---|---|']
    show = lambda x: '' if x is None else said(x)
    for l in lines[:50]:
        files = f'{l.compared["same"]:,} of {snapshot.comparable(l.compared):,}' if l.compared['modules'] else '' if l.is_built else l.became
        out.append(f'| {l.rank} | {l.name}{"-" + l.version if l.version else ""} | {l.downloads:,} | {l.result.get("modules", "") if l.is_built else ""} | ' + ' | '.join(show(l.seconds(who, what)) for what in ('first', 'edit') for who in ('fhc', 'cabal')) + f' | {files} |')
    out.append('')
    differ = [(l, m, v) for l in lines for m, v in l.differ]
    out += snapshot.table('Modules that differ', ('Package', 'Module', 'Interface', 'Object file'), [(f'{l.name}-{l.version}', m.split('/', 1)[1], v['interface'], v['object']) for l, m, v in differ])
    reasons = [(f'{l.name}-{l.version}', snapshot.obstacle(l.result.get('why', '') + (l.result.get('original') or {}).get('why', ''))) for l in lines if l.became in (NOBODY, ONLY_CABAL)]
    out += snapshot.table('What nobody can build here', ('Reason', 'Packages', 'For example'), [(why, n, example) for why, n, _, example in snapshot.grouped(reasons)])
    return '\n'.join(out)


def main():
    words = sys.argv[1:]
    if not words or words[0] in ('-h', '--help', 'help'): print(__doc__); return
    what = words[0]
    if what == 'fetch': fetch(int(words[1]))
    elif what == 'report': report(words[1:])
    elif what == 'run': snapshot.run_packages(words[1:], Popular(), RESULTS, os.path.abspath(__file__))
    elif what in ('work', 'show', 'in'):
        # These are the same for any list with its results.
        snapshot.Snapshot, snapshot.RESULTS = Popular, RESULTS
        snapshot.main()
    else: sys.exit(f'popular.py has no command {what}. `popular.py help` lists them.')


if __name__ == '__main__': main()
