#!/usr/bin/env python3
"""whole.py GHC DIR OUT -- GHC-ARGS..: writes the ORDER for `src/exact/compile/whole`, which compiles all modules of a package from source.

GHC-ARGS are the source files and the options with which `ghc --make` compiles the package; relative paths count from the working directory. DIR has what GHC
made of it: DIR/A/B.hi, DIR/A/B.o. The modules and what they need come from `ghc -M`, the installed packages from their databases."""
import json, os, re, subprocess, sys, tempfile

# GHC knows these packages by their names: the ids in names have no version (GHC.Unit.Types.wiredInUnitIds).
WIRED = ('ghc-prim', 'ghc-bignum', 'base', 'rts', 'template-haskell')

def conf(path):
    """The fields of an installed package's description."""
    d = {}; k = None
    for x in open(path, encoding='utf-8'):
        m = re.match(r'([A-Za-z-]+):\s*(.*)', x)
        if m: k = m[1]; d[k] = m[2].strip()
        elif k and x[:1].isspace(): d[k] += ' ' + x.strip()
    root = os.path.dirname(os.path.dirname(path))
    return {k: v.replace('${pkgroot}', root) for k, v in d.items()}

def loads(known, asked):
    """The units that GHC has loaded before it runs an annotation: those that the command line asks for, and what they need, in GHC's order. For each its name
    in names, its library and its dependencies."""
    by_name = {d['name']: i for i, d in known.items()}; closed = []; out = []
    # `closeUnitDeps` puts what is named last first
    def close(i):
        if i in closed or i not in known: return
        for d in known[i].get('depends', '').split(): close(d)
        closed.append(i)
    def load(i):
        if i in out or i not in known: return
        for d in known[i].get('depends', '').split(): load(d)
        out.append(i)
    for i in [by_name['base'], by_name['rts']] + sorted(asked): close(i)
    for i in [by_name['rts']] + closed[::-1]: load(i)
    called = lambda i: known[i]['name'] if i in known and known[i]['name'] in WIRED + ('ghc',) else i
    lines = []
    for i in out:
        d = known[i]; library = ''
        for name in d.get('hs-libraries', '').split():
            for folder in d.get('dynamic-library-dirs', '').split():
                for ending in ('dylib', 'so'):
                    file = '%s/lib%s-ghc%s.%s' % (folder.strip('"'), name, known[by_name['ghc']]['version'], ending)
                    if not library and d['name'] != 'rts' and os.path.exists(file): library = file
        lines.append({'id': called(i), 'library': library, 'depends': [called(x) for x in d.get('depends', '').split()]})
    return lines

def tools(ghc):
    """The C compiler, its flags, the program that merges object files, and its flags, as GHC calls them."""
    info = dict(re.findall(r'"([^"]*)","([^"]*)"', subprocess.run([ghc, '--info'], capture_output=True, text=True, check=True).stdout))
    return [info[k] for k in ('C compiler command', 'C compiler flags', 'Merge objects command', 'Merge objects flags')]

def packages(bases):
    """The descriptions of all packages in these databases, by their ids. The first database counts most."""
    known = {}
    for b in reversed(bases):
        for f in sorted(os.listdir(b)):
            if f.endswith('.conf'): d = conf(b + '/' + f); known[d['id']] = d
    return known

def exposed(text):
    """`exposed-modules`: names, or `A from unit:B`."""
    parts = [x.split() for x in text.split(',')]
    out = []
    for p in parts:
        if len(p) == 3 and p[1] == 'from': u, m = p[2].split(':'); out.append((p[0], u, m))
        else: out += [(x, '', x) for x in p]
    return out

def order(ghc, place, args):
    """The ORDER as a dictionary."""
    place = os.path.abspath(place)
    lib = subprocess.run([ghc, '--print-libdir'], capture_output=True, text=True, check=True).stdout.strip()
    bases = [args[i + 1] for i, a in enumerate(args) if a == '-package-db'] + [lib + '/package.conf.d']
    files = [a for a in args if re.search(r'\.(l?hs|l?hs-boot)$', a) and a[:1] != '-']; options = [a for a in args if a not in files]
    known = packages(bases)
    def unit(i): return known[i]['name'] if i in known and known[i]['name'] in WIRED else i
    named = [args[i + 1] for i, a in enumerate(args) if a == '-package-id']; direct = list(named)
    if '-hide-all-packages' not in args:
        # The newest version of every package that isn't hidden or ignored
        ignored = {args[i + 1] for i, a in enumerate(args) if a == '-ignore-package'}; newest = {}
        for i, d in known.items():
            v = [int(x) for x in re.findall(r'[0-9]+', d['version'])]
            if d.get('exposed') == 'True' and d['name'] not in ignored and v > newest.get(d['name'], ([], ''))[0]: newest[d['name']] = (v, i)
        direct += [i for _, i in newest.values() if i not in direct]
    below = []
    def visit(i):
        if i in below or i not in known: return
        for j in known[i].get('depends', '').split(): visit(j)
        if i not in below: below.append(i)
    for i in direct: visit(i)
    units = []; macros = []
    for i in below:
        d = known[i]; offers = exposed(d.get('exposed-modules', '')); names = []; paths = []
        for m in [n for n, u, _ in offers if not u] + d.get('hidden-modules', '').replace(',', ' ').split():
            for r in d.get('import-dirs', '').split():
                p = r.strip('"') + '/' + m.replace('.', '/') + ('.dyn_hi' if '-dynamic' in args else '.hi')
                if os.path.exists(p): names.append(m); paths.append(p); break
        units.append({'id': unit(i), 'package': d.get('package-name', d['name']), 'offers': [{'name': n, 'unit': unit(u) if u else '', 'module_': m} for n, u, m in offers], 'depends': [], 'names': names, 'files': paths})
    # GHC makes these for all packages that it can see.
    for i in direct:
        d = known[i]; n = d.get('package-name', d['name']).replace('-', '_'); v = d['version']; a, b, c = (v.split('.') + ['0', '0'])[:3]
        macros.append('#define VERSION_%s "%s"\n#define MIN_VERSION_%s(major1,major2,minor) (\\\n  (major1) <  %s || \\\n  (major1) == %s && (major2) <  %s || \\\n  (major1) == %s && (major2) == %s && (minor) <= %s)\n\n' % (n, v, n, a, a, b, a, b, c))
    with tempfile.TemporaryDirectory() as t:
        if subprocess.run([ghc, '-M', '-dep-suffix', '', '-dep-makefile', t + '/m', '-O0'] + files + options + ['-v0', '-outputdir', t + '/o']).returncode:
            sys.exit('whole.py: `ghc -M` with these arguments failed')
        text = open(t + '/m').read().replace('\\\n', ' '); root = t + '/o/'
    source = {}; needs = {}
    for x in text.split('\n'):
        m = re.match(r'(\S+)\s*:\s*(\S+)$', x)
        if not m or not m[1].startswith(root): continue
        o = m[1][len(root):]
        if m[2].startswith(root): needs.setdefault(o, []).append(re.sub(r'\.hi(-boot)?$', r'.o\1', m[2][len(root):]))
        else: source.setdefault(o, m[2])
    # In the order in which they can be compiled
    names = []
    def after(o):
        stack = [(o, iter(needs.get(o, ())))]; seen.add(o)
        while stack:
            p, rest = stack[-1]
            n = next((n for n in rest if n not in seen and n in source), None)
            if n is None: names.append(p); stack.pop()
            else: seen.add(n); stack.append((n, iter(needs.get(n, ()))))
    seen = set()
    for o in source:
        if o not in seen: after(o)
    number = {o: i for i, o in enumerate(names)}
    this = next((args[i + 1] for i, a in enumerate(args) if a == '-this-unit-id'), 'main')
    dirs = []
    for i in reversed(below):
        for d in known[i].get('include-dirs', '').split():
            if os.path.isdir(d.strip('"')): dirs.append(d.strip('"'))
    units.append({'id': this, 'package': re.sub(r'-[0-9.]+(-inplace)?$', '', this), 'offers': [], 'depends': [unit(i) for i in direct], 'names': [], 'files': []})
    rts = next((d for i, d in known.items() if d['name'] == 'rts'), {})
    header = next((d.strip('"') + '/ghcversion.h' for d in rts.get('include-dirs', '').split() if os.path.exists(d.strip('"') + '/ghcversion.h')), '')
    modules = [{'name': re.sub(r'\.o(-boot)?$', '', o).replace('/', '.'), 'boot': o.endswith('-boot'), 'source': source[o], 'needs': sorted({number[n] for n in needs.get(o, ()) if n in number})} for o in names]
    return {'units': units, 'modules': modules, 'options': options, 'header': header, 'macros': ''.join(macros), 'dirs': dirs, 'place': place, 'loads': loads(known, named), 'tools': tools(ghc)}

if __name__ == '__main__':
    at = sys.argv.index('--'); ghc, place, target = sys.argv[1:at]
    o = order(ghc, place, sys.argv[at + 1:])
    json.dump(o, open(target, 'w'))
    print('%d modules, %d installed units with %d interface files' % (len(o['modules']), len(o['units']) - 1, sum(len(u['files']) for u in o['units'])))
