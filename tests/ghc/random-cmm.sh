#!/bin/bash
# Compiles files of random Cmm with our ghc and with GHC 9.8.4, half of them with -O2, and compares the objects.
#
# random-cmm.sh [N [SEED]]    N files (50), the first with this seed (1)
#
# GHC=PROGRAM     the real GHC 9.8.4 (its `bin/ghc`); without it the first `ghc` in the search path
# OURS=PROGRAM    our ghc; without it out/ghc, which run.sh builds
#
# About one file in a hundred is too much for GHC: it writes instructions that don't exist. Ours must hand over the same files.
cd "$(dirname "$0")/../.."
export real=${GHC:-$(command -v ghc)} ours=${OURS:-$PWD/out/ghc} random=$PWD/tests/ncg/random_cmm.py
tmp=$(mktemp -d) || exit 1; export tmp; trap 'rm -rf "$tmp"' EXIT
one() {
    mkdir "$tmp/$1"; cd "$tmp/$1"; level=-O$(($1 % 2 * 2))
    python3 -I "$random" "$1" 5 > r.cmm
    "$real" $level -c r.cmm -o real.o > real.txt 2>&1; theirs=$?
    FHC_GHC=$real FHC_GHC_ONLY=1 FHC_CACHE=$tmp/cache "$ours" $level -c r.cmm -o ours.o > ours.txt 2>&1; mine=$?
    if [ $theirs != 0 ] && [ $mine != 0 ]; then echo "$1 refused"
    elif cmp -s real.o ours.o; then echo "$1 same"
    else echo "$1 at $level: DIFFERENT (exit $theirs and $mine) $(head -c 200 ours.txt)"; fi
}
export -f one
first=${2:-1}
seq "$first" $((first + ${1:-50} - 1)) | xargs -P 8 -I{} bash -c 'one {}' > "$tmp/all"
echo "$(grep -c same "$tmp/all") objects are GHC's, $(grep -c refused "$tmp/all") files are too much for both, $(grep -c DIFFERENT "$tmp/all") differ"
grep DIFFERENT "$tmp/all" | head -20
! grep -q DIFFERENT "$tmp/all"
