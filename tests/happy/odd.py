"""Odd grammar files, by topic: broken ones, and ones that try a rule of happy's."""

HEAD = '{\nmodule M where\nimport X\n}\n'
BASE = '%name parse\n%tokentype { T }\n%token\n a { A $$ }\n b { B }\n c { C \'\\x41\' "\\x41b\\n" }\n'
RULES = 'E : E a b { f $1 $2 } | a { $1 } | {- -} { 0 }\n'
MONAD = '%monad { P } { bindP } { returnP }\n'
LEXER = '%lexer { lexer } { EOF }\n'
AG = '%attributetype { Attrs a }\n%attribute value { a }\n%attribute len { Int }\n'
AGR = 'E : E a E { $$ = f $1 $3; len = $1.len + 1; $3.len = $$.len; where $1.value } | b { value = 1 }\n'
# So long that the original has written a part of its output before it finds a mistake at the end
MANY = 'E : ' + ' | '.join('a ' * (i // 40) + 'b ' * (i % 40) + '{ foo%d $1 }' % i for i in range(1, 200)) + '\n'


def g(directives='', rules=RULES, foot='{\nx = 1\n}\n', head=HEAD, base=BASE): return (head + base + directives + '%%\n' + rules + foot).encode()
def r(rules): return g(rules=rules)


OK = g()
ODD = {
    'whole file': [
        OK, b'', b'\n\n  \n', b'%%', b'%tokentype { T }\n%%\n', b'%%\nE : { 1 }\n', b'{ foo }', b'{ foo }\n%%\nE : { 1 }',
        b'%token a { A }\n%%\nE : a { 1 }\n', b'%tokentype { T }\n%%\nE : { 1 }\n', b'%tokentype { T }\n%token\n%%\nE : { 1 }\n',
        b'\xef\xbb\xbf' + OK, OK.replace(b'\n', b'\r\n'), r('E : a { x\0y }\n'), r('E\t:\ta\t{\tx\t}\f\v\n'), r('E :\u00a0a\u2003{ x }\n'),
        g(MONAD + LEXER, MANY, '{ x = "' + 'y' * 5000 + '" }\n'),
    ],
    'parameters': [
        r('E(x) : x { 1 }\n'),
        r("E : l(a) { $1 } | l2(b, l(c)) { 2 }\nl(x) : x { [$1] } | l(x) x { $2 : $1 }\nl2(x,y) :: { (x, y) } : x y { ($1,$2) }\n"),
        r('E : l(a) { $1 }\nl(x) :: { [x] } : x { [$1] } | l(x) x { $2 : $1 }\n'), r('E : l(F) { $1 }\nF : a { 1 }\nl(x) :: { [x] } : x { [$1] }\n'),
        r('E : l(F) { $1 }\nF :: { Foo } : a { 1 }\nl(x) :: { M x x1 xx } : x { [$1] }\n'), r('E : l(a, b) { $1 }\nl(x) : x { [$1] }\n'),
        r('E : l { $1 }\nl(x) : x { [$1] }\n'), r('E : m(a) { $1 }\nl(x) : x { [$1] }\n'), r('E : l(a) { $1 }\nl(x,y,z) : x { [$1] }\n'),
        r('E : a(b) { $1 }\n'), r('E : l(l(a)) { $1 } | l(b) { 2 }\nl(x) : x { [$1] }\nl(y) : y b { [$1] }\n'),
        r('E : l(a,b) { $1 }\nl(x,x) : x { [$1] }\n'), r('E : l(l) { $1 }\nl(x) : x(a) { [$1] }\n'),
        r('E : l(a) { $1 }\nl(x) : m(x, l(b)) { [$1] }\nm(p, q) : p q { 1 } | %prec a { 2 }\n'),
    ],
    'rules': [
        r('E : a X { 1 } | Y { 2 }\nF : Z { 1 }\n'), r('E : a { 1 }\nF : E { 1 }\nE : b { 2 }\n'),
        r('E : a { 1 }\nE : b { 2 }\nF : E { 1 }\nF : b { 2 }\n'), r('E : a { 1 }\na : b { 2 }\n'), g('%token a { A2 }\n'),
        g('%token d { D } d { E }\n'), r('{- a {- b -} E : a { 1 }\n'), r('-- foo\nE -- bar\n: {- {- x -} y -} a { 1 } -- baz'), b'{- x',
        b'{- x\n{- y\n -}\n', r('E : a - { 1 }'), r('E : a ! { 1 }\n'), r('E : a \u00e9 { 1 }\n'), r('E = a { 1 }\n'), r('_E : a { 1 }\n'),
        r("E : 'x' \"y\" '\\'' { 1 }\n"), g("%token 'x' { X } \"y z\" { Y } '\\'' { Q } '' { QQ }\n", "E : 'x' \"y z\" '\\'' '' { 1 }\n"),
        r('E : a\n'), r('E a { 1 }\n'), r('E : a { 1 } ; | b { 2 };\n'), r('E : a { 1 };\nF : b { 2 };;\n'), r('E : a { 1 } | ;\n'),
        r('E : a { 1 } | | b { 2 }\n'), r('E :: { Foo -- x\n } : a { 1 }\nF :: { x } E : b { 1 }\nG :: { "x" } : E F { 1 }\n'),
        r('E :: { a } : a { 1 }\nF :: { [b] } : b { 1 }\n'), r('E : a { 1 } { 2 }\n'),
        r('E : A c { 1 } | B c { 2 } | C c { 3 } | a c b { 4 }\nA : a { 1 }\nB : a { 2 }\nC : a { 3 }\n'),
        g('%expect 0\n', 'E : A c { 1 } | B c { 2 }\nA : a { 1 }\nB : a { 2 }\n'),
        g('%name q F\n', 'E : a { 1 }\nF : b { 1 }\nG : G a { 2 } | H { 3 }\nH : c { 1 }\n'), r('E : a E { 1 }\n'),
        r('E : F a { 1 } | b { 2 }\nF : F b { 3 }\n'), r('E : F { 1 } | a { 2 }\nF : E { 3 } | { 4 }\n'),
    ],
    'code': [
        r('E : a { $0 } | b { f $0 $1 } | a b { 0 }\n'), r('E : a { $2 }\n | b { $> $1 $3 } | { $> $1 }\n'),
        r('E : a b { $> $1 \\$1 "$1" \'$\' $ $x $$ }\n'), r('E : a { $18446744073709551617 } | b { $9223372036854775808 }\n'),
        r('E : a { "$1 } | b { \'$1 }\n'), r("E : a { f'$1 '$1' \"\\1234\\&5\\SOH\\SO\\&H \\\"$1\" }\n"),
        r('E : a { % foo $1 } | b {%% bar } | c {%^ baz } | a a { %x } | b b { %%y } | c c {%} | a b {%%} | a c {%^}\n'),
        g(MONAD, 'E : a { % foo $1 } | b {%% bar } | c {%^ baz } | a a { %x } | b b { %%y } | c c {%} | a b {%%} | a c {%^}\n'),
        g('%importedidentity\n', 'E : a { % foo $1 } | b {%% bar } | c {%^ baz }\n'), b'{ foo', r('E : a { "x }\n'), r('E : a { {- } }\n'),
        r('E : a \'x { 1 }\n'), r('E : a "x { 1 }\n'),
    ],
    'priorities': [
        r('E : E a E %prec b { 1 } | b { 2 }\n'),
        g('%left a\n%right b\n%nonassoc c X\n', 'E : E a E { 1 } | E b E { 2 } | E c E { 3 } | a E %prec X { 4 } | b { 5 }\n'),
        g('%left a\n%right b\n%nonassoc c X\n%left\n%left a a\n%right X\n', 'E : E a E { 1 } | E b E { 2 } | E c E { 3 } | a E %prec X { 4 } | b { 5 } | E E %shift { 6 }\n'),
        r('E : a %prec { 1 }\n'), r('E : a %prec Y { 1 } | b %prec Z { 2 }\n'), g('%left error E\n', 'E : E error E { 1 } | a { 2 }\n'),
        r('E : A c { 1 } | B c { 2 } | C c { 3 }\nA : a %shift { 1 }\nB : a %shift { 2 }\nC : a %shift { 3 }\n'),
        r('E : A c { 1 } | B c { 2 } | a c { 3 }\nA : a %shift { 1 }\nB : a { 2 }\n'),
        r('E : A c { 1 } | B c { 2 } | C c { 3 }\nA : a { 1 }\nB : a %shift { 2 }\nC : a %shift { 3 }\n'),
        g('%expect 0\n', 'E : E a E { 1 } | b { 2 }\n'), g('%expect 1\n', 'E : E a E { 1 } | b { 2 }\n'),
        g('%expect 1 %expect 2\n', 'E : E a E { 1 } | b { 2 }\n'), g('%expect -1\n'), g('%expect\n'),
        g('%expect 18446744073709551617\n', 'E : E a E { 1 } | b { 2 }\n'), g('%expect 0\n'),
    ],
    'directives': [
        g('%monad { P }\n'), g('%monad { Monad m } { m }\n'), g(MONAD), g('%monad { Monad m } { m } { b } { r }\n'), g(MONAD + MONAD), g('%monad\n'),
        g('%monad { a } { b } { c } { d } { e }\n'), g(LEXER), g(MONAD + LEXER), g(LEXER + LEXER), g('%lexer { x }\n'),
        g('%monad { Monad m } { m }\n' + LEXER, r('E :: { X } : a { 1 }\n').split(b'%%\n')[1].decode()), g('%importedidentity\n'),
        g('%importedidentity %importedidentity\n'), g('%importedidentity\n' + MONAD), g('%tokentype { U }\n'),
        g('%tokentype {}\n', base=BASE.replace('%tokentype { T }\n', '')), g('%name p2 E\n%partial p3 F\n%partial p4\n', RULES + 'F : b { 1 }\n'),
        g('%name p2 X\n'), g('%name p2 E F\n'), g('%name\n'), g('%name p2 a\n'), g('%name parse F\n', RULES + 'F : b { 1 }\n'),
        g('%partial "x y" E\n'), g('%name p2 error\n'), g('%foo bar\n'), g('%\n'), g('%tokentypes { X }\n'), g('%lefty a\n'), g('%name\u00e9 p\n'),
        g('%Left a\n'), g('% left a\n'), b'%', b'%token', g('%prec a\n'), g('%error.expectedx\n'), g('%error.foo { x }\n'), g('%shift\n'),
    ],
    'errors': [
        g('%error { err }\n'), g('%error { err }\n%errorhandlertype explist\n'), g('%error { err }\n%errorhandlertype default\n'),
        g('%error { err }\n%errorhandlertype foo\n'), g('%error { err } %error { err2 }\n'),
        g('%errorhandlertype explist\n%errorhandlertype explist\n'), g('%error { abort } { report }\n', 'E : a catch b { 1 } | b { 2 }\n'),
        g('%error.expected\n%error { err }\n'), g('%error.expected\n%error { abort } { report }\n' + LEXER, 'E : a error { 1 } | catch { 2 }\n'),
        g('%errorhandlertype explist\n%error.expected\n%error { abort } { report }\n' + MONAD), g('%errorhandlertype "explist"\n'),
        g(MONAD + '%error { err }\n'), g(MONAD + LEXER + '%error { err }\n%errorhandlertype explist\n'), g(LEXER + '%error { err }\n'),
        g(MONAD + LEXER + '%error { err }\n%error.expected\n'), g('%error { }\n'), r('E : a catch { 1 } | b { 2 }\n'),
        r('E : a catch { 1 }\ncatch : b { 2 }\n'), g('%error { abort } { report }\n', 'E : a catch { 1 }\ncatch : b { 2 }\n'),
        g('%token catch { X }\n%left catch\n', 'E : a catch { 1 } | E catch E { 2 }\n'), r('E : error { 1 } | a error b { 2 } | E error { 3 }\n'),
        r('error : a { 1 }\n'), g('%token error { X }\n', 'E : a error { 1 }\n'), g(MONAD + LEXER + '%error { x }\n%errorhandlertype foo\n', MANY),
        g(LEXER + LEXER, MANY),
    ],
    'attributes': [
        g(AG, AGR), g(AG + MONAD, AGR), g(AG + LEXER, AGR), g(AG + MONAD + LEXER, AGR), g('%attributetype { Attrs a }\n', AGR),
        g('%attribute value { a }\n%attribute len { Int }\n', AGR), g(AG + AG, AGR), g(AG, 'E : E a E { $4 = 1; $$ = $5 + $0; $0.len = $> }\n'),
        g(AG, 'E : a b { $1.len = 2; $$ = $2.len; $> = 2 } | b { }\n'), g(AG, 'E : a { $$ = $1.len }\n'),
        g(AG, 'E : a { = 1 } | b { foo } | E { $$ = { a; b } }\n'), g(AG, 'E : a { $$ = "a\\x41" \'b\' $1 where }\n'),
        g(AG, 'E : a E { $$ = 1; $$ = 2; $2 = 3; $2 = 4; $> = 5; where a; where b; $2.len = 6 } | b { $$ = 1 }\n'), g(AG, 'E : a {% $$ = 1 }\n'),
        g('%attributetype { A }\n', 'E : a { x = $1 }\n'), g('%attributetype {}\n%attribute x { Int }\n', 'E : a { x = $1 }\n'),
        g(AG, 'E : a E { $$ = $2.len ++ $2.; }\n'), g(AG, 'E : a E { $$ = $2.len $ 1 $x $$x $$.x $>.x }\n'),
    ],
    'header': [
        b'{-# OPTIONS_HAPPY -a -d #-}\n' + OK, b'{-# OPTIONS_HAPPY #-}\n' + OK, b'{-# OPTIONS_GHC -a #-}\n' + OK,
        b'{-# OPTIONS_HAPPY --foo -x #-}\n' + OK, b'{-# OPTIONS_HAPPY -i -o foo.hs -g x y #-}\n' + OK, b'{-# OPTIONS_HAPPY -i', b'{-##-}\n' + OK,
        OK.replace(b'%name', b'{-# x #-} %name'), b'{-# OPTIONS_HAPPY -p -m Foo -V --help #-}' + OK,
        b'{-#OPTIONS_HAPPY\t-gdc\n--info=x.info#-}\n' + OK,
        g(head='{\n-- module Foo where\n{-# OPTIONS -x #-}\nmodule Bar (\n x) where\nimport Y\n}\n'),
        g(head='{\n{-# LANGUAGE Foo #-}\n  {-# OPTIONS_GHC x #-}\n\nmodule Main where }\n'), g(head=''),
        g(head='{module_x module\' xmodule where module(X)where{y}}\n'), g(head='{ module Foo.Bar_\'1/x wherex }\n'), g(head='{ module }\n'),
    ],
    'characters': [
        b'{ x \xff }\n%%\nE : { 1 }\n', OK + b'\xc3', b'%nope\xff\n', r('E : a { x }\n').replace(b'{ x }', b'{ \xed\xa0\x80 }'),
        b'-- \xe2\x82\n' + OK, OK + b'{ foo }\xfe', b'\xff', b'%nope \xff', b'%left\xff', b'%left foo\xff', b'{- foo\xff', b'%expect 1\xff', b':\xff',
        b'{\xff', b"%name 'x\xff", g('%token \'\u00e9\' { \u00c9 }\n', '\u00e9 : \'\u00e9\' { 1 }\n'),
        g('%token \'\u00e9\' { \u00c9 "\u65e5" }\n', 'E : \'\u00e9\' { \u65e5 $1 "\u65e5" }\n', '{ -- \u65e5\n}\n', '{\nmodule \u00c9.B\' (x) where\n}\n'),
        # Letters of scripts without small ones don't start a name, but go on with it.
        r('E : l(F) { $1 }\nF :: { Foo } : a { 1 }\nl(x) :: { \u00aax \u00b5x \u65e5x x\u65e5 \u02b0x \u01c5x \u00dfx x } : x { [$1] }\n'),
        g(AG + '%attribute x\u65e5 { Int }\n', 'E : a { $$.x\u65e5 = 1; $$ = $$.x\u65e5 }\n'), g(AG, 'E : a { $$ = $$.\u65e5 }\n'),
    ],
}

LITERATE = 'This is literate.\n\n> {\n> module L where\n> }\n\n> %tokentype { T }\n>\n> %token a { A }\n> %%\nfoo\n> E : a { 1\n>   }\n'
ODD_LITERATE = [
    LITERATE, LITERATE + '>x\n', LITERATE + '>\tx\n', LITERATE + '>', LITERATE + '> {', LITERATE + 'foo', ' > x\n' + LITERATE, '', '>', '>>',
    LITERATE + '\n>', LITERATE.replace('\n', '\r\n'),
]
