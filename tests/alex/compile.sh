#!/bin/bash
# compile.sh ALEX GHC [VERSION..]: compiles generated lexers with GHC and runs them. They are alex's own tests, which
# end with an error if they find other tokens than they should.
alex=$1 ghc=$2; shift 2
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
good=0 all=0
for version in "${@:-3.5.4.2}"; do
    for t in tokens unicode tokens_monad_bytestring; do
        for options in "" "-g"; do
            all=$((all + 1)); d=$tmp/$all; mkdir "$d"; cp "$here/specs/tests/$t.x" "$d"
            if (cd "$d" && "$alex" --alex-version=$version $options $t.x -o Main.hs && "$ghc" -v0 -O0 -package bytestring -package array -package text Main.hs -o t && ./t > out 2>&1 < /dev/null) > "$d/log" 2>&1
            then good=$((good + 1)); else echo "alex $version $options $t.x: the lexer doesn't work"; head -5 "$d/log" "$d/out"; fi
        done
    done
done
echo "alex: $good of $all generated lexers work"
[ $good = $all ]
