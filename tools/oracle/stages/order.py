#!/usr/bin/env python3
"""order.py [--flags +ON,-OFF] CABAL_FILE [COMPONENT]: prints GHC's flags for the library, then its module files in order of dependency.

A simple reading of the .cabal file: enough to find source directories, extensions and modules.
Conditions are evaluated for GHC 9.8.4 on macOS arm64, the package's flags by their default or as --flags says."""
import os, re, sys

GHC = (9, 8, 4)
# Automatic flags that cabal's solver would switch off here.
OFF = {'debug', 'bytestring-in-base', 'dev'}

def version(text): return tuple(int(x) for x in re.findall(r'\d+', text))

def holds(text, flags):
    """The value of a cabal condition."""
    toks = re.findall(r'&&|\|\||!|\(|\)|[<>=^]+|[\w.*-]+', text)
    at = 0
    def peek(): return toks[at] if at < len(toks) else ''
    def take():
        nonlocal at
        at += 1
        return toks[at - 1] if at <= len(toks) else ''
    def either():
        v = both()
        while peek() == '||':
            take(); w = both(); v = v or w
        return v
    def both():
        v = unit()
        while peek() == '&&':
            take(); w = unit(); v = v and w
        return v
    def unit():
        t = take()
        if t == '!': return not unit()
        if t == '(':
            v = either(); take(); return v
        if t.lower() in ('true', 'false'): return t.lower() == 'true'
        take()
        inside = []
        depth = 1
        while at < len(toks):
            x = take()
            if x == '(': depth += 1
            if x == ')':
                depth -= 1
                if depth == 0: break
            inside.append(x)
        what = inside[0].lower() if inside else ''
        if t == 'os': return what in ('darwin', 'osx')
        if t == 'arch': return what == 'aarch64'
        if t == 'flag': return flags.get(what, True)
        if t == 'impl':
            if what != 'ghc': return False
            i = 1; result = None
            while i < len(inside):
                if inside[i] in ('&&', '||'): joint = inside[i]; i += 1
                else: joint = None
                op = inside[i]; ver = version(inside[i + 1]); i += 2
                cut = GHC[:len(ver)] if op in ('==', '^>=') else GHC
                v = {'>=': GHC >= ver, '>': GHC > ver, '<': GHC < ver, '<=': GHC <= ver, '==': cut == ver, '^>=': GHC >= ver and GHC[:2] == ver[:2]}[op]
                result = v if result is None else (result or v) if joint == '||' else (result and v)
            return True if result is None else result
        return False
    return either()

def fields(text, component, given):
    """The (field, value) pairs of the common stanzas and the wanted component whose conditions hold."""
    lines = text.split('\n')
    flags = {}; flag = None
    for raw in lines:
        m = re.match(r'(?i)^flag\s+(\S+)', raw)
        if m: flag = m.group(1).lower(); flags[flag] = flag not in OFF; continue
        if raw[:1].strip(): flag = None
        m = re.match(r'(?i)^\s+default\s*:\s*(\w+)', raw)
        if m and flag: flags[flag] = m.group(1).lower() == 'true' and flag not in OFF
    flags.update(given)
    cur = None; name = ('top', ''); bag = {name: []}; stack = []; last = {}
    for raw in lines:
        if raw.strip().startswith('--') or not raw.strip(): continue
        ind = len(raw) - len(raw.lstrip())
        s = raw.strip()
        m = re.match(r'(?i)^(library|executable|test-suite|benchmark|common|flag|source-repository|foreign-library|custom-setup)\b\s*(.*)$', s)
        if ind == 0 and m:
            name = (m.group(1).lower(), m.group(2).strip()); bag.setdefault(name, []); cur = None; stack = []; continue
        if ind == 0: name = ('top', '')
        while stack and ind <= stack[-1][0]: stack.pop()
        m = re.match(r'(?i)^(if|elif|else)\b(.*)$', s)
        if m and not re.match(r'^[A-Za-z-]+\s*:', s):
            word = m.group(1).lower(); c = m.group(2).strip().rstrip('{').strip()
            if word == 'if': value = holds(c, flags); taken = value
            elif word == 'elif': value = not last.get(ind, False) and holds(c, flags); taken = last.get(ind, False) or value
            else: value = not last.get(ind, False); taken = True
            last[ind] = taken
            stack.append((ind, not value)); cur = None; continue
        dead = any(b for _, b in stack)
        m = re.match(r'^([A-Za-z][A-Za-z0-9-]*)\s*:\s*(.*)$', s)
        if m and (cur is None or ind <= cur[1]):
            cur = (m.group(1).lower(), ind)
            bag[name].append(['dead', ''] if dead else [cur[0], m.group(2)])
        elif cur and bag[name]:
            bag[name][-1][1] += ' ' + s
    def collect(n, seen=()):
        res = []
        for k, v in bag.get(n, []):
            if k == 'import':
                for c in re.split(r'[,\s]+', v):
                    if c and c not in seen: res += collect(('common', c), seen + (c,))
            else: res.append((k, v))
        return res
    return collect(component)

def main():
    args, given = sys.argv[1:], {}
    if args[0] == '--flags': given, args = {x[1:].lower(): x[0] == '+' for x in args[1].split(',')}, args[2:]
    cabal, want = (args + [''])[:2]
    comp = ('library', want)
    if want.startswith('exe:'): comp = ('executable', want[4:])
    if want.startswith('test:'): comp = ('test-suite', want[5:])
    text = open(cabal, encoding='utf-8', errors='replace').read()
    fs = fields(text, comp, given)
    base = os.path.dirname(cabal)
    dirs = []; exts = []; mods = []; lang = 'Haskell98'; inc = []; cpp = []; opts = []
    for k, v in fs:
        items = [x for x in re.split(r'[,\s]+', v) if x]
        if k == 'hs-source-dirs': dirs += items
        elif k in ('default-extensions', 'extensions'): exts += items
        elif k in ('exposed-modules', 'other-modules', 'main-is'): mods += items
        elif k == 'default-language': lang = items[0]
        elif k == 'include-dirs': inc += items
        elif k == 'cpp-options': cpp += items
        elif k == 'ghc-options': opts += [o for o in v.split() if o.startswith('-X')]
    if not dirs: dirs = ['.']
    files = {}
    for m in mods:
        for d in dirs:
            p = os.path.join(base, d, m if m.endswith('.hs') else m.replace('.', '/') + '.hs')
            if os.path.exists(p):
                files['Main' if m.endswith('.hs') else m] = p; break
    deps = {}
    for m, p in files.items():
        t = open(p, encoding='utf-8', errors='replace').read()
        deps[m] = {x for x in re.findall(r'^\s*import\s+(?:\{-#\s*SOURCE\s*#-\}\s*)?(?:safe\s+)?(?:qualified\s+)?(?:"[^"]*"\s*)?([A-Z][\w.\']*)', t, re.M) if x in files}
    order = []; state = {}
    def visit(m):
        if state.get(m): return
        state[m] = 1
        for d in sorted(deps[m]): visit(d)
        order.append(m)
    for m in sorted(files): visit(m)
    flags = ['-X' + lang] + ['-X' + e for e in exts] + opts + ['-I' + os.path.join(base, i) for i in inc] + [c for c in cpp if c.startswith('-D')]
    print(' '.join(flags))
    for m in order: print(files[m])
main()
