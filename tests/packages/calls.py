"""calls.py: the modules of packages that fhc's own cabal builds, because they have a `configure` script or a `Setup.hs` of their own (`snapshot.py`, `popular.py`).

There, cabal or the `Setup` calls `ghc --make` for each component, and fhc stands in for GHC. The file that `FHC_GHC_LOG` names has the words of each call, and the log of the build a line about each
module. With the same words, `ghc -c` then compiles one module at a time (`each.py`). With `-dynamic-too` a module has four files: two interfaces and two objects."""
import json, os, re

import each

COMPILED = re.compile(r'(?<![A-Za-z])Compiling (\S+?)(\[boot\])? +\( (\S[^\n]*?), ([^\n ,]+)')
BY_GHC = re.compile(r'^ghc: the real GHC compiles (\S+?)(?:\[boot\])?: (.*)$', re.M)
# Options that take the next word, among those that cabal and packages use
WITH_WORD = {'-o', '-ohi', '-odir', '-hidir', '-hiedir', '-stubdir', '-dumpdir', '-tmpdir', '-outputdir', '-osuf', '-hisuf', '-dynosuf', '-dynhisuf', '-package-id', '-package-db', '-package', '-hide-package',
             '-this-unit-id', '-main-is', '-x', '-framework', '-framework-path', '-jsem', '-pgmF', '-pgmL', '-pgmP', '-pgmc', '-pgml', '-pgma', '-optF', '-optL', '-optP', '-optc', '-optl', '-opta',
             '-L', '-I', '-l', '-i-', '-fplugin', '-fplugin-opt', '-plugin-package', '-plugin-package-id', '-ignore-package', '-trust', '-distrust', '-package-env', '-with-rtsopts', '-hidden-module',
             '-reexported-module', '-working-dir'}
# Of these `ghc -c` needs nothing.
NEEDLESS = {'--make', '-no-link', '-o', '-ohi', '-jsem'}


def for_one(words):
    """The words of a call of `ghc --make` without those that say what it compiles, how many at a time, and what it links."""
    out, i = [], 0
    while i < len(words):
        n = 2 if words[i] in WITH_WORD and i + 1 < len(words) else 1
        if words[i].startswith('-') and words[i] not in NEEDLESS and not re.fullmatch(r'-j\d*|-v\d?', words[i]): out += words[i:i + n]
        i += n
    return out


def value(words, name, otherwise=''):
    """What the last option `name` says."""
    return next((words[i + 1] for i in range(len(words) - 2, -1, -1) if words[i] == name), otherwise)


def name_in(call, name, file):
    """How GHC names the file of a module that it has looked for in the folders of `-i`, though it says only `file`: with `./` in front for `-i.`. The names of files in its words it shortens, and
    the name of a module there means a file, too, if there is one."""
    dirs = []
    for w in call['words']:
        if w == '-i': dirs = []
        elif w.startswith('-i') and not w.startswith('-include'): dirs += w[2:].split(':')
    if file in map(os.path.normpath, call['words']) or name in call['words'] and file in (name + '.hs', name + '.lhs'): return file
    for d in dirs:
        path = os.path.join(d, name.replace('.', '/') + os.path.splitext(file)[1])
        if os.path.normpath(path) == file: return path
    return file


class Called(each.Module):
    """A module that such a call has compiled"""
    def __init__(self, call, name, boot, file, object_, words, out):
        stem, end = object_[:-len('-boot')] if boot else object_, value(call['words'], '-osuf', 'o')
        stem = stem[:-len(end) - 1]
        self.kinds = [(value(call['words'], '-hisuf', 'hi'), end)]
        if '-dynamic-too' in call['words']: self.kinds.append((value(call['words'], '-dynhisuf', 'dyn_hi'), value(call['words'], '-dynosuf', 'dyn_o')))
        super().__init__({'id': os.path.basename(words)[:-len('.words')], 'dir': call['dir']},
                         {'name': name, 'file': os.path.join(call['dir'], file), 'named': name_in(call, name, file), 'boot': boot, 'iface': f'{stem}.{self.kinds[0][0]}{"-boot" if boot else ""}', 'object': object_}, words, out)
        self.stem = stem

    def files(self, out):
        end = '-boot' if self.boot else ''
        return [((f'{self.stem}.{i}{end}', f'{out}.{i}'), (f'{self.stem}.{o}{end}', f'{out}.{o}')) for i, o in self.kinds]


def modules_of(log, text, out):
    """The modules that the calls in the file `log` have compiled: `text` is the log of the build. GHC's files are to go into the folder `out`. `left` says why fhc has left a module's call to GHC."""
    calls, found = [], {}
    for line in each.read(log).decode().splitlines() if os.path.exists(log) else []:
        call = json.loads(line)
        if '--make' in call['words']: calls.append(call)
    os.makedirs(out, exist_ok=True)
    for n, call in enumerate(calls):
        call['place'] = os.path.join(call['dir'], value(call['words'], '-odir') or value(call['words'], '-outputdir', '.')).rstrip('/') + '/'
        call['words file'] = f'{out}/call{n}.words'
        with open(call['words file'], 'w') as f: f.write(''.join(re.sub(r'([\\\s\'"])', r'\\\1', w) + '\n' for w in for_one(call['words'])))
    for name, boot, file, object_ in COMPILED.findall(text):
        # The first call that writes there compiles the modules, others only link them.
        fitting = [c for c in calls if object_.startswith(c['place']) and object_.removesuffix('-boot').endswith('.' + value(c['words'], '-osuf', 'o'))]
        # The package's `Setup` itself is no module of the package.
        if not fitting or name == 'Main' and file.endswith('/setup/setup.hs'): continue
        call = max(fitting, key=lambda c: len(c['place']))
        # To link a program, cabal calls `ghc --make` once more. With `-fforce-recomp` that compiles its modules again.
        twice = object_ in found and '-fforce-recomp' in call['words']
        found[object_] = Called(call, name, bool(boot), file, object_, call['words file'], out)
        found[object_].left, found[object_].twice = call['why'], twice
    return [m for m in found.values() if os.path.exists(m.files('')[0][0][0])]
