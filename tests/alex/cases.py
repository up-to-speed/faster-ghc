"""What the alex suite runs: whole specifications, broken ones, command lines and random specifications."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.dirname(HERE)]
from generators import Rng
from random_specs import random_spec

NAME = 'alex'
DATA_VARIABLES = ['alex_datadir']
VERSIONS = ('3.2.7 3.2.7.1 3.2.7.2 3.2.7.3 3.2.7.4 3.3.0.0 3.4.0.0 3.4.0.1 3.5.0.0 3.5.1.0 3.5.2.0 3.5.3.0 3.5.4.0 3.5.4.2').split()
RANDOM = 150
SLOW = {19, 38, 44, 67, 75, 82, 92, 97, 98, 103, 110, 122, 124, 140, 145}     # random cases that take the originals too long


def normal(result):
    """After an error, the original's info file holds as many blocks of 8 KB as were full. The port leaves it empty."""
    status, out, err, files = result
    if status != 0: files = {name: b'' if name.endswith('.info') else data for name, data in files.items()}
    return status, out, err, files


def spec(rules, head=b''): return head + b'\nt :-\n' + rules + b'\n'


OK = b'{\nmodule Lexer where\n}\n$d = 0-9\n:-\n$d+ { \\s -> read s }\n\' \' ;\n{\nmain = print 1\n}\n'
WRAPPED = b'{ module L where }\n%wrapper "basic"\n:-\na { id }\n'

ODD = {
    'empty': b'', 'no rules': b'{ x }\n:-\n', 'no name': b':-\na ;', 'name': b"foo_Bar'1 :- a ;", 'no :-': b'{ x }\n', 'garbage': b'%%%',
    'tabs': b'\t\t:-\n\ta\t%', 'crlf': OK.replace(b'\n', b'\r\n'), 'byte order mark': b'\xef\xbb\xbf' + OK, 'nul': spec(b'a\0b { x }'),
    ':- in a comment': b'foo -- x :- y :- z\n:- a ;',
    'matches nothing': spec(b'a* { x }\n<foo> (b|c?)+ { y }\n"" { z } () { w }'),
    'number too large': spec(b'\\1114112 { x }'), 'number wraps around': spec(b'\\18446744073709551615 { x }'),
    'number too large, unused': spec(b'a { x }', b'$m = \\1114112'), 'number too large in a range': spec(b'[a-\\1114112] { x }'),
    'number too large before': spec(b'\\1114112 ^ a { x }'), 'number too large after': spec(b'a / \\1114112 { x }'),
    'number too large, empty set': spec(b'[\\0-\\x110000] { x } [] { y }'),
    'empty set': spec(b'[] { x }'), 'empty set, second rule': spec(b'a { x } [] ;'), 'empty set in a sequence': spec(b'a [] b ;'), 'empty set repeated': spec(b'[]* ;'),
    'unknown wrapper': spec(b'a { x }', b'%wrapper "nope"'), 'two wrappers': spec(b'a { x }', b'%wrapper "basic"\n%wrapper "posn"'),
    'two encodings': spec(b'a { x }', b'%encoding "latin1"\n%encoding "utf8"'), 'encoding': spec(b'a { x }', b'%encoding "utf-8"'),
    'encoding twice': spec(b'a { x }', b'%encoding "Latin1"\n%encoding "ISO-8859-1"'), 'unknown encoding': spec(b'a { x }', '%encoding "föö\x07"'.encode()),
    'token without wrapper': spec(b'a { x }', b'%token "T"'), 'two tokens': spec(b'a { x }', b'%wrapper "basic" %token "T" %token "U"'),
    'action type': spec(b'a { x } b ;', b'%action "Foo -> Bar"'), 'two action types': spec(b'a { x }', b'%action "Foo" %action "Foo"'),
    'action type and wrapper': spec(b'a { x }', b'%wrapper "gscan" %action "Foo"'), 'class alone': spec(b'a { x }', b'%typeclass "Read s"'),
    'class and wrapper': spec(b'a { x }', b'%wrapper "monad" %typeclass "Read s"'), 'class and action type': spec(b'a { x }', b'%typeclass "Read s" %action "s"'),
    'two classes': spec(b'a { x }', b'%typeclass "Read s" %typeclass "s"'), 'class and token': spec(b'a { x }', b'%typeclass "Read s" %token "s"'),
    'everything': spec(b'a { x }', b'%wrapper "posn" %typeclass "Read s" %token "s" %action "q"'),
    'bad byte in code': b'{ x \xff }\n:-\na ;', 'bad byte after an error': spec(b'a { x }\n# ') + b'\xc3', 'bad byte after a bad word': b'%nope\n\xff',
    'surrogate': spec(b'a { \xed\xa0\x80 }'), 'cut off character': b'-- \xe2\x82\n:-\na ;', 'bad byte at the end': spec(b'a ;') + b'\xf8', 'bad byte': b'\xff',
    'bad byte in a string': spec(b'a "b\xff" ;'), 'bad byte after the footer': spec(b'a ;\n') + b'{ foo }\xfe',
    'open action': spec(b'a { x '), 'open string in an action': spec(b'a { "x }\n}'), 'open header': b'{ foo', 'open string': spec(b'a "b'),
    'unknown set': spec(b'$nope { x }'), 'unknown expression': spec(b'@nope { x }'), 'macro of itself': b'@a = @a\n:-\n@a ;',
    'macro twice': b'$a = [a-z]\n$a = [0-9]\n:-\n$a ;', 'macro after |': b'@a = b | c\n@a = d\n:-\n@a ;',
    'start codes': spec(b'<0> a { x }\n<foo,bar> b { y }\n<Baz> { c { z } d ; }\n<0,foo,Foo> e / f ;\n'), 'start code without rules': spec(b'a ; <foo> { }'),
    'open start codes': spec(b'<foo a ;'), 'no start codes': spec(b'<> a ;'), 'a stray >': spec(b'> { x } a>b ;'),
    'counts': spec(b'a{2} ; b{2,} ; c{2,4} ; d{0} ; e{4,2} ;'), 'large counts': spec(b'a{12} ; b{12,} ; c{10,12} ;'), 'counts with spaces': spec(b'a{ 2 , 3 } ;'),
    'count of a letter': spec(b'a{x} ;'), 'count without a start': spec(b'a{,3} ;'), 'open count': spec(b'a{3 ;'), 'escaped count': spec(b'a{\\97} ;'),
    'contexts': spec(b'a / b ; [a-z] ^ b { x } \\n ^ c $ { y } d $ { z } e / { foo bar } ; ^ f ; f / {baz} { q }'),
    'unicode': spec('[α-ω]+ { x } "日本" ; 😀 { y } [^\\x80-\\x7ff] { z } ~[a-z\\n] ;'.encode()),
}

COMMANDS = [[], ['-?'], ['--help'], ['-V'], ['--version'], ['--ver'], ['--verb'], ['-v'], ['--verbose'], ['--numeric-version'], ['--num'], ['-x'], ['--nope'],
    ['-gx', 'ok.x'], ['--l', 'ok.x'], ['--in', 'ok.x'], ['-V', '-?'], ['-?', '--nope'], ['ok.x', 'wrap.x'], ['nofile.x'], ['ok.y'], ['ok'], ['x'], ['.x'], ['-o'],
    ['ok.x', '-o'], ['-o', 'a', '-o', 'b', 'ok.x'], ['-ia', '-ib', 'ok.x'], ['-i', '-i', 'ok.x'], ['-i', 'a', 'ok.x'], ['-s', 'x', 'ok.x'], ['-s', '4', '-s4', 'ok.x'],
    ['-s', '-4', 'ok.x'], ['-s', ' 4', 'ok.x'], ['-s', '4 ', 'ok.x'], ['-s', '(4)', 'ok.x'], ['-s', '0x10', 'ok.x'], ['-s', '0b11', 'ok.x'], ['-s', '0o17', 'ok.x'],
    ['-s', '1e2', 'ok.x'], ['-s', '1_0', 'ok.x'], ['-s', '99999999999999999999', 'ok.x'], ['-s', '', 'ok.x'], ['-s', '- 4', 'ok.x'], ['-s', '(-4)', 'ok.x'],
    ['-s', '-(4)', 'ok.x'], ['-s', '4.0', 'ok.x'], ['--', 'ok.x'], ['--', '-g', 'ok.x'], ['-g', '--', 'ok.x'], ['--ghc=1', 'ok.x'], ['--outfile', 'ok.x'],
    ['--outfile=', 'ok.x'], ['--info=', 'ok.x'], ['--tab-size=3', 'ok.x'], ['--template=t', 'ok.x'], ['-t', 'none', 'wrap.x'], ['-t', 'none', 'ok.x'],
    ['-t', 'a', '-t', 't', 'wrap.x'], ['-o', 'no/dir/x.hs', 'ok.x'], ['-ino/x.i', 'ok.x'], ['-iok.hs', 'ok.x'], ['-o', 'ok.x', 'ok.x'],
    ['-i', '-o', 'a', '-o', 'b', 'ok.x'], ['-i', '-s', 'z', 'ok.x'], ['--=', 'ok.x'], ['--=x', 'ok.x'], ['-', 'ok.x'], ['-'], ['-g-', 'ok.x'], ['-é', 'ok.x'],
    ['--é', 'ok.x'], ['-g', '-g', '-l', '-l', '-d', '-d', 'ok.x'], ['', 'ok.x'], [''], ['--gh', 'ok.x'], ['--d', 'ok.x'], ['--t', 'ok.x'], ['--out=q.hs', 'ok.x'],
    ['-i', 'ok.x', '-?'], ['ok.x', '-V'], ['ok.x', 'b.x', '-x'], ['-t'], ['-s'], ['--tab-size'], ['-gdl', 'ok.x'], ['-gdlo', 'z.hs', 'ok.x'], ['-goz.hs', 'ok.x'],
    ['-gis.info', 'ok.x'], ['-tt', 'ok.x'], ['-tt', 'wrap.x'], ['-tb', 'wrap.x']]
COMMAND_FILES = {'ok.x': OK, 'wrap.x': WRAPPED, 'ok.y': OK, 't/AlexTemplate.hs': b'template\n', 't/AlexWrappers.hs': 'wräppers\n'.encode(),
    'b/AlexTemplate.hs': b'bad \xff\n', 'b/AlexWrappers.hs': b''}


def random_case(rng):
    data = random_spec(rng)
    options = rng.pick([], ['-g'], ['-g'], ['--latin1'], ['-g', '--latin1'], ['-d'], ['-g', '-d'])
    return options + (['-i'] if rng.random() < 0.8 else []) + ['R.x'], {'R.x': data}


def cases():
    """Lists (label, arguments, files)."""
    found = []
    for folder in ['tests', 'examples', 'ghc']:
        for name in sorted(os.listdir(os.path.join(HERE, 'specs', folder))):
            with open(os.path.join(HERE, 'specs', folder, name), 'rb') as f: data = f.read()
            for options in [['-g', '--latin1']] if folder == 'ghc' else [[], ['-g', '-i'], ['--latin1', '-d']]:
                found.append((' '.join([folder + '/' + name] + options), options + [name], {name: data}))
    for label, data in ODD.items(): found.append((label, ['-i', 'odd.x'], {'odd.x': data}))
    for args in COMMANDS: found.append(('command ' + repr(args), args, COMMAND_FILES))
    for seed in range(RANDOM):
        if seed not in SLOW: found.append((f'random {seed}',) + random_case(Rng(seed)))
    return found
