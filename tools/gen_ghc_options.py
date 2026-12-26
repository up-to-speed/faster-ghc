#!/usr/bin/env python3
"""gen_ghc_options.py GHC_SOURCE OUT: writes src/ghc/table.blood, the options of GHC's command line, from GHC.Driver.Session.

Each option has a name and a kind, which says where its value stands (`OptKind` in GHC.Driver.CmdLine)."""
import re, sys

KINDS = {
    'NoArg': 'None', 'noArg': 'None', 'noArgM': 'None', 'setDumpFlag': 'None', 'HasArg': 'Has', 'hasArg': 'Has', 'SepArg': 'Next', 'sepArg': 'Next', 'Prefix': 'Joined',
    'OptPrefix': 'MaybeJoined', 'IntSuffix': 'Int', 'intSuffix': 'Int', 'intSuffixM': 'Int', 'OptIntSuffix': 'MaybeInt', 'optIntSuffixM': 'MaybeInt',
    'Word64Suffix': 'Int', 'word64Suffix': 'Int', 'FloatSuffix': 'Float', 'floatSuffix': 'Float', 'AnySuffix': 'Whole',
}


def without_comments(text):
    text = re.sub(r'\{-.*?-\}', '', text, flags=re.S)
    return re.sub(r'(?m)(^|\s)--[ |^-][^\n]*', '', text)


def body(text, name):
    at = re.search(r'\n%s\b(?!\s*::)' % re.escape(name), text).end()
    end = re.compile(r'\n[a-zA-Z]').search(text, at)
    return text[at:end.start() if end else len(text)]


def main():
    source, out = sys.argv[1:]
    text = without_comments(open(source + '/compiler/GHC/Driver/Session.hs').read())
    options = {}

    def add(name, kind, old):
        # GHC takes the first of those with the same name.
        options.setdefault((name, kind == 'None'), (kind, old))

    for table in ('package_flags_deps', 'dynamic_flags_deps'):
        parts = re.split(r'(?=\bmake_(?:ord|dep)_flag\b|\(Deprecated,)', body(text, table))
        for part in parts:
            m = re.match(r'(make_ord_flag|make_dep_flag|\(Deprecated,)\s*def\w*Flag\s+"([^"]+)"', part)
            if not m: continue
            kind = re.search(r'\b(%s)\b' % '|'.join(KINDS), part[m.end():])
            assert kind, part
            add(m[2], KINDS[kind[1]], m[1] != 'make_ord_flag')

    def specs(table): return [(m[2], m[1].startswith('dep')) for m in re.finditer(r'\b(\w*[fF]lag\w*Spec\w*\'?)\s+"([^"]+)"', body(text, table))]

    for table, on, off in (('negatableFlagsDeps', '', 'no-'), ('dFlagsDeps', 'd', 'dno-'), ('fFlagsDeps', 'f', 'fno-'), ('fHoleFlags', 'f', 'fno-'), ('fLangFlagsDeps', 'f', 'fno-'),
                           ('xFlagsDeps', 'X', 'XNo'), ('languageFlagsDeps', 'X', None)):
        found = specs(table)
        assert found, table
        for name, old in found:
            add(on + name, 'None', old)
            if off is not None: add(off + name, 'None', old)
    for mode in ('Unsafe', 'Trustworthy', 'Safe'): add('X' + mode, 'None', False)
    for name in ('W', 'Werror', 'Wwarn', 'w'): add(name, 'None', False)
    add('Wnot', 'None', True)
    for name in ('W', 'Wno-', 'Werror=', 'Wwarn=', 'Wno-error='): add(name, 'Joined', False)
    for name in ('fwarn-', 'fno-warn-'): add(name, 'Joined', False)
    rows = sorted((name, 0 if plain else 1, kind, old) for (name, plain), (kind, old) in options.items())
    lines = ["//! Written by tools/gen_ghc_options.py from the source of GHC 9.8.4. Don't edit.", 'namespace fhc.ghc', '',
             '/// Name, kind, and whether GHC warns that the option is old. In the order of the names; of two with the same name the one without a value comes first.',
             'const OPTIONS: [(str, Kind, bool); %d] = [' % len(rows)]
    lines += ['    ("%s", .%s, %s),' % (name, kind, str(old).lower()) for name, _, kind, old in rows]
    lines.append(']')
    open(out, 'w').write('\n'.join(lines) + '\n')
    print(len(rows), 'options')


main()
