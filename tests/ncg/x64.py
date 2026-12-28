#!/usr/bin/env python3
"""Compares the x86-64 code generator's assembler text with GHC's.

    x64.py PROGRAM [--elf] [--show N] DUMP=REFERENCE.s..

PROGRAM is `src/exact/ncg/x64/tool`. Both texts are cut at their section directives; a piece is `same` when every line
is, `renamed` when only the names of local labels differ, else `different`. The first N different pieces are shown.
"""
import difflib, os, re, struct, subprocess, sys, tempfile

LOCAL = re.compile(r'(?<![\w$.])(?:\.L|L)[0-9A-Za-z_]+')
SECTION = re.compile(r'\s*\.(text|data|section|const|const_data|bss|literal\w*|cstring)\b')
DROPPED = re.compile(r'\s*\.(ident|subsections_via_symbols|file)\b|\s*\.section \.note\.GNU-stack|\s*#|\s*$')


def bits(line):
    """`.double 1.5` as the number that the assembler writes, for both sides."""
    m = re.match(r'\s*\.(double|float)\s+(.*)$', line)
    if not m:
        return line
    x = float(m.group(2))
    if m.group(1) == 'double':
        return '\t.quad\t%d' % struct.unpack('<Q', struct.pack('<d', x))[0]
    return '\t.long\t%d' % struct.unpack('<I', struct.pack('<f', x))[0]


def pieces(text):
    out = []
    for line in text.split('\n'):
        if DROPPED.match(line):
            continue
        if SECTION.match(line) or not out:
            out.append([])
        out[-1].append(bits(line.rstrip()))
    return out


def renamed(piece):
    names = {}
    return [LOCAL.sub(lambda m: names.setdefault(m.group(0), 'L%d' % len(names)), line) for line in piece]


def main():
    args = sys.argv[1:]
    options, show = [], 3
    program = os.path.abspath(args.pop(0))
    while args and args[0].startswith('--'):
        a = args.pop(0)
        if a == '--show':
            show = int(args.pop(0))
        else:
            options.append(a)
    total = [0, 0, 0]
    bad = 0
    with tempfile.TemporaryDirectory() as folder:
        for i, pair in enumerate(args):
            dump, reference = pair.split('=')
            mine = os.path.join(folder, '%d.s' % i)
            r = subprocess.run([program, *options, dump, mine], capture_output=True, text=True)
            for line in r.stderr.split('\n')[:4]:
                if line:
                    print(line[:300])
            if not os.path.exists(mine):
                bad += 1
                print('nothing %s' % dump)
                continue
            a = pieces(open(reference, encoding='utf-8', errors='surrogateescape').read())
            b = pieces(open(mine, encoding='utf-8', errors='surrogateescape').read())
            count = [0, 0, 0]
            for x, y in zip(a, b):
                kind = 0 if x == y else 1 if renamed(x) == renamed(y) else 2
                count[kind] += 1
                if kind == 2 and show > 0:
                    show -= 1
                    lines = list(difflib.unified_diff(renamed(x), renamed(y), 'ghc', 'ours', n=4, lineterm=''))
                    print('--- %s, piece %s' % (os.path.basename(dump), next((l for l in x if l.endswith(':')), '?')[:80]))
                    print('\n'.join(l[:110] for l in lines[2:42]))
            count[2] += abs(len(a) - len(b))
            total = [p + q for p, q in zip(total, count)]
            if count[1] + count[2]:
                bad += 1
            print('%s: %d same, %d renamed, %d different' % (os.path.basename(dump), *count))
    print('%d files, %d not the same; pieces: %d same, %d renamed, %d different' % (len(args), bad, *total))
    return 1 if bad else 0


sys.exit(main())
