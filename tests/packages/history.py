#!/usr/bin/env python3
"""history.py: builds the last commits of well-known projects one after the other, as somebody does who pulls each change, and compares every build with one from nothing.

history.py fetch [--last N] [NAME..]  gets the last N commits (default: 30) that change something that is built, and the packages that they need: this takes the network
history.py run [OPTION..] [NAME..]    builds each of these commits on top of the one before and once more from nothing, and compares exit codes, messages, plans and all files of modules.
                                      Right after a build, another one must find nothing to do. What fhc refuses GHC must refuse, too.
    --new                             builds each commit in a new folder, as with a worktree for each branch: then only the modules that fhc shares between folders are there
    --cabal                           has the real cabal build each commit, too, on top of the one before
    --every N                         compares only each Nth commit with a build from nothing
    --minutes M                       ends after this time. The next run goes on from there
    --again                           begins with the first commit
    --keep                            leaves what has been built
    -j N                              processes at once (default: 4)
history.py show [NAME..]              the results, commit by commit
history.py report [--write]           the table. --write puts it into docs/packages.md

The projects are those of projects.py, up to the commits that it names. So are the places, the variables and the sandbox. A merge counts as one commit."""
import importlib.util, json, os, re, shutil, statistics, subprocess, sys, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import projects, snapshot
from snapshot import read, read_json, write


def script(name, path):
    found = importlib.util.spec_from_file_location(name, f'{snapshot.ROOT}/{path}')
    module = importlib.util.module_from_spec(found)
    found.loader.exec_module(module)
    return module


changes, files = script('changes', 'src/drive/tests/changes.py'), script('files', 'tests/ghc/files.py')
# A commit counts if it changes one of these.
SOURCES = ['*.hs', '*.lhs', '*.hs-boot', '*.hsc', '*.x', '*.y', '*.c', '*.h', '*.cabal', 'cabal.project*']


class Walk(projects.Project):
    """A project whose commits are built one after the other."""

    def __init__(self, name, jobs=4, new=False):
        super().__init__(name, jobs)
        self.clone, self.new = self.folder + '/history', new
        self.root, self.file = self.clone, f'{self.folder}/{"worktrees" if new else "history"}.json'
        # What a user has read about each file since it was compiled last
        self.said = {}

    def git(self, *words): return subprocess.run(['git', '-C', self.clone, *words], check=True, stdout=subprocess.PIPE, text=True).stdout

    def commits(self): return read_json(self.folder + '/commits.json', [])

    def fetch(self, last):
        if not os.path.isdir(self.clone + '/.git'):
            os.makedirs(self.clone, exist_ok=True)
            self.git('init', '-q')
        self.prepare()
        depth = last * 3
        while True:
            self.git('fetch', '-q', '--depth', str(depth), self.source if '://' in self.source else 'file://' + self.source, self.commit)
            # To git, the oldest commits that it has change every file.
            ends = read(self.clone + '/.git/shallow').decode().split() if os.path.exists(self.clone + '/.git/shallow') else []
            found = [c for c in self.git('rev-list', '--first-parent', f'--max-count={last}', self.commit, '--', *SOURCES).split() if c not in ends]
            if len(found) >= last or not ends: break
            depth *= 2
        found.reverse()
        write(self.folder + '/commits.json', json.dumps(found))
        for before, commit in zip([None, *found], found):
            self.checkout(commit)
            if before and not self.git('diff', '--name-only', before, commit, '--', '*.cabal', 'cabal.project*'): continue
            got = self.run('fetch', snapshot.FHC, 'build', 'all', '--only-download')
            if got.code: print(f'{self.name} {commit[:9]}: {snapshot.message(got.text)}')
        print(f'{self.name}: {len(found)} commits', flush=True)

    def checkout(self, commit):
        """Puts the files of a commit there, and leaves those alone that are the same."""
        if self.new:
            self.root = f'{self.folder}/trees/{commit[:12]}'
            if not os.path.isdir(self.root): self.git('worktree', 'add', '-q', '--force', '--detach', self.root, commit)
        else: self.git('checkout', '-q', '--force', '--detach', commit)
        # Git reads files again that are as new as its index, and then writes the index. Splices that ask it for a version depend on that file.
        time.sleep(1.1)
        subprocess.run(['git', '-C', self.root, 'status', '--short'], stdout=subprocess.DEVNULL)
        if os.path.exists(self.root + '/.gitmodules'): self.get_submodules()
        self.settings()

    def get_submodules(self):
        near = []
        if self.new:
            # Git would fetch them anew for each worktree. The first clone has them.
            listed = subprocess.run(['git', 'config', '-f', self.root + '/.gitmodules', '--get-regexp', r'^submodule\..*\.url$'], capture_output=True, text=True).stdout
            for key, url in (l.split(' ', 1) for l in listed.splitlines()):
                kept = f"{self.clone}/.git/modules/{key[len('submodule.'):-len('.url')]}"
                if os.path.isdir(kept): near += ['-c', f'url.{kept}.insteadOf={url}']
            near += ['-c', 'protocol.file.allow=always']
        subprocess.run(['git', '-C', self.root, *near, 'submodule', '-q', 'update', '--init', '--recursive', '--force'], check=True)

    def environment(self):
        env = super().environment()
        if self.new: del env['FHC_SHARE']
        return env

    def call(self, log, *words, **more): return snapshot.run(words, self.root, {**self.environment(), **more}, f'{self.folder}/log/{log}', 3600)

    # What happens in the sandbox

    def work(self, options):
        done = read_json(self.file, {'steps': []})
        commits, began = self.commits(), time.time()
        # Another program begins again, and so does one that finds nothing to go on from.
        going_on = done.get('fhc') == snapshot.program_hash() and done.get('commits') == commits and (self.new or os.path.isdir(self.root + '/dist-newstyle/fhc')) and not options.again
        if not going_on:
            self.clean()
            done = {'project': self.name, 'fhc': snapshot.program_hash(), 'began': time.strftime('%Y-%m-%d %H:%M:%S'), 'commits': commits, 'said': {}, 'steps': []}
        self.said = done['said']
        for k in range(len(done['steps']), len(commits)):
            if options.minutes and time.time() - began > 60 * options.minutes: break
            step = self.step(k, commits, options)
            done['steps'].append(step)
            write(self.file, json.dumps(done))
            print(f'{self.name} {k + 1} of {len(commits)}: {line(step)}', flush=True)

    def clean(self):
        super().clean()
        for d in ('trees', 'aside', 'fresh'): shutil.rmtree(f'{self.folder}/{d}', ignore_errors=True)
        if os.path.isdir(self.clone + '/.git'): self.git('worktree', 'prune')

    def step(self, k, commits, options):
        commit, wrong = commits[k], []
        self.checkout(commit)
        if self.new: self.said = {}
        if self.without:
            self.run(f'{k}-plan', snapshot.FHC, 'build', 'all', '--dry-run')
            self.aim()
        built = self.build(f'{k}-built')
        self.listen(built)
        step = {'commit': commit, 'good': not built.code and not built.why, 'seconds': round(built.seconds, 2), 'modules': len(compiled(built)), 'by ghc': len(re.findall(r'^\[.*\[by GHC\]$', built.text, re.M))}
        if k: step['changed'] = len(self.git('diff', '--name-only', commits[k - 1], commit, '--', *SOURCES).split())
        if step['good']:
            again = self.build(f'{k}-again')
            step['again'] = round(again.seconds, 2)
            if again.code or compiled(again): wrong.append(f'right after the build, another one compiles {len(compiled(again))} modules')
        if options.cabal:
            theirs = self.call(f'{k}-cabal', snapshot.tool('cabal'), f'--store-dir={self.folder}/store', 'build', *self.targets, '--offline', f'--builddir={self.root}/dist-original', f'-j{self.jobs}')
            step['cabal'] = {'good': not theirs.code, 'seconds': round(theirs.seconds, 2), 'modules': len(compiled(theirs))}
            if step['good'] != step['cabal']['good']: wrong.append(f'with cabal it {"fails" if theirs.code else "is fine"}: {snapshot.message((theirs if theirs.code else built).text)[:600]}')
        if k % options.every == 0 or k == len(commits) - 1: wrong += self.compare_with_nothing(k, built, step)
        if self.new: self.git('worktree', 'remove', '--force', self.root)
        step['wrong'] = wrong
        return step

    def listen(self, built):
        """Notes the warnings of a build, and forgets those about files that it has compiled again or that are gone."""
        again, broken = set(compiled(built)), set(re.findall(r'^(\S+?\.l?hs):\S+ error:', built.text, re.M))
        new = {f: w for f, w in changes.warnings(built.text).items() if f not in broken}
        gone = {f for f in self.said if not os.path.exists(f'{self.root}/{f}')} if not built.code else set()
        self.said = {f: w for f, w in self.said.items() if f not in gone and (f not in again or f in broken) and f not in new} | new

    def compare_with_nothing(self, k, built, step):
        """Builds the commit from nothing in the same place, and says what is different then."""
        dist, aside, fresh = f'{self.root}/dist-newstyle', self.folder + '/aside', self.folder + '/fresh'
        for d in (aside, fresh): shutil.rmtree(d, ignore_errors=True)
        os.rename(dist, aside)
        try:
            alone = {'FHC_SHARE': 'off', 'FHC_SERVER': 'off'}
            anew = self.call(f'{k}-fresh', snapshot.FHC, 'build', *self.targets, f'-j{self.jobs}', **alone)
            step['from nothing'], step['all modules'] = round(anew.seconds, 2), len(compiled(anew))
            if anew.code and mistakes(anew.text):
                theirs = self.call(f'{k}-ghc', snapshot.FHC, 'build', *self.targets, f'-j{self.jobs}', **alone, FHC_COMPILER='ghc-modules')
                step['GHC'] = 'builds it' if not theirs.code else 'finds the same mistakes' if mistakes(theirs.text) == mistakes(anew.text) else 'finds other mistakes'
        finally:
            if os.path.isdir(dist): os.rename(dist, fresh)
            put_back(aside, dist)
        if built.code != anew.code: return [f'the exit code is {built.code}, from nothing {anew.code}: {snapshot.message((built if built.code else anew).text)[:600]}']
        wrong = [] if step.get('GHC') in (None, 'finds the same mistakes') else [f'GHC {step["GHC"]}: {snapshot.message(anew.text)[:600]}']
        if built.code:
            if mistakes(built.text) != mistakes(anew.text): wrong.append(f'other mistakes than from nothing: {sorted(mistakes(built.text) ^ mistakes(anew.text))[:4]}')
            return wrong
        if read(dist + '/cache/plan.json') != read(fresh + '/cache/plan.json'): wrong.append('another plan')
        wrong += [f'the program {p} is missing' for p in programs(fresh) - programs(dist)]
        left, new = modules_in(dist + '/fhc/exact'), modules_in(fresh + '/fhc/exact')
        step['compared'] = len(new)
        for f in sorted(new):
            if f not in left: wrong.append(f + ' is missing')
            elif not is_same(left[f], new[f]): wrong.append(f + ' differs')
        said = changes.warnings(anew.text)
        for f in sorted(self.said.keys() | said.keys()):
            ours, theirs = (set(changes.meaning(x.get(f, []))) for x in (self.said, said))
            if ours != theirs: wrong.append(f'warnings of {f}: {sorted(ours ^ theirs)[0][:300]}')
        return wrong[:40]


def put_back(source, to):
    """Moves a folder back to its place. After a new plan fhc unpacks archives behind the build, so parts of the other folder can appear there again."""
    for left in range(50, -1, -1):
        shutil.rmtree(to, ignore_errors=True)
        try: return os.rename(source, to)
        except OSError:
            if not left: raise
            time.sleep(0.2)


def compiled(ran): return re.findall(r'^\[ *\d+ of *\d+\] Compiling \S+ +\( ([^\s,]+)', ran.text, re.M)
def mistakes(text): return set(re.findall(r'^\S+:\d+:\d+: error: \[GHC-\d+\]', text, re.M))
def programs(dist): return {f'{u}/bin/{p}' for u in os.listdir(dist + '/fhc/o0') if os.path.isdir(f'{dist}/fhc/o0/{u}/bin') for p in os.listdir(f'{dist}/fhc/o0/{u}/bin')}


def modules_in(top): return {os.path.relpath(f'{d}/{f}', top): f'{d}/{f}' for d, _, fs in os.walk(top) for f in fs if f.endswith(('.dyn_hi', '.dyn_o', '.hi', '.o'))}


def is_same(one, other):
    """Whether two files mean the same. The rules are those of changes.py, for programs of Linux those of tests/ghc."""
    a, b = read(one), read(other)
    if a == b: return True
    if not one.endswith('o'): shown = changes.shown(one); return shown != '' and shown == changes.shown(other)
    if snapshot.MAC: return changes.without_numbers(a) == changes.without_numbers(b)
    return files.loose(one, a, {}) == files.loose(other, b, {})


def line(s):
    out = f'{s["commit"][:9]}, {s.get("changed", "all")} files: ' + (f'{s["modules"]} modules in {s["seconds"]} s' if s['good'] else f'fails after {s["seconds"]} s')
    if 'again' in s: out += f', again {s["again"]} s'
    if 'cabal' in s: out += f'; cabal {s["cabal"]["modules"]} in {s["cabal"]["seconds"]} s'
    if 'from nothing' in s: out += f'; from nothing {s["all modules"]} in {s["from nothing"]} s' + (f', {s["compared"]} files compared' if 'compared' in s else '') + (f', GHC {s["GHC"]}' if 'GHC' in s else '')
    return out + ''.join('\n    WRONG: ' + w for w in s['wrong'])


def results(name='history'): return {n: r for n in projects.PROJECTS if (r := read_json(f'{projects.PLACE}/{n}.{name}.json', None)) and r['steps']}


BEGIN, END = '<!-- written by tests/packages/history.py report --write -->', '<!-- end of the histories -->'


def table():
    rows = ['| Project | Commits | .. that nobody can build | Modules | .. compiled for a commit | Time for a commit | .. for 95 % of them at most | From nothing | Files compared | .. that differ |', '|' + '---|' * 10]
    for n, r in results().items():
        good = [s for s in r['steps'][1:] if s['good']]
        if not good or n not in projects.LISTED: continue
        whole = [s for s in r['steps'] if s['good'] and 'from nothing' in s]
        middle, most = lambda xs: statistics.median(xs), lambda xs: sorted(xs)[min(len(xs) - 1, int(0.95 * len(xs)))]
        times = [s['seconds'] for s in good]
        cells = [f'[{n}](https://github.com/{projects.PROJECTS[n][0]})', len(r['steps']), sum(not s['good'] for s in r['steps']), max(s['all modules'] for s in whole), f'{middle([s["modules"] for s in good]):.0f}']
        cells += [f'{middle(times):.1f} s', f'{most(times):.1f} s', f'{middle([s["from nothing"] for s in whole]):.1f} s', f'{sum(s.get("compared", 0) for s in whole):,}', sum(w.endswith(' differs') for s in whole for w in s['wrong'])]
        rows.append('| ' + ' | '.join(map(str, cells)) + ' |')
    return '\n'.join(rows)


class Options:
    def __init__(self, words):
        self.new, self.cabal, self.again, self.keep, self.write = (w in words for w in ('--new', '--cabal', '--again', '--keep', '--write'))
        number = lambda word, otherwise: int(words[words.index(word) + 1]) if word in words else otherwise
        self.last, self.every, self.minutes, self.jobs = number('--last', 30), number('--every', 1), number('--minutes', 0), number('-j', 4)
        self.words = words
        self.names = [w for before, w in zip(['', *words], words) if not w.startswith('-') and before not in ('--last', '--every', '--minutes', '-j')]
        if unknown := [n for n in self.names if n not in projects.PROJECTS]: sys.exit(f'These projects are not in the list: {" ".join(unknown)}')
        if self.new and self.cabal: sys.exit('--cabal needs one folder for all commits, so it does not go with --new.')


def main():
    if len(sys.argv) < 2: sys.exit(__doc__)
    command, o = sys.argv[1], Options(sys.argv[2:])
    if command == 'fetch':
        for n in o.names or projects.PROJECTS: Walk(n).fetch(o.last)
    elif command == 'run':
        for n in o.names or projects.PROJECTS:
            w = Walk(n, o.jobs, o.new)
            if not w.commits(): print(f'{n} is not there: history.py fetch {n}'); continue
            w.prepare()
            w.in_sandbox([sys.executable, '-I', os.path.abspath(__file__), 'work', n, *(x for x in o.words if x not in o.names)], stdin=subprocess.DEVNULL)
            if r := read_json(w.file, None): write(f'{projects.PLACE}/{n}.{os.path.basename(w.file)}', json.dumps({k: v for k, v in r.items() if k != 'said'}, indent=1))
            if not o.keep and r and len(r['steps']) == len(r['commits']): w.clean()
    elif command == 'work': Walk(o.names[0], o.jobs, o.new).work(o)
    elif command == 'show':
        for kind in ('history', 'worktrees'):
            for n, r in results(kind).items():
                if o.names and n not in o.names: continue
                print(f'{n}{", each commit in a new folder" if kind == "worktrees" else ""}, {len(r["steps"])} of {len(r["commits"])} commits')
                for s in r['steps']: print('  ' + line(s))
    elif command == 'report':
        if o.write: write(snapshot.PAGE, snapshot.put(read(snapshot.PAGE).decode(), BEGIN, END, table() + '\n'))
        else: print(table())
    else: sys.exit(__doc__)


if __name__ == '__main__': main()
