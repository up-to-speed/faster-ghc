#!/usr/bin/env python3
"""mixed.py PROJECT [OPTION..]: compiles modules of a project that fhc has built once more, each with a few options of GHC that chance picks, and compares all that `ghc -c` and fhc in its
place say and write: exit codes, messages, interfaces and object files. A package needs only a small part of what the compiler can do with its modules. Here they meet options that their
authors never thought of. PROJECT can also be the folder of a package that `snapshot.py run --keep` has left.

  -n N          how many cases (default 40)
  --seed N      for others (default 1)
  --only TEXT   only modules whose name contains this
  --with WORDS  these options instead of those that chance picks
  --passes N    N options of the optimiser for each case, and none of the language or about messages
  -j N          processes at once (default 4)
  --fhc FILE    the compiler (default out/fhc)
  --json FILE   writes what is known about each case to FILE
  --keep DIR    leaves the files in DIR
  --lines N     lines of each difference (default 8)

If a case differs, it is tried again without each of its options, so that only those are named that it takes. The states: `same`, `left` (fhc leaves the module to GHC), `files` (others than
GHC's), `words` (other messages), `accepted` (only GHC refuses it), `refused` (only fhc does), `random` (GHC itself writes other files each time) and `gave up` (GHC did)."""
import collections, difflib, glob, importlib.util, json, os, random, re, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.realpath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
spec = importlib.util.spec_from_file_location('each', HERE + '/each.py')
each = importlib.util.module_from_spec(spec)
spec.loader.exec_module(each)
STATES = ('same', 'left', 'files', 'words', 'accepted', 'refused', 'random', 'gave up')
LEFT = re.compile(r'(?:^|\n)ghc: the real GHC (?:does this|compiles [\w.\']+): (.*)')

# ---- Options ----

# Extensions with which most modules still compile, and all others
EASY = '''ApplicativeDo AllowAmbiguousTypes BangPatterns BinaryLiterals BlockArguments CApiFFI ConstraintKinds DataKinds DeepSubsumption DefaultSignatures DeriveAnyClass DeriveDataTypeable DeriveFunctor
DeriveGeneric DeriveLift DerivingStrategies DerivingVia DisambiguateRecordFields DuplicateRecordFields EmptyCase EmptyDataDeriving ExistentialQuantification ExplicitForAll ExtendedDefaultRules
ExtendedLiterals FlexibleContexts FlexibleInstances FunctionalDependencies GADTs GADTSyntax GeneralizedNewtypeDeriving HexFloatLiterals ImplicitParams ImpredicativeTypes IncoherentInstances
InstanceSigs KindSignatures LambdaCase LexicalNegation LiberalTypeSynonyms LinearTypes MagicHash MonadComprehensions MonoLocalBinds MultiParamTypeClasses MultiWayIf NamedFieldPuns NamedWildCards
NegativeLiterals NoMonoLocalBinds NoMonomorphismRestriction NoPolyKinds NoCUSKs NPlusKPatterns NullaryTypeClasses NumDecimals NumericUnderscores OverlappingInstances OverloadedLabels
PackageImports ParallelListComp PartialTypeSignatures PatternSynonyms PolyKinds PostfixOperators QualifiedDo QuantifiedConstraints RankNTypes RecordWildCards RoleAnnotations
ScopedTypeVariables StandaloneDeriving StandaloneKindSignatures Strict StrictData TemplateHaskellQuotes TransformListComp TupleSections TypeAbstractions TypeApplications TypeData
TypeFamilies TypeFamilyDependencies TypeOperators UnboxedSums UnboxedTuples UndecidableInstances UndecidableSuperClasses UnicodeSyntax UnliftedDatatypes UnliftedFFITypes UnliftedNewtypes
ViewPatterns'''.split()
HARD = '''Arrows CPP Haskell98 Haskell2010 GHC2021 NoBangPatterns NoDatatypeContexts NoDeepSubsumption NoDoAndIfThenElse NoEmptyDataDecls NoExistentialQuantification NoExplicitForAll NoFieldSelectors
NoFlexibleContexts NoFlexibleInstances NoForeignFunctionInterface NoGeneralizedNewtypeDeriving NoImplicitPrelude NoImportQualifiedPost NoInstanceSigs NoKindSignatures NoMultiParamTypeClasses
NoNamedFieldPuns NoPatternGuards NoRankNTypes NoRecordWildCards NoScopedTypeVariables NoStandaloneDeriving NoStarIsType NoTraditionalRecordSyntax NoTupleSections NoTypeApplications
NoTypeOperators OverloadedLists OverloadedRecordDot OverloadedStrings QuasiQuotes RebindableSyntax RecursiveDo Safe StaticPointers TemplateHaskell Trustworthy Unsafe'''.split()
SWITCHES = '''asm-shortcutting block-layout-cfg block-layout-weightless call-arity case-folding case-merge catch-nonexhaustive-cases check-prim-bounds cmm-control-flow cmm-elim-common-blocks
cmm-sink cmm-static-pred core-constant-folding cpr-anal cross-module-specialise cse dicts-cheap dicts-strict dmd-tx-dict-sel do-eta-reduction do-lambda-eta-expansion eager-blackholing
enable-rewrite-rules excess-precision exitification expose-all-unfoldings expose-internal-symbols external-dynamic-refs family-application-cache fast-pap-calls float-in full-laziness
fun-to-thunk ignore-asserts ignore-interface-pragmas inline-generics inline-generics-aggressively irrefutable-tuples late-dmd-anal late-specialise liberate-case local-float-out
local-float-out-top-level loopification num-constant-folding omit-interface-pragmas omit-yields optimal-applicative-do pedantic-bottoms polymorphic-specialisation pre-inlining
solve-constant-dicts spec-constr spec-constr-keen specialise specialise-aggressively specialise-incoherents static-argument-transformation stg-cse stg-lift-lams stg-lift-lams-known strictness
unbox-small-strict-fields unbox-strict-fields worker-wrapper worker-wrapper-cbv'''.split()
NUMBERS = {'binary-blob-threshold': (0, 8, 4000), 'dmd-unbox-width': (0, 1, 3), 'float-lam-args': (0, 1, 4), 'liberate-case-threshold': (0, 100), 'max-inline-alloc-size': (0, 64, 512),
           'max-inline-memcpy-insns': (0, 8, 64), 'max-inline-memset-insns': (0, 8, 64), 'max-simplifier-iterations': (1, 2, 8), 'max-worker-args': (0, 1, 5, 30), 'proc-alignment': (8, 64),
           'simplifier-phases': (0, 1, 3), 'spec-constr-count': (0, 1, 6), 'spec-constr-recursive': (0, 5), 'spec-constr-threshold': (0, 50), 'stg-lift-lams-non-rec-args': (0, 1, 8),
           'stg-lift-lams-rec-args': (0, 1, 8), 'strictness-before': (0, 1, 2), 'unfolding-case-scaling': (1, 5, 100), 'unfolding-case-threshold': (0, 10), 'unfolding-creation-threshold': (0, 20, 3000),
           'unfolding-dict-discount': (0, 100), 'unfolding-fun-discount': (0, 200), 'unfolding-use-threshold': (0, 5, 400)}
# Options about the code that have no opposite, or none with a number
WHOLE = '''-fPIC -fno-PIC -ffloat-all-lams -fno-liberate-case-threshold -fno-opt-coercion -fno-spec-constr-count -fno-spec-constr-threshold -fno-state-hack -fstg-lift-lams-non-rec-args-any
-fstg-lift-lams-rec-args-any'''.split()
# What changes the words of messages
WORDING = '''abstract-refinement-hole-fits defer-diagnostics defer-out-of-scope-variables defer-type-errors defer-typed-holes diagnostics-show-caret enable-th-splice-warnings error-spans helpful-errors
hide-source-paths print-axiom-incomps print-equality-relations print-expanded-synonyms print-explicit-coercions print-explicit-foralls print-explicit-kinds print-explicit-runtime-reps
print-potential-instances print-redundant-promotion-ticks print-typechecker-elaboration print-unicode-syntax reverse-errors show-error-context show-hole-constraints
show-hole-matches-of-hole-fits show-provenance-of-hole-fits show-type-app-of-hole-fits show-type-app-vars-of-hole-fits show-type-of-hole-fits show-valid-hole-fits show-warning-groups
sort-by-size-hole-fits sort-by-subsumption-hole-fits sort-valid-hole-fits'''.split()
LIMITS = '''-fmax-errors=1 -fmax-errors=3 -fmax-pmcheck-models=0 -fmax-pmcheck-models=2 -fmax-pmcheck-models=500 -fmax-refinement-hole-fits=0 -fmax-refinement-hole-fits=2 -fmax-relevant-binds=0
-fmax-relevant-binds=2 -fmax-uncovered-patterns=0 -fmax-uncovered-patterns=1 -fmax-uncovered-patterns=20 -fmax-valid-hole-fits=0 -fmax-valid-hole-fits=1 -fmax-valid-hole-fits=20
-fno-max-relevant-binds -frefinement-level-hole-fits=1 -funclutter-valid-hole-fits -fdiagnostics-color=always -dppr-cols=40 -dppr-cols=200 -dppr-user-length=1 -dppr-user-length=20'''.split()


def warnings():
    """The names of all warnings"""
    if not WARNINGS:
        known = subprocess.run([each.GHC, '--show-options'], capture_output=True, text=True).stdout.split()
        groups = {'all', 'extra', 'default', 'compat', 'everything', 'error', 'warn'}
        WARNINGS.extend(sorted({w[2:] for w in known if re.match(r'-W[a-z][a-z-]*$', w) and not re.match(r'-W(no-|error|warn)', w)} - groups))
    return WARNINGS


WARNINGS = []


def switch(rnd, names): return rnd.choice(('-f', '-f', '-fno-')) + rnd.choice(names)


def number(rnd):
    name = rnd.choice(sorted(NUMBERS))
    return '-f%s=%d' % (name, rnd.choice(NUMBERS[name]))


def chosen(rnd):
    """The options of a case. About two of three cases should compile, so most have only options with which modules do."""
    out = []
    for _ in range(rnd.choice((0, 1, 1, 2, 3))): out.append('-X' + rnd.choice(EASY))
    if rnd.random() < 0.2: out.append('-X' + rnd.choice(HARD))
    level = rnd.choice(('', '', '-O', '-O2'))
    if level: out.append(level)
    for _ in range(rnd.choice((0, 0, 1, 2, 4))): out.append(switch(rnd, SWITCHES))
    if level and rnd.random() < 0.3: out.append(number(rnd))
    if level and rnd.random() < 0.2: out.append(rnd.choice(WHOLE))
    if rnd.random() < 0.2: out.append('-haddock')
    if rnd.random() < 0.15: out.append('-fwrite-ide-info')
    if rnd.random() < 0.6:
        out.append(rnd.choice(('-Weverything', '-Weverything', '-Wall', '-Wextra', '-Wcompat', '-w')))
        for _ in range(rnd.choice((0, 0, 1, 3))): out.append(rnd.choice(('-W', '-Wno-', '-Werror=', '-Wwarn=')) + rnd.choice(warnings()))
        for _ in range(rnd.choice((0, 1, 2))): out.append(switch(rnd, WORDING))
        if rnd.random() < 0.3: out.append(rnd.choice(LIMITS))
        if rnd.random() < 0.1: out.append('-Werror')
    return out or ['-X' + rnd.choice(EASY)]


def of_passes(rnd, count):
    """Options that have the optimiser work in another way, for each case at `-O` or `-O2`"""
    out = [rnd.choice(('-O', '-O2', '-O2'))]
    for _ in range(count):
        kind = rnd.random()
        out.append(rnd.choice(('-f', '-fno-')) + rnd.choice(SWITCHES) if kind < 0.65 else number(rnd) if kind < 0.9 else rnd.choice(WHOLE))
    return out


# ---- Cases ----

def cleaned(path):
    """What `ghc -c` makes of a path before it compiles the file (`normalise`). `ghc --make`, and so the forks, leave `./X.hs` as it is."""
    return re.sub(r'(^|/)(?:\./+)+', r'\1', re.sub('//+', '/', path))


class Case:
    def __init__(self, number, module, options): self.number, self.module, self.options, self.state, self.code, self.lines = number, module, options, '', 0, []

    def ask(self, options, out):
        """What both say and write with these options: for GHC and fhc the exit code, the words and the files, and why fhc leaves the module to GHC."""
        m, answers = self.module, []
        kind, code = m.kinds[0]
        for who in 'ghc', 'fhc':
            place = '%s/%s' % (out, who)
            shutil.rmtree(place, ignore_errors=True)
            os.makedirs(place)
            # Both look for the interface of the module's own hs-boot file beside the interface that they write.
            if not m.boot and os.path.exists(m.iface + '-boot'): shutil.copyfile(m.iface + '-boot', f'{place}/M.{kind}-boot')
        def run(who, objects):
            place = '%s/%s' % (out, who)
            names, words = (f'{place}/M.{kind}', f'{place}/M.{code}'), options + ['-hiedir', place + '/hie'] * ('-fwrite-ide-info' in options)
            if who == 'ghc' and m.forks:
                r = m.forks.compile(cleaned(m.named), place + '/says', [names], '', '', objects, words)
                if r: return r
            command = [each.GHC] if who == 'ghc' else [FHC, '--as-ghc']
            return subprocess.run(['bash', '-c', 'ulimit -s 65520; exec "$@"', '-', *command, '-c', '-v0', '@' + m.words, *words, m.named, *objects, '-o', names[1], '-ohi', names[0]], cwd=m.dir,
                                  env={**os.environ, 'FHC_GHC_ONLY': '1', 'FHC_GHC_WHY': '1', 'TERM': 'dumb'}, capture_output=True, text=True, errors='replace')
        objects = []
        r = run('ghc', objects)
        if r.returncode and m.below and 'find the following symbol' in r.stderr:
            objects = m.below
            r = run('ghc', objects)
        for who, r in ('ghc', r), ('fhc', run('fhc', objects)):
            place, files = '%s/%s' % (out, who), []
            for end in (kind,) if m.boot else (kind, code):
                path = f'{place}/M.{end}'
                files.append(each.read(path) if os.path.exists(path) else None)
            if '-fwrite-ide-info' in options: files.append([each.read(f) for f in glob.glob(place + '/hie/**/*.hie*', recursive=True)])
            left = LEFT.search(r.stderr)
            answers.append((r.returncode, plain(LEFT.sub('', r.stderr), place), files, left[1] if left else ''))
        return answers

    def judge(self, options, out):
        """A state, and lines about it"""
        (code, theirs, files, _), (our_code, ours, our_files, left) = self.ask(options, out)
        self.code = code
        if left: return 'left', [left]
        if code not in (0, 1): return 'gave up', theirs.split('\n')
        if code != our_code: return ('accepted', theirs.split('\n')) if code else ('refused', ours.split('\n') if ours.strip() else ['exit code %d' % our_code])
        if theirs != ours: return 'words', [l for l in list(difflib.unified_diff(theirs.split('\n'), ours.split('\n'), lineterm='', n=0))[2:] if not l.startswith('@@')]
        if code == 0 and files != our_files:
            names = ('interface', 'file for editors') if self.module.boot else ('interface', 'object', 'file for editors')
            lines = [n for n, a, b in zip(names, files, our_files) if a != b]
            if self.ask(options, out + '/twice')[0][2] != files: return 'random', []
            if 'interface' in lines:
                kind = self.module.kinds[0][0]
                lines += [l.strip() for l in each.lines_that_differ(f'{out}/ghc/M.{kind}', f'{out}/fhc/M.{kind}', LINES)]
                if all(re.search(r'interface hash: |^fhc  addDependentFile ".*/dist-newstyle/fhc/', l) for l in lines[1:]) and lines[1:]: return 'same', []
            elif 'object' in lines and each.shape(files[1]) == each.shape(our_files[1]): lines.append('only the numbers in local names')
            return 'files', lines
        return 'same', []

    def look(self, out):
        self.state, self.lines = self.judge(self.options, out)
        if self.state in ('files', 'words', 'accepted', 'refused'):
            needed = list(self.options)
            for o in list(needed):
                fewer = [x for x in needed if x is not o]
                state, lines = self.judge(fewer, out)
                if state == self.state: needed, self.lines = fewer, lines
            self.options = needed
        return self

    def note(self): return {'case': self.number, 'module': self.module.name, 'file': self.module.named, 'options': self.options, 'state': self.state, 'code': self.code, 'lines': self.lines[:60]}


def plain(text, place):
    """Messages without the names of what only one of both made: its folder, and the C preprocessor's file with the macros `MIN_VERSION_x`. GHC's forks give their own name as the program's."""
    text = text.replace(place, 'OUT').replace(os.path.realpath(place), 'OUT')
    text = re.sub(r'\S*/(ghc\d+_\d+/ghc_\d+\.h|cabal_macros\.h):\d+', 'macros.h', text)
    text = re.sub(r'(?m)^forks-[0-9a-f]+: ', 'ghc-9.8.4: ', text)
    return '\n'.join(l.rstrip() for l in text.strip('\n').split('\n'))


FHC, LINES = ROOT + '/out/fhc', 8


def main():
    global FHC, LINES
    o, words = {'n': '40', 'seed': '1', 'only': '', 'with': '', 'j': '4', 'fhc': FHC, 'json': '', 'keep': '', 'lines': '8', 'passes': '0'}, sys.argv[1:]
    places = []
    while words:
        w = words.pop(0)
        if not w.startswith('-'): places.append(os.path.abspath(w))
        elif w.lstrip('-') in o and words: o[w.lstrip('-')] = words.pop(0)
        else: print(__doc__); sys.exit(2)
    if len(places) != 1: print(__doc__); sys.exit(2)
    # Each project gets others, too.
    FHC, LINES, rnd = os.path.abspath(o['fhc']), int(o['lines']), random.Random(o['seed'] + ' ' + os.path.basename(places[0]))
    with tempfile.TemporaryDirectory() as temporary:
        out = os.path.abspath(o['keep']) if o['keep'] else temporary
        os.makedirs(out, exist_ok=True)
        modules = [m for m in each.modules_of(places[0], out) if o['only'] in m.name]
        if not modules: sys.exit('no such modules')
        each.Forks.prepare(temporary)
        # Each module gets a turn before one gets a second.
        order = [m for _ in range(int(o['n']) // len(modules) + 1) for m in rnd.sample(modules, len(modules))][:int(o['n'])]
        passes = int(o['passes'])
        cases = [Case(i, m, o['with'].split() or (of_passes(rnd, passes) if passes else chosen(rnd))) for i, m in enumerate(order)]
        with ThreadPoolExecutor(int(o['j'])) as pool:
            for words in dict.fromkeys(c.module.words for c in cases):
                mine = [c for c in cases if c.module.words == words]
                forks = each.Forks(words, mine[0].module.dir) if each.Forks.program else None
                for c in mine: c.module.forks = forks
                try: list(pool.map(lambda c: c.look('%s/%d' % (out, c.number)), mine))
                finally:
                    if forks: forks.end()
        count = collections.Counter(c.state for c in cases)
        for c in cases:
            if c.state in ('same', 'gave up', 'random'): continue
            print('%s %s: %s' % (c.module.name, ' '.join(c.options), c.state))
            for l in c.lines[:LINES]: print('      ' + l[:300])
        print('%d cases: %s; GHC compiled %d' % (len(cases), ', '.join('%d %s' % (count[s], s) for s in STATES if count[s]), sum(c.code == 0 for c in cases)))
        if o['json']:
            with open(o['json'], 'w') as f: json.dump([c.note() for c in cases], f, indent=1)
    sys.exit(1 if any(count[s] for s in ('files', 'words', 'accepted', 'refused')) else 0)


if __name__ == '__main__': main()
