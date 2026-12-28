#!/bin/bash
# Compares the passes from Cmm to raw Cmm with GHC's.
#
# run.sh                 the stored examples: the Cmm GHC 9.8.4 makes of `Forms.hs` and `Low.cmm`, before and after its passes
# run.sh --store         makes those again
# run.sh --ghc PACKAGE.. compiles packages of the corpus with GHC, such as async-2.2.6, for static and for shared libraries,
#                        and compares all their modules
set -e
cd "$(dirname "$0")/../.."
command -v blood > /dev/null || . tools/env.sh
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
sh tests/build-tool.sh fhc.exact.cmm.tool.main "$tmp/cmm" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }

if [ "$1" = --store ]; then
    tools/oracle/stages/build.sh
    stages=$PWD/out/stages
    cp tests/cmm/{Forms.hs,Low.cmm} "$tmp"
    # tests/stgcmm starts from the STG.
    (cd "$tmp" && "$stages" --stage stg,cmm,rawcmm --dump dump -O0 -v0 -w -c Forms.hs Low.cmm)
    "$tmp/cmm" run -v "$tmp"/dump/*.cmm
    for f in "$tmp"/dump/*; do gzip -9 -n < "$f" > "tests/cmm/$(basename "$f").gz"; done
elif [ "$1" = --ghc ]; then
    shift
    tools/oracle/stages/build.sh
    python3 -I tools/oracle/stages/export.py --dynamic "$@" -- "$tmp/cmm" run -v
else
    for f in tests/cmm/*.gz; do gunzip < "$f" > "$tmp/$(basename "$f" .gz)"; done
    "$tmp/cmm" run -v "$tmp"/*.cmm
fi
