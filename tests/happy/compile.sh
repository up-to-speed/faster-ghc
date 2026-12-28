#!/bin/bash
# compile.sh HAPPY GHC: compiles generated parsers with GHC and runs them. Most are happy's own tests, which end with an
# error if a parser does something else than it should.
happy=$1 ghc=$2
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
good=0 all=0

# try NAME WANTED COMMAND: runs the command in a new directory, and then the program t that it makes. With WANTED, that
# is what the program should print.
try() {
    all=$((all + 1)); d=$tmp/$all; mkdir "$d"
    if (cd "$d" && eval "$3" && ./t > out 2>&1 < /dev/null) > "$d/log" 2>&1 && { [ -z "$2" ] || [ "$(cat "$d/out")" = "$2" ]; }
    then good=$((good + 1)); else echo "$1: the parser doesn't work"; head -5 "$d/log" "$d/out"; fi
}

compile="'$ghc' -v0 -O0 -package array -package mtl"
while read -r version test options; do
    try "happy $version $options $test" "" "'$happy' --happy-version=$version $options '$here/grammars/tests/$test' -o Main.hs && $compile Main.hs -o t"
done <<'END'
1.20.1.1 Test.ly
1.20.1.1 monad001.y -a
1.20.1.1 AttrGrammar001.y -ag
1.20.1.1 TestPrecedence.ly -agc --strict
2.0.2 Partial.ly -g
2.0.2 typeclass_monad_lexer.y -gcd
2.1.7 Test.ly -g
2.1.7 monaderror-explist.y -gc --strict
2.1.7 AttrGrammar002.y -gcd
END

# All trees of an ambiguous expression. The GLR parsers of the later versions need a GHC before 9.0.
main='import Expr
import Data.Map (toList)
main = case doParse (map (: []) (lexer "1+2*4-3")) of
    ParseOK root forest -> print (decode (\i -> head [x | (j, x) <- toList forest, i == j]) root :: [Int])
    _ -> print "no parse"'
try "happy 1.20.1.1 -lk ExprEval.y" "[3,3,6,6,9]" "'$happy' --happy-version=1.20.1.1 -lk '$here/grammars/examples/ExprEval.y' -o Expr.hs && \
    echo '$main' > Main.hs && $compile -cpp -fglasgow-exts -w -package containers Main.hs -o t"

echo "happy: $good of $all generated parsers work"
[ $good = $all ]
