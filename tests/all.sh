#!/bin/bash
# all.sh [NAME..]: runs the tests that need nothing but fhc (tools/build.sh), GHC 9.8.4 and cabal 3.14.1.0 on PATH, or only those named. Prints a line for each. What a test says
# is in out/all/NAME.txt. AT_ONCE=N runs N of them side by side (2); each also starts several processes.
cd "$(dirname "$0")/.."; command -v blood ghc > /dev/null || . tools/env.sh
# On a Mac each test runs in a sandbox in which it can send signals only to its own processes. IN_JAIL says that there is one already: they can't be put into each other.
rules='(version 1) (allow default) (deny signal) (allow signal (target same-sandbox)) (allow process-exec (literal "/bin/ps") (with no-sandbox))'
safely() { if [ "$(uname)" = Darwin ] && [ -z "$IN_JAIL" ]; then IN_JAIL=1 sandbox-exec -p "$rules" "$@"; else "$@"; fi; }
# The recorded answers are those of a Mac with Apple silicon. On another machine GHC and cabal are asked there first, and what they say stays in out/all/answers.
if [ "$(ghc --print-target-platform)" != aarch64-apple-darwin ]; then export STEPS_ANSWERS=$PWD/out/all/answers ANSWERS=$PWD/out/all/answers/errors; fi
names="unit exact driver driver-exact driver-own driver-ghc driver-shared driver-kept driver-cases cabal tools ghc ghc_pkg hsc2hs cpp link asm alex happy shake errors flags packages options"
if [ "$1" = --one ]; then
    s=$SECONDS; log=out/all/$2.txt
    case $2 in
        unit) safely blood test src ;;
        exact) safely bash tests/exact.sh ;;
        driver) safely bash src/drive/tests/run.sh ;;
        driver-own | driver-ghc) export FHC_COMPILER=${2#driver-}; safely bash src/drive/tests/run.sh ;;
        driver-exact | driver-shared | driver-kept | driver-cases) safely bash "src/drive/tests/${2#driver-}.sh" ;;
        errors) TOOL=$PWD/bin/tools/ghc FHC=$PWD/out/fhc safely python3 tests/errors/run.py --quiet ;;
        flags) safely python3 tests/flags/run.py ;;
        packages) FHC_PROGRAM=$PWD/out/fhc safely python3 tests/packages/kinds.py ;;
        options) FHC_PROGRAM=$PWD/out/fhc safely python3 tests/packages/options.py ;;
        *) export FHC_PROGRAM=$PWD/out/fhc; safely bash "tests/$2/run.sh" ;;
    esac > "$log" 2>&1
    code=$?
    if [ $code = 0 ]; then echo "ok      $2, $((SECONDS - s)) s"; else
        echo "FAILED  $2, $((SECONDS - s)) s: exit $code"
        { grep -a "FAILED\|differ\|error" "$log" | head -5; tail -3 "$log"; } | cut -c1-200 | sed 's/^/        /'
        echo "$2" >> out/all/failed
    fi
    exit 0
fi
[ -x out/fhc ] || { echo "fhc isn't built yet: run tools/build.sh" >&2; exit 1; }
for n in "$@"; do case " $names " in *" $n "*) ;; *) echo "no test is called $n; there are: $names" >&2; exit 1 ;; esac; done
[ $# != 0 ] || set -- $names
mkdir -p out/all/bin; rm -f out/all/failed
# Two builds in one tree stop each other, so those of all tests take turns.
printf '#!/bin/sh\nexec %s "%s" "%s" "$@"\n' "$(command -v flock || echo lockf -k)" "$PWD/out/all/turn" "$(command -v blood)" > out/all/bin/blood
chmod +x out/all/bin/blood; export PATH=$PWD/out/all/bin:$PATH
# Room for so many processes besides those that run now: a program that starts itself again and again stops there, not when the machine has none left. On Linux threads count, too.
if [ "$(uname)" = Linux ]; then room=4000 threads=-L; else room=700 threads=; fi
ulimit -u $(($(ps $threads -U "$(id -u)" -o pid= | wc -l) + room)) 2> /dev/null
printf '%s\n' "$@" | xargs -P "${AT_ONCE:-2}" -I NAME bash tests/all.sh --one NAME
[ ! -e out/all/failed ]
