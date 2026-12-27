#!/bin/bash
# Compares what our `ghc -c` prints about modules that GHC refuses, and its exit code, with GHC's own output, byte for byte.
#
# run.sh [NAME..]            all files NAME.hs next to this script, or only these
# run.sh --accept [NAME..]   asks GHC again and writes what it says to NAME.txt
#
# A file whose first line is `-- flags: ..` is compiled with these flags, one whose first line is `-- needs: FILE..` after these files of the folder `with`.
# NAME.txt ends with the exit code. FHC_GHC_ONLY keeps our `ghc` from handing a module to the real one, so that a message nobody has ported is a difference.
# TOOL names a built `ghc`; else tests/build-tool.sh makes it.
cd "$(dirname "$0")/../.."; root=$PWD
command -v blood > /dev/null || . tools/env.sh
export FHC_GHC=${GHC:-/nix/store/149bdvyldc5jg3wb1d6klmljn9wwab4i-ghc-9.8.4/bin/ghc} FHC_CACHE=${FHC_CACHE:-$root/out/fhc-cache} HOME=$root/out/errors/home TERM=dumb
mkdir -p out/errors/o "$HOME"
accept=; [ "$1" = --accept ] && { accept=1; shift; }
tool=${TOOL:-$root/out/ghc-tool}
[ -n "$accept" ] || [ -n "$TOOL" ] || sh tests/build-tool.sh fhc.ghc.main "$tool" > out/errors/log 2>&1 || { cat out/errors/log; exit 1; }
cd tests/errors; same=0; bad=0
[ $# -gt 0 ] || set -- *.hs
for f in "$@"; do
    f=${f%.hs}
    flags=$(sed -n '1s/^-- flags: //p' "$f.hs")
    needs=$(sed -n '1s/^-- needs: //p' "$f.hs")
    ask() {
        for n in $needs; do "$@" -c -v0 -outputdir "$root/out/errors/o" "with/$n" 2>&1 < /dev/null; done
        "$@" -c -v0 -fforce-recomp -outputdir "$root/out/errors/o" $flags "$f.hs" 2>&1 < /dev/null; echo "exit $?"
    }
    if [ -n "$accept" ]; then ask "$FHC_GHC" > "$f.txt"; continue; fi
    FHC_GHC_ONLY=1 FHC_GHC_WHY=1 ask "$tool" > "$root/out/errors/$f.txt"
    if d=$(diff "$f.txt" "$root/out/errors/$f.txt"); then same=$((same + 1)); else bad=$((bad + 1)); echo "$f:"; head -${SHOW:-20} <<< "$d"; fi
done
[ -n "$accept" ] || echo "$same modules with GHC's words, $bad others"
[ $bad = 0 ]
