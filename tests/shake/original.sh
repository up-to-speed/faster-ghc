#!/bin/bash
# original.sh PLACE SHAKE: builds shake 0.19.8 and its own test suite from the sources in SHAKE, with the real cabal and GHC.
# Then PLACE/bin has shake and shake-test. Everything stays in PLACE (300 MB): the archives of the packages it needs (the
# versions Hadrian uses), a home, a store. Takes a minute on fast cores. JOBS is how many packages are built at once (4).
set -e -o pipefail
mkdir -p "$1"; place=$(cd "$1" && pwd -P); shake=$(cd "$2" && pwd -P)
. "$(dirname "$0")/../ghc.sh"
CABAL=${CABAL:-$(command -v cabal)}

# The last three are only for Hadrian.
packages="splitmix-0.1.0.5 random-1.2.1.2 QuickCheck-2.14.3 extra-1.7.14 filepattern-0.1.3 hashable-1.4.4.0 heaps-0.4
    js-dgtable-0.5.2 js-flot-0.8.3 js-jquery-3.3.1 os-string-2.0.2.1 primitive-0.9.0.0 unordered-containers-0.2.20 utf8-string-1.0.2
    base16-bytestring-1.0.2.0 clock-0.8.4 cryptohash-sha256-0.11.102.1"
mkdir -p "$place/pkgs" "$place/home" "$place/bin"
for p in $packages; do
    [ -f "$place/pkgs/$p.tar.gz" ] && continue
    curl -sSfL -o "$place/pkgs/.new" "https://hackage.haskell.org/package/$p/$p.tar.gz"
    gzip -t "$place/pkgs/.new"
    mv "$place/pkgs/.new" "$place/pkgs/$p.tar.gz"
done
# Hadrian takes shake from here, too. macOS would add files with its attributes.
[ -f "$place/pkgs/shake-0.19.8.tar.gz" ] ||
    COPYFILE_DISABLE=1 tar --no-xattrs $([ "$(uname)" = Darwin ] && echo --no-mac-metadata) --format ustar -czf "$place/pkgs/shake-0.19.8.tar.gz" -C "$(dirname "$shake")" shake-0.19.8

cat > "$place/config" <<END
repository local
  url: file+noindex://$place/pkgs
store-dir: $place/store
remote-repo-cache: $place/packages
build-summary: $place/logs/build.log
installdir: $place/bin
documentation: False
library-profiling: False
executable-profiling: False
shared: False
executable-dynamic: False
write-ghc-environment-files: never
END
[ -d "$place/shake" ] || cp -R "$shake" "$place/shake"
chmod -R u+w "$place/shake"
cat > "$place/cabal.project" <<END
packages: shake
optimization: 1
allow-newer: all
tests: True
END

export HOME="$place/home" CABAL_DIR="$place/home/.cabal" PATH="$(dirname "$GHC"):/usr/bin:/bin"
export LANG=$([ "$(uname)" = Darwin ] && echo en_US.UTF-8 || echo C.UTF-8)
cd "$place"
cabal() { "$CABAL" --config-file="$place/config" "$@"; }
cabal update
cabal build -j"${JOBS:-4}" all
# Where the programs look for the page that --report fills in: a folder named after the machine and GHC
data=$(grep -a -o "$place/home/.cabal/share/[^/]*/shake-0.19.8" "$(cabal list-bin shake)" | head -1); mkdir -p "$(dirname "$data")"; ln -sfn "$place/shake" "$data"
for program in shake shake-test; do ln -sf "$(cabal list-bin $program)" "$place/bin/$program"; done
"$place/bin/shake" --numeric-version
