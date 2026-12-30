#!/usr/bin/env python3
"""archives.py [OPTIONS] ARCHIVE|FOLDER..: reads every Haskell file of these packages with GHC's parser and with fhc's, and compares the trees.

An ARCHIVE is what Hackage has of a package (`NAME-VERSION.tar.gz`); in a FOLDER all of them are taken. Neither the package nor anything it depends on is built, so
this also tests with packages that no compiler can build any more. A file is read with the extensions that its .cabal file gives to any of the package's parts,
and with macros for the versions of the packages it depends on. GHC runs its own C preprocessor. A file that both refuse counts as the same; `--words` compares
what they say about it, too. Files that fhc has the C compiler preprocess (those with `__TIME__`, for example) and those with `-haddock` aren't compared.

Needs `out/stages` (tools/oracle/stages/build.sh), `out/parse` (blood build fhc.exact.core.parsetool.main -o out/parse) and `out/hi/builtin.things` (tests/hi/setup.sh).

  -j N         processes at once (default 4)
  --out DIR    where files and results go (default out/archives)
  --show N     how many differences of each file (default 2)
  --files N    how many files GHC reads at a time (default 150)
  --stop FILE  stops when this file exists, or after --minutes N; the next run goes on with the packages that are left
  --words FHC  compares what `FHC --as-ghc -c` says about the files that GHC's parser refuses
  --stages FILE, --parse FILE, --builtin FILE   other builds of what this needs
  --versions FILE   lines with a package and its version, for the macros (default: 1.0.0 for all that GHC doesn't have)"""
import collections, concurrent.futures, glob, json, os, re, shutil, subprocess, sys, tarfile, threading, time
HERE = os.path.dirname(os.path.realpath(__file__))
TREE = os.path.dirname(os.path.dirname(HERE))
GHC = os.environ.get('GHC') or shutil.which('ghc') or sys.exit('this needs GHC 9.8.4: put it on PATH, or its file name in GHC')
BIG_STACK = ['/bin/bash', '-c', 'ulimit -s 65520; exec "$@"', 'bash']
o = {'j': '4', 'out': TREE + '/out/archives', 'show': '2', 'files': '150', 'stop': '', 'minutes': '100000', 'words': '', 'stages': TREE + '/out/stages', 'parse': TREE + '/out/parse',
     'builtin': TREE + '/out/hi/builtin.things', 'versions': ''}
places, args = [], sys.argv[1:]
while args:
    a = args.pop(0)
    if a.startswith('-'):
        if a.lstrip('-') not in o or not args: print(__doc__); sys.exit(2)
        o[a.lstrip('-')] = args.pop(0)
    else: places.append(a)
OUT, END = os.path.abspath(o['out']), time.time() + 60 * float(o['minutes'])
os.makedirs(OUT + '/lists', exist_ok=True)

versions = {}  # first those that GHC has, for which it writes these macros itself
for r in subprocess.run([os.path.dirname(GHC) + '/ghc-pkg', 'list', '--global', '--simple-output'], capture_output=True, text=True, check=True).stdout.split():
    name, _, v = r.rpartition('-')
    versions[name] = v
own = set(versions)
if o['versions']:
    for line in open(o['versions']): versions.setdefault(*line.split())
# Headers of the packages that come with GHC, such as MachDeps.h: GHC knows where they are.
HEADERS = [d for d in dict.fromkeys(re.findall(r'/\S+', subprocess.run([os.path.dirname(GHC) + '/ghc-pkg', 'field', '*', 'include-dirs', '--global', '--simple-output'], capture_output=True, text=True).stdout)) if os.path.isdir(d)]

SOURCE = re.compile(r'\.l?hs(-boot)?$')
# What a source file may include
OTHER = re.compile(r'(^|/)[^/]*(\.(h|inc|hsinc|include|def|macros?|cpp)|\.cabal)$', re.I)
# A program that such a file names isn't run.
PROGRAMS = re.compile(rb'\{-#\s*OPTIONS(_GHC)?[^#]*\s-(F\b|pgm|fplugin)', re.I)


def unpack(archive, folder):
    """The sources of a package, and what they may include. Names that lead out of the folder are left out, and so are links."""
    out = []
    with tarfile.open(archive) as t:
        for m in t:
            parts = m.name.split('/')
            if not m.isfile() or m.size > 4000000 or m.name.startswith('/') or '..' in parts or not (SOURCE.search(m.name) or OTHER.search(m.name)): continue
            data = t.extractfile(m).read()
            path = folder + '/' + m.name
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'wb') as f: f.write(data)
            if SOURCE.search(m.name) and not PROGRAMS.search(data[:20000]) and '\t' not in m.name and '\n' not in m.name: out.append(path)
    return sorted(out)


def fields(text):
    """The fields of a .cabal file, those of all its parts together."""
    out, name, depth = collections.defaultdict(list), '', 0
    for line in text.split('\n'):
        if re.match(r'\s*--', line) or not line.strip(): continue
        indent = len(line) - len(line.lstrip())
        m = re.match(r'\s*([A-Za-z][\w-]*)\s*:(.*)', line)
        if m and not (name and indent > depth): name, depth, line = m[1].lower(), indent, m[2]
        elif name and indent > depth: pass
        else: name = ''; continue
        out[name].append(line.strip())
    return {k: ' '.join(v) for k, v in out.items()}


def flags_of(root):
    """With what GHC reads the files of a package."""
    cabal = glob.glob(glob.escape(root) + '/*.cabal')
    f = fields(open(cabal[0], encoding='utf-8', errors='replace').read()) if cabal else {}
    words = lambda *names: [w for n in names for w in re.split(r'[\s,]+', f.get(n, '')) if w]
    language = [w for w in words('default-language') if re.match(r'(Haskell|GHC)\d+$', w)]
    out = ['-X' + (language[0] if language else 'Haskell98')]
    # Parts of a package may ask for different modes of Safe Haskell, and GHC takes only one.
    out += ['-X' + w for w in dict.fromkeys(words('default-extensions', 'extensions')) if re.match(r'[A-Z]\w+$', w) and w not in ('Safe', 'Trustworthy', 'Unsafe')]
    out += [w for w in dict.fromkeys(words('ghc-options')) if re.match(r'-X[A-Z]\w+$|-cpp$|-fglasgow-exts$', w)]
    out += ['-optP' + w for w in dict.fromkeys(words('cpp-options')) if re.match(r'-[DU][A-Za-z_]\w*(=[\w.]*)?$', w)]
    out += ['-I' + os.path.normpath(root + '/' + d) for d in dict.fromkeys(words('include-dirs')) if not d.startswith(('/', '..', '$'))] + ['-I' + root] + ['-I' + d for d in HEADERS]
    needs = {m[1] for m in re.finditer(r'(?:^|[,\s])([A-Za-z][\w-]*[A-Za-z][\w-]*|[A-Za-z])(?=[\s,<>=^&|:{]|$)', f.get('build-depends', '') + ' ' + f.get('setup-depends', ''))} | own
    with open(root + '/fhc-test-macros.h', 'w') as h:
        for n in sorted(needs):
            v, u = versions.get(n, '1.0.0'), n.replace('-', '_')
            a, b, c = (v.split('.') + ['0', '0'])[:3]
            h.write('#define VERSION_%s "%s"\n#define MIN_VERSION_%s(major1,major2,minor) (\\\n  (major1) <  %s || \\\n  (major1) == %s && (major2) <  %s || \\\n  (major1) == %s && (major2) == %s && (minor) <= %s)\n'
                    % (u, v, u, a, a, b, a, b, c))
    return out + ['-optP-include', '-optP' + root + '/fhc-test-macros.h']


def words_of(fhc, name, path, flags, folder):
    """What is different in what the two say about a file that GHC's parser refuses."""
    env = {**os.environ, 'FHC_GHC_ONLY': '1', 'FHC_CACHE': OUT + '/cache', 'HOME': OUT + '/home'}

    def ask(*program):
        try: r = subprocess.run(BIG_STACK + list(program) + ['-c', '-v0', '-outputdir', folder] + flags + [path], capture_output=True, text=True, errors='replace', env=env, timeout=60)
        except subprocess.TimeoutExpired: return 'more than a minute'
        return r.stdout + r.stderr
    said, ours = open(name + '.refused', encoding='utf-8', errors='replace').read(), ask(fhc, '--as-ghc')
    if re.search("failed in phase `(C|Literate) pre-processor'", ours): return ''  # GHC lets these programs speak for themselves
    clean = lambda t: re.sub(r'\n{2,}', '\n', '\n' + t).strip()
    # `stages` leaves out some of what the whole of GHC says.
    if clean(ours) != clean(said): said = ask(GHC)
    return '' if clean(ours) == clean(said) else '  GHC says\n' + '\n'.join('    ' + x for x in clean(said).split('\n')[:8]) + '\n  fhc says\n' + '\n'.join('    ' + x for x in clean(ours).split('\n')[:8]) + '\n'


lock, total, start = threading.Lock(), collections.Counter(), time.time()


def batch(number, archives):
    folder = '%s/work%d' % (OUT, number)
    shutil.rmtree(folder, ignore_errors=True)
    os.makedirs(folder + '/trees')
    lines, names, bad = [], [], {}
    for archive in archives:
        name = re.sub(r'\.tar\.gz$', '', os.path.basename(archive))
        try: files = unpack(archive, folder)
        except (tarfile.TarError, OSError, EOFError) as e: files = []; bad[name] = '  the archive: %s\n' % e
        if files:
            flags = flags_of(folder + '/' + files[0][len(folder) + 1:].split('/')[0])
            for f in files:
                lines.append([str(len(lines)), f] + flags)
                names.append(name)
    write = lambda path, first: open(path, 'w').write(''.join('\t'.join([first(x)] + x[1:]) + '\n' for x in lines))
    write(folder + '/ghc.txt', lambda x: x[0])
    r = subprocess.run(BIG_STACK + [o['stages'], '--parse', folder + '/ghc.txt', folder + '/trees', '-package-env=-', '-no-user-package-db'], capture_output=True, text=True, errors='replace',
                       stdin=subprocess.DEVNULL, cwd=folder)
    done = [x for x in lines if any(os.path.exists('%s/trees/%s%s' % (folder, x[0], e)) for e in ('.ps', '.refused'))]
    lost = {x[0] for x in lines} - {x[0] for x in done}
    if r.returncode or lost: print('GHC: exit %d, %d files without an answer: %s' % (r.returncode, len(lost), (r.stderr or r.stdout)[-300:]), flush=True)
    asked = [x for x in lines if x[0] not in lost]
    first = 0
    said = ''
    # A file that ends the program is reported, and the next one goes on.
    while first < len(asked):
        open(folder + '/ours.txt', 'w').write(''.join('\t'.join(['%s/trees/%s.ps' % (folder, x[0])] + x[1:]) + '\n' for x in asked[first:]))
        try: p = subprocess.run(BIG_STACK + [o['parse'], o['builtin'], folder + '/ours.txt', '--show', o['show'], '--name'], capture_output=True, text=True, errors='replace', stdin=subprocess.DEVNULL, timeout=600)
        except subprocess.TimeoutExpired as e: p = subprocess.CompletedProcess([], 99, (e.stdout or b'').decode('utf-8', 'replace'), 'more than ten minutes')
        said += p.stdout
        if p.returncode in (0, 1) and ' modules the same, ' in p.stdout: break
        begun = re.findall(r'^-- (.*)$', p.stdout, re.M)
        at = next((i for i, x in enumerate(asked) if begun and x[1] == begun[-1]), first)
        said += '== crashed %s\n  %s\n' % (asked[at][1], (p.stderr.strip().split('\n') or [''])[0][:300])
        first = at + 1
    result = {}
    for m in re.finditer(r'^== \S+ (.*)\n((?:  .*\n?)*)', said, re.M): result[m[1]] = m[2]
    refused = [x for x in asked if os.path.exists('%s/trees/%s.refused' % (folder, x[0]))]
    if o['words']:
        for x in refused:
            if x[1] in result: continue
            d = words_of(o['words'], '%s/trees/%s' % (folder, x[0]), x[1], x[2:], folder + '/made')
            if d: result[x[1]] = d
    with lock:
        total['files'] += len(lines); total['packages'] += len(archives); total['refused'] += len(refused); total['different'] += len(result); total['no answer'] += len(lost)
        total['unsure'] += sum(int(n) for n in re.findall(r'(\d+) not compared$', said, re.M))
        with open(OUT + '/results.txt', 'a') as f:
            for x, n in zip(lines, names):
                if x[1] in result: f.write('== %s %s\n%s' % (n, x[1][len(folder) + 1:], result[x[1]].replace(folder + '/', '')))
            for n, why in bad.items(): f.write('== %s\n%s' % (n, why))
        with open(OUT + '/done.txt', 'a') as f: f.write(''.join(a + '\n' for a in archives))
        print('%d packages, %d files, %d refused by GHC, %d different, %d not compared, %d without an answer, %d s'
              % (total['packages'], total['files'], total['refused'], total['different'], total['unsure'], total['no answer'], time.time() - start), flush=True)
    shutil.rmtree(folder, ignore_errors=True)


found = []
for p in places: found += sorted(glob.glob(glob.escape(p) + '/**/*.tar.gz', recursive=True)) if os.path.isdir(p) else [p]
before = set(open(OUT + '/done.txt').read().split('\n')) if os.path.exists(OUT + '/done.txt') else set()
found = [a for a in found if a not in before]
print('%d packages, %d done before' % (len(found), len(before)), flush=True)


def batches():
    """Packages with about `--files` files together"""
    now, n = [], 0
    for a in found:
        try:
            with tarfile.open(a) as t: k = sum(1 for m in t if SOURCE.search(m.name))
        except (tarfile.TarError, OSError, EOFError): k = 0
        now.append(a); n += k
        if n >= int(o['files']): yield now; now, n = [], 0
    if now: yield now


def lane(items):
    while time.time() < END and not (o['stop'] and os.path.exists(o['stop'])):
        with lock: x = next(items, None)
        if x is None: return
        batch(*x)


items = iter(enumerate(batches()))
with concurrent.futures.ThreadPoolExecutor(int(o['j'])) as pool:
    for f in [pool.submit(lane, items) for _ in range(int(o['j']))]: f.result()
sys.exit(1 if total['different'] or total['no answer'] else 0)
