#!/usr/bin/env python3
"""packages.py: makes the mistakes of edits.py in packages of a Stackage snapshot, and compares all that fhc says about each with what
`ghc --make` says when all other modules are up to date.

packages.py run [OPTION..] [NAME..]     takes those packages, or the next ones that haven't had their turn, and prints a line about each
    --count N           mistakes in each package (default: 10)
    --seed N            for other mistakes (default: 1)
    --kinds K,..        only these kinds of mistakes, as for edits.py (default: four of ten are of the most common ones, the others of all kinds)
    --max N             only modules of at most N lines (default: 1000)
    --minutes M         begins nothing new after M minutes (default: 1)
    --first N           only the first N packages of the snapshot's order: those come first that the most others need
    --again [STATE..]   those that have a result, with one of these states if there are any. GHC isn't asked again about a mistake that it has seen
    -j N                processes at once (default: 2)
    --keep              leaves a package's folder in work/
    --plain             no mistakes: the modules as they are, --count of them. The results are in plain/ beside those of the mistakes
    --with WORDS        more options of GHC for every module, such as '-Weverything'
    --mixed             no mistakes: modules as they are, each with a few options that chance picks, --count of them, and what is compared are the files, too
                        (tests/packages/mixed.py). The results are in mixed/
    --passes N          with --mixed: N options of the optimiser for each module, and no others
packages.py show [--mixed] [WORD..]     each mistake where fhc doesn't have GHC's words, or those whose package, kind, module or state has one of these words
packages.py report [--write]            the numbers; --write puts them into docs/errors.md

The states: `same`, `left` (fhc leaves the module to GHC), `different` (other words), `accepted` (only GHC refuses it), `refused` (only fhc does) and `gave up` (GHC did). With --mixed there
are also `files` (other files) and `random` (GHC itself writes other files each time), and other words are `words`.

tests/packages/snapshot.py fetches the snapshot, builds the packages and runs all their code in a sandbox; the results are in mistakes/ beside its own. Several `run` can work side by side."""
import collections, importlib.util, json, os, random, re, shutil, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))


def program(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


snapshot = program('snapshot', os.environ.get('FHC_SNAPSHOT_PROGRAM') or ROOT + '/tests/packages/snapshot.py')
edits = program('edits', HERE + '/edits.py')
# How project.py asks GHC. It asks again about mistakes that it asked about in another way.
ASKED = 'ghc --make'
STATES = ('same', 'left', 'files', 'different', 'words', 'accepted', 'refused', 'random', 'gave up')


class Options(snapshot.Options):
    count, seed, kinds, max, minutes, first, jobs, again, keep, plain, mixed, passes, extra = 10, 1, '', 1000, 1.0, 0, 2, None, False, False, False, 0, ''


def results_of(o): return os.path.join(snapshot.PLACE, 'mixed' if o.mixed else 'plain' if o.plain else 'mistakes')


def result_file(name, o): return f'{results_of(o)}/{name}.{o.seed}.json'


def chosen_kinds(name, o):
    """Other kinds for each package"""
    rnd = random.Random(f'{name} {o.seed}')
    rare = [k for k in edits.KINDS if k not in edits.COMMON]
    return ','.join(rnd.sample(list(edits.COMMON), 4) + rnd.sample(rare, 6))


def work(words):
    """What `run` starts in the sandbox of a package: builds its library and programs, makes the mistakes and compares. The result has a list of cases, or says in `why` what went wrong."""
    o, (name,) = options(words)
    p, before = snapshot.Package(snapshot.Snapshot(), name, o), snapshot.read_json(result_file(name, o), {})
    if before.get('asked') != ASKED: before = {}
    out, r = p.folder + '/mistakes', {'package': p.id, 'asked': ASKED, 'fhc': snapshot.program_hash(), 'began': time.strftime('%Y-%m-%d %H:%M:%S'), 'cases': [], 'why': ''}
    try:
        p.prepare()
        p.project(False, False)
        built = p.command('build', [snapshot.FHC, 'build', 'all', '-v1', f'-j{o.jobs}'])
        order = p.folder + '/dist-newstyle/fhc/exact/order.json'
        if built.code or built.why: r['why'] = 'not built: ' + (built.why or snapshot.message(built.text))
        elif not os.path.exists(order): r['why'] = 'nothing to compile'
        elif o.mixed:
            os.makedirs(out)
            told = p.command('mixed', [sys.executable, '-I', ROOT + '/tests/packages/mixed.py', p.folder, '-n', str(o.count), '--seed', str(o.seed), '-j', str(o.jobs), '--lines', '60',
                                       '--fhc', snapshot.FHC, '--json', out + '/cases.json', '--with', o.extra, '--passes', str(o.passes)])
            r['cases'] = snapshot.read_json(out + '/cases.json', [])
            if told.why or not r['cases']: r['why'] = 'nothing compiled: ' + (told.why or told.text.strip()[-300:])
        else:
            os.makedirs(out + '/src')
            for c in before.get('cases', []):
                os.makedirs(f'{out}/src/{c["case"]}', exist_ok=True)
                snapshot.write(f'{out}/src/{c["case"]}/{c["file"]}', c['source'])
                snapshot.write(f'{out}/{c["case"]}.ghc', c['ghc'])
            told = p.command('mistakes', [sys.executable, '-I', HERE + '/project.py', order, out, '-n', str(o.count), '--seed', str(o.seed), '--kinds', o.kinds or chosen_kinds(name, o),
                                          '--max', str(o.max), '-j', str(o.jobs), '--fhc', snapshot.FHC, '--json', out + '/cases.json', '--with', o.extra] + ['--plain', '--lines', '60'] * o.plain, GHC=snapshot.tool('ghc'))
            r['cases'] = snapshot.read_json(out + '/cases.json', [])
            if told.why or not r['cases']: r['why'] = 'no mistakes made: ' + (told.why or told.text.strip()[-300:])
    finally:
        if not o.keep: p.clean()
        p.end_programs()
    snapshot.write(p.folder + '/result.json', json.dumps(r, indent=1))


def line(r):
    count = collections.Counter(c['state'] for c in r['cases'])
    return f'{r["package"]}: ' + (', '.join(f'{count[x]} {x}' for x in STATES if count[x]) or r['why'].replace('\n', ' | ')[:300])


def options(words):
    o, names, words = Options(), [], list(words)
    while words:
        w = words.pop(0)
        if w in ('--count', '--seed', '--max', '--first', '--passes'): setattr(o, w[2:], int(words.pop(0)))
        elif w == '--kinds': o.kinds = words.pop(0)
        elif w == '--minutes': o.minutes = float(words.pop(0))
        elif w == '-j': o.jobs = int(words.pop(0))
        elif w == '--keep': o.keep = True
        elif w == '--plain': o.plain = True
        elif w == '--mixed': o.mixed = True
        elif w == '--with': o.extra = words.pop(0)
        elif w == '--again': o.again = []
        elif w.startswith('-'): sys.exit(f'packages.py has no option {w}.')
        elif o.again is not None and w in STATES: o.again.append(w)
        else: names.append(re.sub(r'-[0-9.]+$', '', w))
    return o, names


def run(words):
    o, names = options(words)
    os.makedirs(os.path.dirname(result_file('', o)), exist_ok=True)
    s, start = snapshot.Snapshot(), time.time()
    unknown = [n for n in names if n not in s.packages]
    if unknown: sys.exit(f'{s.name} has no ' + ', '.join(unknown))
    began = time.strftime('%Y-%m-%d %H:%M:%S', time.localtime(start))
    for name in names or s.order[:o.first or None]:
        if time.time() - start > o.minutes * 60: break
        before = snapshot.read_json(result_file(name, o), None)
        if o.again is None and before and not names: continue
        if o.again is not None and (not before or before['began'] >= began or before['fhc'] == snapshot.program_hash() or o.again and not any(c['state'] in o.again for c in before['cases'])): continue
        turn = snapshot.Turn(s, name)
        if not turn.claim(): continue
        r = {'cases': [], **turn.take(['--count', str(o.count), '--seed', str(o.seed), '--max', str(o.max), '-j', str(o.jobs), *(['--kinds', o.kinds] if o.kinds else []), *['--plain'] * o.plain, *['--mixed'] * o.mixed, *['--passes', str(o.passes)] * (o.passes > 0), *(['--with', o.extra] if o.extra else [])], o.keep, os.path.abspath(__file__))}
        snapshot.write(result_file(name, o), json.dumps(r, indent=1))
        print(line(r), flush=True)


def results(o=Options()):
    place = results_of(o)
    return [snapshot.read_json(os.path.join(place, f), {'cases': []}) for f in sorted(os.listdir(place)) if f.endswith('.json')]


def show(words):
    o = Options()
    if words[:1] == ['--mixed']: o.mixed, words = True, words[1:]
    for r in results(o):
        for c in r['cases']:
            about = f'{c["state"]}: {r["package"]} {" ".join(c["options"]) if o.mixed else c["case"]} ({c["module"]})'
            if c['state'] in ('same', 'gave up', 'random') and not words or words and not any(w in about for w in words): continue
            print(about + (': ' + c['why'] if c.get('why') else ''))
            for l in c['lines']: print('      ' + l)


PAGE = ROOT + '/docs/errors.md'
BEGIN, END = '<!-- written by tests/errors/packages.py report --write -->', '<!-- end of packages.py -->'


def report(words):
    rs = [r for r in results() if r['cases']]
    kinds, states, where = set(), collections.Counter(), collections.defaultdict(collections.Counter)
    for r in rs:
        for c in r['cases']:
            if c['state'] == 'gave up': continue
            kinds.add(c['case'].split('_', 1)[1])
            states[c['state']] += 1
            where[c['state']][r['package']] += 1
    out = [f"**fhc reports {states['same']:,} of {sum(states.values()):,} mistakes in GHC's words**, in modules of {len(rs):,} packages. The mistakes are of {len(kinds)} kinds."]
    rest = {'left': 'left to GHC', 'different': 'other words', 'accepted': 'accepted, but GHC refuses it', 'refused': 'refused, but GHC accepts it'}
    if set(rest) & set(states): out += ['', '| The others | Mistakes | In |', '|---|---|---|']
    for x, name in rest.items():
        names = [k for k, _ in where[x].most_common()]
        if names: out.append(f"| {name} | {states[x]:,} | {', '.join(names[:5])}{f' and {len(names) - 5} more packages' if len(names) > 5 else ''} |")
    text = '\n'.join(out) + '\n'
    if words != ['--write']: print(text); return
    page = open(PAGE, encoding='utf-8').read()
    snapshot.write(PAGE, page[:page.index(BEGIN) + len(BEGIN)] + '\n' + text + page[page.index(END):])


def main():
    words = sys.argv[1:]
    what = words.pop(0) if words else 'help'
    if what == 'run': run(words)
    elif what == 'work': work(words)
    elif what == 'show': show(words)
    elif what == 'report': report(words)
    else: print(__doc__)


if __name__ == '__main__': main()
