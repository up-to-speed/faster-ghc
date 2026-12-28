#!/bin/bash
# Compares what our Core passes make of a program with what GHC makes of it: the simple optimiser after desugaring (`dsraw` to `ds`), the
# simplifier (`ds` to `simpl`) and tidying (`simpl` to `tidy`). All names must have GHC's unique numbers.
#
# run.sh                       the stored examples: `Corners.hs` and `Rewrite.hs`, those of tests/cmm, tests/stgcmm and tests/tostg, and `Loop.hs`,
#                              which must end as it does in GHC; then the 25 passes of `-O2` on `Passes.hs`, each on what ours before it made
# run.sh --store               makes those again
# run.sh --literals PRIMOPS    calls every primitive operation with literals; PRIMOPS is compiler/GHC/Builtin/primops.txt.pp of GHC's source
# run.sh --programs FILE..     single programs, such as those of GHC's test suite; `@LIST` reads their names from a file
# run.sh --ghc PACKAGE..       all modules of packages of the corpus, such as async-2.2.6
# run.sh --passes FILE..       the passes of `-O2` on single programs that need no other modules but GHC's
set -e
cd "$(dirname "$0")/../.."
command -v blood > /dev/null || . tools/env.sh
ulimit -s 65520
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
sh tests/build-tool.sh fhc.exact.core.simpltool.main "$tmp/simpl" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
[ $# = 0 ] || tools/oracle/stages/build.sh
stages=dsraw,ds,simpl,tidy
# passes MODULE [OPTIONS]: compares the dumps of the passes of a module in $tmp/passes
passes() {
    m=$1; shift
    [ -f out/hi/index.txt ] || bash tests/hi/setup.sh > "$tmp/log" 2>&1 || { cat "$tmp/log"; return 1; }
    echo "$tmp/passes/$m.hi" > "$tmp/homes"
    "$tmp/simpl" --join out/hi/builtin.things out/hi/index.txt "$tmp/homes" "$@" "$tmp/passes/$m".p*
}
# dump_passes FILE: makes them
dump_passes() { m=$(basename "$1" .hs); mkdir -p "$tmp/passes"; out/stages --stage passes --dump "$tmp/passes" -outputdir "$tmp/passes" -O2 -v0 -w -o "$tmp/passes/$m.o" -ohi "$tmp/passes/$m.hi" -c "$1"; }

case "$1" in
--literals)
    python3 -I tests/simpl/literals.py "$2" > "$tmp/Literals.hs"
    # The assembler refuses some of the constants that GHC makes. The dumps are there by then.
    (cd "$tmp" && "$OLDPWD/out/stages" --stage $stages --dump dump -O0 -v0 -w -outputdir o -c Literals.hs) > "$tmp/log" 2>&1 || true
    "$tmp/simpl" --uniques "$tmp"/dump/*; exit ;;
--programs) shift; python3 -I tests/simpl/suite.py "$tmp/simpl" out/stages "$@"; exit ;;
--ghc) shift; python3 -I tools/oracle/stages/export.py --stage $stages "$@" -- "$tmp/simpl" --uniques; exit ;;
--passes) shift; for f in "$@"; do dump_passes "$f"; passes "$(basename "$f" .hs)" --in-turn; done; exit ;;
--store)
    mkdir "$tmp/src"
    cp tests/simpl/{Corners,Rewrite,Loop}.hs tests/cmm/Forms.hs tests/stgcmm/Rare.hs tests/tostg/Sums.hs "$tmp/src"
    # GHC gives up on `Loop.hs`: there is nothing after `ds`.
    for m in Corners Rewrite Forms Rare Sums Loop; do
        (cd "$tmp/src" && "$OLDPWD/out/stages" --stage $stages --dump ../dump -outputdir ../o -O0 -v0 -w -c $m.hs) > "$tmp/log" 2>&1 || [ $m = Loop ] || { cat "$tmp/log"; exit 1; }
    done
    rm -f tests/simpl/*.gz
    for f in "$tmp"/dump/*; do gzip -9 -n < "$f" > "tests/simpl/$(basename "$f").gz"; done
    dump_passes tests/simpl/Passes.hs
    # Without the name of whoever makes it
    (cd "$tmp/passes" && COPYFILE_DISABLE=1 tar cf - --format ustar --uid 0 --gid 0 --uname '' --gname '' Passes.hi Passes.p*) | xz -9e > tests/simpl/passes.tar.xz ;;
*)
    mkdir "$tmp/dump"
    for f in tests/simpl/*.gz; do gunzip < "$f" > "$tmp/dump/$(basename "$f" .gz)"; done
    mkdir "$tmp/passes"; tar xf tests/simpl/passes.tar.xz -C "$tmp/passes" ;;
esac
sed '1s/ds/simpl/' "$tmp/dump/Loop.ds" > "$tmp/dump/Loop.simpl"
"$tmp/simpl" --from ds "$tmp"/dump/Loop.* | grep -q 'Simplifier ticks exhausted' || { echo 'Loop: the simplifier did not give up as GHC does'; exit 1; }
rm "$tmp"/dump/Loop.simpl
"$tmp/simpl" --uniques "$tmp"/dump/*
passes Passes --in-turn
