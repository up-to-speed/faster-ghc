#!/bin/bash
# Compares the modules of tests/rn/modules with what GHC makes of them: `modules.sh [OPTIONS of the module tool]`, a few seconds.
# Each of them is something that was wrong once, cut down from real code.
#
# Needs `out/stages`, `out/hi/builtin.things` and `out/hi/index.txt` (tests/hi/setup.sh), and the module tool:
# `blood build fhc.exact.core.moduletool.main -o out/module-tool`. TOOL is another build of it.
cd "$(dirname "$0")/../.."
ulimit -s 65520
root=$PWD
tool=${TOOL:-$root/out/module-tool}
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
mkdir "$work/dump" "$work/o"
cd tests/rn/modules || exit 1
"$root/out/stages" --stage ps,rn,iface,tc --dump "$work/dump" --make -w -v0 -outputdir "$work/o" -i. ./*.hs || exit 1
cd "$work" || exit 1
find o -name '*.hi' -o -name '*.hi-boot' > o/homes
"$tool" "$root/out/hi/builtin.things" "$root/out/hi/index.txt" o/homes "$@" dump/*.ps
