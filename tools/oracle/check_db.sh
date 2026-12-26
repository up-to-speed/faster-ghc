#!/bin/sh
# Exports packages to an interface database and checks it three ways: a line of text for everything in
# it must match what GHC says, so must a database that starts from one of GHC's own packages (`--onto`), and
# every function's arity, argument kinds and every constructor's layout must match the compiled libraries.
#
#   tools/oracle/check_db.sh OUT_DIR [ARGUMENTS FOR export]
#
# GHC names the compiler, by default the one on the PATH. LIBS adds directories with libraries.
set -e
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1; shift
mkdir -p "$out/helper"
out=$(cd "$out" && pwd)
ghc=${GHC:-ghc}
libdir=$("$ghc" --print-libdir)

cd "$root" && . tools/env.sh
(cd helper && "$ghc" -v0 -j -O1 -dynamic -threaded -rtsopts "-with-rtsopts=-A64m -n4m -G3" \
    -package ghc -package ghc-boot -package bytestring -package containers -package directory -package filepath \
    -outputdir "$out/helper" -o "$out/export" Export.hs) &
build=$!
blood build fhc.dbdump.main --release -o "$out/dbdump" > /dev/null
wait $build

cd "$out"
./export --libdir "$libdir" --out raw.db --text ghc.txt --stats "$@"
./dbdump index raw.db deps.fdb
./dbdump check deps.fdb
./dbdump text deps.fdb fhc.txt
./dbdump symbols deps.fdb symbols.txt
LC_ALL=C sort ghc.txt > ghc.sorted &
LC_ALL=C sort fhc.txt > fhc.sorted
wait
if cmp ghc.sorted fhc.sorted; then
    echo "$(wc -l < fhc.sorted | tr -d ' ') lines agree with GHC"
else
    LC_ALL=C comm -3 ghc.sorted fhc.sorted | head -20 | cut -c1-300
fi
./export --libdir "$libdir" --out few.raw
./dbdump index few.raw few.fdb
./export --libdir "$libdir" --onto few.fdb --out more.raw "$@"
./dbdump index more.raw more.fdb
./dbdump check more.fdb
./dbdump text more.fdb more.txt
if LC_ALL=C sort more.txt | cmp - ghc.sorted; then echo "the same in two steps"; fi
python3 "$root/tools/oracle/symbols.py" symbols.txt $(dirname "$(find "$libdir/.." -name 'libHSbase-*.dylib' | head -1)") $LIBS | cut -c1-200
