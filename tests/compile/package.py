#!/usr/bin/env python3
"""package.py [-j N] [--tool PATH] [--show N] [--keep] OUT [MODULE..] -- GHC-ARGS..: compiles all modules of a package from source and compares both files of each with GHC's.

GHC-ARGS are the source files and the options with which `ghc --make` compiles the package. OUT keeps what is slow to make: OUT/o with what `ghc -O0 -c` writes
for each module in a process of its own, and OUT/order.json (`tools/whole.py`). A run that was stopped goes on where it was. GHC names the compiler."""
import json, os, re, shutil, subprocess, sys, types
from concurrent.futures import ThreadPoolExecutor, wait, FIRST_COMPLETED
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
whole = types.ModuleType('whole'); exec(compile(open(ROOT + '/tools/whole.py').read(), 'whole.py', 'exec'), whole.__dict__)
GHC = os.environ.get('GHC') or shutil.which('ghc') or sys.exit('this needs GHC 9.8.4: put it on PATH, or its file name in GHC')

def reference(o, out, jobs):
    """GHC's files, module by module, each after those that it imports."""
    left = {i: set(m['needs']) for i, m in enumerate(o['modules'])}; running = {}; bad = []
    def one(m):
        boot = '-boot' if m['boot'] else ''; f = o['place'] + '/' + m['name'].replace('.', '/')
        if os.path.exists(f + '.hi' + boot) and os.path.exists(f + '.o' + boot): return ''
        r = subprocess.run([GHC, '-c', '-O0'] + o['options'] + ['-v0', m['source']], capture_output=True, text=True)
        return '' if r.returncode == 0 else (r.stdout + r.stderr).strip()[-400:] or 'exit %d' % r.returncode
    with ThreadPoolExecutor(jobs) as pool:
        while left or running:
            for i in [i for i in left if not left[i]]: running[pool.submit(one, o['modules'][i])] = i; del left[i]
            if not running: break
            for f in wait(running, return_when=FIRST_COMPLETED)[0]:
                i = running.pop(f); m = o['modules'][i]['name']
                if f.result(): bad.append(m); print('GHC on %s: %s' % (m, f.result()))
                for n in left.values(): n.discard(i)
    return bad

def main():
    at = sys.argv.index('--'); a = sys.argv[1:at]; args = sys.argv[at + 1:]; jobs = 4; tool = ROOT + '/out/whole-tool'; pass_on = []
    while a and a[0][0] == '-':
        if a[0] == '-j': jobs = int(a[1]); a = a[2:]
        elif a[0] == '--tool': tool = os.path.abspath(a[1]); a = a[2:]
        elif a[0] == '--show': pass_on += a[:2]; a = a[2:]
        else: pass_on.append(a[0]); a = a[1:]
    out = os.path.abspath(a[0]); os.makedirs(out + '/o', exist_ok=True)
    file = out + '/order.json'; said = out + '/args.json'
    # With other arguments GHC's files are others, too.
    if os.path.exists(said) and json.load(open(said)) != args: shutil.rmtree(out + '/o'); os.remove(file) if os.path.exists(file) else None; os.makedirs(out + '/o')
    json.dump(args, open(said, 'w'))
    if not os.path.exists(file): json.dump(whole.order(GHC, out + '/o', args), open(file, 'w'))
    o = json.load(open(file)); place = ['-outputdir', out + '/o']
    # Once only: each of them adds a directory for C headers, which are part of the hash of the flags.
    options = list(o['options'])
    while '-outputdir' in options: i = options.index('-outputdir'); del options[i:i + 2]
    if options + place != o['options']: o['options'] = options + place; json.dump(o, open(file, 'w'))
    reference(o, out, jobs)
    def part(i): return subprocess.run(['/bin/bash', '-c', 'ulimit -s 65520; exec "$@"', 'tool', tool, ROOT + '/out/hi/builtin.things', file, '--part', '%d/%d' % (i, jobs)] + pass_on + a[1:], capture_output=True, text=True)
    total = {}; order = []
    with ThreadPoolExecutor(jobs) as pool:
        for r in pool.map(part, range(jobs)):
            for x in (r.stdout + r.stderr).splitlines():
                b = re.fullmatch(r'\d+ .*', x)
                if not b: print(x); continue
                for n, what in re.findall(r'(\d+) ([^,]+)', x):
                    if what not in total: total[what] = 0; order.append(what)
                    total[what] += int(n)
            if r.returncode not in (0, 1): print('the tool ended with %d' % r.returncode); total['crashed'] = total.get('crashed', 0) + 1
    print(', '.join('%d %s' % (total[w], w) for w in order))
    return any(total.get(w) for w in ('different', 'refused', 'not read', 'crashed'))

if __name__ == '__main__': sys.exit(main())
