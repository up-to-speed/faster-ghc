# Source this file to use the pinned Blood toolchain:  . tools/env.sh
# Everything it uses stays inside this repository, never in $HOME. In a copy outside the repository it leaves the toolchain that is on PATH.
_fhc_root="$PWD"
[ -d "$_fhc_root/.toolchain" ] || _fhc_root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
if [ -d "$_fhc_root/.toolchain" ]; then
    export BLOOD_CACHE_DIR="$_fhc_root/.toolchain/cache"
    export BLOOD_PKG_CACHE="$_fhc_root/.toolchain/pkgs"
    export BLOOD_TOOLCHAIN=local
    export PATH="$_fhc_root/.toolchain/blood-0.0.22:$PATH"
elif ! command -v blood >/dev/null; then
    echo "tools/env.sh: no Blood toolchain here; run tools/get-blood.sh in the repository first" >&2
fi
unset _fhc_root
