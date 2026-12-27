#!/usr/bin/env python3
"""run.py [OPTIONS] [PART..]: compares what we make of the modules of GHC's test suite with what GHC makes of them.

A PART is a piece of a folder's path in `testsuite/tests`: `rename`, `typecheck/should_fail`; without one all are run. Needs `out/stages`,
`out/hi/builtin.things` and `out/hi/index.txt` (tests/hi/setup.sh), and `out/suite-tool` (blood build fhc.exact.core.suitetool.main -o out/suite-tool).

GHC's answers go to `out/suite/ghc`; the trees that ours are equal to are deleted at once, because all together take 3 GB. Ours go to
`out/suite/ours.txt`, a line for each module as src/exact/rn/suite/main.blood says; what isn't run this time stays there from the last time.

  -j N         processes at once (default 4); run this through dev/slot.py -n N
  --bad        only modules that neither were the same nor refused by both the last time
  --again      ask GHC once more
  --show N     how many differences of each tree
  --print      write both trees next to GHC's dumps (ours: MODULE.ours, GHC's: MODULE.ghc)
  --only TEXT  only tests with TEXT in their names
  --flags TEXT flags for every module, before its own: `--flags -Wall`. The answers go to a folder of their own, `out/suite-Wall`.
  --texts      compares the warnings of the modules that GHC accepts, to the letter and in order, instead of the trees. This needs GHC's answers of a run
               without `--texts`, which say what modules have warnings.
  --refused    the same for what is said about the modules that GHC refuses
  --list FILE  other modules than those of the test suite: a line has a name, the source and GHC's flags, separated by tabs. The answers go to the folder of FILE,
               and `--texts` and `--refused` need no run before.
  --ask        only asks GHC about the modules of `--list`
  --tool FILE  another build of the suite tool
  --tests DIR  `testsuite/tests` of GHC's source (default: the one that dev/setup.py unpacks)"""
import collections, concurrent.futures, glob, os, re, shutil, subprocess, sys, time
HERE = os.path.dirname(os.path.realpath(__file__))
TREE = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
GHC = os.environ.get('GHC') or shutil.which('ghc') or sys.exit('this needs GHC 9.8.4: put it on PATH, or its file name in GHC')
OUT = TREE + '/out/suite'
WIRED = {'base', 'ghc-prim', 'ghc-bignum', 'rts', 'template-haskell'}  # their units have no version

o = {'j': '4', 'show': '2', 'only': '', 'flags': '', 'list': '', 'tool': TREE + '/out/suite-tool', 'tests': '/tmp/fghc-research.sw3Ezt/src/ghc-testsuite/ghc-9.8.4/testsuite/tests'}
again, bad, printing, texts, refused, only_ask, parts, args = False, False, False, False, False, False, [], sys.argv[1:]
while args:
    a = args.pop(0)
    if a == '--again': again = True
    elif a == '--bad': bad = True
    elif a == '--print': printing = True
    elif a == '--texts': texts = True
    elif a == '--refused': texts = refused = True
    elif a == '--ask': texts = only_ask = True
    elif a.startswith('-'):
        if a.lstrip('-') not in o or not args: print(__doc__); sys.exit(2)
        o[a.lstrip('-')] = args.pop(0)
    else: parts.append(a)
jobs = int(o['j'])
OUT += re.sub(r'[^\w-]', '', o['flags'])
if o['list']: OUT = os.path.dirname(os.path.abspath(o['list']))
os.makedirs(OUT + '/lists', exist_ok=True)

LIBDIR = subprocess.run([GHC, '--print-libdir'], capture_output=True, text=True, check=True).stdout.strip()
# Where MachDeps.h is: GHC knows that from the package `rts`.
INCLUDE = os.path.dirname(glob.glob(LIBDIR + '/*/rts-*/include/MachDeps.h')[0])

def packages():
    """What the tool must know of the package database."""
    lines, names = [], {}
    records = [r for r in subprocess.run([os.path.dirname(GHC) + '/ghc-pkg', 'dump', '--global'], capture_output=True, text=True, check=True).stdout.split('\n---\n')]
    fields = []
    for r in records:
        f = collections.defaultdict(str)
        key = ''
        for line in r.split('\n'):
            m = re.match(r'([a-z-]+):(.*)', line)
            if m: key, line = m[1], m[2]
            f[key] += ' ' + line.strip()
        f = {k: v.split() for k, v in f.items()}
        fields.append(f)
        names[f['id'][0]] = f['name'][0] if f['name'][0] in WIRED else f['id'][0]
    for f in fields:
        unit = names[f['id'][0]]
        lines.append(' '.join(['unit', unit, f['name'][0], 'yes' if f.get('exposed') == ['True'] else 'no'] + [names[x] for x in f.get('depends', []) if x in names]))
        # `M from U:M` is a module of another unit that has it exposed as well.
        lines += ['module %s %s' % (m, unit) for m in re.split(r'[ ,]+', re.sub(r'\S+ from \S+', '', ' '.join(f.get('exposed-modules', [])))) if m]
    with open(OUT + '/packages.txt', 'w') as out: out.write('\n'.join(lines) + '\n')
    # `generatePackageVersionMacros`: without cabal GHC itself writes these for the packages that are exposed.
    with open(OUT + '/macros.h', 'w') as out:
        for f in fields:
            if f.get('exposed') != ['True']: continue
            name, version = f['name'][0].replace('-', '_'), f['version'][0]
            a, b, c = (version.split('.') + ['0', '0'])[:3]
            out.write('#define VERSION_%s "%s"\n#define MIN_VERSION_%s(major1,major2,minor) (\\\n  (major1) <  %s || \\\n  (major1) == %s && (major2) <  %s || \\\n  (major1) == %s && (major2) == %s && (minor) <= %s)\n\n'
                      % (name, version, name, a, a, b, a, b, c))

def chunks(tests, name):
    """Splits the tests into lists of about 60, so that a slow or broken one delays few others. The modules of a test stay together."""
    lists, last = [[]], ''
    for x in tests:
        m = re.search(r'\t-hidir\t([^\t]*)', x)
        if len(lists[-1]) >= 60 and not (m and m[1] == last): lists.append([])
        lists[-1].append(x)
        last = m[1] if m else ''
    out = []
    for i, l in enumerate(lists):
        p = '%s/lists/%s%d.txt' % (OUT, name, i)
        with open(p, 'w') as f: f.write('\n'.join(l) + '\n')
        out.append(p)
    return out

BIG_STACK = ['/bin/bash', '-c', 'ulimit -s 65520; exec "$@"', 'bash']

def answered(test):
    """Whether GHC's answer to a line of the list is there, with the tree if there is one. The file `asked` has the flags it was given."""
    name, _, *flags = test.split('\t')
    d = '%s/ghc/%s' % (OUT, name)
    try:
        with open(d + '/asked') as f:
            if f.read() != '\n'.join(flags): return False
        with open(d + '/messages') as f: accepted = f.readline().startswith('accepted')
    except FileNotFoundError: return False
    return not accepted or any(x.endswith('.tc') for x in os.listdir(d))

def warned(test):
    """Whether GHC accepted a line of the list and warned; with `--refused`, whether it refused it."""
    try:
        with open('%s/ghc/%s/messages' % (OUT, test.split('\t')[0])) as f: said = f.read()
    except FileNotFoundError: return False
    return said.startswith('refused') if refused else said.startswith('accepted') and '\nwarning\t' in said

def ask_ghc(listing):
    there = (lambda x: os.path.exists('%s/ghc/%s/texts' % (OUT, x.split('\t')[0]))) if texts else answered
    left = [x for x in open(listing).read().split('\n') if x and (again or not there(x))]
    if not left: return 0
    with open(listing + '.ghc', 'w') as f: f.write('\n'.join(left) + '\n')
    r = subprocess.run(BIG_STACK + [TREE + '/out/stages', '--suite', listing + '.ghc'] + (['--texts', '--stage', 'ps'] if texts else ['--stage', 'tc']) + ['--dump', OUT + '/ghc', '-package-env=-', '-no-user-package-db'],
                       capture_output=True, text=True, errors='replace', stdin=subprocess.DEVNULL, cwd=OUT)
    if r.returncode: print('%s: exit %d: %s' % (listing, r.returncode, (r.stderr or r.stdout)[-300:]))
    for x in left:
        name, _, *flags = x.split('\t')
        d = '%s/ghc/%s' % (OUT, name)
        if os.path.exists(d + '/messages'):
            with open(d + '/asked', 'w') as f: f.write('\n'.join(flags))
        for y in os.listdir(d) if texts else []:
            if y.endswith('.ps'): os.remove(d + '/' + y)
    return len(left)

def both(listing):
    start = time.time()
    n = ask_ghc(listing)
    middle = time.time()
    answers = ask_us(listing)
    end = time.time()
    if not (printing or texts):
        for x in answers.split('\n'):
            if x[:1] in ('', ' ') or x.split('\t')[1] != 'same': continue
            d = '%s/ghc/%s/' % (OUT, x.split('\t')[0])
            # A refused module that has a tree is one that GHC's desugarer or driver refuses. `answered` can't tell that its tree is missing.
            with open(d + 'messages') as f: accepted = f.readline().startswith('accepted')
            for y in os.listdir(d) if accepted else []:
                if y.endswith('.tc'): os.remove(d + y)
    return answers, n, middle - start, end - middle

def by_name(text):
    """The answers of the suite tool, by module."""
    out, name = {}, None
    for x in text.split('\n'):
        if x and x[0] != ' ':
            name = x.split('\t')[0]
            out[name] = x
        elif x and name: out[name] += '\n' + x
    return out

def ask_us(listing):
    """Our answers. A module that ends the program gets the answer `crashed`, and the next one goes on."""
    names, out, start = [x.split('\t')[0] for x in open(listing)], '', []
    options = ['--show', o['show'], '--flag', '-I' + INCLUDE, '--flag', '-optP-include', '--flag', '-optP' + OUT + '/macros.h'] + (['--print'] if printing else []) + (['--texts'] if texts else [])
    while True:
        with subprocess.Popen(BIG_STACK + [os.path.abspath(o['tool']), TREE + '/out/hi/builtin.things', TREE + '/out/hi/index.txt', OUT + '/packages.txt', listing, OUT + '/ghc'] + options + start,
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, errors='replace') as p:
            try: said, err = p.communicate(timeout=120)
            except subprocess.TimeoutExpired:
                p.kill()
                said, err = p.communicate()
                err = 'more than 120 s'
        out += said
        if p.returncode == 0: return out
        done = [x.split('\t')[0] for x in out.split('\n') if x[:1] not in ('', ' ')]
        left = names[len(done):]
        if not left: return out
        why = [x.strip() for x in err.split('\n') if x.strip()]
        spots = [re.sub(r'fhc_fhc\.exact\.core\.|\(0x\w+\)|#\d+', '', x).strip() for x in why if x.startswith('#')]
        out += '%s\tcrashed\t%s; %s\n' % (left[0], why[0] if why else 'signal %d' % -p.returncode, ' < '.join(spots[:4]))
        start = ['--from', left[0]]
        if len(left) == 1: return out

def told(text):
    """The warnings that a tool printed, in order: the text of each, or a match with place and flag if it has no text."""
    blocks = [x.strip('\n') for x in re.findall(r'^<<<\n(.*?)^>>>$', text, re.S | re.M)]
    return [re.fullmatch(r'no text: (\d+:\d+) ?(\S*)', x) or x for x in blocks]

def is_at(message, place):
    """Whether a message of GHC is about this place and has this flag."""
    m = re.search(r'(?:^|:)(?:(\d+):(\d+)|\((\d+),(\d+)\)-\S+?)(?:-\d+)?: warning:(.*)', message.split('\n')[0])
    return bool(m) and '%s:%s' % (m[1] or m[3], m[2] or m[4]) == place[1] and ('[-W' + place[2] in m[5] if place[2] else '[-W' not in m[5])

def unnumbered(message):
    """A message about a rule without the unique numbers of local names (`$dNum_a2YR`). They count what the process did before, and many modules share one here."""
    return re.sub(r'(?<=\w)_[a-z][0-9A-Za-z]{2,}\b', '_N', message) if re.search(r'RULE|[Rr]ule', message) else message

def codes(messages):
    """The numbers of the messages, for a summary."""
    return ' '.join(sorted({m[1] for x in messages for m in [re.search(r'\[GHC-(\d+)\]', x)] if m}))

def compare_texts(answers):
    """Prints how what we say and what GHC says differ."""
    same, modules, no_text, left = 0, collections.Counter(), collections.Counter(), collections.Counter()
    with open(OUT + '/texts.txt', 'w') as out:
        for name, x in by_name(answers).items():
            word, *why = x.split('\n')[0].split('\t')[1:]
            with open('%s/ghc/%s/texts' % (OUT, name)) as f: theirs = told(f.read())
            if word not in ('told', 'said') and {'87110', '61948'} & set(codes(theirs).split()):
                modules['a module is missing'] += 1
                continue
            if word not in ('told', 'said'):
                modules['not told'] += 1
                left[word + ': ' + re.sub(r'\d+', 'N', re.sub(r'^\d+:\d+ ', '', ' '.join(why)))] += 1
                out.write('%s: %s %s | %s\n' % (name, word, ' '.join(why), codes(theirs)))
                continue
            ours = told('\n'.join(l[2:] for l in x.split('\n')[1:]))
            # GHC's side reads the options itself, and says nothing about them.
            ours = [y for y in ours if not (isinstance(y, str) and y.startswith('on the commandline:'))]
            rest, order = list(theirs), []
            for y in list(ours):
                at = next((i for i, z in enumerate(theirs) if i not in order and (unnumbered(y) == unnumbered(z) if isinstance(y, str) else is_at(z, y))), None)
                if at is None: continue
                order.append(at)
                ours.remove(y)
                rest.remove(theirs[at])
                if isinstance(y, str): same += 1
                else:
                    no_text[y[2] or 'no flag'] += 1
                    out.write('%s: %s\n' % (name, y[0]))
            lines = ['  GHC:\n    ' + z.replace('\n', '\n    ') for z in rest] + ['  here:\n    ' + (y if isinstance(y, str) else y[0]).replace('\n', '\n    ') for y in ours]
            if not lines and order != sorted(order): lines = ['  another order: GHC\'s number %s' % ' '.join(str(i + 1) for i in order)]
            modules['different' if lines else 'the same'] += 1
            if lines: out.write('%s:\n%s\n' % (name, '\n'.join(lines)))
    print('%d messages the same; modules: %s; details: %s' % (same, ', '.join('%d %s' % (n, k) for k, n in modules.most_common()), OUT + '/texts.txt'))
    if no_text: print('without a text: ' + ', '.join('%s %d' % x for x in no_text.most_common()))
    for why, n in left.most_common(): print('%5d %s' % (n, why[:150]))

if o['list']: listing = open(o['list']).read()
else: listing = subprocess.run([sys.executable, '-I', HERE + '/list.py', o['tests'], OUT + '/interfaces'] + parts, capture_output=True, text=True, check=True).stdout
tests, seen = [], set()
for x in listing.split('\n'):
    name = x.split('\t')[0]
    if not name or name in seen or o['only'] not in name: continue
    seen.add(name)
    tests.append('\t'.join(x.split('\t')[:2] + o['flags'].split() + x.split('\t')[2:]))
old = by_name(open(OUT + '/ours.txt').read()) if os.path.exists(OUT + '/ours.txt') else {}
if not (parts or bad or o['only']): old = {k: x for k, x in old.items() if k in seen}
if bad: tests = [x for x in tests if old.get(x.split('\t')[0], '\t').split('\t')[1] not in ('same', 'elsewhere')]
packages()
if texts and o['list']:
    # Who asks for the texts gets the answers to all modules.
    with concurrent.futures.ThreadPoolExecutor(jobs) as pool: list(pool.map(ask_ghc, chunks(tests, 'ask')))
    again = False
if only_ask: sys.exit()
if texts: tests = [x for x in tests if warned(x)]
with concurrent.futures.ThreadPoolExecutor(jobs) as pool: parts = list(pool.map(both, chunks(tests, 'part')))
answers = ''.join(x[0] for x in parts)
if texts:
    compare_texts(answers)
    sys.exit()
old.update(by_name(answers))
with open(OUT + '/ours.txt', 'w') as f: f.write('\n'.join(old.values()) + '\n')
count, reasons, example = collections.Counter(), collections.Counter(), {}
for line in answers.split('\n'):
    if line[:1] in ('', ' '): continue
    name, word, *more = line.split('\t')
    count[word] += 1
    if word in ('same', 'different'): continue
    why = word + ': ' + re.sub(r'\d+', 'N', re.sub(r'^\d+:\d+ ', '', ' '.join(more)).split('; GHC:')[0] if word != 'accepted' else re.sub(r'^GHC: \d+:\d+', 'GHC', ' '.join(more)).split(']')[0])
    reasons[why] += 1
    example.setdefault(why, name)
print('%d modules: %s' % (len(tests), ', '.join('%d %s' % (n, k) for k, n in count.most_common())))
print('GHC took %.0f s for %d, we took %.0f s (processor time of %d processes)' % (sum(x[2] for x in parts), sum(x[1] for x in parts), sum(x[3] for x in parts), jobs))
for why, n in reasons.most_common(60): print('%5d %s | %s' % (n, why[:150], example[why]))
