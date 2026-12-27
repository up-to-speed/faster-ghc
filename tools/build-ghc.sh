#!/bin/sh
# build-ghc.sh TREE [OPTION..]: builds GHC 9.8.4 with its own build system, Hadrian, and the programs of this repository.
#
# TREE     the unpacked source of GHC 9.8.4. The new compiler is TREE/_build/stage1/bin/ghc.
# OPTION   goes to Hadrian, for example -j8.
#
# `ghc` on PATH, or $GHC, has to be GHC 9.8.4: it compiles what our `ghc` doesn't.
set -e
[ -d "$1/hadrian" ] || { echo "usage: build-ghc.sh TREE [OPTION..], with the source of GHC 9.8.4 in TREE" >&2; exit 2; }
repo=$(cd "$(dirname "$0")/.." && pwd -P)
tree=$(cd "$1" && pwd -P)
shift
GHC=${GHC:-$(command -v ghc || true)}
[ -n "$GHC" ] && [ "$("$GHC" --numeric-version)" = 9.8.4 ] || { echo "build-ghc.sh: needs GHC 9.8.4, on PATH or as GHC" >&2; exit 1; }
export GHC

cd "$repo"
. tools/env.sh
for program in fhc:main ghc:ghc.main ghc-pkg:ghc_pkg.main hsc2hs:hsc2hs.main; do
    [ -x "out/${program%%:*}" ] || blood build "fhc.${program#*:}" -o "out/${program%%:*}"
done

cd "$tree"
[ -f hadrian/cfg/system.config ] || CONFIG_SITE="$repo/tools/config.site" ./configure GHC="$GHC"
cd hadrian
"$repo/bin/cabal" build hadrian
hadrian=$("$repo/bin/cabal" list-bin hadrian)

echo "Hadrian builds GHC now. Its output goes to $tree/_ours/build.log."
export OURS="$repo/out" STAGE1=ours
exec sh "$repo/tests/ghc/hadrian/build.sh" "$tree" "$hadrian" "$tree/_ours" --flavour=quickest --docs=none \
    "stage0.*.ghc.hs.opts += -O0" "stageBoot.*.ghc.hs.opts += -O0" "$@"
