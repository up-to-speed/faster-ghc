#!/bin/sh
# Download the pinned Blood compiler for this machine into .toolchain/, checking its SHA-256.
set -eu
ver=0.0.22
root="$(cd "$(dirname "$0")/.." && pwd)"
dir="$root/.toolchain/blood-$ver"
case "$(uname -sm)" in
"Darwin arm64")
    platform=macos-arm64 sum=c25990eff1787df0a1be04a66173f5f46c32d0c9c90766ec3b28a70d6f17d5c4 ;;
"Linux aarch64" | "Linux arm64")
    platform=linux-arm64 sum=2a40114ff137097ea3910351f8859762712af567d5d4387ccf92ed15071da468
    dir="$dir-$platform" ;;
"Linux x86_64")
    platform=linux-x86_64 sum=f2189452575967f00d754e8a9c67dc6a915f9d8e8110b65514dcf52547e20b7b
    dir="$dir-$platform" ;;
*)
    echo "Blood $ver has no compiler for $(uname -sm); docs/platforms.md says where fhc runs" >&2; exit 1 ;;
esac
[ -x "$dir/blood" ] && { echo "already installed: $dir"; exit 0; }
tmp="$(mktemp -d)" || exit 1; trap 'rm -rf "$tmp"' EXIT
curl -fsSL "https://github.com/anomalyco/blood/releases/download/v$ver/blood-$ver-$platform.tar.gz" -o "$tmp/blood.tgz"
if command -v sha256sum >/dev/null; then check=sha256sum; else check="shasum -a 256"; fi
echo "$sum  $tmp/blood.tgz" | $check -c - >/dev/null
mkdir -p "$dir" && tar -xzf "$tmp/blood.tgz" -C "$dir" && echo "installed $dir"
