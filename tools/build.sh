#!/bin/sh
# Builds out/fhc, from any shell and any folder. Fetches the Blood compiler first if it isn't here yet. After a `git pull`, run it again.
set -eu
cd "$(dirname "$0")/.."
tools/get-blood.sh
. tools/env.sh
if [ "$(uname -s)" = Linux ] && [ -z "${BLOOD_CC:-}" ]; then
    echo "Building fhc takes Clang 16 or newer, and lld. On Debian and Ubuntu: apt install clang-19 lld-19" >&2; exit 1
fi
blood build fhc.main -o out/fhc.new
# Builds that run meanwhile keep the program they started.
mv -f out/fhc.new out/fhc
echo "built: $PWD/out/fhc"
