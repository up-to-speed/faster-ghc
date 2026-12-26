"""What the happy suite runs: whole grammars, odd files, command lines and random grammars."""
import os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.dirname(HERE)]
from generators import Rng
from odd import MANY, ODD, ODD_LITERATE, OK, g
from random_grammars import random_grammar

NAME = 'happy'
DATA_VARIABLES = ['happy_datadir', 'happy_lib_datadir']
VERSIONS = ['1.20.1.1', '2.0.2', '2.1.7', '2.2']
RANDOM = 250
SLOW = set()        # random cases that take the originals too long
DUMPS = ['--ddump-mangle', '--ddump-lr0', '--ddump-action', '--ddump-goto', '--ddump-lookaheads']


def normal(result):
    """The port doesn't print the call stacks that GHC adds to some errors, or where the original's data are."""
    status, out, err, files = result
    err = re.sub(rb'\nCallStack \(from HasCallStack\):\n(  .*\n?)*', b'\n', err)
    return status, out, re.sub(rb'/[^ :]*/data/', b'/', err), files


COMMANDS = [[], ['-?'], ['--help'], ['-V'], ['-v'], ['--version'], ['--ver'], ['--numeric-version'], ['--num'], ['-x'], ['--nope'], ['-gx', 'ok.y'], ['--g', 'ok.y'],
    ['--in', 'ok.y'], ['-V', '-?'], ['-?', '-V'], ['-V', '--numeric-version'], ['--numeric-version', '-?'], ['-?', '--nope'], ['ok.y', 'big.y'], ['nofile.y'],
    ['nofile.ly'], ['ok.x'], ['ok'], ['y'], ['.y'], ['.ly'], ['ly'], ['-o'], ['ok.y', '-o'], ['-o', 'a', '-o', 'b', 'ok.y'], ['-ia', '-ib', 'ok.y'],
    ['-i', '-i', 'ok.y'], ['-pa', '-pb', 'ok.y'], ['-p', '-p', 'ok.y'], ['-p', '-i', 'ok.y'], ['-i', 'a', 'ok.y'], ['-ma', '-mb', 'ok.y'], ['-m', '', 'ok.y'],
    ['-m', 'éA', '-ag', 'ok.y'], ['-m', 'HAPPY', 'ok.y'], ['-m', 'x y', 'ok.y'], ['-m', 'ßx', 'ok.y'], ['--', 'ok.y'], ['--', '-g', 'ok.y'], ['-g', '--', 'ok.y'],
    ['--ghc=1', 'ok.y'], ['--outfile', 'ok.y'], ['--outfile=', 'ok.y'], ['--info=', 'ok.y'], ['--pretty=', 'ok.y'], ['--magic-name=q', 'ok.y'], ['-d', 'ok.y'],
    ['-ad', 'ok.y'], ['-lad', 'ok.y'], ['-ladg', 'ok.y'], ['-ld', 'ok.y'], ['-c', 'ok.y'], ['-ac', 'ok.y'], ['-lc', 'ok.y'], ['-lcg', 'ok.y'], ['-d', '-?'],
    ['-d'], ['-d', '-x', 'ok.y'], ['-k', 'ok.y'], ['-f', 'ok.y'], ['-c', '-i', 'conflicts.y'], ['-c', 'empty.y'], ['-o', '-', 'ok.y'], ['-o', '-', '-l', 'ok.y'],
    ['-o', 'no/dir/x.hs', 'ok.y'], ['-ino/x.i', 'ok.y'], ['-pno/x.i', 'ok.y'], ['-o', 'no/dir/x.hs', '-lg', 'ok.y'], ['-iok.hs', 'ok.y'], ['-o', 'ok.y', 'ok.y'],
    ['-o', 'a.b.c', '-l', 'ok.y'], ['-o', '.hidden', '-l', 'ok.y'], ['--=', 'ok.y'], ['--=x', 'ok.y'], ['-', 'ok.y'], ['-'], ['-g-', 'ok.y'], ['-é', 'ok.y'],
    ['--é', 'ok.y'], ['-g', '-g', '-a', '-a', 'ok.y'], ['', 'ok.y'], [''], ['--gh', 'ok.y'], ['--d', 'ok.y'], ['--ddump', 'ok.y'], ['--ddump-l', 'ok.y'],
    ['--ddump-m', 'ok.y'], ['--ddump-goto=x', 'ok.y'], ['--t', 'ok.y'], ['--out=q.hs', 'ok.y'], ['-i', 'ok.y', '-?'], ['ok.y', '-V'], ['ok.y', 'b.y', '-x'], ['-t'],
    ['-m'], ['--template'], ['-gacs', 'ok.y'], ['-gaco', 'z.hs', 'ok.y'], ['-goz.hs', 'ok.y'], ['-gis.info', 'ok.y'], ['-gm', 'ok.y'], ['./ok.y'], ['-l', './ok.y'],
    ['./ok.y', '-o', 'x'], ['-li', 'ok.y'], ['ok.y', '--ddump-goto', '--ddump-lr0', '-o', '-'],
    # Other template files: the user's, broken ones, none
    ['--template=t', 'ok.y'], ['-tt', '-g', 'ok.y'], ['-tt', '-agc', 'ok.y'], ['-tt', '-l', 'ok.y'], ['-tt', '-lg', 'ok.y'], ['-tt', '-lgad', 'ok.y'],
    ['-tb', 'ok.y'], ['-tb', '-g', 'ok.y'], ['-tb', '-l', 'ok.y'], ['-tb', '-lg', 'ok.y'], ['-te', '-g', 'ok.y'], ['-te', '-l', 'ok.y'], ['-te', '-lg', 'ok.y'],
    ['-t', 'none', 'ok.y'], ['-t', 'none', 'empty.y'], ['-t', 'none', '-l', 'ok.y'], ['-t', 'none', '-lg', 'ok.y'], ['-t', 'none', '-t', 't', '-g', 'ok.y']]


def templates(folder, parser, base, lib):
    """The files of a template directory for all versions."""
    files = {name: parser for name in ['HappyTemplate.hs', 'HappyTemplate', 'HappyTemplate-ghc', 'HappyTemplate-arrays-coerce', 'HappyTemplate-arrays-ghc']}
    files.update({name: base for name in ['GLR_Base', 'GLR_Base.hs']})
    files.update({name: lib for name in ['GLR_Lib', 'GLR_Lib.hs', 'GLR_Lib-ghc', 'GLR_Lib-ghc-debug']})
    return {folder + '/' + name: data for name, data in files.items()}


COMMAND_FILES = {'ok.y': OK, 'ok.x': OK, 'big.y': g(rules=MANY), 'empty.y': b'', 'conflicts.y': g('%expect 0\n', 'E : E a E { 1 } | b { 2 }\n'),
    **templates('t', 'pärser\n'.encode(), b'base\n\nmore', b'{-\nx\n-}\nmodule X where\nfakeimport DATA\nlib\n  end'),
    **templates('b', b'bad \xff\n', b'base \xff', b'fakeimport DATA\n\xff'), **templates('e', b'', b'', b'no line for the data\n')}


def random_case(rng):
    name, data = random_grammar(rng)
    options = rng.pick([], ['-a'], ['-g'], ['-ag'], ['-agc'], ['-agc'], ['-gc'], ['-c'], ['-ad'], ['-agd'], ['-d'], ['-l'], ['-lg'], ['-lgk'], ['-lf'], ['-lgkfad'])
    if rng.random() < 0.2: options = options + rng.pick(['--strict'], ['-m', 'Foo'], ['-o', 'out.hs'], ['-p'], ['-o', '-'])
    if rng.random() < 0.05: options = options + [rng.choice(DUMPS)]
    return options + (['-i'] if rng.random() < 0.8 else []) + [name], {name: data}


def cases():
    """Lists (label, arguments, files)."""
    found = []
    ways = {'ghc': [['-agc', '--strict'], ['-ad', '-i']]}
    for folder in ['tests', 'examples', 'own', 'ghc']:
        for name in sorted(os.listdir(os.path.join(HERE, 'grammars', folder))):
            with open(os.path.join(HERE, 'grammars', folder, name), 'rb') as f: data = f.read()
            for options in ways.get(folder) or [[], ['-agc', '-i'], ['-ad', '-p', '--strict'], ['-l'], ['-lgkfad', '-i'], ['-g'] + DUMPS]:
                found.append((' '.join([folder + '/' + name] + options), options + [name], {name: data}))
    for topic, files in ODD.items():
        for i, data in enumerate(files):
            for options in [['-i', '-p'], ['-agcd'], ['-lgk']]: found.append((f'{topic} {i} {" ".join(options)}', options + ['odd.y'], {'odd.y': data}))
    for i, text in enumerate(ODD_LITERATE):
        for options in [['-gip'], ['-l']]: found.append((f'literate {i} {options[0]}', options + ['odd.ly'], {'odd.ly': text.encode()}))
    for args in COMMANDS: found.append(('command ' + repr(args), args, COMMAND_FILES))
    for seed in range(RANDOM):
        if seed not in SLOW: found.append((f'random {seed}',) + random_case(Rng(seed)))
    return found
