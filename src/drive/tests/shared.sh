#!/bin/bash
# A project in two folders: what one has compiled serves in the other (`src/drive/shared.blood`), with the same bytes as if it was compiled there.
# Needs what run.sh needs.
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
fhc=${FHC_PROGRAM:-$root/out/fhc}
tmp=$(mktemp -d) && tmp=$(cd "$tmp" && pwd -P) || exit 1
export FHC_CACHE=$tmp/cache FHC_COMPILER=exact
# A home folder of their own: cabal and fhc write logs, stores and caches there. It has a copy of the package index.
mkdir -p "$tmp/home/.cache/cabal" "$tmp/home/.config"
mac() { [ "$(uname)" = Darwin ]; }
if [ -d "$HOME/.cache/cabal/packages" ]; then cp $(mac && echo -c) -R "$HOME/.cache/cabal/packages" "$tmp/home/.cache/cabal/packages"; fi
# change SCRIPT FILE: edits a file in place.
change() { if mac; then sed -i '' "$@"; else sed -i "$@"; fi; }
export HOME=$tmp/home FHC_PACKAGES=plain
finish() { for d in one other/two other/three other/four other/five other/six other/seven other/eight other/nine; do [ -d "$tmp/$d" ] && cd "$tmp/$d" && "$fhc" clean; done; rm -rf "$tmp"; }
trap finish EXIT
failures=0

# check NAME EXIT-STATUS PATTERN COMMAND…: PATTERN has to match the output; `!X` means X must not.
check() {
    local name=$1 want=$2 pattern=$3 text code good=1
    shift 3
    text=$("$@" 2>&1); code=$?
    # Where Rosetta translates them, GHC's programs say this now and then, in the middle of a line.
    case "$text" in *"Ticker: poll failed"*) text=$(perl -0pe 's/\S+: Ticker: poll failed: Interrupted system call: Interrupted system call\s//g' <<<"$text") ;; esac
    [ "$code" = "$want" ] || good=0
    if [ "${pattern#!}" != "$pattern" ]; then grep -Eq -- "${pattern#!}" <<<"$text" && good=0
    else grep -Eq -- "$pattern" <<<"$text" || good=0; fi
    if [ $good = 1 ]; then echo "ok      $name"; else
        failures=$((failures + 1))
        echo "FAILED  $name: exit status $code, wanted $want and /$pattern/ in:"; sed 's/^/        /' <<<"$text" | tail -${LINES_SHOWN:-15}
    fi
}
# Which modules a build compiles, in one line.
compiled() { "$fhc" build all "$@" >"$tmp/out" 2>&1 || { cat "$tmp/out"; return 1; }; echo "compiled: $(sed -n 's/.*\] Compiling \([^ ]*\) .*/\1/p' "$tmp/out" | sort | tr '\n' ' ')"; }

arch=$(ghc --info | sed -n 's/.*"target arch","\([^"]*\)".*/\1/p')
# For x86-64 fhc leaves modules that ask for optimization to GHC, and what GHC compiles isn't shared: `Quick` here.
quick=; if [ "$arch" = ArchX86_64 ]; then quick='Ropes.Quick '; fi

cp -R "$here/exact" "$tmp/one"; cd "$tmp/one" || exit 1
# Two splices that read a file. One says so.
echo first >ropes/word.txt
cat >ropes/src/Ropes/Word.hs <<'END'
{-# LANGUAGE TemplateHaskell #-}
module Ropes.Word (word) where
import Language.Haskell.TH
import Language.Haskell.TH.Syntax
word :: String
word = $(addDependentFile "word.txt" >> runIO (readFile "word.txt") >>= litE . stringL . head . lines)
END
sed 's/Ropes.Word/Ropes.Secret/; s/addDependentFile "word.txt" >> //' ropes/src/Ropes/Word.hs >ropes/src/Ropes/Secret.hs
change 's/^import Ropes.End$/import Ropes.End; import qualified Ropes.Word; import qualified Ropes.Secret/' ropes/src/Ropes.hs
change 's/^module Ropes (/module Ropes (words2, /' ropes/src/Ropes.hs
change 's/^report = \[/report = [words2, /; s/^import Ropes (total)/import Ropes (total, words2)/' climb/src/Climb.hs
printf '\nwords2 :: String\nwords2 = Ropes.Word.word ++ " " ++ Ropes.Secret.word ++ " " ++ show (deep 1)\nforeign import ccall "deep" deep :: Int -> Int\n' >>ropes/src/Ropes.hs
change 's/^\( *\)Ropes.Table$/&\n\1Ropes.Word\n\1Ropes.Secret/' ropes/ropes.cabal
# C code with a header that isn't in one of the package's `include-dirs` itself.
mkdir -p ropes/cbits/inner
echo '#define DEPTH 40' >ropes/cbits/inner/deep.h
printf '#include "inner/deep.h"\nlong deep(long n) { return DEPTH + n; }\n' >ropes/cbits/deep.c
change 's|^  other-modules:|  c-sources:          cbits/deep.c\n&|' ropes/ropes.cabal

# Another folder with the same sources.
folder() { mkdir -p "$tmp/other/$1"; tar -C "$tmp/one" --exclude dist-newstyle -cf - . | tar -C "$tmp/other/$1" -xf -; cd "$tmp/other/$1" || exit 1; }

"$fhc" build all >"$tmp/first" 2>&1; code=$?
check "a first build compiles everything" 0 "Compiling Ropes.Table" bash -c "cat '$tmp/first'; exit $code"
folder two
export FHC_SHARE=off
check "without sharing, another folder compiles everything too" 0 "Ropes.Table" compiled
unset FHC_SHARE
cp -R dist-newstyle/fhc/exact "$tmp/alone"; rm -rf dist-newstyle
# GHC compiles Fast. Calls has a C header, and nobody knows what Secret reads.
check "with it, only what can't be shared" 0 "^compiled: Ropes.Calls Ropes.Fast ${quick}Ropes.Secret $" compiled
same() { (cd "$1" && find . -name "${2:-*.dyn_*}" -type f | sort) >"$tmp/files"; [ -s "$tmp/files" ] && while read -r f; do cmp "$1/$f" "dist-newstyle/fhc/exact/$f" || return 1; done <"$tmp/files"; }
check "all files are the same as without" 0 "" same "$tmp/alone"
check "the program runs" 0 "^first first 41$" "$fhc" run climb
check "then there is nothing to do" 0 "^Up to date$" "$fhc" build all

c_code() { rm -rf dist-newstyle; "$fhc" build all -v2; }
check "an object file of C code serves here, too" 0 "Compiling cbits/deep.c: done before" c_code
echo '#define DEPTH 41' >ropes/cbits/inner/deep.h
check "a changed header reaches C code" 0 "^first first 42$" "$fhc" run climb
echo '#define DEPTH 40' >ropes/cbits/inner/deep.h
check "what comes back needs no C compiler" 0 "Compiling cbits/deep.c: done before" "$fhc" build all -v2

echo "waste x = ()" >>ropes/strands/Ropes/Strand.hs
change '1s/^/{-# OPTIONS_GHC -Wunused-matches #-} /' ropes/strands/Ropes/Strand.hs
check "a changed module is compiled" 0 "^compiled: Ropes.Strand $" compiled
warning="^ropes/strands/Ropes/Strand.hs:[0-9]+:7: warning: .GHC-40910. .-Wunused-matches.$"
cp ropes/strands/Ropes/Strand.hs "$tmp/one/ropes/strands/Ropes/Strand.hs"
elsewhere() { (cd "$tmp/one" && "$fhc" build all >"$tmp/out" 2>&1 && ! grep Compiling "$tmp/out" && cat "$tmp/out"); }
check "elsewhere it isn't, but its warnings are shown" 0 "$warning" elsewhere
sed 's/LENGTH 40/LENGTH 42/' ropes/include/length.h >"$tmp/length.h"; cat "$tmp/length.h" >ropes/include/length.h
check "a changed header reaches CPP" 0 "Ropes.Macros" compiled
cp "$tmp/one/ropes/include/length.h" ropes/include/length.h
check "what comes back needs no compiler" 0 "^compiled: $" compiled
change 's/i \* i/i * i * i/' ropes/src/Ropes/Table.hs
check "changed code reaches the splices that run it" 0 "Ropes.Spliced" compiled
cp ropes/src/Ropes/Table.hs "$tmp/one/ropes/src/Ropes/Table.hs"
check "elsewhere neither is compiled again: the splices are kept with the code that they ran" 0 "" elsewhere

folder five
check "a further folder gets all that can be shared" 0 "^compiled: Ropes.Calls Ropes.Fast ${quick}Ropes.Secret $" compiled
change 's/i \* i \* i/i * i * i + 0/' ropes/src/Ropes/Table.hs
check "splices that came from another folder run again with changed code, and their module isn't compiled" 0 "^compiled: Ropes.Table $" compiled
cp ropes/src/Ropes/Table.hs "$tmp/one/ropes/src/Ropes/Table.hs"
cp -R dist-newstyle/fhc/exact "$tmp/changed"
folder six
check "that module is kept with the changed code, too" 0 "^compiled: Ropes.Calls Ropes.Fast ${quick}Ropes.Secret $" compiled
check "with the same object files" 0 "" same "$tmp/changed" '*.dyn_o'
check "and the same records of splices" 0 "" same "$tmp/changed" '*.splices'
change 's/i \* i + 0/i * i + 0 + 0/' ropes/src/Ropes/Table.hs
check "and its splices can run again there" 0 "^compiled: Ropes.Table $" compiled

# A change before anything was built in a folder: nothing fits, but most modules don't see the change.
folder seven
change 's/i \* i + 0/i * i + 0 + 0 + 0/' ropes/src/Ropes/Table.hs
check "with a changed function in a new folder, only its module is compiled" 0 "^compiled: Ropes.Calls Ropes.Fast ${quick}Ropes.Secret Ropes.Table $" compiled
folder eight
change 's/i \* i + 0/i * i + 0 + 0 + 0/; s/(table)/(table, unseen)/' ropes/src/Ropes/Table.hs; printf 'unseen :: Int\nunseen = 1\n' >>ropes/src/Ropes/Table.hs
change 's/^data Knot = .*/& | Tight/' ropes/src/Ropes/Knot.hs
check "with a new function and a changed type, only those that use the type" 0 "^compiled: Climb Ropes Ropes.Calls Ropes.End (Ropes.End )?Ropes.Fast Ropes.Knot ${quick}Ropes.Secret Ropes.Table $" compiled -v2
# fhc looks into object files only on Macs with Apple silicon.
mac && [ "$arch" = ArchAArch64 ] && check "what splices can run is known from the folder before: here it isn't what has changed" 0 "Ropes.Spliced: its splices can't run what has changed" cat "$tmp/out"
check "the program runs with all of them" 0 "^first first 41$" "$fhc" run climb
cp -R dist-newstyle/fhc/exact "$tmp/near"; rm -rf dist-newstyle
export FHC_SHARE=off
check "without sharing it compiles all" 0 "Ropes.Spliced" compiled
unset FHC_SHARE
check "to the same interface files" 0 "" same "$tmp/near" '*.dyn_hi'

# A warning names a type as it is in scope.
cd "$tmp/one" || exit 1
printf 'module Ropes.Made (make) where\ndata Stuff = Stuff\nmake :: Stuff\nmake = Stuff\n' >ropes/src/Ropes/Made.hs
printf '{-# OPTIONS_GHC -Wmissing-signatures #-}\nmodule Ropes.Maker (maker) where\nimport Ropes.Made\nmaker = make\n' >ropes/src/Ropes/Maker.hs
change 's/^\( *\)Ropes.Table$/&\n\1Ropes.Made\n\1Ropes.Maker/' ropes/ropes.cabal
check "a warning names a type that isn't in scope" 0 "maker :: Ropes.Made.Stuff$" "$fhc" build all
folder nine; change 's/(make)/(make, Stuff)/' ropes/src/Ropes/Made.hs
check "and is worded anew in a new folder where the type is in scope" 0 "maker :: Stuff$" "$fhc" build all
# What was said here about a module no longer holds when it comes back without a warning.
printf 'module Ropes.Taker (taker) where\nimport Ropes.Made\ntaker :: Stuff\ntaker = make\n' >ropes/src/Ropes/Taker.hs
change 's/^\( *\)Ropes.Maker$/&\n\1Ropes.Taker/' ropes/ropes.cabal
cp ropes/src/Ropes/Made.hs "$tmp/plain"; compiled >/dev/null
printf '{-# DEPRECATED make "use Stuff" #-}\n' >>ropes/src/Ropes/Made.hs
check "a function is deprecated" 0 "Taker.hs:4:9: warning: .GHC-68441" "$fhc" build all
cp "$tmp/plain" ropes/src/Ropes/Made.hs
check "a module that comes back without its warning is called compiled" 0 "^compiled: Ropes.Taker $" compiled
printf '{-# DEPRECATED make "use Stuff" #-}\n' >>ropes/src/Ropes/Made.hs; compiled >/dev/null
sed 's/(make, /(make, unseen, /' "$tmp/plain" >ropes/src/Ropes/Made.hs; printf 'unseen :: Int\nunseen = 1\n' >>ropes/src/Ropes/Made.hs
check "so it is beside a new function that it doesn't use" 0 "^compiled: Ropes.Made Ropes.Taker $" compiled

# With the same text an import can lead to another package's module, or to none.
mkdir -p "$tmp/moves/one/low/src" "$tmp/moves/one/high/src"; cd "$tmp/moves/one" || exit 1
echo 'packages: low high' >cabal.project
describe() { printf 'cabal-version: 3.0\nname: %s\nversion: 1.0\nlibrary\n  default-language: Haskell2010\n  hs-source-dirs: src\n  build-depends: base%s\n  exposed-modules: %s\n' "$1" "$3" "$2" >"$1/$1.cabal"; }
describe low "Low Mover" ""; describe high "High Higher" ", low"
echo 'module Low where' >low/src/Low.hs; printf 'module Mover where\ndata Move = Move deriving Show\n' >low/src/Mover.hs
printf 'module High where\nimport Low ()\nimport Mover (Move(..))\nhigh :: Move\nhigh = Move\n' >high/src/High.hs
printf 'module Higher where\nimport High\nhigher :: String\nhigher = show high\n' >high/src/Higher.hs
for d in two three; do cp -R . "$tmp/moves/$d"; done
check "a project of two packages" 0 "^compiled: High Higher Low Mover $" compiled
cd "$tmp/moves/two" || exit 1; describe low Low ""; describe high "High Higher Mover" ", low"; mv low/src/Mover.hs high/src/
check "in another folder a module has moved to the other package: those that see it are compiled again" 0 "^compiled: High Higher Mover $" compiled
cp -R dist-newstyle/fhc/exact "$tmp/moved"; rm -rf dist-newstyle
export FHC_SHARE=off
check "without sharing it compiles all of these" 0 "^compiled: High Higher Low Mover $" compiled
unset FHC_SHARE
check "to the same files" 0 "" same "$tmp/moved"
cd "$tmp/moves/three" || exit 1; describe low Low ""; rm low/src/Mover.hs
check "in a third folder the module is gone: what imports it can't be compiled" 1 "High.hs:3:1: error: .GHC-87110." "$fhc" build all

# A header can stand in front of the one that was found somewhere else. The C code that a module brings along is made with headers, too, and a module can ask whether there is one.
mkdir -p "$tmp/heads/one/app" "$tmp/heads/one/near" "$tmp/heads/one/far" "$tmp/heads/one/c"; cd "$tmp/heads/one" || exit 1
echo 'packages: .' >cabal.project; touch near/other.h
printf 'cabal-version: 3.0\nname: heads\nversion: 1.0\nexecutable heads\n  default-language: Haskell2010\n  hs-source-dirs: app\n  main-is: Main.hs\n  other-modules: Asks Code Words\n  include-dirs: near far\n  c-sources: c/deep.c\n  build-depends: base\n' >heads.cabal
printf '{-# LANGUAGE CPP #-}\n#include "words.h"\nmodule Words where\nsaid :: String\nsaid = WORDS\n' >app/Words.hs; echo '#define WORDS "far"' >far/words.h
printf '{-# LANGUAGE CPP #-}\nmodule Asks where\nasks :: String\n#if __has_include("asks.h")\nasks = "there"\n#else\nasks = "none"\n#endif\n' >app/Asks.hs
printf '{-# LANGUAGE CApiFFI #-}\nmodule Code where\nimport Foreign.C.Types\nforeign import capi "code.h value CODE" code :: CInt\n' >app/Code.hs; echo '#define CODE 1' >far/code.h
printf '#include "deep.h"\nlong deep(void) { return DEEP; }\n' >c/deep.c; echo '#define DEEP 2' >far/deep.h
printf 'module Main where\nimport Asks\nimport Code\nimport Words\nforeign import ccall "deep" deep :: IO Int\nmain :: IO ()\nmain = deep >>= \\n -> putStrLn (unwords [said, asks, show code, show n])\n' >app/Main.hs
for d in two three four; do cp -R . "$tmp/heads/$d"; done
check "a project with headers" 0 "^far none 1 2$" "$fhc" run -v0 heads
echo '#define WORDS "near"' >near/words.h; echo '#define CODE 3' >far/code.h
check "a header in front of the one that was found is noticed, and a changed one for the C code of a module" 0 "^near none 3 2$" "$fhc" run -v0 heads
cd "$tmp/heads/two" || exit 1
check "with the same headers all serves elsewhere but the module that asks for one" 0 "^compiled: Asks $" compiled
cd "$tmp/heads/three" || exit 1; echo '#define WORDS "beside"' >app/words.h; echo '#define CODE 4' >near/code.h; echo '#define DEEP 5' >c/deep.h; touch near/asks.h
check "with others in front of them nothing does" 0 "^beside there 4 5$" "$fhc" run -v0 heads
cd "$tmp/heads/four" || exit 1; echo '#define CODE 6' >far/code.h
check "nor does a module's C code with another header" 0 "^far none 6 2$" "$fhc" run -v0 heads

# When a machine goes down without warning, its newest files may have their names and sizes, but zeros inside. FHC_STARTED=SECONDS is when it started again.
mkdir -p "$tmp/crash/one"; cd "$tmp/crash/one" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 3.0\nname: crash\nversion: 1\nexecutable crash\n  default-language: Haskell2010\n  main-is: Main.hs\n  other-modules: Count\n  build-depends: base\n' >crash.cabal
printf 'module Count where\ncount :: Int\ncount = 7\n' >Count.hs; printf 'module Main where\nimport Count\nmain = print count\n' >Main.hs
cp -R . "$tmp/crash/two"; touch "$tmp/before"; "$fhc" build all -v0
zeros() { for f in "$@"; do cp -p "$f" "$tmp/old"; head -c "$(wc -c <"$tmp/old")" /dev/zero >"$f"; touch -r "$tmp/old" "$f"; done; }
zeros $(find "$FHC_CACHE/modules" dist-newstyle/fhc/exact dist-newstyle/fhc/o0 -type f -size +0 -newer "$tmp/before")
later=$(($(date +%s) + 60))
check "what a machine lost when it went down is made again" 0 "^7$" env FHC_STARTED=$later "$fhc" run -v0 crash
check "after another start, when nothing was lost, all is there" 0 "^Up to date$" env FHC_STARTED=$((later + 100)) "$fhc" build all
cd "$tmp/crash/two" || exit 1
check "and no other folder gets a damaged file" 0 "^7$" env FHC_STARTED=$((later + 100)) "$fhc" run -v0 crash

folder three; echo second >ropes/word.txt
check "splices that read a file run again if it is another one" 0 "^compiled: Ropes.Calls Ropes.Fast ${quick}Ropes.Secret Ropes.Word $" compiled
check "and get its content" 0 "^second second 41$" "$fhc" run climb
for f in "$FHC_CACHE"/modules/*/*/*.o; do echo damaged >"$f"; done
folder four
check "damaged files are of no use" 0 "Ropes.Table" compiled
check "nor do they reach a program" 0 "^first first 41$" "$fhc" run climb
[ $failures = 0 ] && echo "All checks passed." || { echo "$failures checks failed."; exit 1; }
