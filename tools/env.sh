# Source this file to use the pinned Blood toolchain:  . tools/env.sh
# Everything it uses stays inside this repository, never in $HOME. In a copy outside the repository it leaves the toolchain that is on PATH.
_fhc_root="$PWD"
[ -d "$_fhc_root/.toolchain" ] || _fhc_root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
if [ -d "$_fhc_root/.toolchain" ]; then
    export BLOOD_CACHE_DIR="$_fhc_root/.toolchain/cache"
    export BLOOD_PKG_CACHE="$_fhc_root/.toolchain/pkgs"
    export BLOOD_TOOLCHAIN=local
    # tools/get-blood.sh names the folder after the machine, except on a Mac.
    case "$(uname -sm)" in
    "Linux aarch64" | "Linux arm64") _fhc_blood=blood-0.0.22-linux-arm64 ;;
    "Linux x86_64") _fhc_blood=blood-0.0.22-linux-x86_64 ;;
    *) _fhc_blood=blood-0.0.22 ;;
    esac
    export PATH="$_fhc_root/.toolchain/$_fhc_blood:$PATH"
elif ! command -v blood >/dev/null; then
    echo "tools/env.sh: no Blood toolchain here; run tools/get-blood.sh in the repository first" >&2
fi
# Blood compiles through Clang 16 or newer. Debian and Ubuntu name those with their version, and their `clang` may be older.
if [ "$(uname -s)" = Linux ] && [ -z "${BLOOD_CC:-}" ]; then
    for _fhc_clang in clang clang-22 clang-21 clang-20 clang-19 clang-18 clang-17 clang-16; do
        _fhc_version="$("$_fhc_clang" -dumpversion 2>/dev/null)" || continue
        if [ "${_fhc_version%%.*}" -ge 16 ]; then BLOOD_CC="$(command -v "$_fhc_clang")"; export BLOOD_CC; break; fi
    done
    unset _fhc_clang _fhc_version
fi
# What only this machine needs, such as the folders of GHC and cabal on PATH. Not in git.
if [ -f "$_fhc_root/tools/local.sh" ]; then . "$_fhc_root/tools/local.sh"; fi
unset _fhc_root _fhc_blood
