#!/bin/bash
# Compares what we make of Core on its way to Cmm with what GHC makes of it: CorePrep, CoreToStg and the passes on STG. Then the object files
# that `fhc.exact.backend` makes of the tidied program.
#
# run.sh                 the stored examples: `Sums.hs`, `Forms.hs` of tests/cmm and `Rare.hs` of tests/stgcmm; and `Passes.hs` of tests/simpl, compiled with `-O2`
# run.sh --store         makes those again
# run.sh --ghc PACKAGE.. compiles packages of the corpus with GHC, such as async-2.2.6, and compares all their modules, object files included
set -e
cd "$(dirname "$0")/../.."
command -v blood > /dev/null || . tools/env.sh
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
build() { sh tests/build-tool.sh "$1" "$2" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }; }
build fhc.exact.tostg.tool.main "$tmp/tostg"
build fhc.exact.backend.tool.main "$tmp/backend"
[ $# = 0 ] || tools/oracle/stages/build.sh

if [ "$1" = --ghc ]; then
    shift
    cat > "$tmp/compare" <<END
#!/bin/sh
"$tmp/tostg" prep -v "\$@"; "$tmp/tostg" stg --from-tidy -v "\$@"; "$tmp/backend" "\$@"; true
END
    chmod +x "$tmp/compare"
    python3 -I tools/oracle/stages/export.py --stage tidy,prep,stg "$@" -- "$tmp/compare"
    exit
elif [ "$1" = --store ]; then
    mkdir "$tmp/src"
    cp tests/tostg/Sums.hs tests/cmm/Forms.hs tests/stgcmm/Rare.hs tests/simpl/Passes.hs "$tmp/src"
    for m in Sums Forms Rare Passes; do
        level=-O0; [ $m = Passes ] && level=-O2
        (cd "$tmp/src" && "$OLDPWD/out/stages" --stage tidy,prep,stg0,stg --dump ../dump -outputdir ../o $level -v0 -w -c $m.hs)
    done
    # GHC links a C part into the object of `Forms.hs`, so that one can't be compared.
    for f in "$tmp"/dump/* "$tmp"/o/{Sums,Rare,Passes}.o; do gzip -9 -n < "$f" > "tests/tostg/$(basename "$f").gz"; done
else
    mkdir "$tmp/dump" "$tmp/o"
    for f in tests/tostg/*.gz; do
        case "$f" in *.o.gz) to=o ;; *) to=dump ;; esac
        gunzip < "$f" > "$tmp/$to/$(basename "$f" .gz)"
    done
fi
compare() { printf '%s: ' "$1"; shift; "$tmp/tostg" "$@"; }
compare 'CorePrep' prep -v "$tmp"/dump/*.tidy
compare 'CoreToStg' stg0 -v "$tmp"/dump/*.prep
compare 'CoreToStg and the passes on STG' stg -v "$tmp"/dump/*.prep
compare 'all of these' stg --from-tidy -v "$tmp"/dump/*.tidy
"$tmp/backend" "$tmp"/dump/{Sums,Rare,Passes}.tidy
