#!/usr/bin/env python3
"""packages.py: makes the mistakes of edits.py in packages of a Stackage snapshot, and compares all that fhc says about each with what `ghc -c` says.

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
packages.py show [WORD..]               each mistake where fhc doesn't have GHC's words, or those whose package, kind, module or state has one of these words
packages.py report [--write]            the numbers; --write puts them into docs/errors.md

The states: `same`, `left` (fhc leaves the module to GHC), `different` (other words), `accepted` (only GHC refuses it), `refused` (only fhc does) and `gave up` (GHC did).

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
RESULTS = os.path.join(snapshot.PLACE, 'mistakes')
STATES = ('same', 'left', 'different', 'accepted', 'refused', 'gave up')


class Options:
    count, seed, kinds, max, minutes, first, jobs, again, keep = 10, 1, '', 1000, 1.0, 0, 2, None, False


def python():
    """A Python that works in the sandbox, which lets nobody read this Mac's home folder. `/usr/bin/python3` is a program that looks for the real one."""
    me = os.path.realpath(sys.executable)
    return me if not me.startswith(os.path.realpath(os.path.expanduser('~')) + '/') else subprocess.run(['/usr/bin/python3', '-c', 'import sys; print(sys.executable)'], capture_output=True, text=True, check=True).stdout.strip()


def result_file(name, o): return os.path.join(RESULTS, f'{name}.{o.seed}.json')


def chosen_kinds(name, o):
    """Other kinds for each package"""
    rnd = random.Random(f'{name} {o.seed}')
    rare = [k for k in edits.KINDS if k not in edits.COMMON]
    return ','.join(rnd.sample(list(edits.COMMON), 4) + rnd.sample(rare, 6))


def work(s, name, o):
    """Builds a package's library and programs, makes the mistakes and compares. The result has a list of cases, or says in `why` what went wrong."""
    p = snapshot.Package(s, name, o)
    if not p.claim(): return None
    out, before = p.folder + '/mistakes', snapshot.read_json(result_file(name, o), {})
    r = {'package': p.id, 'fhc': snapshot.program_hash(), 'began': time.strftime('%Y-%m-%d %H:%M:%S'), 'cases': [], 'why': ''}
    try:
        p.prepare()
        p.project(False, False)
        built = p.command('build', [snapshot.FHC, 'build', 'all', '-v1', f'-j{o.jobs}'])
        order = p.folder + '/dist-newstyle/fhc/exact/order.json'
        if built.code or built.why: r['why'] = 'not built: ' + (built.why or snapshot.message(built.text))
        elif not os.path.exists(order): r['why'] = 'nothing to compile'
        else:
            os.makedirs(out + '/src')
            for c in before.get('cases', []):
                os.makedirs(f'{out}/src/{c["case"]}', exist_ok=True)
                snapshot.write(f'{out}/src/{c["case"]}/{c["file"]}', c['source'])
                snapshot.write(f'{out}/{c["case"]}.ghc', c['ghc'])
            words = [python(), '-I', HERE + '/project.py', order, out, '-n', str(o.count), '--seed', str(o.seed), '--kinds', o.kinds or chosen_kinds(name, o), '--max', str(o.max), '-j', str(o.jobs), '--fhc', snapshot.FHC, '--json', out + '/cases.json']
            told = p.command('mistakes', words, GHC=snapshot.tool('ghc'))
            r['cases'] = snapshot.read_json(out + '/cases.json', [])
            if told.why or not r['cases']: r['why'] = 'no mistakes made: ' + (told.why or told.text.strip()[-300:])
    finally:
        if not o.keep:
            p.clean()
            for d in ('/private/tmp/fhc-' + snapshot.user(p.folder), p.folder): shutil.rmtree(d, ignore_errors=True)
    snapshot.write(result_file(name, o), json.dumps(r, indent=1))
    return r


def line(r):
    count = collections.Counter(c['state'] for c in r['cases'])
    return f'{r["package"]}: ' + (', '.join(f'{count[x]} {x}' for x in STATES if count[x]) or r['why'].replace('\n', ' | ')[:300])


def run(words):
    o, names = Options(), []
    while words:
        w = words.pop(0)
        if w in ('--count', '--seed', '--max', '--first'): setattr(o, w[2:], int(words.pop(0)))
        elif w == '--kinds': o.kinds = words.pop(0)
        elif w == '--minutes': o.minutes = float(words.pop(0))
        elif w == '-j': o.jobs = int(words.pop(0))
        elif w == '--keep': o.keep = True
        elif w == '--again': o.again = []
        elif w.startswith('-'): sys.exit(f'packages.py has no option {w}.')
        elif o.again is not None and w in STATES: o.again.append(w)
        else: names.append(re.sub(r'-[0-9.]+$', '', w))
    os.makedirs(RESULTS, exist_ok=True)
    s, start = snapshot.Snapshot(), time.time()
    unknown = [n for n in names if n not in s.packages]
    if unknown: sys.exit(f'{s.name} has no ' + ', '.join(unknown))
    began = time.strftime('%Y-%m-%d %H:%M:%S', time.localtime(start))
    for name in names or s.order[:o.first or None]:
        if time.time() - start > o.minutes * 60: break
        before = snapshot.read_json(result_file(name, o), None)
        if o.again is None and before and not names: continue
        if o.again is not None and (not before or before['began'] >= began or before['fhc'] == snapshot.program_hash() or o.again and not any(c['state'] in o.again for c in before['cases'])): continue
        r = work(s, name, o)
        if r: print(line(r), flush=True)


def results():
    return [snapshot.read_json(os.path.join(RESULTS, f), {'cases': []}) for f in sorted(os.listdir(RESULTS)) if f.endswith('.json')]


def show(words):
    for r in results():
        for c in r['cases']:
            about = f'{c["state"]}: {r["package"]} {c["case"]} ({c["module"]})'
            if c['state'] in ('same', 'gave up') and not words or words and not any(w in about for w in words): continue
            print(about + (': ' + c['why'] if c.get('why') else ''))
            for l in c['lines']: print('      ' + l)


PAGE = ROOT + '/docs/errors.md'
BEGIN, END = '<!-- written by tests/errors/packages.py report --write -->', '<!-- end of packages.py -->'


def report(words):
    rs = [r for r in results() if r['cases']]
    kinds = collections.defaultdict(collections.Counter)
    for r in rs:
        for c in r['cases']: kinds[c['case'].split('_', 1)[1]][c['state']] += 1
    all_ = sum(kinds.values(), collections.Counter())
    judged = sum(n for x, n in all_.items() if x != 'gave up')
    head = {'same': "GHC's words", 'left': 'left to GHC', 'different': 'other words', 'accepted': 'accepted wrongly', 'refused': 'refused wrongly'}
    row = lambda name, c: f'| {name} | ' + ' | '.join(f'{c[x]:,}' for x in head) + ' |'
    out = [f'{judged:,} mistakes in modules of {len(rs):,} packages:', '', '| Mistake | ' + ' | '.join(head.values()) + ' |', '|---|' + '---|' * len(head), row('**all**', all_)]
    out += [row(k, c) for k, c in sorted(kinds.items(), key=lambda x: (-(sum(x[1].values()) - x[1]['same']), x[0]))]
    text = '\n'.join(out) + '\n'
    if words != ['--write']: print(text); return
    page = open(PAGE, encoding='utf-8').read()
    snapshot.write(PAGE, page[:page.index(BEGIN) + len(BEGIN)] + '\n' + text + page[page.index(END):])


def main():
    words = sys.argv[1:]
    what = words.pop(0) if words else 'help'
    if what == 'run': run(words)
    elif what == 'show': show(words)
    elif what == 'report': report(words)
    else: print(__doc__)


if __name__ == '__main__': main()
