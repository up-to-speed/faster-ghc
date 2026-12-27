#!/bin/sh
# Download the pinned Blood compiler into .toolchain/, checking its SHA-256.
set -eu
ver=0.0.22
sum=c25990eff1787df0a1be04a66173f5f46c32d0c9c90766ec3b28a70d6f17d5c4   # macos-arm64
root="$(cd "$(dirname "$0")/.." && pwd)"; dir="$root/.toolchain/blood-$ver"
[ -x "$dir/blood" ] && { echo "already installed: $dir"; exit 0; }
[ "$(uname -sm)" = "Darwin arm64" ] || { echo "only macOS arm64 is pinned so far" >&2; exit 1; }
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
curl -fsSL "https://github.com/anomalyco/blood/releases/download/v$ver/blood-$ver-macos-arm64.tar.gz" -o "$tmp/blood.tgz"
echo "$sum  $tmp/blood.tgz" | shasum -a 256 -c - >/dev/null
mkdir -p "$dir" && tar -xzf "$tmp/blood.tgz" -C "$dir" && echo "installed $dir"
