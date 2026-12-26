#!/bin/bash
# Makes the interface files of whole packages from what GHC has just before it makes them (the exporter's stage `iface`), and compares the bytes
# with the files that the same run of GHC wrote.
#
# new.sh [OPTION..] PACKAGE..    options and packages as for tools/oracle/stages/export.py
#
# With `--args DIR` for GHC's own packages. Modules that switch `-O` on themselves are counted apart: their interfaces need the optimiser.
set -e
cd "$(dirname "$0")/../.."
command -v blood > /dev/null || . tools/env.sh
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sh tests/build-tool.sh fhc.exact.core.hitool.main "$tmp/hi" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
tools/oracle/stages/build.sh "$PWD/out/stages" 2> /dev/null
out/stages --builtin "$tmp/builtin"
ghc=${GHC:-/nix/store/149bdvyldc5jg3wb1d6klmljn9wwab4i-ghc-9.8.4/bin/ghc}
find -L "$("$ghc" --print-libdir)" "$HOME/.local/state/cabal/store/ghc-9.8.4-inplace" -name '*.hi' > "$tmp/files"
ulimit -s 65520
"$tmp/hi" "$tmp/builtin" index "$tmp/files" > "$tmp/index"
python3 -I tools/oracle/stages/export.py --out "$tmp/out" --stage iface "$@" -- "$tmp/hi" "$tmp/builtin" new "$tmp/index" o | tee "$tmp/log"
awk '/interfaces the same/ { same += $1; bad += $5; optimised += $7 }
    END { print "all: " same + 0 " the same, " bad + 0 " different, " optimised + 0 " compiled with -O"; exit bad > 0 || same == 0 }' "$tmp/log"
