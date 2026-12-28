#!/bin/bash
# originals.sh TOOL ORIGINALS VERSION..: builds original versions of alex or happy to compare with.
# Fetches the sources from Hackage. Needs GHC and cabal on the PATH. Puts each into ORIGINALS/VERSION.
set -e -o pipefail
tool=$1; mkdir -p "$2"; to=$(cd "$2" && pwd); shift 2
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
for v in "$@"; do
    mkdir "$tmp/$v"; cd "$tmp/$v"
    packages=$tool-$v
    # Since 2.0, most of happy is in a library.
    case $packages in happy-[2-9]*) packages="$packages happy-lib-$v";; esac
    for p in $packages; do curl -sSfL "https://hackage.haskell.org/package/$p/$p.tar.gz" | tar -xzf -; done
    echo "packages: */*.cabal" > cabal.project
    cabal build -v1 "exe:$tool" --disable-tests
    mkdir -p "$to/$v"
    cp "$(cabal list-bin "exe:$tool" --disable-tests)" "$to/$v/$tool"
    cp -R */data "$to/$v/"
    echo "built $tool $v"
done
