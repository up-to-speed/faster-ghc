#!/usr/bin/env python3
"""projects.py: builds well-known projects from GitHub, most of them of several packages, as somebody who works on them does, and compares fhc's plans with the real cabal's.

projects.py fetch [NAME..]          gets the projects at the commits below, the index of Hackage if there is none, and the packages that the projects need: this takes the network
projects.py run [OPTION..] [NAME..] for each project: both plans; a build of everything, with test suites, from nothing; the same again; a function more in the module that the most
                                    others import; the same again. Without names those that have no result yet
    --keep                          leaves what fhc has built, for `in`
    --plan                          only the plans
    -j N                            processes at once (default: 4)
projects.py in NAME COMMAND..       runs a command in a project's folder, in its sandbox and with its environment; `fhc` is the fhc to test
projects.py show [NAME..]           the results, with all reasons
projects.py report [--write]        the table. --write puts it into docs/packages.md

The places, the variables and the sandbox are those of snapshot.py. A project's folder is projects/NAME beside its work/. Each project gets a cache of its own, so that the first
build also builds all packages from Hackage that it needs."""
import json, os, re, shutil, subprocess, sys, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import snapshot
from snapshot import read, read_json, write

# Whose it is, the commit, and the packages that aren't built because they need programs or C libraries that few machines have.
PROJECTS = {
    'aeson': ('haskell/aeson', 'f8e9b7a11a00a80779d117f6c42621c49cf36da1'),
    'agda': ('agda/agda', '153f16c7496d2ea88f27288d1cb63a9c88b31ac3'),
    'cubix': ('cubix-framework/cubix', 'c3bb5b1469de1f40cf3c6d3905a7f95e65c408a5'),
    'dhall-haskell': ('dhall-lang/dhall-haskell', 'b56f28c0517c43cd696417cb80b87fc8b3390187'),
    'ghcup-hs': ('haskell/ghcup-hs', 'e24077bc3640f55171735b11dffc0223dacfc7fe'),
    'hakyll': ('jaspervdj/hakyll', 'bb01a287bb394775ffc781f25951ee1c0c2f9fbd'),
    'haskell-language-server': ('haskell/haskell-language-server', 'eeef29e6b888c265aff857da88c04fd4e5751e6b'),
    'hledger': ('simonmichael/hledger', '2d86ae6e44627e14b48452702e11f7141dbb8aa7'),
    'lens': ('ekmett/lens', '7ee4b39c64dded1ba40c0636fc4cdc6bec6ca306'),
    'pandoc': ('jgm/pandoc', '07c12f1c216867815669d748b970e73c44eb65d4'),
    'persistent': ('yesodweb/persistent', '25c180968b0743e9963ae272a89ffb5482b53f9d', 'persistent-mysql'),
    'postgrest': ('PostgREST/postgrest', 'a94cbcc245f0a035c32b6316662384d8f1c5d515'),
    'purescript': ('purescript/purescript', '59d99e6cf7bd9975a3329108c437824ce6e75903'),
    'servant': ('haskell-servant/servant', 'a91a19d7028ef6a451a0929df1f451a2fea1a0c6', 'cookbook-openapi3'),
    'shellcheck': ('koalaman/shellcheck', 'd41442190ed339cf4b10d13fd3adf65e87c94bd1'),
    'wai': ('yesodweb/wai', 'f454905d22bb1376da11233ffcabf41920e47074'),
    'yesod': ('yesodweb/yesod', '3842c9cc6eb9876f885cad0ec246afc86a86d039'),
}
LISTED = list(PROJECTS)
# FHC_PROJECTS names a JSON file with more projects in the same form. Theirs can be the path of a repository on this machine, and the tables leave them out.
PROJECTS |= {n: tuple(p) for n, p in read_json(os.environ.get('FHC_PROJECTS', ''), {}).items()}
# For projects that don't say which state of Hackage they want
INDEX_STATE = '2026-12-28T00:00:00Z'
PLACE = os.path.join(snapshot.PLACE, 'projects')


class Project:
    def __init__(self, name, jobs=4):
        self.name, self.jobs = name, jobs
        self.source, self.commit, *self.without = PROJECTS[name]
        if not self.source.startswith('/'): self.source = 'https://github.com/' + self.source
        self.targets = ['all']
        self.folder = os.path.join(PLACE, name)
        self.root, self.cache = self.folder + '/project', self.folder + '/cache'
        self.result = {'project': name, 'commit': self.commit, 'fhc': snapshot.program_hash(), 'began': time.strftime('%Y-%m-%d %H:%M:%S')}

    def fetch(self):
        if not os.path.isdir(self.root + '/.git'):
            os.makedirs(self.root, exist_ok=True)
            for words in (['init', '-q'], ['fetch', '-q', '--depth', '1', self.source, self.commit], ['checkout', '-q', 'FETCH_HEAD'], ['submodule', '-q', 'update', '--init', '--depth', '1']):
                subprocess.run(['git', '-C', self.root, *words], check=True)
        self.settings()
        self.prepare()
        got = self.run('fetch', snapshot.FHC, 'build', 'all', '--only-download')
        if got.code: print(f'{self.name}: {got.text.strip()[-1500:]}')
        # What a project takes from other repositories each of the two gets for itself.
        if re.search(r'^source-repository-package', read(self.root + '/cabal.project').decode(), re.M): self.plan_of_cabal('fetch-cabal')

    def settings(self):
        """Writes what a build of everything needs beside the project's own settings."""
        own = [f'{self.root}/cabal.project{x}' for x in ('', '.freeze')]
        if not os.path.exists(own[0]): write(own[0], 'packages: .\n')
        state = '' if any(re.search(r'^index-state:', read(f).decode(), re.M) for f in own if os.path.exists(f)) else f'index-state: {INDEX_STATE}\n'
        more, file = f'{state}tests: True\noptimization: False\n', own[0] + '.local'
        if not os.path.exists(file) or read(file).decode() != more: write(file, more)

    def prepare(self):
        for d in ('tmp', 'log', 'home/.cache/cabal', 'home/.config', 'cache', '/private/tmp/fhc-' + snapshot.user(self.folder) if snapshot.MAC else 'sockets'): os.makedirs(os.path.join(self.folder, d), exist_ok=True)
        # GitHub gives a submodule that is named for SSH to everybody by HTTPS.
        write(self.folder + '/home/.gitconfig', '[url "https://github.com/"]\n\tinsteadOf = git@github.com:\n\tinsteadOf = ssh://git@github.com/\n')
        if not os.path.islink(self.folder + '/home/.cache/cabal/packages'): os.symlink(snapshot.HOME + '/.cache/cabal/packages', self.folder + '/home/.cache/cabal/packages')

    def environment(self): return snapshot.environment(self.folder, self.folder + '/home', FHC_CACHE=self.cache)
    def run(self, log, *words): return snapshot.run(words, self.root, self.environment(), f'{self.folder}/log/{log}', 3000)
    def plan_of_cabal(self, log, *more): return self.run(log, snapshot.tool('cabal'), f'--store-dir={self.folder}/store', 'build', 'all', '--dry-run', f'--builddir={self.root}/dist-original', *more)

    def clean(self):
        """Removes what builds have left, but for the sources of other repositories."""
        for d in ('dist-newstyle/fhc', 'dist-newstyle/build', 'dist-newstyle/cache', 'dist-newstyle/packagedb', 'dist-original/cache'): shutil.rmtree(f'{self.root}/{d}', ignore_errors=True)
        shutil.rmtree(self.folder + '/home/.local/state/cabal/store', ignore_errors=True)
        for d in ('store', 'modules', 'bundles', 'files', 'optimized'): shutil.rmtree(f'{self.cache}/{d}', ignore_errors=True)

    def in_sandbox(self, words, **more):
        """Runs this program in the project's sandbox."""
        write(self.folder + '/sandbox', snapshot.profile(self.folder))
        env = {**self.environment(), 'FHC_SNAPSHOT_PLACE': snapshot.PLACE, 'FHC_SNAPSHOT_PATH': snapshot.MORE_PATH, 'FHC_PROGRAM': snapshot.FHC, 'FHC_PROJECTS': os.environ.get('FHC_PROJECTS', '')}
        return subprocess.run([*(['/usr/bin/sandbox-exec', '-f', self.folder + '/sandbox'] if snapshot.MAC else []), *words], cwd=self.root, env=env, **more)

    # What happens in the sandbox

    def work(self, only_plan):
        self.clean()
        # The programs that fhc has GHC compile once for all projects
        for d in os.listdir(snapshot.CACHE):
            if d not in ('store', 'modules', 'bundles', 'checkouts', 'files', 'optimized', 'original', 'servers') and not os.path.exists(f'{self.cache}/{d}'):
                shutil.copytree(f'{snapshot.CACHE}/{d}', f'{self.cache}/{d}', symlinks=True)
        self.plans()
        if not only_plan and not self.result.get('no plan'):
            self.note('first', self.build('first'))
            if self.result['first']['good']:
                self.note('again', self.build('again'))
                self.edit()
        write(self.folder + '/result.json', json.dumps(self.result, indent=1))

    def plans(self):
        ours = self.run('plan', snapshot.FHC, 'build', 'all', '--dry-run')
        # Else cabal asks its other repositories for news.
        theirs = self.plan_of_cabal('plan-cabal', '--offline')
        self.result['plan'] = {'fhc': round(ours.seconds, 2), 'cabal': round(theirs.seconds, 2), **snapshot.compared_plans(self.root)}
        if ours.code or theirs.code: self.result['no plan'] = {'fhc': snapshot.message(ours.text) if ours.code else '', 'cabal': snapshot.message(theirs.text) if theirs.code else ''}
        self.result['packages'] = len(self.aim())

    def aim(self):
        """Chooses the packages to build, and returns the names of all that the project has. That takes a plan."""
        plan = read_json(self.root + '/dist-newstyle/cache/plan.json', {'install-plan': []})['install-plan']
        own = sorted({p['pkg-name'] for p in plan if p.get('style') == 'local'})
        # cabal refuses the name of a package that has nothing to build.
        full = {p['pkg-name'] for p in plan if p.get('component-name') or p.get('components')}
        if self.without: self.targets = [n for n in own if n in full and n not in self.without]
        return own

    def build(self, log): return self.run(log, snapshot.FHC, 'build', *self.targets, f'-j{self.jobs}')

    def note(self, step, ran, **more):
        """What a build has done: the modules that fhc or GHC compiled, and why it was GHC."""
        by_ghc = dict(re.findall(r'^GHC compiles (.*?): (.*?)\.?$', ran.text, re.M))
        for file in re.findall(r'^\[ *\d+ of *\d+\] Compiling .*? \( (.*?) \) \[by GHC\]$', ran.text, re.M): by_ghc.setdefault(file, 'as in the first build')
        left = re.findall(r'^fhc: leaving (this|the rest) to cabal: (.*?)\.?$', ran.text, re.M)
        self.result[step] = {'good': not ran.code and not ran.why, 'seconds': round(ran.seconds, 2), 'modules': len(re.findall(r'^\[ *\d+ of *\d+\] Compiling ', ran.text, re.M)), 'by ghc': by_ghc, **more}
        if left: self.result[step]['by cabal'] = ': '.join(left[0])
        if ran.code or ran.why: self.result[step]['why'] = ran.why or snapshot.message(ran.text)

    def edit(self):
        """One more function in the library module of the project that the most others import."""
        count, places = {}, {}
        for d, ds, fs in os.walk(self.root):
            ds[:] = [x for x in ds if x not in ('dist-newstyle', 'dist-original', '.git')]
            for f in fs:
                if not f.endswith('.hs'): continue
                text = read(os.path.join(d, f)).decode(errors='replace')
                if m := re.search(r'^module\s+([A-Z][\w.]*)', text, re.M): places.setdefault(m[1], []).append(os.path.join(d, f))
                for i in set(re.findall(r'^import\s+(?:qualified\s+|safe\s+)?([A-Z][\w.]*)', text, re.M)): count[i] = count.get(i, 0) + 1
        library = lambda f: not re.search(r'/(tests?|test-?suite|spec|bench\w*|examples?|docs?|cookbook|app|exe)/', f[len(self.root):], re.I)
        found = sorted((-count.get(m, 0), m) for m, fs in places.items() if len(fs) == 1 and m != 'Main' and library(fs[0]))
        if not found: return
        importers, module = found[0]
        file = places[module][0]
        old = read(file).decode()
        try:
            write(file, old + '\n\n-- | Added by an edit.\naddedByAnEdit :: Int -> Int\naddedByAnEdit n = n + 1\n')
            self.note('edit', self.build('edit'), module=module, importers=-importers)
            self.note('again after the edit', self.build('again-edit'))
        finally: write(file, old)


def results(): return {n: r for n in PROJECTS if (r := read_json(f'{PLACE}/{n}.json', None))}


def line(r):
    p = r['plan']
    out = f'{r["project"]}: ' + (f'no plan ({r["no plan"]["fhc"][:200]})' if 'no plan' in r else f'{p["packages"]} units, {"the same plan" if p["same"] else "ANOTHER PLAN"}, fhc {p["fhc"]} s, cabal {p["cabal"]} s')
    for step in ('first', 'again', 'edit', 'again after the edit'):
        if s := r.get(step): out += f'\n    {step}{" of " + s["module"] if "module" in s else ""}: {s["seconds"]} s, {s["modules"]} modules, {len(s["by ghc"])} by GHC' + (f'; by cabal: {s["by cabal"]}' if 'by cabal' in s else '') + ('' if s['good'] else f'; FAILED: {s["why"][:600]}')
    return out


BEGIN, END = '<!-- written by tests/packages/projects.py report --write -->', '<!-- end of the projects -->'


def table():
    rows = ['| Project | Packages | Units in the plan | The plan is cabal\'s | Modules | .. by GHC | First build | Next build | A function more in | .. compiles | .. takes |', '|' + '---|' * 11]
    seconds = lambda s: f'{s:.1f} s'
    for n, r in results().items():
        if n not in LISTED or 'first' not in r or 'no plan' in r: continue
        first, edit = r['first'], r.get('edit')
        cells = [f'[{n}](https://github.com/{PROJECTS[n][0]}/tree/{r["commit"][:12]})', r['packages'], r['plan']['packages'], 'yes' if r['plan']['same'] else 'no', first['modules'], len(first['by ghc'])]
        cells += [seconds(first['seconds']) if first['good'] else 'fails', seconds(r['again']['seconds']) if 'again' in r else '-']
        cells += [f'`{edit["module"]}`', f'{edit["modules"]} module{"s" if edit["modules"] != 1 else ""}', seconds(edit['seconds'])] if edit else ['-', '-', '-']
        rows.append('| ' + ' | '.join(map(str, cells)) + ' |')
    return '\n'.join(rows)


def main():
    if len(sys.argv) < 2: sys.exit(__doc__)
    command, words = sys.argv[1], sys.argv[2:]
    keep, only_plan = '--keep' in words, '--plan' in words
    jobs = int(words[words.index('-j') + 1]) if '-j' in words and command == 'run' else 4
    if '-j' in words and command == 'run': del words[words.index('-j'):words.index('-j') + 2]
    names = words[:1] if command in ('in', 'work') else [w for w in words if not w.startswith('--')]
    unknown = [n for n in names if n not in PROJECTS]
    if unknown: sys.exit(f'These projects are not in the list: {" ".join(unknown)}')
    if command == 'fetch':
        os.makedirs(snapshot.HACKAGE, exist_ok=True)
        if not os.path.exists(snapshot.INDEX): subprocess.run([snapshot.FHC, 'update'], env=snapshot.environment(PLACE, snapshot.HOME), check=True)
        for n in names or PROJECTS: print(n, flush=True); Project(n).fetch()
    elif command == 'run':
        for n in names or [n for n in PROJECTS if n not in results()]:
            p = Project(n, jobs)
            if not os.path.isdir(p.root): print(f'{n} is not there: projects.py fetch {n}'); continue
            p.prepare()
            for f in ('result.json',):
                if os.path.exists(f'{p.folder}/{f}'): os.remove(f'{p.folder}/{f}')
            done = p.in_sandbox([sys.executable, '-I', os.path.abspath(__file__), 'work', n, '-j', str(jobs), *(['--plan'] if only_plan else [])], stdin=subprocess.DEVNULL, capture_output=True, text=True, errors='replace')
            r = read_json(p.folder + '/result.json', None)
            if not r: print(f'{n}: {(done.stdout + done.stderr)[-2000:]}'); continue
            write(f'{PLACE}/{n}.json', json.dumps(r, indent=1))
            print(line(r), flush=True)
            if not keep: p.clean()
    elif command == 'work':
        p = Project(words[0], int(words[2]))
        p.work(only_plan)
    elif command == 'in':
        sys.exit(Project(words[0]).in_sandbox([snapshot.FHC if w == 'fhc' else w for w in words[1:]]).returncode)
    elif command == 'show':
        for n, r in results().items():
            if names and n not in names: continue
            print(line(r))
            for what, why in r.get('first', {}).get('by ghc', {}).items(): print(f'    GHC: {what}: {why[:200]}')
            if not r['plan']['same'] and 'no plan' not in r: print('    only ours:', r['plan']['only ours'], '\n    only theirs:', r['plan']['only theirs'])
    elif command == 'report':
        if '--write' in words: write(snapshot.PAGE, snapshot.put(read(snapshot.PAGE).decode(), BEGIN, END, table() + '\n'))
        else: print(table())
    else: sys.exit(__doc__)


if __name__ == '__main__': main()
