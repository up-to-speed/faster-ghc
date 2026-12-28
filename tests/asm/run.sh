#!/bin/bash
# Compares our assembler's objects with clang's (macOS) and GNU as's (Linux), byte for byte.
#
# run.sh             the stored examples: `module.s` and `module-linux.s` are modules that GHC 9.8.4 compiled
#                    with -O0 on the two systems, `forms.s` and `forms-linux.s` have every instruction form its
#                    printer can write, `alias-linux.s` has closures that are other names of others
# run.sh CC [SEEDS]  also that many files of random instructions (100), assembled by CC, which must be
#                    clang 19.1.7, or a GCC with GNU as 2.40 when this runs on Linux
set -e
cd "$(dirname "$0")/../.."
. tools/env.sh
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
blood build fhc.exact.asm.tool.main -o "$tmp/as" --dev > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
mkdir "$tmp/macos" "$tmp/linux"
for f in module forms; do cp tests/asm/$f.s "$tmp/macos/"; cp tests/asm/$f.object "$tmp/macos/$f.o"; done
for f in module forms alias; do cp tests/asm/$f-linux.s "$tmp/linux/"; cp tests/asm/$f-linux.object "$tmp/linux/$f-linux.o"; done
"$tmp/as" --compare "$tmp"/macos/*.s
"$tmp/as" --linux --compare "$tmp"/linux/*.s
[ "$(uname)" = Darwin ] && system= || system=linux
[ $# = 0 ] || python3 -I tests/asm/random_files.py "$tmp/as" "$1" "${2:-100}" "$tmp" $system
