#!/bin/bash
# Compares STG to Cmm with GHC's, and the object files that come out in the end.
#
# run.sh                 the stored examples: `Rare.hs`, `Forms.hs` of tests/cmm, and GHC's wrappers for its primitive operations
# run.sh --store ARGS    makes those again, except `Forms.hs`; `tools/oracle/stages/ghc_source.py` made ARGS
# run.sh --flags         compiles `Rare.hs` and `Forms.hs` with the flags that change the code
# run.sh --ghc PACKAGE.. compiles packages of the corpus with GHC, such as async-2.2.6, for static and for shared libraries,
#                        and compares all their modules
set -e
cd "$(dirname "$0")/../.."
command -v blood > /dev/null || . tools/env.sh
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
sh tests/build-tool.sh fhc.exact.stgcmm.tool.main "$tmp/stgcmm" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
[ $# = 0 ] || tools/oracle/stages/build.sh
stages=$PWD/out/stages

# compile FILE FLAG..: the dumps of a Haskell file go to $tmp/dump, its object to $tmp/o.
compile() {
    file=$PWD/$1; shift
    mkdir -p "$tmp/src"
    cp "$file" "$tmp/src"
    (cd "$tmp/src" && "$stages" --stage stg,cmm,rawcmm --dump ../dump -outputdir ../o -O0 -v0 -w "$@" -c "$(basename "$file")")
}

if [ "$1" = --store ]; then
    compile tests/stgcmm/Rare.hs
    python3 -I tools/oracle/stages/export.py --args "$2" --out "$tmp/out" --stage stg,cmm,rawcmm ghc-prim-0.11.0
    cp "$tmp"/out/*/dump/GHC.PrimopWrappers.* "$tmp/dump"
    mkdir "$tmp/o/GHC"; cp "$tmp"/out/*/o/GHC/PrimopWrappers.o "$tmp/o/GHC"
    "$tmp/stgcmm" object -v "$tmp"/dump/*.stg
    for f in "$tmp"/dump/*; do gzip -9 -n < "$f" > "tests/stgcmm/$(basename "$f").gz"; done
    gzip -9 -n < "$tmp/o/Rare.o" > tests/stgcmm/Rare.o.gz
    gzip -9 -n < "$tmp/o/GHC/PrimopWrappers.o" > tests/stgcmm/GHC.PrimopWrappers.o.gz
elif [ "$1" = --flags ]; then
    for flag in -O0 -mfma -fcheck-prim-bounds -feager-blackholing -fno-omit-yields -fmax-inline-alloc-size=1024 '-dynamic -fPIC' \
        -fexternal-dynamic-refs -fno-omit-interface-pragmas -floopification -ffast-pap-calls; do
        rm -rf "$tmp"/{dump,o}
        compile tests/stgcmm/Rare.hs $flag
        compile tests/cmm/Forms.hs $flag
        echo "$flag: $("$tmp/stgcmm" object -v "$tmp"/dump/*.stg)"
    done
elif [ "$1" = --ghc ]; then
    shift
    python3 -I tools/oracle/stages/export.py --dynamic --stage stg,cmm,rawcmm "$@" -- "$tmp/stgcmm" object -v
else
    mkdir -p "$tmp"/{dump,o/GHC}
    for f in tests/stgcmm/*cmm.gz tests/stgcmm/*.stg.gz tests/cmm/Forms.*.gz; do gunzip < "$f" > "$tmp/dump/$(basename "$f" .gz)"; done
    gunzip < tests/stgcmm/Rare.o.gz > "$tmp/o/Rare.o"
    gunzip < tests/stgcmm/GHC.PrimopWrappers.o.gz > "$tmp/o/GHC/PrimopWrappers.o"
    # The Cmm, then what the passes make of it, then the objects. GHC links a C part into that of `Forms.hs`.
    "$tmp/stgcmm" run -v "$tmp"/dump/*.stg
    "$tmp/stgcmm" raw -v "$tmp"/dump/Forms.stg
    "$tmp/stgcmm" object -v "$tmp"/dump/{Rare,GHC.PrimopWrappers}.stg
fi
