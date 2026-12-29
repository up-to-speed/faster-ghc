#!/usr/bin/env python3
"""plans.py: has fhc and the real cabal plan the packages of a Stackage snapshot, and compares the plans. Nothing is built, and no package is needed: its description is enough.

plans.py run [--together N] [--minutes M] [NAME..]  goes on where the last run stopped, with N packages in a project (default: 25), and begins nothing new after M minutes (default: 1)
plans.py show [NAME..]                              what differs and what has no plan, or all about those named

First fhc plans each package alone, with tests and benchmarks. If there is no such plan, it leaves out the benchmarks, and then the tests. After that, fhc and cabal plan N packages of the same
kind as one project. That asks more of the solver, and cabal hardly takes longer for it than for one package. If the plans differ, both plan each half of these packages, until it is clear which
package it is. For a package without any plan, both have to say why in the same words.

The results are in plans.json in $FHC_SNAPSHOT_PLACE, and `snapshot.py report` counts them. `snapshot.py help` says what else this needs."""
import json, os, re, shutil, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import snapshot

# With which components a package can be planned: tests, benchmarks
KINDS = {'all': (True, True), 'no benchmarks': (True, False), 'no tests': (False, False)}


class Plans:
    def __init__(self, together, minutes):
        self.snapshot, self.together, self.until = snapshot.Snapshot(), together, time.time() + minutes * 60
        self.folder, self.known = snapshot.PLACE + '/planning', snapshot.read_json(snapshot.PLANS, {})
        self.texts, self.told = None, 0
        # A plan of another fhc says nothing about this one.
        self.known = {n: k for n, k in self.known.items() if k['fhc'] == snapshot.program_hash()}

    def id(self, name): return f'{name}-{self.snapshot.packages[name]["version"]}'

    def write(self):
        snapshot.write(snapshot.PLANS, json.dumps(self.known, indent=0))

    def project(self, names, kind):
        """Makes a project of these packages. Of each there is only its description."""
        if self.texts is None:
            self.texts = snapshot.Descriptions({n: p['version'] for n, p in self.snapshot.packages.items()}, self.snapshot.time).text
        shutil.rmtree(self.folder, ignore_errors=True)
        for d in ('tmp', 'log', 'home/.cache/cabal', 'home/.config'): os.makedirs(os.path.join(self.folder, d))
        os.symlink(snapshot.HOME + '/.cache/cabal/packages', self.folder + '/home/.cache/cabal/packages')
        for n in names:
            os.makedirs(f'{self.folder}/{self.id(n)}')
            with open(f'{self.folder}/{self.id(n)}/{n}.cabal', 'w') as f: f.write(self.texts[n])
        tests, benchmarks = KINDS[kind]
        snapshot.write(self.folder + '/cabal.project', f'packages: {" ".join(map(self.id, names))}\nindex-state: {self.snapshot.time}\noptimization: False\ntests: {tests}\nbenchmarks: {benchmarks}\n'
                       f'package *\n    optimization: False\n{self.snapshot.pins('')}')

    def command(self, name, words): return snapshot.run(words, self.folder, snapshot.environment(self.folder, self.folder + '/home'), f'{self.folder}/log/{name}')
    def ours(self): return self.command('fhc', [snapshot.FHC, 'build', 'all', '--dry-run'])
    def theirs(self): return self.command('cabal', [snapshot.tool('cabal'), f'--store-dir={self.folder}/store', 'build', 'all', '--dry-run', f'--builddir={self.folder}/dist-original'])

    def alone(self, name):
        """With which of its components fhc finds a plan for a package."""
        for kind in KINDS:
            self.project([name], kind)
            got = self.ours()
            if not got.code: break
        self.known[name] = {'package': self.id(name), 'fhc': snapshot.program_hash(), 'kind': '' if got.code else kind, 'seconds': round(got.seconds, 2)}
        if not got.code: return
        cabal = self.theirs()
        ours, theirs = reason(got.text), reason(cabal.text)
        self.known[name].update({'why': snapshot.message(got.text), 'plan': {'same': bool(cabal.code) and ours == theirs, 'packages': 0, 'only ours': [ours], 'only theirs': [theirs]}})
        self.say(name)

    def compare(self, names, kind):
        """Has both plan these packages as one project."""
        self.project(names, kind)
        ours, theirs = self.ours(), self.theirs()
        if ours.code or theirs.code: plan = {'same': False, 'packages': 0, 'only ours': [reason(ours.text)] if ours.code else [], 'only theirs': [reason(theirs.text)] if theirs.code else []}
        else: plan = snapshot.compared_plans(self.folder)
        print(f'{len(names)} packages, {kind}: {"the same" if plan["same"] else "another"} plan of {plan["packages"]} units; fhc {ours.seconds:.1f} s, cabal {theirs.seconds:.1f} s', flush=True)
        if not plan['same'] and len(names) > 1:
            half = len(names) // 2
            self.compare(names[:half], kind)
            self.compare(names[half:], kind)
            return
        for n in names: self.known[n].update({'plan': plan if len(names) == 1 else {'same': True, 'packages': plan['packages'], 'only ours': [], 'only theirs': []}, 'together': len(names)})
        if not plan['same']: self.say(names[0])
        self.write()

    def say(self, name):
        k = self.known[name]
        if not k['plan']['same']: print(f'{k["package"]}: another plan than cabal\'s: {str(k["plan"]["only ours"])[:300]} | {str(k["plan"]["only theirs"])[:300]}', flush=True)

    def run(self, names):
        # Some packages at a time, so that there are comparisons soon.
        some = 4 * self.together
        for i in range(0, len(names), some):
            for n in names[i:i + some]:
                if time.time() > self.until: break
                if n in self.known: continue
                self.alone(n)
                if len(self.known) % 20 == 0: self.write()
            self.write()
            self.compare_rest(names[:i + some], any(n not in self.known for n in names))
            if time.time() > self.until: break
        shutil.rmtree(self.folder, ignore_errors=True)
        print(self.summary())

    def compare_rest(self, names, more):
        """Compares those of the packages that have been planned alone. If there are `more` to come, only as many as make full projects."""
        for kind in KINDS:
            rest = [n for n in names if self.known.get(n, {}).get('kind') == kind and 'plan' not in self.known[n]]
            for i in range(0, len(rest), self.together):
                if time.time() > self.until or more and i + self.together > len(rest): break
                self.compare(rest[i:i + self.together], kind)

    def summary(self):
        planned = [k for k in self.known.values() if 'plan' in k]
        return f'{len(self.known)} of {len(self.snapshot.packages)} packages planned alone, {sum(not k["kind"] for k in self.known.values())} of them have no plan; compared with cabal: {len(planned)}, ' \
               f'{sum(not k["plan"]["same"] for k in planned)} differ'


def reason(text):
    """Why there is no plan, from the first words that both use."""
    at = max(text.find('Could not resolve dependencies'), 0)
    return re.sub(r'\s+', ' ', text[at:])[:600]


def main():
    words = sys.argv[1:]
    if not words or words[0] not in ('run', 'show'): print(__doc__); return
    what, together, minutes, names = words.pop(0), 25, 1.0, []
    while words:
        w = words.pop(0)
        if w == '--together': together = int(words.pop(0))
        elif w == '--minutes': minutes = float(words.pop(0))
        elif w.startswith('-'): sys.exit(f'plans.py has no option {w}.')
        else: names.append(re.sub(r'-[0-9.]+$', '', w))
    p = Plans(together, minutes)
    unknown = [n for n in names if n not in p.snapshot.packages]
    if unknown: sys.exit(f'{p.snapshot.name} has no ' + ', '.join(unknown))
    if what == 'run': p.run(names or p.snapshot.order)
    elif names:
        for n in names: print(json.dumps(p.known.get(n, 'nothing yet'), indent=1))
    else:
        for n, k in p.known.items():
            if not k['kind']: print(f'no plan: {k["package"]}: ' + ' '.join(k['why'].split())[:200])
            if 'plan' in k: p.say(n)
        print(p.summary())


if __name__ == '__main__': main()
