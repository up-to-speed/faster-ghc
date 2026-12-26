#!/bin/bash
# Compares what our Core passes make of a program with what GHC makes of it: the simple optimiser after desugaring (`dsraw` to `ds`), the
# simplifier (`ds` to `simpl`) and tidying (`simpl` to `tidy`). All names must have GHC's unique numbers.
#
# run.sh                       the stored examples: `Corners.hs` and `Rewrite.hs`, those of tests/cmm, tests/stgcmm and tests/tostg, and `Loop.hs`,
#                              which must end as it does in GHC
# run.sh --store               makes those again
# run.sh --literals PRIMOPS    calls every primitive operation with literals; PRIMOPS is compiler/GHC/Builtin/primops.txt.pp of GHC's source
# run.sh --programs FILE..     single programs, such as those of GHC's test suite; `@LIST` reads their names from a file
# run.sh --ghc PACKAGE..       all modules of packages of the corpus, such as async-2.2.6
set -e
cd "$(dirname "$0")/../.."
command -v blood > /dev/null || . tools/env.sh
ulimit -s 65520
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sh tests/build-tool.sh fhc.exact.core.simpltool.main "$tmp/simpl" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
[ $# = 0 ] || tools/oracle/stages/build.sh
stages=dsraw,ds,simpl,tidy

case "$1" in
--literals)
    python3 -I tests/simpl/literals.py "$2" > "$tmp/Literals.hs"
    # The assembler refuses some of the constants that GHC makes. The dumps are there by then.
    (cd "$tmp" && "$OLDPWD/out/stages" --stage $stages --dump dump -O0 -v0 -w -outputdir o -c Literals.hs) > "$tmp/log" 2>&1 || true
    "$tmp/simpl" --uniques "$tmp"/dump/*; exit ;;
--programs) shift; python3 -I tests/simpl/suite.py "$tmp/simpl" out/stages "$@"; exit ;;
--ghc) shift; python3 -I tools/oracle/stages/export.py --stage $stages "$@" -- "$tmp/simpl" --uniques; exit ;;
--store)
    mkdir "$tmp/src"
    cp tests/simpl/{Corners,Rewrite,Loop}.hs tests/cmm/Forms.hs tests/stgcmm/Rare.hs tests/tostg/Sums.hs "$tmp/src"
    # GHC gives up on `Loop.hs`: there is nothing after `ds`.
    for m in Corners Rewrite Forms Rare Sums Loop; do
        (cd "$tmp/src" && "$OLDPWD/out/stages" --stage $stages --dump ../dump -outputdir ../o -O0 -v0 -w -c $m.hs) > "$tmp/log" 2>&1 || [ $m = Loop ] || { cat "$tmp/log"; exit 1; }
    done
    rm -f tests/simpl/*.gz
    for f in "$tmp"/dump/*; do gzip -9 -n < "$f" > "tests/simpl/$(basename "$f").gz"; done ;;
*)
    mkdir "$tmp/dump"
    for f in tests/simpl/*.gz; do gunzip < "$f" > "$tmp/dump/$(basename "$f" .gz)"; done ;;
esac
sed '1s/ds/simpl/' "$tmp/dump/Loop.ds" > "$tmp/dump/Loop.simpl"
"$tmp/simpl" --from ds "$tmp"/dump/Loop.* | grep -q 'Simplifier ticks exhausted' || { echo 'Loop: the simplifier did not give up as GHC does'; exit 1; }
rm "$tmp"/dump/Loop.simpl
"$tmp/simpl" --uniques "$tmp"/dump/*
