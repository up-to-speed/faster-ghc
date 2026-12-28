#!/bin/bash
# Compares src/happy with the original happy, versions 1.20.1.1, 2.0.2, 2.1.7 and 2.2.
#
# run.sh                    1312 cases for each version, against the recorded results of the originals
# run.sh ORIGINALS [COUNT]  also shows what is different, and tries COUNT random grammars (500) against the programs
#                           ORIGINALS/VERSION/happy (see tests/originals.sh)
# GHC=PATH run.sh           also compiles some generated parsers with that GHC and runs them
set -e
cd "$(dirname "$0")/../.."
. tools/env.sh
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
blood build fhc.happy.main -o "$tmp/happy" --dev > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
status=0
python3 -I tests/generators.py check happy "$tmp/happy" $1 || status=1
[ $# = 0 ] || python3 -I tests/generators.py random happy "$tmp/happy" "$1" "${2:-500}" $RANDOM || status=1
[ -z "$GHC" ] || tests/happy/compile.sh "$tmp/happy" "$GHC" || status=1
exit $status
