#!/usr/bin/env python3
"""project.py ORDER OUT [OPTIONS]: makes the mistakes of edits.py in the modules of a whole project, one at a time, and compares all that fhc says about each with what `ghc -c` says.

ORDER is the file dist-newstyle/fhc/exact/order.json of a project that fhc has built. It names the modules, their options and the files that others import, so that modules with splices and
imports from everywhere are covered as well. Nothing in the project is changed. OUT gets the changed modules (src/NNNN_KIND/NAME.hs) and what GHC and fhc say about each (NNNN_KIND.ghc
and .ours); GHC isn't asked again about a module that is there already.

  -n N         how many modules (default 100)
  --seed N     for other mistakes (default 1)
  --kinds K,.. only these kinds of mistakes, as for edits.py
  --max N      only modules of at most N lines (default 400)
  --only TEXT  only modules whose name contains this
  --each FILE  the modules that FILE names, one a line, of any length; each gets every kind of mistake before one gets a second of the same kind
  --splices    only modules that may have splices
  --plain      no mistakes: each module once as it is
  --alone      without GHC: prints what fhc leaves to GHC and what it accepts
  -j N         processes at once (default 4)
  --fhc FILE   the compiler (default out/fhc)
  --json FILE  writes all about each mistake to FILE, for packages.py
  --lines N    lines of each difference (default 12)"""
import collections, difflib, importlib.util, json, os, random, re, shutil, statistics, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.realpath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
GHC = os.environ.get('GHC') or shutil.which('ghc') or sys.exit('this needs GHC 9.8.4: put it on PATH, or its file name in GHC')
spec = importlib.util.spec_from_file_location('edits', HERE + '/edits.py')
edits = importlib.util.module_from_spec(spec)
spec.loader.exec_module(edits)

o = {'n': '100', 'seed': '1', 'kinds': 'text,names,decls,wrong-import', 'max': '400', 'only': '', 'each': '', 'j': '4', 'fhc': ROOT + '/out/fhc', 'lines': '12', 'json': ''}
splices, plain, alone, files, args = False, False, False, [], sys.argv[1:]
while args:
    a = args.pop(0)
    if a == '--splices': splices = True
    elif a == '--plain': plain = True
    elif a == '--alone': alone = True
    elif a.startswith('-'):
        if a.lstrip('-') not in o or not args: print(__doc__); sys.exit(2)
        o[a.lstrip('-')] = args.pop(0)
    else: files.append(os.path.abspath(a))
if len(files) != 2: print(__doc__); sys.exit(2)
ORDER, OUT = files
FHC, LINES = os.path.abspath(o['fhc']), int(o['lines'])
base = json.load(open(ORDER))
units = base['units']
of = {m['number']: m for m in base['modules']}


def may_splice(m, text): return bool(re.search(r'TemplateHaskell\b|QuasiQuotes', text + ' '.join(units[m['unit']]['how']['options'])))


def read(path): return open(path, encoding='utf-8', errors='replace', newline='').read()


def words(u):
    """GHC's options for a unit: the driver writes them for the modules that GHC has to compile."""
    return '%s/%s.words' % (os.path.dirname(ORDER), units[u]['id'])


def options(u):
    """The same with GHC's own preprocessor and assembler: messages name the program."""
    at = '%s/o/%s.words' % (OUT, units[u]['id'])
    with open(at, 'w') as f: f.write(re.sub(r'^(-pgm[aP]\n.*|-opta.*)\n', '', read(words(u)), flags=re.M))
    return at


def in_one_shot(text):
    """What `ghc --make` says about a program that failed, as `ghc -c` says it: without a place."""
    return re.sub(r"^\n?\S+:1:1: error:\n    (`[^\n]*' failed in phase [^\n]*)\n  \|\n1 \|[^\n]*\n  \| \^[^\n]*", r'\1', text, flags=re.M)


def without_macros(text):
    """The C preprocessor names the file with the macros `MIN_VERSION_x`. GHC writes one of its own under a name that is always another one; fhc uses cabal's."""
    return re.sub(r'^ *\d+ \|', '1 |', re.sub(r'\S*/(ghc\d+_\d+/ghc_\d+\.h|cabal_macros\.h):\d+', 'macros.h', text), flags=re.M) if 'macros.h:' in text or re.search(r'/ghc_\d+\.h:', text) else text


def needed(u):
    """The project's units that a unit depends on."""
    by_id, out, new = {x['id']: i for i, x in enumerate(units)}, set(), [u]
    while new:
        for d in units[new.pop()].get('depends', []):
            i = by_id.get(d)
            if i is not None and i not in out: out.add(i); new.append(i)
    return out


def run(command, **more):
    since = time.monotonic()
    r = subprocess.run(['bash', '-c', 'ulimit -s 65520; exec "$@"', '-'] + command, capture_output=True, **more)
    return r, time.monotonic() - since


def ask_ghc(case):
    here, m, file = case
    at = '%s/%s.ghc' % (OUT, here)
    if os.path.exists(at): return
    # GHC looks for a library of each of the project's other packages if a splice needs one, and there is none; object files on the command line do as well.
    more, links = [], '%s/o/%s.links' % (OUT, here)
    if may_splice(m, read(file)):
        os.makedirs(links, exist_ok=True)
        others = needed(m['unit'])
        for x in base['modules']:
            if x['unit'] not in others or x['boot'] or not os.path.exists(x['object']): continue
            more.append('%s/%d.o' % (links, x['number']))
            if not os.path.lexists(more[-1]): os.symlink(x['object'], more[-1])
    r, took = run([GHC, '-c', '@' + options(m['unit']), '-fforce-recomp'] + more + ['-o', '%s/o/%s.dyn_o' % (OUT, here), '-ohi', '%s/o/%s.dyn_hi' % (OUT, here), file], cwd=units[m['unit']]['dir'], env=dict(os.environ, HOME=OUT + '/home', TERM='dumb'))
    text = r.stderr.decode(errors='replace')
    if text.startswith('Warning: the following files would be used as linker inputs'): text = text.split('\n', 1)[1]
    # Warnings about options name the file that these come in here. cabal writes them into the command.
    text = text.replace('%s/o/%s.words: ' % (OUT, units[m['unit']]['id']), 'on the commandline: ')
    # The linker's remarks can stand between each other's words.
    text = re.sub(r'(dylib \(.*was built for newer macOS version.*|ignoring duplicate libraries.*)\n+', '', text.replace('ld: warning: ', ''))
    with open(at, 'w') as f: f.write('exit %d, %.3f s\n%s' % (r.returncode, took, text))
    shutil.rmtree(links, ignore_errors=True)


def ask_fhc(case):
    here, m, file = case
    order = dict(base, modules=[dict(x, file=file, text=file, iface='%s/o/%s.dyn_hi' % (OUT, here), object='%s/o/%s.dyn_o' % (OUT, here)) if x['number'] == m['number'] else x for x in base['modules']])
    at = '%s/o/%s.json' % (OUT, here)
    json.dump(order, open(at, 'w'))
    boot = next((x['number'] for x in base['modules'] if x['boot'] and x['unit'] == m['unit'] and x['name'] == m['name']), 0)
    task = {'number': m['number'], 'imports': [{'number': x['number'], 'object': ''} for x in base['modules'] if x['number'] != m['number'] and os.path.exists(x['iface'])], 'boot': boot, 'units': [], 'homes': [], 'confs': []}
    r, took = run([FHC, '--exact-compiler', at, '6000'], input=json.dumps(task).encode() + b'\n', env=dict(os.environ, HOME=OUT + '/home', FHC_CACHE=OUT + '/cache', FHC_HOME=ROOT, TERM='dumb'))
    os.remove(at)
    answers = [json.loads(l) for l in r.stdout.split(b'\n') if l.strip()]
    if r.returncode or not answers: return {'ok': False, 'lacks': '', 'final': True, 'messages': ['fhc stopped with exit code %d: %s' % (r.returncode, r.stderr[-300:].decode(errors='replace'))]}, took
    return answers[-1], took


def main():
    os.makedirs(OUT + '/o', exist_ok=True)
    os.makedirs(OUT + '/home', exist_ok=True)
    modules = [m for m in base['modules'] if not m['boot'] and m['file'].endswith('.hs') and os.path.exists(m['file']) and os.path.exists(words(m['unit'])) and o['only'] in m['name']]
    texts = {m['number']: read(m['file']) for m in modules}
    each = open(o['each']).read().split() if o['each'] else []
    modules = [m for m in modules if (m['name'] in each if each else texts[m['number']].count('\n') <= int(o['max'])) and (not splices or may_splice(m, texts[m['number']]))]
    if not modules: sys.exit('no such modules')
    kinds = edits.kinds_of(o['kinds'])
    if each and len(modules) * len(kinds) > int(o['n']): print('-n is less than %d modules times %d kinds' % (len(modules), len(kinds)))
    rnd, tries, cases = random.Random(int(o['seed'])), 0, []
    while len(cases) < int(o['n']) and tries < 20 * int(o['n']):
        if plain and tries == len(modules): break
        m, kind = (modules[tries], 'plain') if plain else (modules[tries % len(modules)], kinds[tries // len(modules) % len(kinds)]) if each else (rnd.choice(modules), kinds[tries % len(kinds)])
        tries += 1
        text = texts[m['number']]
        new = text if plain else edits.KINDS[kind](edits.Module(text, rnd))
        if not new or not plain and new == text: continue
        here = '%04d_%s' % (len(cases), kind)
        file = '%s/src/%s/%s' % (OUT, here, os.path.basename(m['file']))
        os.makedirs(os.path.dirname(file), exist_ok=True)
        if os.path.exists(file) and read(file) != new and os.path.exists('%s/%s.ghc' % (OUT, here)): os.remove('%s/%s.ghc' % (OUT, here))
        with open(file, 'w', encoding='utf-8', newline='') as f: f.write(new)
        cases.append((here, m, file))
    with ThreadPoolExecutor(int(o['j'])) as pool:
        if not alone: list(pool.map(ask_ghc, cases))
        ours = list(pool.map(ask_fhc, cases))
    count, times, notes = collections.Counter(), [], []
    for (here, m, file), (a, took) in zip(cases, ours):
        mine = '\n\n'.join(x.strip('\n') for x in a['messages'])
        with open('%s/%s.ours' % (OUT, here), 'w') as f: f.write('%s, %.3f s\n%s' % ('ok' if a['ok'] else a['lacks'] or ('refused' if a.get('final') else 'left to GHC'), took, mine))
        name = '%s (%s)' % (here, m['name'])
        if alone:
            how = 'accepted' + (' with warnings' if mine else '') if a['ok'] else 'refused' if a.get('final') else 'left to GHC'
            count[how] += 1
            if how != 'refused': print('%s: %s %s' % (name, how, '' if a['ok'] else a['lacks'] or ' '.join(a['messages'])[:200]))
            continue
        first, _, theirs = read('%s/%s.ghc' % (OUT, here)).partition('\n')
        refused = first.startswith('exit 1')
        # What fhc doesn't word costs its own time and then GHC's.
        final = a['ok'] or a.get('final')
        times.append((float(first.split()[-2]), took if final else took + float(first.split()[-2])))
        why, lines = '', []
        if not first.startswith(('exit 0', 'exit 1,')): state = 'gave up'
        elif not final: state, why = 'left', a['lacks'] or ' '.join(a['messages'])[:200]
        elif a['ok'] == refused: state, lines = 'accepted' if a['ok'] else 'refused', (theirs if a['ok'] else mine).split('\n')
        elif without_macros(in_one_shot(mine)).strip() == without_macros(theirs).strip(): state = 'same'
        else: state, lines = 'different', [l for l in list(difflib.unified_diff(theirs.strip().split('\n'), mine.strip().split('\n'), lineterm='', n=0))[2:] if not l.startswith('@@')]
        count[state] += 1
        lines = [l[:300] for l in lines[:LINES]]
        notes.append({'case': here, 'module': m['name'], 'file': os.path.basename(file), 'state': state, 'why': why, 'lines': lines, 'source': read(file), 'ghc': first + '\n' + theirs})
        if state in ('same', 'gave up'): continue
        print(name + {'left': ': left to GHC: ' + why, 'accepted': ': fhc accepts it', 'refused': ': fhc refuses it', 'different': ": other words (-: GHC's)"}[state])
        for l in lines: print('      ' + l)
    p95 = lambda l: sorted(l)[max(0, len(l) * 95 // 100 - 1)]
    print('%d modules: %s' % (len(cases), ', '.join('%d %s' % (n, k) for k, n in count.most_common())))
    if alone: return
    if o['json']:
        with open(o['json'], 'w') as f: json.dump(notes, f, indent=1)
    print('until the message, median and 95th percentile: GHC %.2f s and %.2f s, fhc %.2f s and %.2f s' % (statistics.median(x for x, _ in times), p95([x for x, _ in times]), statistics.median(y for _, y in times), p95([y for _, y in times])))
    sys.exit(1 if count['different'] or count['accepted'] or count['refused'] else 0)


if __name__ == '__main__': main()
