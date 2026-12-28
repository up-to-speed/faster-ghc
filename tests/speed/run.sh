#!/bin/bash
# Measures how fast fhc is. Prints one line for each measurement, with the change since the numbers in expected.txt.
#
# run.sh [DEPS]          DEPS is a database of interfaces (docs/interfaces.md) with base, containers and mtl; without
#                        one the stages of fhc's own compiler are left out
# run.sh --save [DEPS]   also writes expected.txt anew
#
# Needs GHC 9.8.4 and cabal 3.14.1.0 on PATH for the driver. Takes 40 s, more the first time.
# Times differ by 10% and more from run to run, instruction counts by 0.2%: look at those first.
cd "$(dirname "$0")/../.." || exit 1
command -v blood > /dev/null || . tools/env.sh
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
for tool in fhc.main:fhc fhc.linktool.main:linktool fhc.speed.main:stages fhc.speed.backend.main:backend fhc.exact.cmm.tool.main:cmm fhc.exact.ncg.tool.main:ncg fhc.exact.asm.tool.main:asm; do
    blood build "${tool%:*}" -o "$tmp/${tool#*:}" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
done
python3 -I tests/speed/measure.py "$tmp" "$@"
