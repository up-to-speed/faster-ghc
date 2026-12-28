#!/bin/bash
# Compares the Core program that our desugarer makes of a typechecked module (`tc` to `dsraw`) with the one GHC makes. Names are compared without
# their unique numbers.
#
# run.sh                 the stored examples: the programs here and those of tests/simpl, tests/cmm, tests/stgcmm and tests/tostg
# run.sh --store         makes those again
# run.sh --programs FILE..   single programs; `@LIST` reads their names from a file
# run.sh --ghc PACKAGE..     all modules of packages of the corpus, such as async-2.2.6
set -e
cd "$(dirname "$0")/../.."
command -v blood > /dev/null || . tools/env.sh
ulimit -s 65520
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
sh tests/build-tool.sh fhc.exact.core.dstool.main "$tmp/ds" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
[ $# = 0 ] || tools/oracle/stages/build.sh

case "$1" in
--programs) shift; python3 -I tests/simpl/suite.py --desugar "$tmp/ds" out/stages "$@"; exit ;;
--ghc) shift; python3 -I tools/oracle/stages/export.py --stage tc,dsraw "$@" -- "$tmp/ds"; exit ;;
--store)
    mkdir "$tmp/src"
    cp tests/ds/*.hs tests/simpl/{Corners,Rewrite}.hs tests/cmm/Forms.hs tests/stgcmm/Rare.hs tests/tostg/Sums.hs "$tmp/src"
    for f in "$tmp"/src/*.hs; do
        (cd "$tmp/src" && "$OLDPWD/out/stages" --stage tc,dsraw --dump ../dump -outputdir ../o -O0 -v0 -w -c "$(basename "$f")") > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
    done
    rm -f tests/ds/*.gz
    for f in "$tmp"/dump/*; do gzip -9 -n < "$f" > "tests/ds/$(basename "$f").gz"; done ;;
*)
    mkdir "$tmp/dump"
    for f in tests/ds/*.gz; do gunzip < "$f" > "$tmp/dump/$(basename "$f" .gz)"; done ;;
esac
"$tmp/ds" "$tmp"/dump/*.tc
