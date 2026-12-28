#!/bin/sh
# suite.sh SHAKE-TEST SOURCE [CASE..]: runs shake's own test suite (all cases or some), each case by itself in a copy of the source below $TMPDIR,
# and prints for each one its exit code and the seconds it took. The program is one that `fhc build` or the original build made.
# `docs`, `self` and `selfmake` need the packages of shake in GHC's own database and are left out unless named; `random` runs for minutes.
set -u
program=$1 source=$2
shift 2
work=$(mktemp -d) || exit 1
mkdir "$work/home"
cp -R "$source" "$work/shake"
chmod -R u+w "$work/shake"
cd "$work/shake" || exit 2
HOME=$work/home
export HOME
cases=$*
[ "$cases" ] || cases=$("$program" --help | sed -n 's/^Demos: //p' | tr ' ' '\n' | grep -vx -e docs -e self -e selfmake -e random)
bad=0
for case in $cases; do
    start=$(date +%s)
    "$program" "$case" test > "$work/$case.txt" 2>&1
    code=$?
    echo "$case: exit code $code, $(($(date +%s) - start)) s"
    if [ $code != 0 ]; then bad=$((bad + 1)); tail -"${LINES_SHOWN:-8}" "$work/$case.txt" | cut -c1-300; fi
    "$program" "$case" clean > /dev/null 2>&1
done
echo "$bad failed"
cd /
rm -rf "$work"
[ $bad = 0 ]
