#!/usr/bin/env python3
"""gen_flags.py GHC_SOURCE OUT: writes src/exact/flags/table.blood, GHC's general flags, from GHC.Driver.{Flags, DynFlags, Session}.

A general flag is a number: its place in GHC's `GeneralFlag`, which is what interface files hash."""
import re, sys


def read(source, name): return open('%s/compiler/GHC/Driver/%s.hs' % (source, name)).read()


def without_comments(text):
    text = re.sub(r'\{-.*?-\}', '', text, flags=re.S)
    return re.sub(r'--[^\n]*', '', text)


def body(text, name):
    """The definition of `name`: what follows it in the first column, up to the next line that begins there with a letter."""
    at = re.search(r'\n%s\b(?!\s*::)' % re.escape(name), text).end()
    end = re.compile(r'\n[a-zA-Z]').search(text, at)
    return text[at:end.start() if end else len(text)]


def main():
    source, out = sys.argv[1:]
    flags, dyn, session = [without_comments(read(source, x)) for x in ('Flags', 'DynFlags', 'Session')]
    enum = re.findall(r'\bOpt_\w+', body(flags, 'data GeneralFlag'))
    place = {x: i for i, x in enumerate(enum)}

    def group(text, name): return [place[x] for x in re.findall(r'\bOpt_\w+', body(text, name)) if x in place]

    levels = [(set(int(n) for n in a.split(',')), place[f]) for a, f in re.findall(r'\(\[([\d,]+)\],\s*(Opt_\w+)', body(dyn, 'optLevelFlags'))]
    zero = [f for l, f in levels if 0 in l]
    # On macOS for arm64, `default_PIC` is `Opt_PIC`.
    default = [place[x] for x in re.findall(r'\bOpt_\w+', body(dyn, 'defaultFlags'))]
    default += zero + [place['Opt_PIC']] + group(dyn, 'validHoleFitDefaults')

    def named(table):
        found = {}
        for name, flag in re.findall(r"[fF]lag\w*Spec'?\s+\"([^\"]+)\"\s+(Opt_\w+)", body(session, table)): found.setdefault(name, place[flag])
        return found

    names = named('fFlagsDeps')
    names.update(named('fHoleFlags'))
    d_names = named('dFlagsDeps')

    def implied(table): return [(place[a], b == 'turnOn', place[c]) for a, b, c in re.findall(r'\((Opt_\w+),\s*(turn\w+),\s*(Opt_\w+)\)', body(session, table))]

    on = implied('impliedGFlags') + implied('validHoleFitsImpliedGFlags')
    off = implied('impliedOffGFlags')

    def constant(x): return re.sub(r'(?<=[a-z0-9])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])', '_', x[4:]).upper().replace('__', '_')

    lines = ['//! Written by tools/gen_flags.py from the source of GHC 9.8.4. Don\'t edit.', 'namespace fhc.exact.flags', '',
             '// The places of flags in GHC\'s `GeneralFlag`']
    lines += ['pub const %s: u32 = %d' % (constant(x), i) for x, i in place.items()]
    lines += ['', 'pub const FLAG_COUNT: u32 = %d' % len(enum)]

    def numbers(doc, name, l):
        lines.extend(['', '/// ' + doc, 'pub const %s: [u32; %d] = [' % (name, len(l))])
        for i in range(0, len(l), 24): lines.append('    ' + ', '.join(map(str, l[i:i + 24])) + ',')
        lines.append(']')

    numbers('`defaultFlags`, on macOS for arm64', 'DEFAULT_FLAGS', sorted(set(default)))
    numbers('`optLevelFlags` that `-O0` turns off', 'OFF_AT_ZERO', sorted(f for l, f in levels if 0 not in l))
    numbers('`optLevelFlags` that `-O0` turns on', 'ON_AT_ZERO', sorted(zero))
    numbers('`optLevelFlags` that only `-O2` turns on', 'ON_AT_TWO', sorted(f for l, f in levels if l == {2}))
    numbers('`optimisationFlags`', 'OPTIMISATION_FLAGS', sorted(group(flags, 'optimisationFlags')))
    numbers('`codeGenFlags`', 'CODE_GEN_FLAGS', sorted(group(flags, 'codeGenFlags')))

    def pairs(doc, name, l):
        lines.extend(['', '/// ' + doc, 'pub const %s: [(u32, bool, u32); %d] = [' % (name, len(l))])
        lines.extend('    (%d, %s, %d),' % (a, str(b).lower(), c) for a, b, c in l)
        lines.append(']')

    pairs('`impliedGFlags`: turning the first on turns the last on or off', 'IMPLIED_ON', on)
    pairs('`impliedOffGFlags`: turning the first off turns the last on or off', 'IMPLIED_OFF', off)

    def table(doc, name, l):
        lines.extend(['', '/// ' + doc, 'pub fn %s(name: str) -> Option<u32> {' % name, '    match name {'])
        lines.extend('        "%s" => .Some(%s)' % (k, constant(enum[l[k]])) for k in sorted(l))
        lines.extend(['        _ => .None', '    }', '}'])

    table('`fFlags`: what `-f<name>` turns on and `-fno-<name>` off', 'f_flag', names)
    table('`dFlags`: what `-d<name>` turns on and `-dno-<name>` off', 'd_flag', d_names)

    # Warnings: numbers of their own, their places in `WarningFlag`.
    warn_enum = re.findall(r'\bOpt_\w+', body(flags, 'data WarningFlag'))
    warn_place = {x: i for i, x in enumerate(warn_enum)}

    def warn_group(name): return [warn_place[x] for x in re.findall(r'\bOpt_\w+', body(flags, name))]

    names_of = {}
    for flag, first, more in re.findall(r'(Opt_\w+)\s*->\s*"([^"]+)"\s*:\|\s*\[([^\]]*)\]', body(flags, 'warnFlagNames')):
        for name in [first] + re.findall(r'"([^"]+)"', more): names_of[name] = warn_place[flag]
    assert set(names_of.values()) == set(warn_place.values())
    lines += ['', '// The places of warnings in GHC\'s `WarningFlag`']
    lines += ['pub const %s: u32 = %d' % (constant(x), i) for x, i in warn_place.items()]
    lines += ['', 'pub const WARNING_COUNT: u32 = %d' % len(warn_enum)]
    standard = warn_group('standardWarnings')
    extra = standard + warn_group('minusWOpts')
    numbers('`standardWarnings`', 'STANDARD_WARNINGS', sorted(standard))
    numbers('`minusWOpts`', 'EXTRA_WARNINGS', sorted(extra))
    numbers('`minusWallOpts`', 'ALL_WARNINGS', sorted(extra + warn_group('minusWallOpts')))
    numbers('`minusWcompatOpts`', 'COMPAT_WARNINGS', sorted(warn_group('minusWcompatOpts')))
    numbers('`unusedBindsFlags`', 'UNUSED_BINDS_WARNINGS', sorted(warn_group('unusedBindsFlags')))
    lines += ['', '/// `warnFlagNames`: what `-W<name>` turns on and `-Wno-<name>` off', 'pub fn warning(name: str) -> Option<u32> {', '    match name {']
    lines += ['        "%s" => .Some(%s)' % (k, constant(warn_enum[names_of[k]])) for k in sorted(names_of)]
    lines += ['        _ => .None', '    }', '}']
    open(out, 'w').write('\n'.join(lines) + '\n')


main()
