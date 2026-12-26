#!/usr/bin/env python3
"""warnings.py [OPTIONS] PACKAGE..: compares our warnings on whole packages with GHC's: place and flag of each.

Needs the dumps of the packages, one archive each (DUMPS/PACKAGE.tgz with `dump/` and `o/`, stages ps, rn, iface, tc of tools/oracle/stages/export.py),
and the module tool (`blood build fhc.exact.core.moduletool.main -o out/module-tool`). GHC compiles the packages once more, with `-fno-code`; its answers
stay in out/warnings/PACKAGE.ghc.

  --dumps DIR    default: out/dumps
  --args DIR     GHC's own packages: the files that tools/oracle/stages/ghc_source.py wrote
  --flags TEXT   which warnings GHC looks for (default: -Wall)
  --tool FILE    another build of the module tool
  --texts        compares everything that is printed for a warning, and the order. For this the tool must be that of src/exact/compile/tool, because the
                 desugarer warns, too (default: out/compile-tool). GHC compiles with `--make` here, and then knows where the names of the package's other
                 modules are; what it says of that is left out. So are packages in front of module names, because the tool doesn't know the visible ones.
  --show N       how many differences of a module (default 6)
  -j N           packages at a time (default 3); run it through dev/slot.py -n N"""
import concurrent.futures, glob, os, re, shutil, subprocess, sys, tempfile, types

HERE = os.path.dirname(os.path.realpath(__file__))
TREE = os.path.dirname(os.path.dirname(HERE))
o = {'dumps': TREE + '/out/dumps', 'args': None, 'flags': '-Wall', 'tool': None, 'show': '6', 'j': '3'}
packages, args = [], sys.argv[1:]
while args:
    a = args.pop(0)
    if not a.startswith('-'): packages.append(a); continue
    if a == '--texts': o['texts'] = '1'; continue
    if a.lstrip('-') not in o or not args: print(__doc__); sys.exit(2)
    o[a.lstrip('-')] = args.pop(0)
o['tool'] = os.path.abspath(o['tool'] or TREE + ('/out/compile-tool' if 'texts' in o else '/out/module-tool'))
OUT = TREE + '/out/warnings' + re.sub(r'[^\w-]', '', o['flags'].replace('-Wall', ''))
os.makedirs(OUT, exist_ok=True)

# export.py knows how GHC is called for a package.
export = types.ModuleType('export')
export.__file__ = TREE + '/tools/oracle/stages/export.py'
with open(export.__file__) as f: text = f.read()
assert text.endswith('\nmain()\n')
exec(compile(text[:-7], export.__file__, 'exec'), export.__dict__)

# Codes of the driver's and the desugarer's warnings, which the module tool can't know
with open(TREE + '/src/exact/rn/suite/main.blood') as f: OTHERS = set(re.findall(r'"(\d+)"', re.search(r'const OTHERS.*?\n\]', f.read(), re.S)[0]))

def words(text):
    """Takes a response file apart as GHC does."""
    out, cur, quote, escaped = [], None, None, False
    for c in text:
        if escaped: cur, escaped = (cur or '') + c, False
        elif c == '\\': escaped = True
        elif quote:
            if c == quote: quote = None
            else: cur += c
        elif c in '"\'': quote, cur = c, cur or ''
        elif c.isspace():
            if cur is not None: out.append(cur); cur = None
        else: cur = (cur or '') + c
    return out + ([cur] if cur is not None else [])

def command(package):
    """GHC's source files and other arguments for a package."""
    all_ = []
    for a in export.command(package, o['args']) or []:
        if a[:1] == '@':
            with open(a[1:]) as f: all_ += words(f.read())
        else: all_.append(a)
    files = [a for a in all_ if re.search(r'\.(hs|lhs|hsc|hs-boot|lhs-boot)$', a) and a[:1] != '-']
    return files, [x for a in all_ if a not in files and a != '-v0' for x in (o['flags'].split() if a == '-w' else [a])]

def ghc(package, files, flags, work):
    """GHC's warnings by source file, or by module for those that are about the command line: place and flag. Some modules of some packages don't compile."""
    path = '%s/%s.ghc' % (OUT, package)
    if not os.path.exists(path):
        r = subprocess.run([export.GHC, '--make', '-fkeep-going', '-fno-code', '-fforce-recomp', '-v0'] + flags + files + ['-outputdir', work + '/ghc', '-ferror-spans', '-fdiagnostics-color=never', '-fno-show-warning-groups'],
                           capture_output=True, text=True, errors='replace', stdin=subprocess.DEVNULL, cwd=work)
        with open(path, 'w') as f: f.write(r.stderr)
    out = {}
    with open(path) as f: said = f.read()
    for m in re.finditer(r'^on the commandline: warning:(?: \[GHC-\d+\])? \[-W([\w-]+)[^\n]*\n\s*‘([\w.]+)’', said, re.M): out.setdefault(m[2], set()).add('0:0-0:1 ' + m[1])
    for m in re.finditer(r'^(\S[^\n]*?):(\S+): warning:((?: \[[^\]\n]*\])*)', said, re.M):
        code = re.search(r'\[GHC-0*(\d+)\]', m[3])
        if code and code[1] in OTHERS: continue
        flag = re.search(r'\[-W([\w-]+)', m[3])
        p = m[2]
        q = re.fullmatch(r'\((\d+),(\d+)\)-\((\d+),(\d+)\)', p)
        if q: place = '%s:%s-%s:%d' % (q[1], q[2], q[3], int(q[4]) + 1)
        else:
            q = re.fullmatch(r'(\d+):(\d+)(?:-(\d+))?', p)
            if not q: place = '0:0-0:0'
            else: place = '%s:%s-%s:%d' % (q[1], q[2], q[1], int(q[3] or q[2]) + 1)
        name = flag[1] if flag else '-'
        if name.startswith('x-') or name in ('deprecations', 'warnings-deprecations'): name = 'category'
        out.setdefault(os.path.normpath(m[1]), set()).add(place + ' ' + name)
    return out

HEAD = re.compile(r'(\S[^\n]*?):((?:\d+:\d+(?:-\d+)?|\(\d+,\d+\)-\(\d+,\d+\)): (?:warning|error):(?: \[[^\]]*\])*)')

def blocks(text):
    """The messages among what GHC printed: the file, the rest of the first line's head, and the whole text."""
    out, keep = [], False
    for line in text.split('\n'):
        m = HEAD.match(line)
        if m: out.append([os.path.normpath(m[1]), m[2], []])
        elif line.startswith('on the commandline: '): out.append(['', line, []]); m = True
        if m or re.match(r'(In file included from|<no location info>|\S+:\d+:\d+: )', line): keep = bool(m)
        if keep: out[-1][2].append(line)
    return [(f, h, '\n'.join(l).strip('\n')) for f, h, l in out]

def one_shot(text):
    """A text of `ghc --make` as `ghc -c` would have it, but for line breaks: without the places of names from other modules of the package. Nothing if it has none."""
    if not re.search(r'originally\s+defined', text): return ''
    text = re.sub(r'\s*\(and originally defined\s+at\s+[^\s)]+\)', '', text)
    return re.sub(r'\s+', ' ', re.sub(r'(originally\s+defined\s+in\s+‘[^’]*’)\s+at\s+[^\s)]+', r'\1', text))

def texts(package, by_dump, stdout):
    """Compares whole messages: how many modules, how many with differences, how many messages the same."""
    with open('%s/%s.ghc' % (OUT, package)) as f: said = blocks(f.read())
    ours, failed, module, block = {}, {}, '', None
    for line in stdout.split('\n'):
        if block is not None:
            if line != '>>>': block.append(line); continue
            ours.setdefault(module, []).append('\n'.join(block).strip('\n'))
            block = None
        elif line == '<<<': block = []
        elif line.startswith('== '): module = os.path.basename(line[3:])
        elif re.match(r'  (not ported|refused) by the ', line): failed[module] = line.strip()
    out, same, bad = [], 0, 0
    paths = set(os.path.normpath(s) for s in by_dump.values())
    for x, s in by_dump.items():
        if x[:-3] in failed:
            not_compiled.append('%s: %s' % (s, failed[x[:-3]]))
            continue
        # About the command line GHC says which module it means, and what is in an included file has that file's name.
        module = '‘%s’' % x[:-3].replace('.hi-boot', '')
        theirs = [(h, t) for f, h, t in said if f == os.path.normpath(s) or not f and module in t or f and f not in paths and any(o_.startswith(f + ':') for o_ in ours.get(x[:-3], []))]
        mine, lines, lacking = [], [], []
        for t in ours.get(x[:-3], []):
            m = re.match(r'no text: (\d+:\d+) (\S*)', t)
            if m: lacking.append((m[1], m[2])); continue
            m = HEAD.match(t)
            mine.append((m[2] if m else t.split('\n')[0], t))
        for at, flag in lacking:
            no_text[flag or '-'] = no_text.get(flag or '-', 0) + 1
            # GHC's message of this place and flag has nothing to be compared with.
            for i, (h, t) in enumerate(theirs):
                p = re.match(r'\(?(\d+)[:,](\d+)', h)
                if '%s:%s' % (p[1], p[2]) == at and (('[-W' + flag in h) if flag else '[-W' not in h): del theirs[i]; break
        theirs = [(h, re.sub(r'‘[\w-]+-[\d.]+:([A-Z][\w.]*)’', r'‘\1’', t)) for h, t in theirs]
        a, b = list(theirs), list(mine)
        for h, t in theirs:
            for i, (h2, t2) in enumerate(b):
                if h2 == h and (t2 == t or one_shot(t) and re.sub(r'\s+', ' ', t2) == one_shot(t)): del b[i]; a.remove((h, t)); same += 1; break
        for h, t in a:
            other = [t2 for h2, t2 in b if h2 == h]
            lines += ['  GHC:'] + ['    ' + l for l in t.split('\n')]
            if other: b.remove((h, other[0])); lines += ['  here:'] + ['    ' + l for l in other[0].split('\n')]
        for h, t in b: lines += ['  only here:'] + ['    ' + l for l in t.split('\n')]
        if not a and not b and [h for h, _ in theirs] != [h for h, _ in mine]:
            lines += ['  another order: GHC has %s' % ' '.join(h.split(' ')[0] + re.sub(r'.*\[GHC-', ' GHC-', h)[:10] for h, _ in theirs), '    here %s' % ' '.join(h.split(' ')[0] + re.sub(r'.*\[GHC-', ' GHC-', h)[:10] for h, _ in mine)]
        if lines: bad += 1; out += ['%s:' % s] + lines[:20 * int(o['show'])]
    return package, len(by_dump), bad, same, '\n'.join(out)

no_text, not_compiled = {}, []

def as_shown(line):
    """One of our lines, with a place that has no width as wide as GHC shows it: one character."""
    return re.sub(r'^(\d+):(\d+)-\1:\2 ', lambda m: '%s:%s-%s:%d ' % (m[1], m[2], m[1], int(m[2]) + 1), line)

def sources(files, flags, dumps):
    """The source file of each dump `ps`, for the modules that GHC could compile."""
    roots = [a[2:] for a in flags if a[:2] == '-i' and len(a) > 2]
    out = {}
    for x in sorted(y for y in os.listdir(dumps) if y.endswith('.ps') and os.path.exists(dumps + '/' + y[:-3] + '.tc')):
        boot = '-boot' if x.endswith('.hi-boot.ps') else ''
        path = (x[:-11] if boot else x[:-3]).replace('.', '/')
        found = [f + boot for f in files if re.sub(r'\.l?hs$', '', f) == path or re.sub(r'\.l?hs$', '', f).endswith('/' + path)]
        found = [f for f in found if os.path.exists(f)] or [f for r in roots for s in ('.hs', '.lhs') for f in ['%s/%s%s%s' % (r, path, s, boot)] if os.path.exists(f)]
        if found: out[x] = min(found, key=len)
    return out

def header():
    """Where GHC has `ghcversion.h`."""
    libdir = subprocess.run([export.GHC, '--print-libdir'], capture_output=True, text=True).stdout.strip()
    return glob.glob(libdir + '/../lib/*/rts-*/include/ghcversion.h')[0]

def one(package):
    archive = '%s/%s.tgz' % (o['dumps'], package)
    if not os.path.exists(archive): return package, 0, 0, 0, 'no dumps'
    with tempfile.TemporaryDirectory(dir=OUT) as work:
        subprocess.run(['tar', 'xzf', archive, '-C', work], check=True)
        d = work + '/' + package
        files, flags = command(package)
        by_dump = sources(files, flags, d + '/dump')
        if not by_dump: return package, 0, 0, 0, ''
        said = ghc(package, files, flags, work)
        # What GHC says about a file that a source includes; our tool doesn't name the file.
        paths = set(os.path.normpath(s) for s in by_dump.values())
        included = set(y for s, l in said.items() if '/' in s and s not in paths for y in l)
        spans = ['-ferror-spans'] if 'texts' in o else []
        with open(d + '/list', 'w') as f: f.write(''.join('\t'.join(['%s/dump/%s' % (d, x), s] + flags + spans) + '\n' for x, s in by_dump.items()))
        with open(d + '/homes', 'w') as f: f.write('\n'.join('o/' + os.path.relpath(x, d + '/o') for y in ('hi', 'hi-boot') for x in glob.glob(d + '/o/**/*.' + y, recursive=True)) + '\n')
        what = ['--header', header(), '--texts'] + ['dump/%s.iface' % x[:-3] for x in by_dump] if 'texts' in o else ['--warnings'] + ['dump/' + x for x in by_dump]
        r = subprocess.run(['/bin/bash', '-c', 'ulimit -s 65520; exec "$@"', 'bash', o['tool'], TREE + '/out/hi/builtin.things', TREE + '/out/hi/index.txt', 'homes',
                            '--source', 'list', '--show', '1'] + what, capture_output=True, text=True, errors='replace', cwd=d)
        if 'texts' in o: return texts(package, by_dump, r.stdout)
        ours, module = {}, ''
        for line in r.stdout.split('\n'):
            if line.startswith('== '): module = os.path.basename(line[3:])
            if line.startswith('  warning: '): ours.setdefault(module, set()).add(as_shown(line[11:]))
        text, same, bad = [], 0, 0
        for x, s in by_dump.items():
            a, b = said.get(os.path.normpath(s), set()) | said.get(x[:-3], set()), ours.get(x[:-3], set())
            b -= included - a
            same += len(a & b)
            if a == b: continue
            bad += 1
            lines = ['  GHC warns: ' + y for y in sorted(a - b)] + ['  we warn:   ' + y for y in sorted(b - a)]
            text += ['%s: %d missing, %d too many' % (s, len(a - b), len(b - a))] + lines[:int(o['show'])]
        if r.returncode not in (0, 1): text.append('the tool failed: %d %s' % (r.returncode, r.stderr[-300:]))
        return package, len(by_dump), bad, same, '\n'.join(text)

with concurrent.futures.ThreadPoolExecutor(int(o['j'])) as pool:
    modules = bad = same = 0
    for package, m, b, s, text in pool.map(one, packages):
        modules, bad, same = modules + m, bad + b, same + s
        if text: print('== %s\n%s' % (package, text), flush=True)
print('%d modules: %d with other warnings than GHC; %d warnings the same' % (modules, bad, same))
if no_text: print('without a text: ' + ', '.join('%s %d' % (k, v) for k, v in sorted(no_text.items(), key=lambda x: -x[1])))
if not_compiled: print('%d modules not compiled:\n  %s' % (len(not_compiled), '\n  '.join(not_compiled)))
