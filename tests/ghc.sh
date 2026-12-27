# Source this for the GHC that a test compares with: $GHC, or else the first `ghc` on PATH. Sets GHC, and GHC_DIR to the folder with its `bin`.
GHC=${GHC:-$(command -v ghc || true)}
if [ -z "$GHC" ] || [ "$("$GHC" --numeric-version)" != 9.8.4 ]; then echo "this needs GHC 9.8.4: put it on PATH, or its file name in GHC" >&2; exit 1; fi
export GHC GHC_DIR=${GHC_DIR:-$(dirname "$(dirname "$(readlink -f "$GHC")")")}
