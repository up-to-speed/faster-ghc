#!/bin/bash
# exact.sh: the tests of the exact compiler that don't compile whole packages: unit tests, compile cases (tests/compile), refused modules (tests/errors) and the
# suites of single stages, all at the same time. Takes about a minute, most of it for building one program that has all tools in it (src/exact/tools). What each suite prints is in
# out/suites/NAME.txt. SLOT is put before each command, followed by `-n` and
# the number of processes: on a machine with other work it can be a program that waits until there is room.
cd "$(dirname "$0")/.."; command -v blood > /dev/null || . tools/env.sh
mkdir -p out/suites; begin=$SECONDS
slot() { n=$1; shift; if [ -n "$SLOT" ]; then $SLOT -n $n "$@"; else "$@"; fi; }
o=$(slot 1 blood check src/exact 2>&1); [ "$(tail -1 <<< "$o")" = "ok: check" ] || { echo "$o" | head -60 | cut -c1-400; exit 1; }
slot 2 blood build fhc.exact.core.tools.main -o out/exact-tools > out/suites/build.txt 2>&1 || { head -40 out/suites/build.txt; exit 1; }
export EXACT_TOOLS=$PWD/out/exact-tools TOOL=$PWD/out/compile-tool
for t in hi-tool compile-tool; do rm -f out/$t; sh tests/build-tool.sh - out/$t; done
# The suites build it too. Two at once would disturb each other.
tools/oracle/stages/build.sh "$PWD/out/stages" 2> out/suites/setup.txt || { tail -3 out/suites/setup.txt; exit 1; }
bash tests/hi/setup.sh > out/suites/setup.txt 2>&1 || { tail -3 out/suites/setup.txt; exit 1; }
run() {
    name=$1; n=$2; shift 2; s=$SECONDS
    slot $n "$@" > out/suites/$name.txt 2>&1; c=$?
    [ $c = 0 ] || echo $name >> out/suites/failed
    echo "$name: exit $c, $((SECONDS - s)) s: $(grep -v '^ *$' out/suites/$name.txt | tail -1 | cut -c1-200)"
}
rm -f out/suites/failed
run compile 2 bash tests/compile/run.sh &
for t in ds pmc deriv simpl tostg stgcmm cmm ncg; do run $t 1 bash tests/$t/run.sh & done
run hi 2 bash tests/hi/run.sh ghc-prim ghc-bignum template-haskell containers-0.6.8-inplace base &
run write 2 bash tests/hi/write.sh &
run errors 2 env TOOL= python3 -I tests/errors/run.py --modules --quiet --jobs 2 &
run unit 2 blood test src/exact &
wait
echo "all: $((SECONDS - begin)) s"
[ ! -e out/suites/failed ]
