#!/bin/bash
# Loads an object file into a process whose low addresses are taken, with and without `helper/Near.c`. Without it GHC's runtime puts the object's parts more than
# 4 GB from each other and ends the process; if it ever stops doing that, Near.c isn't needed any longer. Only for macOS. Needs `ghc` and `cc`.
[ "$(uname)" = Darwin ] || { echo "ok      (nothing to test here: only macOS scatters an object's parts)"; exit 0; }
cd "$(dirname "$0")/near" || exit 1
out=$(mktemp -d) || exit 1; trap 'rm -rf "$out"' EXIT
export MACOSX_DEPLOYMENT_TARGET=11.3   # as GHC's own programs, or the linker warns
for source in parts.c fill.c ../../../helper/Near.c; do cc -Wall -c $source -o "$out/$(basename $source .c).o" || exit 1; done
ghc -v0 -dynamic -threaded -package-env - -package ghci -outputdir "$out" Load.hs "$out/fill.o" "$out/Near.o" -o "$out/load" || exit 1
failed=0
report() { if [ "$2" = "$3" ]; then echo "ok      $1"; else echo "FAILED  $1: $2"; failed=1; fi; }
said=$("$out/load" near "$out/parts.o" 2>&1); report "with Near.c an object works though the low addresses are taken" "$? $said" "0 [41,42,43]"
said=$("$out/load" scattered "$out/parts.o" 2>&1); code=$?
report "without it the runtime ends the process" "$code $(grep -o 'out of range' <<< "$said" | head -1)" "66 out of range"
exit $failed
