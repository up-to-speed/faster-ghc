"""cmpstore.py CABAL OURS: compares two stores unit by unit: files, hash inputs, registrations, interfaces."""
import os, sys, re, hashlib
a, b = sys.argv[1:3]
def units(s): return {f[:-5] for f in os.listdir(s + '/package.db') if f.endswith('.conf')} | {u for u in os.listdir(s) if os.path.isfile(f'{s}/{u}/cabal-hash.txt')}
def files(s, u):
    out = {}
    root = f'{s}/{u}'
    for d, _, fs in os.walk(root):
        for f in fs: out[os.path.relpath(f'{d}/{f}', root)] = f'{d}/{f}'
    return out
def read(p):
    try: return open(p, 'rb').read()
    except OSError: return None
ua, ub = units(a), units(b)
print('units', len(ua), len(ub), 'only cabal', sorted(ua - ub), 'only ours', sorted(ub - ua))
count = {}
def note(kind, u, detail=''):
    count.setdefault(kind, []).append((u, detail))
def fields(t):
    out = {}; name = None
    for l in t.split('\n'):
        m = re.match(r'([a-z][a-z0-9-]*):(.*)', l)
        if m: name = m[1]; out[name] = m[2].strip()
        elif name: out[name] += '\n' + l.strip()
    return {k: v.strip() for k, v in out.items()}
abi_diff = set()
confs = {}
for u in sorted(ua & ub):
    fa, fb = files(a, u), files(b, u)
    # Shared libraries are in STORE/lib on macOS.
    for x in sorted(set(fa) - set(fb)): note('file missing', u, x)
    for x in sorted(set(fb) - set(fa)): note('file extra', u, x)
    ca, cb = read(f'{a}/package.db/{u}.conf'), read(f'{b}/package.db/{u}.conf')
    if (ca is None) != (cb is None): note('registration missing', u)
    if ca and cb:
        ca, cb = ca.decode().replace(a, 'STORE'), cb.decode().replace(b, 'STORE')
        fa_, fb_ = fields(ca), fields(cb)
        for k in sorted(set(fa_) | set(fb_)):
            if fa_.get(k) != fb_.get(k):
                note(f'registration field {k}', u, f'{fa_.get(k)!r} / {fb_.get(k)!r}'[:300])
                if k == 'abi': abi_diff.add(u)
        if ca == cb: note('registration same', u)
        lib = f'libHS{u}-ghc9.8.4.dylib'
        for s, n in ((a, 'cabal'), (b, 'ours')):
            if not os.path.exists(f'{s}/lib/{lib}'): note(f'library missing ({n})', u)
    for x in sorted(set(fa) & set(fb)):
        ta, tb = read(fa[x]), read(fb[x])
        if ta == tb: note('same ' + (x.rsplit('.', 1)[-1] if '.' in x else x), u); continue
        ext = x.rsplit('.', 1)[-1] if '.' in os.path.basename(x) else 'program'
        if ext not in ('dyn_hi',) :
            if ta.replace(a.encode(), b'STORE') == tb.replace(b.encode(), b'STORE'): note('same but the path: ' + ext, u); continue
        note('differs ' + ext, u, x)
for k in sorted(count):
    v = count[k]
    us = sorted({u for u, _ in v})
    print(f'{k}: {len(v)} in {len(us)} units')
    if not k.startswith('same') and k != 'registration same':
        for u, d in v[:int(sys.argv[3]) if len(sys.argv) > 3 else 6]: print('   ', u, d)
print('other ABI hash:', len(abi_diff), sorted(abi_diff))
