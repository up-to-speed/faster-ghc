#!/usr/bin/env python3
"""list.py TESTS INTERFACES [PART..]: the modules that the tests of GHC's test suite compile, for `stages --suite` and the suite tool.

TESTS is `testsuite/tests` of GHC's source. Prints a line for each module of the tests whose folder has one of the PARTs in its path: name, source
file, GHC's flags, separated by tabs. The files `all.T` are Python programs; they are read (`ast`), never run.

A test of several modules has a line for each, `FOLDER/TEST/MODULE`, after those that the module imports. Their flags name a folder below INTERFACES
for the interface files (`-hidir`).

Left out, with the number of each on stderr: tests that are switched off or need a preparing command, whose source isn't there, whose modules import each
other in circles."""
import ast, collections, os, re, shlex, sys

KINDS = {'compile', 'compile_fail', 'compile_and_run', 'compile_dont_warn', 'warn_and_run', 'compile_timecheck'}
MULTI = {'multimod_compile', 'multimod_compile_fail', 'multimod_compile_and_run', 'multi_compile', 'multi_compile_fail', 'multi_compile_and_run'}
root, interfaces, parts = os.path.realpath(sys.argv[1]), os.path.abspath(sys.argv[2]), sys.argv[3:]
left = collections.Counter()

def constant(x):
    try: return ast.literal_eval(x)
    except ValueError: return None

def called(x):
    """The name of the function that x calls, or x itself if it is a name."""
    if isinstance(x, ast.Call): x = x.func
    return x.id if isinstance(x, ast.Name) else ''

def setups(x):
    """The single setup functions in the second argument of `test`. What stands under a condition is left out."""
    if isinstance(x, ast.List):
        for y in x.elts: yield from setups(y)
    elif called(x) not in ('when', 'unless'): yield x

def one(folder, name, setup, kind, args):
    flags, literate = [], False
    for x in setup:
        f = called(x)
        if f == 'extra_hc_opts': flags += shlex.split(constant(x.args[0]) or '')
        elif f == 'literate': literate = True
        elif f in ('skip', 'expect_broken', 'pre_cmd', 'c_src', 'objc_src', 'use_specs'): left[f] += 1; return
    if not args or not isinstance(args, list) or not all(isinstance(x, (str, list)) for x in args): left['arguments'] += 1; return
    flags += shlex.split(args[-1] if isinstance(args[-1], str) else '')
    # `-package "p (M as N)"` renames modules, which the suite tool doesn't know.
    if any('$' in f or '(' in f or f.startswith('-fplugin') for f in flags): left['flags'] += 1; return
    # GHC numbers names on from file to file, so each module is compiled alone, without the other files that the test compiles with it.
    flags = [f for f in flags if f != '--make' and (f.startswith('-') or not re.search(r'\.(cmm|c|l?hs)$', f))]
    # What only later stages or the output depend on would change nothing here.
    flags = [f for f in flags if not re.match(r'-(ddump|dsuppress|d(no-)?debug-output|O|g\d?$|fno-code|prof|v\d?$|dcore-lint|dunique|dinitial)', f)]
    if kind in MULTI: several(folder, name, args[0], flags); return
    source = os.path.join(folder, name + ('.lhs' if literate else '.hs'))
    if not os.path.exists(source): left['no source'] += 1; return
    print('\t'.join([os.path.relpath(folder, root) + '/' + name, source] + flags))

def several(folder, name, tops, flags):
    """Prints the lines of a test with the modules TOPS and all that these import."""
    dirs, own, i = ['.'], [], 0
    while i < len(flags):
        f = flags[i]
        i += 1
        if f in ('-o', '-odir', '-hidir', '-outputdir', '-stubdir', '-dumpdir'): i += 1
        elif f.startswith('-i'): dirs = dirs + f[2:].split(':') if f[2:] else []
        elif not re.match(r'-(j\d*$|no-link|fwrite-interface|keep|threaded|fobject-code|fbyte-code|fprefer-byte-code)', f): own.append(f)
    def find(module, suffix=''):
        for d in dirs:
            for end in ('.hs', '.lhs'):
                p = os.path.normpath(os.path.join(folder, d, module.replace('.', '/') + end + suffix))
                if os.path.isfile(p): return p
        for p in given:
            if os.path.splitext(os.path.basename(p))[0] == module and os.path.isfile(p + suffix): return p + suffix
    order, state, todo, given = [], {}, [], []
    def visit(path):
        # 1: on the way, 2: done
        if state.get(path): return state[path] == 2
        state[path] = 1
        with open(path, encoding='utf-8', errors='replace') as f: text = f.read()
        for boot, m in re.findall(r'^>?[ \t]*import\s+(\{-#\s*SOURCE\s*#-\}\s*)?(?:safe\s+)?(?:qualified\s+)?(?:"[^"]*"\s*)?([A-Z][\w.\']*)', text, re.M):
            p = find(m, '-boot' if boot else '')
            if not p: continue
            # The module of an `hs-boot` file belongs to the program too.
            if boot and find(m): todo.append(find(m))
            if not visit(p): return False
        # A module comes after its own `hs-boot` file.
        if os.path.isfile(path + '-boot') and not visit(path + '-boot'): return False
        state[path] = 2
        order.append(path)
        return True
    for t in tops.split():
        p = os.path.normpath(os.path.join(folder, t)) if re.search(r'\.l?hs$', t) else find(t)
        if not p or not os.path.isfile(p): left['no source'] += 1; return
        given.append(p)
    todo += given
    while todo:
        if not visit(todo.pop(0)): left['circles'] += 1; return
    test = os.path.relpath(folder, root) + '/' + name
    for p in order:
        module = re.sub(r'\.l?hs(-boot)?$', r'\1', os.path.relpath(p, folder)).replace('/', '.')
        print('\t'.join([test + '/' + module, p, '-hidir', interfaces + '/' + test] + own))

for folder, dirs, files in os.walk(root):
    dirs.sort()
    if 'all.T' not in files or parts and not any(p in os.path.relpath(folder, root) for p in parts): continue
    with open(os.path.join(folder, 'all.T'), encoding='utf-8') as f: tree = ast.parse(f.read())
    general = []
    for x in ast.walk(tree):
        if not isinstance(x, ast.Call): continue
        if called(x) == 'setTestOpts': general += setups(x.args[0])
        if called(x) != 'test' or len(x.args) < 4: continue
        name, kind = constant(x.args[0]), called(x.args[2])
        if kind not in KINDS and kind not in MULTI: left['kind ' + kind] += 1; continue
        if not isinstance(name, str): left['name'] += 1; continue
        one(folder, name, general + list(setups(x.args[1])), kind, constant(x.args[3]))
print(', '.join(f'{k}: {n}' for k, n in left.most_common()), file=sys.stderr)
