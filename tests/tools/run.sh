#!/bin/bash
# Checks the programs in bin/tools: that they do what GHC's own do, and that builds with cabal go on as before when the directory comes first on PATH.
# Needs GHC 9.8.4 and cabal on PATH, and fhc built (tools/build.sh).
#
# run.sh [WORD]    runs the checks whose names contain WORD
{ # bash reads all of this before it runs anything, so the file can be edited meanwhile.
here=$(cd "$(dirname "$0")" && pwd -P)
repo=$(cd "$here/../.." && pwd -P)
tmp=$(mktemp -d) && tmp=$(cd "$tmp" && pwd -P) || exit 1
only=${1:-}
others=$PATH
mkdir -p "$tmp/home/.cache/cabal"
if [ -d "$HOME/.cache/cabal/packages" ]; then cp $([ "$(uname)" = Darwin ] && echo -c) -R "$HOME/.cache/cabal/packages" "$tmp/home/.cache/cabal/packages"; fi
export HOME=$tmp/home FHC_CACHE=$tmp/cache
finish() { (cd "$tmp/project" && "$repo/out/fhc" clean); rm -rf "$tmp"; }
trap finish EXIT
cp -R "$here/project" "$here/plain" "$tmp"
export PATH=$repo/bin/tools:$others
failures=0

# Where Rosetta translates them, GHC's programs say now and then, in the middle of a line, that their ticker's poll failed.
without_ticker() { case "$1" in *"Ticker: poll failed"*) perl -0pe 's/\S+: Ticker: poll failed: Interrupted system call: Interrupted system call\s//g' <<<"$1" ;; *) echo "$1" ;; esac; }
# judge NAME GOOD OUTPUT
judge() {
    if [ "$2" = 1 ]; then echo "ok      $1"; else failures=$((failures + 1)); echo "FAILED  $1:"; sed 's/^/        /' <<<"$3" | tail -${LINES_SHOWN:-15}; fi
}
# check NAME EXIT-STATUS PATTERN COMMAND..: PATTERN has to match the output; `!X` means X must not.
check() {
    local name=$1 want=$2 pattern=$3 out code good=1
    shift 3
    case "$name" in *"$only"*) ;; *) return ;; esac
    out=$("$@" 2>&1); code=$?; out=$(without_ticker "$out")
    [ "$code" = "$want" ] || good=0
    if [ "${pattern#!}" != "$pattern" ]; then grep -Eq -- "${pattern#!}" <<<"$out" && good=0; else grep -Eq -- "$pattern" <<<"$out" || good=0; fi
    judge "$name" $good "exit status $code, wanted $want and /$pattern/ in:
$out"
}
# same COMMAND..: the program in bin/tools says what the original says, and writes the same files.
same() {
    local ours original
    case "$*" in *"$only"*) ;; *) return ;; esac
    rm -rf "$tmp/one" "$tmp/two"
    cp -R "$tmp/plain" "$tmp/one"; cp -R "$tmp/plain" "$tmp/two"
    original=$(cd "$tmp/one" && FHC=off "$@" 2>&1; echo "exit status $?"); original=$(without_ticker "$original")
    ours=$(cd "$tmp/two" && FHC_GHC_ONLY=1 "$@" 2>&1; echo "exit status $?")
    if [ "$ours" = "$original" ] && diff -r "$tmp/one" "$tmp/two" >"$tmp/differences"; then judge "$*" 1; else
        judge "$*" 0 "$(diff <(echo "$original") <(echo "$ours"); cat "$tmp/differences")"
    fi
}

# The scripts are one text.
for name in ghc-pkg hsc2hs alex happy shake; do
    check "bin/tools/$name is written like bin/tools/ghc" 0 "^$" diff <(sed "/stand-in/d; s/$name/ghc/g" "$repo/bin/tools/$name") <(sed '/stand-in/d' "$repo/bin/tools/ghc")
done

same ghc --version
same ghc --print-libdir
same ghc --info
same ghc -v0 -c Shape.hs
same ghc -v0 -c Wrong.hs
same ghc-pkg list
same ghc-pkg describe base
same ghc-pkg field ghc-prim id,depends
same ghc-pkg --user list
same ghc-pkg latest nothing
same ghc-pkg frobnicate
same hsc2hs --version
same hsc2hs --help
same hsc2hs Sizes.hsc
same hsc2hs --cc=cc -I. --cflag=-DMORE=1 Sizes.hsc -o More.hs
same hsc2hs Missing.hsc

cd "$tmp/plain" || exit 1
check "ghc makes a program" 0 "^3 shapes$" sh -c 'ghc -v0 Main.hs && ./Main'
check "ghc -e is left to the real one" 0 "^42$" ghc -e '6 * 7'
check "a lexer from alex" 0 '^\["fhc","is","quick"\]$' sh -c 'alex Words.x && ghc -v0 Words.hs -o words && ./words'
check "a parser from happy" 0 "^6$" sh -c 'happy Sum.y && ghc -v0 Sum.hs -o sum && ./sum'
check "shake builds what a Ninja file describes" 0 "^LOUD$" sh -c 'shake -q -f build.ninja && cat loud.txt'
for name in "alex:Alex version 3.5.4.2" "happy:Happy Version 2.1.7" "shake:Shake build system, version 0.19.8"; do
    check "${name%%:*} says its version" 0 "^${name#*:}" "${name%%:*}" --version
    env "PATH=$others" sh -c "command -v ${name%%:*}" >/dev/null || check "without fhc, ${name%%:*} is missing" 127 "^${name%%:*}: no real ${name%%:*} on the PATH$" env FHC=off "${name%%:*}" --version
done

# A checkout where fhc isn't built, with the way to a program through a link
mkdir -p "$tmp/new/bin" "$tmp/links"
cp -R "$repo/bin/tools" "$tmp/new/bin/tools"
ln -s "$tmp/new/bin/tools/ghc" "$tmp/links/ghc"
check "without out/fhc the real one goes on" 0 "^fhc isn't built yet, so the real ghc goes on: run $tmp/new/tools/build.sh$" env "PATH=$tmp/new/bin/tools:$others" ghc --numeric-version
check "a link to a script does the same" 0 "^9.8.4$" env "PATH=$tmp/links:$others" ghc --numeric-version
ln -sf "$repo/bin/tools/ghc" "$tmp/links/ghc"
check "a link finds fhc" 0 "^9.8.4$" env "PATH=$tmp/links:$others" FHC_GHC_ONLY=1 ghc --numeric-version

# Builds with cabal pass over the scripts.
cd "$tmp/project" || exit 1
export PATH=$repo/bin:$repo/bin/tools:$others
real=$(python3 -I -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$(PATH=$others command -v ghc)")
check "cabal build" 0 "Linking .*greet" cabal build all
check "cabal run" 0 "^ints have 4 bytes, up to 2147483647$" cabal run -v0 greet
check "fhc works with the real GHC" 0 "\"ghc\":\"$real\"" cat dist-newstyle/fhc/plan.json
check "cabal exec" 0 "version 9.8.4$" cabal exec -- ghc --version
check "cabal repl" 0 "> 4$" sh -c 'echo "print sizeOfInt" | cabal repl -v0 lib:tools-check'
cat >"$tmp/editors-ghc" <<'END'
#!/bin/sh
if [ "$1" = --interactive ]; then printf '%s\n' "$@"; else exec ghc "$@"; fi
END
chmod +x "$tmp/editors-ghc"
check "a language server's session" 0 "^Sizes$" cabal --builddir="$tmp/for-editor" v2-repl --with-compiler "$tmp/editors-ghc" --with-hc-pkg ghc-pkg lib:tools-check
check "the real cabal, without fhc" 0 "Linking .*greet|\[2 of 2\]" env FHC=off cabal build --builddir="$tmp/original" all
check "the real cabal, with these programs" 0 "^ints have 4 bytes, up to 2147483647$" sh -c "\"$(PATH=$others command -v cabal)\" --builddir='$tmp/both' run -v0 greet"

[ $failures = 0 ] && echo "All checks passed." || { echo "$failures checks failed."; exit 1; }
exit
}
