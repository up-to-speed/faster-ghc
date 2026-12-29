#!/bin/sh
# c_files.sh OURS GHC: what GHC calls its temporary file with the C code of a module depends on the temporary files before it. The C compiler puts that name into its warnings
# and, on Linux, into the object file. Compares both compilers' warnings and object files in 24 cases, and prints how many are the same.
ours=$1; ghc=$2; here=$(mktemp -d) || exit 1; trap 'rm -rf "$here"' EXIT
# GHC counts on where the folder that it wants is there already: left by another GHC that had its process number and was ended.
mkdir "$here/tmp"; export TMPDIR="$here/tmp"
# Without the numbers of processes, and without what GHC says now and then where Rosetta translates it
plain() { sed -e '/: Ticker: poll failed: Interrupted system call: Interrupted system call$/d' -e 's|ghc[0-9]*_[0-9]*/|ghcN_0/|'; }
one() {
    mkdir -p "$here/$1"; cd "$here/$1" || exit 1
    f=A.hs; cpp=
    case $1 in *cpp) cpp='{-# LANGUAGE CPP #-}' ;; esac
    text=$(printf '%s\n' "$cpp" '{-# LANGUAGE CApiFFI #-}' 'module A where' 'foreign import capi "math.h sin" csin :: Double -> Double' 'x = csin 1')
    case $1 in lhs*) f=A.lhs; printf '%s\n' "$text" | sed 's/^/> /' > $f ;; *) printf '%s\n' "$text" > $f ;; esac
    n=0
    for options in "" "-package base" "-hide-all-packages -package base" "-package base -fno-version-macros" "-dynamic-too" "-dynamic-too -package base"; do
        n=$((n + 1)); mkdir $n.ghc $n.ours
        # shellcheck disable=SC2086
        "$ghc" -c -O0 $options -optc-Wmissing-prototypes $f -o $n.ghc/A.o -ohi $n.ghc/A.hi 2>&1 | plain > $n.ghc/words
        # shellcheck disable=SC2086
        FHC_GHC=$ghc FHC_GHC_ONLY=1 "$ours" -c -O0 $options -optc-Wmissing-prototypes $f -o $n.ours/A.o -ohi $n.ours/A.hi 2>&1 | plain > $n.ours/words
        if grep -q 'ghc_[0-9]*\.c' $n.ghc/words && diff -r $n.ghc $n.ours > diff; then echo same; else echo "different: $f $1 $options"; head -6 diff; fi
    done > ../$1.said
}
for v in plain cpp lhs lhscpp; do one $v & done; wait
cat "$here"/*.said | grep -v '^same$'
same=$(cat "$here"/*.said | grep -c '^same$')
echo "names of temporary C files: $same of 24 are GHC's"
[ "$same" = 24 ]
