#!/usr/bin/env python3
"""Compares the object files of the x86-64 code generator with those that a real assembler makes from its text.

    x64_objects.py PROGRAM CC [--elf] [--static] [--show N] [--jobs N] --random FROM TO
    x64_objects.py PROGRAM CC [--elf] [--dynamic] [--show N] [--jobs N] DUMP..

PROGRAM is `src/exact/ncg/x64/tool`. CC is clang (its option `-arch x86_64` is added), or with `--elf` a GCC for x86-64 Linux. With `--random` the code is random: one file for each seed.
Prints a line for each file that isn't the same in every byte, and where the first N of them differ.
"""
import concurrent.futures, difflib, os, shutil, subprocess, sys, tempfile


def run(*words):
    return subprocess.run(words, capture_output=True, text=True, errors='replace')


def views(file, elf):
    """What to look at when two object files differ, the most telling thing first"""
    if elf:
        tools = [['objdump', '-dr', '--no-show-raw-insn'], ['objdump', '-s'], ['readelf', '-rsSW']]
    else:
        tools = [['otool', '-tV'], ['otool', '-s', '__TEXT', '__text'], ['otool', '-rv'], ['nm', '-apm'], ['otool', '-l'], ['otool', '-s', '__TEXT', '__const'], ['otool', '-s', '__DATA', '__data']]
    for t in tools:
        yield ' '.join(t), [l for l in run(*t, file).stdout.split('\n') if file not in l]


def explain(ours, theirs, elf):
    for (name, a), (_, b) in zip(views(theirs, elf), views(ours, elf)):
        if a != b:
            lines = list(difflib.unified_diff(a, b, 'assembler', 'ours', n=2, lineterm=''))
            return ['    ' + name] + ['    ' + l[:130].replace('\t', ' ') for l in lines[2:16]]
    return ['    only in what these tools do not show: `cmp -l %s %s`' % (ours, theirs)]


def main():
    args = sys.argv[1:]
    program, cc = os.path.abspath(args.pop(0)), args.pop(0)
    options, show, jobs, seeds = [], 3, 4, None
    while args and args[0].startswith('--'):
        a = args.pop(0)
        if a == '--show':
            show = int(args.pop(0))
        elif a == '--jobs':
            jobs = int(args.pop(0))
        elif a == '--random':
            seeds = (int(args.pop(0)), int(args.pop(0)))
        else:
            options.append(a)
    elf = '--elf' in options
    folder = tempfile.mkdtemp()
    if seeds:
        r = run(program, *options, '--random', str(seeds[0]), str(seeds[1]), folder)
        names = [str(s) for s in range(seeds[0], seeds[1] + 1)]
    else:
        names = []
        for i, d in enumerate(args):
            names.append('%d-%s' % (i, os.path.basename(d)))
            os.symlink(os.path.abspath(d), os.path.join(folder, names[-1]))
        r = run(program, *options, '--objects', *[os.path.join(folder, n) for n in names])
    for line in r.stderr.split('\n')[:8]:
        if line:
            print(line[:300])

    def check(name):
        base = os.path.join(folder, name)
        if not os.path.exists(base + '.s') or not os.path.exists(base + '.o'):
            return name, 'nothing', ''
        more = [] if elf else ['-arch', 'x86_64', '-mmacosx-version-min=11.3']
        r = run(cc, *more, '-c', base + '.s', '-o', base + '.ref')
        if r.returncode != 0:
            return name, 'the assembler refuses the text', '\n'.join('    ' + l[:150] for l in r.stderr.split('\n')[:8])
        a, b = open(base + '.o', 'rb').read(), open(base + '.ref', 'rb').read()
        return name, '' if a == b else 'different', ''

    good = 0
    with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
        for name, wrong, why in pool.map(check, names):
            if not wrong:
                good += 1
                continue
            if show > 0:
                show -= 1
                print('%s: %s' % (name, wrong))
                if why:
                    print(why)
                if wrong == 'different':
                    print('\n'.join(explain(os.path.join(folder, name + '.o'), os.path.join(folder, name + '.ref'), elf)))
            elif len(names) - good < 40:
                print('%s: %s' % (name, wrong))
    print('%d files, %d the same in every byte' % (len(names), good))
    if good == len(names):
        shutil.rmtree(folder)
    else:
        print('kept in %s' % folder)
    return 0 if good == len(names) else 1


sys.exit(main())
