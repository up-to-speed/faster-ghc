#!/bin/sh
# record.sh TREE HADRIAN PLACE ARGS..: writes down what Hadrian runs to build GHC 9.8.4, without building it.
#
# TREE     a configured GHC tree, whose configuration names the real tools. Its `_build` will be full of placeholders: delete it afterwards.
# HADRIAN  the program
# PLACE    a directory of its own: the calls go to calls.jsonl, Hadrian's output to build.log
# ARGS     targets and options for Hadrian, such as `-j8 --flavour=quickest`
#
# GHC names the real GHC 9.8.4 (its `bin/ghc`), SHAKE_DATA the directory with shake's data files.
set -e
here=$(cd "$(dirname "$0")" && pwd -P)
tree=$(cd "$1" && pwd -P); hadrian=$2; place=$3; shift 3
mkdir -p "$place/home"
place=$(cd "$place" && pwd -P)
config=$tree/hadrian/cfg/system.config
tools=$(sed -n 's|^ar *= *\(.*\)/ar$|\1|p' "$config")
PATH=$(dirname "$GHC"):$tools:/usr/bin:/bin:/usr/sbin:/sbin:$PATH python3 -I "$here/stand_in.py" "$place" set-up "$tree" "$GHC"
cp "$config" "$place/system.config.real"
trap 'cp "$place/system.config.real" "$config"' EXIT
trap 'exit 1' INT TERM
cp "$place/system.config" "$config"
env -i HOME="$place/home" LANG=en_US.UTF-8 PATH="$(dirname "$GHC"):$tools:/usr/bin:/bin:/usr/sbin:/sbin" GHC="$GHC" \
    hadrian_datadir="$tree/hadrian" shake_datadir="$SHAKE_DATA" \
    "$hadrian" --directory "$tree" "$@" > "$place/build.log" 2>&1 || { code=$?; tail -30 "$place/build.log"; echo "exit $code"; exit $code; }
tail -4 "$place/build.log"
wc -l "$place/calls.jsonl"
