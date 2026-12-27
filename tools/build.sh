#!/bin/sh
# Builds out/fhc, from any shell and any folder. Fetches the Blood compiler first if it isn't here yet. After a `git pull`, run it again.
set -eu
cd "$(dirname "$0")/.."
tools/get-blood.sh
. tools/env.sh
blood build fhc.main -o out/fhc.new
# Builds that run meanwhile keep the program they started.
mv -f out/fhc.new out/fhc
echo "built: $PWD/out/fhc"
