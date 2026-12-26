# Source this file to use the pinned Blood toolchain:  . tools/env.sh
# Everything it uses stays inside this repository, never in $HOME.
_fhc_root="$(git rev-parse --show-toplevel)"
export BLOOD_CACHE_DIR="$_fhc_root/.toolchain/cache"
export BLOOD_PKG_CACHE="$_fhc_root/.toolchain/pkgs"
export BLOOD_TOOLCHAIN=local
export PATH="$_fhc_root/.toolchain/blood-0.0.22:$PATH"
unset _fhc_root
