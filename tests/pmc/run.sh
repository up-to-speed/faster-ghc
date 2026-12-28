#!/bin/bash
# Compares the pattern-match checker with GHC's: the places it warns about, and the unique numbers in the program that the desugarer makes, which
# are GHC's only if the checker takes as many as GHC's does, at the same moments.
#
# run.sh                     the stored examples: the programs here
# run.sh --store             makes those again
# run.sh --programs FILE..   single programs, such as those of GHC's tests/pmcheck; `@LIST` reads their names from a file. FLAGS in the environment
#                            says which warnings are on; all of the checker's are without it.
# run.sh --ghc PACKAGE..     all modules of packages of the corpus, such as async-2.2.6, with GHC's usual warnings (FLAGS says others). Options before
#                            the packages go to `tools/oracle/stages/export.py`.
set -e
cd "$(dirname "$0")/../.."
command -v blood > /dev/null || . tools/env.sh
ulimit -s 65520
root=$PWD
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
sh tests/build-tool.sh fhc.exact.core.dstool.main "$tmp/ds" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
[ $# = 0 -a -f out/hi/index.txt ] || tools/oracle/stages/build.sh "$root/out/stages" 2> /dev/null
[ -f out/hi/index.txt ] || tests/hi/setup.sh > /dev/null
files="--files $root/out/hi/builtin.things $root/out/hi/index.txt"
# GHC desugars each module three times: what the first two runs read from interface files takes no numbers in the third, which we compare with.
export WARM=1

case "$1" in
--programs) shift; python3 -I tests/simpl/suite.py --patterns "$tmp/ds" out/stages "$@"; exit ;;
--ghc)
    shift
    cat > "$tmp/one" <<END
#!/bin/bash
find o -name '*.hi' -o -name '*.hi-boot' > o/homes
exec perl -e 'alarm 120; exec @ARGV' $tmp/ds $files o/homes --uniques $OPTIONS "\$@"
END
    chmod +x "$tmp/one"
    python3 -I tools/oracle/stages/export.py --out out/export-pmc --warn "${FLAGS:--Wdefault}" --stage tc,iface,dsraw "$@" -- "$tmp/one"
    exit ;;
--store)
    rm -f tests/pmc/*.{gz,txt}
    for m in Forms Literals Types; do
        (cd tests/pmc && "$root/out/stages" --stage tc,iface,dsraw --dump "$tmp/dump" -outputdir "$tmp/o" -O0 -v0 -Wincomplete-patterns -Wincomplete-uni-patterns \
            -Wincomplete-record-updates -Wredundant-bang-patterns -c $m.hs) 2> "$tmp/$m.said" || { cat "$tmp/$m.said"; exit 1; }
        cp "$tmp/$m.said" tests/pmc/$m.txt
    done
    for f in "$tmp"/dump/*; do gzip -9 -n < "$f" > "tests/pmc/$(basename "$f").gz"; done ;;
*)
    mkdir "$tmp/dump"
    for f in tests/pmc/*.gz; do gunzip < "$f" > "$tmp/dump/$(basename "$f" .gz)"; done ;;
esac
how=0
"$tmp/ds" $files /dev/null --uniques --warnings "$tmp"/dump/*.tc > "$tmp/ours" || how=1
grep -v "^$tmp" "$tmp/ours" || true
# The warnings: line, column, flag
for m in Forms Literals Types; do
    sed -nE 's/^[^ ]*\.hs:([0-9]+:[0-9]+): warning: \[GHC-[0-9]+\] \[-W((incomplete|overlapping|redundant-bang)[a-z-]*).*/\1: \2/p' tests/pmc/$m.txt | sort > "$tmp/theirs"
    sed -nE "s|^$tmp/dump/$m:([0-9]+:[0-9]+): ([a-z-]+)\$|\1: \2|p" "$tmp/ours" | grep -E ': (incomplete|overlapping|redundant-bang)' | sort > "$tmp/mine"
    if diff "$tmp/theirs" "$tmp/mine" > "$tmp/diff"; then echo "$m: $(wc -l < "$tmp/theirs" | tr -d ' ') warnings, all at GHC's places"; else how=1; echo "$m: warnings differ (< GHC, > ours)"; cat "$tmp/diff"; fi
done
exit $how
