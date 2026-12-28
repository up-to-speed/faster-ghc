#!/usr/bin/env python3
"""page.py: writes docs/flags.md from what the last full run of run.py found (out/flags/results.json), from used.txt (how many packages use an option) and from reasons.txt."""
import collections, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))

# What an option is about: the first pattern that fits the whole name
KINDS = [
    ('Language extensions', r'-X.*|-f(no-)?(th|fi|ffi|arrows|implicit-prelude|bang-patterns|monomorphism-restriction|extended-default-rules|implicit-params|scoped-type-variables|allow-.*-instances|glasgow-exts|package-trust)|-fno-safe-.*'),
    ('Warnings', r'-W.*|-w|-f(no-)?warn-.*'),
    ('How messages look', r'-f(no-)?(print-|diagnostics-|show-|sort-|abstract-|unclutter-|reverse-errors|error-spans|helpful-errors|building-cabal-package|max-(errors|relevant|valid|refinement|uncovered|pmcheck)|refinement-level|enable-th-splice-warnings|defer-diagnostics|keep-going|hide-source-paths).*|-dppr-(cols|user-length)'),
    ('Files that come out', r'-(o|ohi|dyno|dynohi|odir|hidir|hiedir|stubdir|dumpdir|outputdir|tmpdir|osuf|hisuf|hiesuf|hcsuf|dynosuf|dynhisuf|hpcdir)|-(no-)?keep-.*|-f(no-)?write-.*|-fno-code|-(no-)?haddock|-haddock-opts|-dynamic-too|-dth-dec-file|-fvalidate-ide-info|-fno-validate-ide-info'),
    ('Packages', r'-(no-|hide-|ignore-|clear-|global-|user-|plugin-|dis)?(package|trust|user-package|global-package|all-packages|all-plugin-packages).*|-(syslib|this-.*|hidden-module|reexported-module|working-dir|instantiated-with|distrust.*)'),
    ('The preprocessor and other programs', r'-(pgm|opt).*|-(D|U|I|F|cpp|#include|ghcversion-file)|-m(sse|avx|bmi|fma).*|-f(no-)?version-macros'),
    ('Linking', r'-(main-is|with-rtsopts|(no-)?rtsopts.*|threaded|debug|single-threaded|eventlog|static|dynamic|rdynamic|pie|no-pie|split-.*|copy-libs-when-linking|no-link|staticlib|shared|relative-dynlib-paths|no-auto-link-packages|no-hs-main|dynload|dylib-install-name|framework.*|l|L)|-f(no-)?(use-rpaths|whole-archive-hs-libs|link-rts|keep-cafs|compact-unwind|shared-implib|gen-manifest|embed-manifest|split-sections)'),
    ('Profiling, coverage and debugging', r'-(prof|ticky.*|g\d?|(no-)?auto.*|(no-)?caf-all)|-f(no-)?(prof-.*|hpc|info-table-map.*|distinct-constructor-tables|ignore-hpc-changes)|-dipe-stats'),
    ('What goes on inside GHC', r'-d.*|-Rghc-timing|-fdump-with-ways|-fno-dump-with-ways'),
    ('Several modules', r'-(j|jsem|n|v\d?|recomp|no-recomp|i|dep-suffix|dep-makefile|include-pkg-deps|include-cpp-deps|exclude-module|unit|H)|-f(no-)?(force-recomp|ignore-optim-changes)'),
    ('GHCi, plugins and other code generators', r'-f(no-)?(ghci-.*|history-size|break-.*|byte-code.*|object-code|prefer-byte-code|unoptimized-core.*|plugin.*|clear-plugins|external-interpreter|llvm.*|via-[cC]|asm)|-ffrontend-opt|-ddisable-js-minifier'),
    ('Modes', r'--.*|-[cSCEMVe?]'),
    ('Code and optimization', r'.*'),
]
STATES = ['same', 'nothing', 'partly', 'left', 'refused', 'different']
SAID = {'same': 'fhc', 'nothing': 'fhc', 'partly': 'fhc or GHC', 'left': 'GHC', 'refused': 'an error of GHC\'s', 'different': '**different**', '': ''}


def kind_of(option): return next(k for k, p in KINDS if re.fullmatch(p, option))


def load():
    """What was found about each option: {option: [case]}"""
    found = collections.OrderedDict()
    for case in json.load(open(ROOT + '/out/flags/results.json')).values(): found.setdefault(case['name'], []).append(case)
    order = {o: i for i, o in enumerate(open(ROOT + '/out/flags/options').read().split())}
    missing = [o for o in order if o not in found]
    if missing: sys.exit('run tests/flags/run.py first: nothing is known about %d options, such as %s' % (len(missing), missing[0]))
    return {o: found[o] for o in order}


def state(cases):
    """What fhc does with an option, in one word"""
    kinds = {c['what'] for c in cases}
    if 'different' in kinds: return 'different'
    if kinds == {'same'}: return 'same' if any(c['effect'] for c in cases) else 'nothing'
    if kinds == {'refused'}: return 'refused'
    return 'partly' if 'same' in kinds else 'left'


def reasons():
    """reasons.txt: under `== TITLE` lines of `OPTIONS: REASON`. OPTIONS are patterns for whole names, with a comma between them."""
    found, title = [], ''
    for line in open(HERE + '/reasons.txt'):
        line = line.rstrip('\n')
        if line.startswith('== '): title = line[3:]
        elif line.startswith('-') and not line.startswith('-- '):
            names, _, why = line.partition(': ')
            found += [(title, n, why) for n in names.split(', ')]
    return found


def used():
    """How many packages have an option in a .cabal file or in a module: {option: count}"""
    found = {}
    for line in open(HERE + '/used.txt'):
        if line.startswith('#'): found[''] = int(line.split()[1]); continue
        library, whole, pragma, option = line.split(None, 3)
        found[option.strip()] = max(int(whole), int(pragma))
    return found


def code(l): return ', '.join('`%s`' % x for x in l)


# ---- Tables ----

def table(head, rows):
    return ['| ' + ' | '.join(head) + ' |', '|' + '---|' * len(head)] + ['| ' + ' | '.join(str(x) for x in r) + ' |' for r in rows] + ['']


def folded(names):
    """The names of options, `-fthis` and `-fno-this` as `-f(no-)this`"""
    there, out = set(names), []
    for n in names:
        if n not in there: continue
        there.discard(n)
        for on, off in (('-f', '-fno-'), ('-d', '-dno-'), ('-X', '-XNo'), ('-', '-no-')):
            other = off + n[len(on):] if n.startswith(on) and not n.startswith(off) else on + n[len(off):] if n.startswith(off) else ''
            if other in there:
                there.discard(other)
                n = '%s(%s)%s' % (on, off[len(on):], (n[len(off):] if n.startswith(off) else n[len(on):]))
                break
        out.append(n)
    return out


WORDS_FOR = {'words': 'messages', 'exit code': 'whether it is an error', '.o': 'code', '.hi': 'interface', '.dyn_o': 'dynamic code', '.dyn_hi': 'dynamic interface', '.hie': '`.hie` file', '.h': 'C header', 'M': 'program', 'a.out': 'program', '.a': 'library', '.dylib': 'library'}


def changes(cases):
    """What an option changes for GHC, over all cases on the command line"""
    said = []
    for c in cases:
        for e in c['effect']:
            gone, new = e.startswith('no '), e.startswith('a new ')
            what = e[3:] if gone else e[6:] if new else e
            word = WORDS_FOR.get(what, 'files' if what.startswith('.') else '`%s`' % what)
            if (gone or new) and 'exit code' in c['effect']: continue
            word = 'no ' + word if gone else 'one more ' + word if new and word != 'files' else 'more files' if new else word
            if word not in said: said.append(word)
    return ', '.join(said)


# The forms in which each warning has options
FORMS = ['-W%s', '-Wno-%s', '-Werror=%s', '-Wwarn=%s', '-Wno-error=%s', '-fwarn-%s', '-fno-warn-%s']


def warnings_of(options):
    """Those options that are about one warning: {name: [option]}"""
    there, found = set(options), {}
    for o in options:
        name = o[len('-Wno-error='):] if o.startswith('-Wno-error=') else ''
        if name: found[name] = [f % name for f in FORMS if f % name in there]
    return found


INTRO = """# GHC's options: what fhc does with them

GHC 9.8.4 has {all} options; `ghc --show-options` lists them. They come from the command line, from `ghc-options` in a `.cabal` file, and from `OPTIONS_GHC` pragmas. fhc does one of two
things with each:

- **It follows the option itself** ({ours} options). The object files, interface files, messages and exit codes are those of GHC, byte for byte. {nothing} of them change nothing in what
  `ghc` writes, and each has a reason below.
- **It lets GHC compile the module** ({ghcs} options). The result is GHC's again, only later. {partly} more need GHC only together with others, such as `-dsuppress-all`, which matters
  for dumps alone.

{refused} options are an error on their own, and GHC says so itself.{different} No option is ignored silently: for each one there is a small module on which it matters, and both compilers get it, on
the command line and in a pragma. `FHC_GHC_WHY=1` prints the reason whenever our `ghc` command ([ghc.md](ghc.md)) leaves something to GHC, and `fhc build -v2` does the same.
"""

HOW = """## How the options are tested

    tests/flags/run.sh                     # the options that are about neither an extension nor a warning, and every tenth other one: about a minute
    tests/flags/run.py -j 8                # all, with all words of a line in options.txt; answers are remembered until fhc changes
    tests/flags/run.py --part 2/4          # every fourth test
    tests/flags/run.py -fspec-constr '-Wno-error=*'   # these options
    tests/flags/run.py --show -dppr-cols   # the same, with both answers
    tests/flags/run.py --page              # writes this page

`samples.txt` has the modules, `options.txt` says which of them an option needs, with which value and which other options, and `reasons.txt` has the reasons on this page. Extensions and
warnings have a module each (`extensions.txt`, `warnings.txt`). A test compiles the module with GHC twice, with the option and without it, which gives the column "What it changes", and
once with fhc. `used.py` counts the packages of Stackage LTS 23.28 ({packages} of them) that ask for an option, in a `.cabal` file or in a module.
"""


def main():
    found, why, uses = load(), reasons(), used()
    lines = {o: [c for c in l if not c['pragma']] for o, l in found.items()}
    pragmas = {o: [c for c in l if c['pragma']] for o, l in found.items()}
    states, in_pragma = {o: state(l) for o, l in lines.items()}, {o: state(l) if l else '' for o, l in pragmas.items()}

    def reason(title, option):
        for t, pattern, text in why:
            if t == title and re.fullmatch(pattern, option): return text
        return ''
    # What GHC does because of the option itself, and not because of another one that the test needs
    unknown = [o for o in found if states[o] == 'nothing' and not reason('Nothing', o)] + [o for o in found if states[o] in ('left', 'partly') and not reason('GHC', o)]
    if unknown: print('reasons.txt has no reason for %d options: %s' % (len(unknown), ' '.join(unknown)), file=sys.stderr)
    total = collections.Counter(states.values())
    n = lambda k: '{:,}'.format(k)
    out = [INTRO.format(all=n(len(found)), ours=n(total['same'] + total['nothing']), nothing=n(total['nothing']), ghcs=n(total['left']), partly=n(total['partly']), refused=n(total['refused']),
        different=' With %d the result is still another one than GHC\'s.' % total['different'] if total['different'] else ''), '<!-- written by tests/flags/page.py -->']

    # Numbers
    rows = []
    for kind, _ in KINDS:
        k = collections.Counter(states[o] for o in found if kind_of(o) == kind)
        rows.append([kind, n(sum(k.values()))] + [n(k[s]) if k[s] else '' for s in STATES if s != 'different' or total[s]])
    rows.append(['**All**', n(len(found))] + [n(total[s]) if total[s] else '' for s in STATES if s != 'different' or total[s]])
    out += table(['Options', 'All', 'fhc does the same', 'They change nothing', 'fhc or GHC', 'GHC', 'An error'] + (['Different'] if total['different'] else []), rows)

    # What packages use
    rows = []
    for option, k in sorted(uses.items(), key=lambda x: -x[1]):
        if not option or k < 4: continue
        name = next((option[:i] for i in range(len(option), 0, -1) if option[:i] in found), None)
        if name and (states[name] not in ('same', 'nothing') or len(rows) < 12): rows.append([n(k), '`%s`' % option, SAID[states[name]], reason('GHC', name) if states[name] not in ('same', 'nothing') else ''])
    out += ['## What packages use', '', 'The most common options, and all others that GHC has to follow and at least four packages of Stackage use:', ''] + table(['Packages', 'Option', 'Who follows it', 'Why GHC'], rows)

    # What GHC does, and what changes nothing
    for title, wanted, head, text in (('GHC', ('left', 'partly'), 'What GHC does', ''), ('Nothing', ('nothing',), 'What changes nothing', 'Neither the files nor the messages of `ghc` look different with them:')):
        groups = collections.OrderedDict((text, []) for t, _, text in why if t == title)
        for o in found:
            if states[o] in wanted: groups.setdefault(reason(title, o), []).append(o)
        out += ['## ' + head, ''] + ([text, ''] if text else []) + table(['Why', 'Options'], [[w, code(folded(l))] for w, l in groups.items() if l])

    # Everything
    out += ['## All options', '', 'Who follows an option on the command line, and who in a pragma. Many are errors in a pragma, such as those about packages.', '']
    for kind, _ in KINDS:
        rows, there = collections.OrderedDict(), [o for o in found if kind_of(o) == kind]
        whole = warnings_of(there) if kind == 'Warnings' else {}
        cells = lambda o: (changes(lines[o]) or 'nothing', SAID[states[o]], SAID[in_pragma[o]])
        # Warnings whose forms all fare the same share a line.
        done = set()
        for name, l in whole.items():
            if len({cells(o)[1:] for o in l}) == 1 and len(l) == len(FORMS): done.update(l)
        for o in there:
            if o not in done: rows.setdefault(cells(o), []).append(o)
        out += ['### ' + kind, '']
        if done:
            alike = collections.OrderedDict()
            for name, l in whole.items():
                if l[0] in done: alike.setdefault(cells(l[0])[1:], []).append(name)
            out += ['Each of these has seven options: %s.' % code(f % 'x' for f in FORMS), ''] + table(['Warnings', 'Who', 'In a module'], [[code(l), *k] for k, l in alike.items()]) + ['The others:', '']
        out += table(['Options', 'What they change', 'Who', 'In a module'], [[code(folded(l)), *k] for k, l in rows.items()])
    out.append(HOW.format(packages=n(uses[''])).rstrip())
    open(ROOT + '/docs/flags.md', 'w').write('\n'.join(out) + '\n')
    print('docs/flags.md: %s' % ', '.join('%d %s' % (total[s], s) for s in STATES if total[s]))
    sys.exit(1 if unknown else 0)


if __name__ == '__main__': main()
