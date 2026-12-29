#!/bin/bash
# Tests fhc on this machine with the GHC and the cabal on PATH, and writes the results into the tables of docs/platforms.md.
#
# run.sh [--again] [NAME..]    runs these tests of tests/all.sh, or all that make sense here, and prints a line for each. A test that has passed is left out until fhc or the test
#                              changes, unless it is asked --again. It needs what tests/all.sh needs: fhc built (tools/build.sh), GHC and cabal on PATH. AT_ONCE=N runs N side by side.
# run.sh --table               only writes the tables, from the results of all machines in tests/platforms/results
cd "$(dirname "$0")/../.." || exit 1
command -v ghc > /dev/null || . tools/env.sh
[ "$1" = --table ] && exec python3 -I tests/platforms/results.py table
again=; [ "$1" = --again ] && { again=--again; shift; }
if [ $# = 0 ]; then
    # With another GHC than 9.8.4 only what the driver does is different, and with another cabal only what it plans and says.
    case "$(ghc --numeric-version) $(cabal --numeric-version)" in
        "9.8.4 3.14.1.0")
            set -- driver driver-exact driver-shared driver-ghc packages cabal errors ghc tools alex happy hsc2hs ghc_pkg shake
            # fhc's fast compiler and its C preprocessor are for Macs with Apple silicon.
            [ "$(ghc --print-target-platform)" != aarch64-apple-darwin ] || set -- "$@" driver-own cpp ;;
        *) set -- driver ;;
    esac
fi
names=$(python3 -I tests/platforms/results.py left $again "$@") || exit 1
status=0
if [ -n "$names" ]; then bash tests/all.sh $names || status=1; fi
python3 -I tests/platforms/results.py add $names && python3 -I tests/platforms/results.py table
exit $status
