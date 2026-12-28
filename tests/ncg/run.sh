#!/bin/bash
# Compares the native code generator's objects with GHC's, byte for byte.
#
# run.sh                  the stored example: the raw Cmm GHC 9.8.4 makes of `Forms.hs`, and its object
# run.sh --ghc [N [SEED]] also compiles `Forms.hs` with GHC, for static and for shared libraries, and N files
#                         of random Cmm (100). GHC fails on about one in a hundred of them: its code generator
#                         writes instructions that don't exist. fhc must refuse the same files.
set -e
cd "$(dirname "$0")/../.."
command -v blood > /dev/null || . tools/env.sh
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
export tmp
sh tests/build-tool.sh fhc.exact.ncg.tool.main "$tmp/ncg" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
mkdir -p "$tmp"/{stored,ghc,static,dynamic}/{dump,o}
gunzip -c tests/ncg/Forms.rawcmm.gz > "$tmp/stored/dump/Forms.rawcmm"
cp tests/ncg/Forms.object "$tmp/stored/o/Forms.o"
"$tmp/ncg" --compare "$tmp"/stored/dump/*.rawcmm
[ "$1" = --ghc ] || exit 0

tools/oracle/stages/build.sh > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
export stages=$PWD/out/stages random=$PWD/tests/ncg/random_cmm.py
cp tests/ncg/Forms.hs "$tmp/ghc"
(cd "$tmp/ghc" && "$stages" --stage rawcmm --dump dump -O0 -v0 -w -dynamic-too -dynosuf dyn_o -c Forms.hs -outputdir o)
"$tmp/ncg" --compare "$tmp"/ghc/dump/*.rawcmm

one() {
    kind=static; flag=; [ $(($1 % 2)) = 0 ] && { kind=dynamic; flag=-dynamic; }
    python3 -I "$random" "$1" 5 > "$tmp/r$1.cmm"
    # What GHC can't assemble goes away again: `refused` is the right answer there.
    "$stages" --stage rawcmm --dump "$tmp/$kind/dump" -O0 $flag -c "$tmp/r$1.cmm" -o "$tmp/$kind/o/r$1.o" > "$tmp/r$1.log" 2>&1 ||
        { grep -q "Assembler" "$tmp/r$1.log" || cat "$tmp/r$1.log"; mv "$tmp/$kind/dump/r$1.rawcmm" "$tmp/bad$1.rawcmm"; }
}
export -f one
from=${3:-1}
seq "$from" $((from + ${2:-100} - 1)) | xargs -P 6 -I{} bash -c 'one {}'
"$tmp/ncg" --compare "$tmp"/static/dump/*.rawcmm
"$tmp/ncg" --dynamic --compare "$tmp"/dynamic/dump/*.rawcmm
for f in "$tmp"/bad*.rawcmm; do
    [ -e "$f" ] || continue
    if "$tmp/ncg" "$f" "$tmp/x.o" 2> /dev/null; then echo "$f: GHC fails, fhc doesn't"; exit 1; fi
done
