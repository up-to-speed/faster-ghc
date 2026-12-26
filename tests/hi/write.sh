#!/bin/bash
# Writes interface files again in two ways and compares the bytes with the original ones:
#   1. `write`: copies all parts of a file and computes all fingerprints anew;
#   2. `decls`: loads the declarations and instances as Core data, and writes them from there.
#
# write.sh            the 1,801 files of GHC (20 s)
# write.sh --store    those and the ones of the cabal store (1 min)
#
# Fingerprints that depend on hs-boot files can't be checked, because their interfaces aren't installed; the script counts the modules that have some.
# Declarations that differ only because reading simplifies types are counted by normal.py.
set -e
cd "$(dirname "$0")/../.."
command -v blood > /dev/null || . tools/env.sh
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sh tests/build-tool.sh fhc.exact.core.hitool.main "$tmp/hi" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
tools/oracle/stages/build.sh "$PWD/out/stages" 2> /dev/null
out/stages --builtin "$tmp/builtin"
ghc=${GHC:-/nix/store/149bdvyldc5jg3wb1d6klmljn9wwab4i-ghc-9.8.4/bin/ghc}
libdir=$("$ghc" --print-libdir)
find -L "$libdir" -name '*.hi' -print | sort -u > "$tmp/files"
[ "$1" != --store ] || find -L "$HOME/.local/state/cabal/store/ghc-9.8.4-inplace" -name '*.hi' >> "$tmp/files"
ulimit -s 65520
for k in 0 1 2 3 4 5 6 7; do "$tmp/hi" "$tmp/builtin" write "$tmp/files" / $k 8 > "$tmp/w$k" 2>&1 & done
wait
cat "$tmp"/w[0-7] | grep -av ' ms$' | head -100 || true
awk '/ ms$/ { files += $1; bad += $3; boot += $5; n++ }
    END { print files " files, " bad " different, " boot " depend on hs-boot files"; exit bad > 0 || n != 8 }' "$tmp"/w[0-7]
for k in 0 1 2 3 4 5 6 7; do "$tmp/hi" "$tmp/builtin" decls "$tmp/files" / $k 8 1000 100000000 > "$tmp/d$k" 2>&1 & done
wait
awk '/^[0-9]+ files, .* ms$/ { same += $5; bad += $9; n++ } END { print same " declarations the same, " bad + 0 " different"; exit n != 8 }' "$tmp"/d[0-7]
python3 -I tests/hi/normal.py "$tmp"/d[0-7]
