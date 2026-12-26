#!/bin/sh
# build-tool.sh MAIN PROGRAM: builds a test program of the exact compiler. If EXACT_TOOLS names the program that has all of them in one
# (blood build fhc.exact.core.tools.main -o out/exact-tools), PROGRAM becomes a link to it, and suites can run at the same time.
[ -n "$EXACT_TOOLS" ] || exec blood build "$1" -o "$2"
ln -f "$EXACT_TOOLS" "$2" 2> /dev/null || cp "$EXACT_TOOLS" "$2"
