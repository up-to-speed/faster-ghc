#!/bin/bash
# Compares src/alex with the original alex, versions 3.2.7 to 3.5.4.2.
#
# run.sh                    441 cases for each version, against the recorded results of the originals
# run.sh ORIGINALS [COUNT]  also shows what is different, and tries COUNT random specifications (500) against the
#                           programs ORIGINALS/VERSION/alex (see tests/originals.sh)
# GHC=PATH run.sh           also compiles some generated lexers with that GHC and runs them
set -e
cd "$(dirname "$0")/../.."
. tools/env.sh
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
blood build fhc.alex.main -o "$tmp/alex" --dev > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
status=0
python3 -I tests/generators.py check alex "$tmp/alex" $1 || status=1
[ $# = 0 ] || python3 -I tests/generators.py random alex "$tmp/alex" "$1" "${2:-500}" $RANDOM || status=1
[ -z "$GHC" ] || tests/alex/compile.sh "$tmp/alex" "$GHC" || status=1
exit $status
