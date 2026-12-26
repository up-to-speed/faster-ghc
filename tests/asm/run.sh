#!/bin/bash
# Compares our assembler's objects with clang's, byte for byte.
#
# run.sh             the stored examples: `module.s` is a module GHC 9.8.4 compiled with -O0,
#                    `forms.s` has every instruction form its printer can write
# run.sh CC [SEEDS]  also that many files of random instructions (100), assembled by CC, which must be
#                    clang 19.1.7
set -e
cd "$(dirname "$0")/../.."
. tools/env.sh
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
blood build fhc.exact.asm.tool.main -o "$tmp/as" --dev > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
for f in module forms; do cp tests/asm/$f.s "$tmp/$f.s"; cp tests/asm/$f.object "$tmp/$f.o"; done
"$tmp/as" --compare "$tmp"/*.s
[ $# = 0 ] || python3 -I tests/asm/random_files.py "$tmp/as" "$1" "${2:-100}" "$tmp"
