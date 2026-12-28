#!/bin/bash
# Compares the instances that our type checker derives with those that GHC derives: contexts, the names of the instances, their code after renaming,
# instances of associated types, the names that they use, and how many unique numbers all of that takes, in which order.
#
# run.sh                 the stored examples (5 s, after the tools are built)
# run.sh --store         makes those again
# run.sh --programs FILE..   single programs; `@LIST` reads their names from a file
# run.sh --ghc PACKAGE..     all modules of packages of the corpus, such as async-2.2.6
#
# `Classes` checks something else: the code of every class that GHC can derive, for all types of the module, before it is renamed.
set -e
cd "$(dirname "$0")/../.."
command -v blood > /dev/null || . tools/env.sh
ulimit -s 65520
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
sh tests/build-tool.sh fhc.exact.core.hitool.main out/hi-tool > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
[ $# = 0 -a -f out/hi/index.txt ] || tools/oracle/stages/build.sh "$PWD/out/stages" 2> /dev/null
[ -f out/hi/index.txt ] || tests/hi/setup.sh > /dev/null

case "$1" in
--programs) shift; python3 -I tests/deriv/programs.py "$@"; exit ;;
--ghc) shift; STAGE=deriving tests/hi/solve.sh "$@"; exit ;;
--store)
    cp tests/deriv/*.hs "$tmp"
    for f in Strategies:deriving Classes:generated; do
        (cd "$tmp" && "$OLDPWD/out/stages" --stage ${f#*:} --dump dump -outputdir o -O0 -v0 -w -c ${f%:*}.hs) > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
        gzip -9 -n < "$tmp/dump/${f/:/.}" > "tests/deriv/${f/:/.}.gz"
    done ;;
esac
sh tests/build-tool.sh fhc.exact.core.derivtool.main "$tmp/deriv" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
for f in tests/deriv/*.gz; do gunzip < "$f" > "$tmp/$(basename "$f" .gz)"; done
"$tmp/deriv" "$tmp"/*.generated
out/hi-tool out/hi/builtin.things deriving out/hi/index.txt /dev/null "$tmp"/*.deriving
