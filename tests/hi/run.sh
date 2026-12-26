#!/bin/bash
# Compares what we load from interface files with what GHC loads: every declaration, instance, export and fixity.
#
# run.sh                 ghc-prim, ghc-bignum, base, template-haskell and containers (15 s)
# run.sh UNIT..          these units, by their ids, such as text-2.1.1-inplace
# run.sh --all           all packages of GHC (1 min)
# run.sh --store K/N     the K-th of N parts of the cabal store, from 0
#
# FLAGS holds flags for GHC, such as -package-db.
set -e
cd "$(dirname "$0")/../.."
command -v blood > /dev/null || . tools/env.sh
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sh tests/build-tool.sh fhc.exact.core.hitool.main "$tmp/hi" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
tools/oracle/stages/build.sh "$PWD/out/stages" 2> /dev/null
out/stages --builtin "$tmp/builtin"
ghc=${GHC:-/nix/store/149bdvyldc5jg3wb1d6klmljn9wwab4i-ghc-9.8.4/bin/ghc}
libdir=$("$ghc" --print-libdir)
find -L "$libdir" -name '*.hi' -print | sort -u > "$tmp/files"
case "$1" in
    --all)
        # The large package is shared by six processes.
        set -- $(ls "$libdir/package.conf.d" | sed -n 's/\.conf$//p' | grep -v '^rts\|^system-\|^ghc-9' | sed -E 's/^(base|ghc-prim|ghc-bignum|template-haskell)-[0-9].*/\1/') \
            ghc-9.8.4-inplace@{0,1,2,3,4,5}/6 ;;
    --store)
        store=$HOME/.local/state/cabal/store/ghc-9.8.4-inplace
        FLAGS="$FLAGS -package-db $store/package.db"
        find -L "$store" -name '*.hi' >> "$tmp/files"
        set -- $(ls "$store/package.db" | sed -n 's/\.conf$//p' | awk -v part="$2" '{ split(part, p, "/"); if (NR % p[2] == p[1]) print }') ;;
    '') set -- ghc-prim ghc-bignum base template-haskell containers-0.6.8-inplace ;;
esac
one() {
    dir=$1/$(echo "$2" | tr '/@' '--'); mkdir -p "$dir"
    out/stages --iface "$2" "$dir" -O0 $FLAGS > "$dir.log" 2>&1 || { echo "$2: can't export: $(grep -v '^$' "$dir.log" | head -3)"; exit 1; }
    # GHC.Prim has no file, and we have the wrappers of primitive operations from the start, as GHC makes them itself.
    rm -f "$dir"/*-GHC.PrimopWrappers.things "$dir"/ghc-prim-GHC.Prim.things
    ulimit -s 65520
    find "$dir" -name '*.things' | sort | xargs "$1/hi" "$1/builtin" things "$1/files" > "$dir.txt" 2>&1 || { sed '$d' "$dir.txt" | cut -c1-600 | head -40; }
    echo "$2: $(tail -1 "$dir.txt")"
    rm -rf "$dir"
    grep -q ' 0 different$' "$dir.txt"
}
export -f one; export FLAGS
printf '%s\n' "$@" | xargs -P 6 -I{} bash -c 'one "$0" "$1"' "$tmp" {}
