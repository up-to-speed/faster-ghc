#!/bin/bash
# The exact compiler in the driver: its files and those of `ghc -c` for the project `exact` must be the same, and each must take the other's.
# Needs what run.sh needs.
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
fhc=${FHC_PROGRAM:-$root/out/fhc}
tmp=$(mktemp -d) && tmp=$(cd "$tmp" && pwd -P) || exit 1
# Without shared modules: with them, a second run of this test would find what the first one compiled.
export FHC_CACHE=${FHC_CACHE:-$tmp/cache} FHC_COMPILER=exact FHC_SHARE=off
# A home folder of their own: cabal and fhc write logs, stores and caches there. It has a copy of the package index.
mkdir -p "$tmp/home/.cache/cabal" "$tmp/home/.config"
if [ -d "$HOME/.cache/cabal/packages" ]; then cp -cR "$HOME/.cache/cabal/packages" "$tmp/home/.cache/cabal/packages"; fi
export HOME=$tmp/home FHC_PACKAGES=plain
cp -R "$here/exact" "$tmp/exact"; cd "$tmp/exact" || exit 1
trap '"$fhc" clean; rm -rf "$tmp"' EXIT
failures=0
out=dist-newstyle/fhc/exact

# check NAME EXIT-STATUS PATTERN COMMAND…: PATTERN has to match the output; `!X` means X must not.
check() {
    local name=$1 want=$2 pattern=$3 text code good=1
    shift 3
    text=$("$@" 2>&1); code=$?
    [ "$code" = "$want" ] || good=0
    if [ "${pattern#!}" != "$pattern" ]; then grep -Eq -- "${pattern#!}" <<<"$text" && good=0
    else grep -Eq -- "$pattern" <<<"$text" || good=0; fi
    if [ $good = 1 ]; then echo "ok      $name"; else
        failures=$((failures + 1))
        echo "FAILED  $name: exit status $code, wanted $want and /$pattern/ in:"; sed 's/^/        /' <<<"$text" | tail -${LINES_SHOWN:-15}
    fi
}
# The interface and object files that a build left, in a folder of their own.
keep() { rm -rf "$tmp/$1"; mkdir "$tmp/$1"; (cd $out && find . -name '*.dyn_*' ! -name '*.splices' ! -name '*.runs' -type f | cpio -pdm --quiet "$tmp/$1"); }
# compare KEPT PATTERN COMMAND: runs a command on each of GHC's files $1 and the one in KEPT, $2. There have to be as many of both.
compare() {
    local one=$1 pattern=$2 files
    files=$(cd "$tmp/ghc" && find . -name "$pattern" | sort)
    [ "$files" ] && [ "$files" = "$(cd "$tmp/$one" && find . -name "$pattern" | sort)" ] || { echo "not the same files"; return 1; }
    for f in $files; do bash -c "$3" compare "$tmp/ghc/$f" "$tmp/$one/$f" || { echo "$f"; return 1; }; done
}

"$fhc" build all >"$tmp/first" 2>&1; code=$?
check "a first build works" 0 "Linking" bash -c "cat '$tmp/first'; exit $code"
check "GHC compiles the module that asks for what only GHC has" 0 "^GHC compiles ropes/src/Ropes/Fast.hs: it asks for -fregs-graph\.$" cat "$tmp/first"
check "and no others, although one has splices" 0 "^1$" grep -c "^GHC compiles" "$tmp/first"
check "a module that asks for -O2 gets it" 0 "Quick_zdwmean" nm $out/ropes-0.3-inplace/Ropes/Quick.dyn_o
check "C code of foreign declarations gets its header" 0 "ropes_pull" grep -r --include=Calls_stub.h ropes_pull dist-newstyle/fhc
check "no server is needed" 1 "" test -e dist-newstyle/fhc/server
check "the program runs" 0 "^\[4,3,1\]$" "$fhc" run climb
check "hs-boot files get their files" 0 "" ls $out/ropes-0.3-inplace/Ropes/End.dyn_hi-boot $out/ropes-0.3-inplace/Ropes/End.dyn_o-boot
check "then there is nothing to do" 0 "^Up to date$" "$fhc" build all
keep ours

echo "-- a comment" >>ropes/src/Ropes/Table.hs
check "what splices ran and what depends on it by its interface only: a comment changes neither" 0 "!Compiling Ropes.Spliced" "$fhc" build all
sed -i '' 's/(table)/(table, other)/; s/^-- a comment$/other = ()/' ropes/src/Ropes/Table.hs
at_once() { "$fhc" build all >"$tmp/out" && grep "Compiling Ropes.Fast" "$tmp/out" && ! grep "^GHC compiles" "$tmp/out"; }
check "GHC gets its modules at once when only their imports have changed" 0 "" at_once
sed -i '' 's/i \* i/i * i * i/' ropes/src/Ropes/Table.hs
check "changed code reaches the splices that run it" 0 "Compiling Ropes.Spliced" "$fhc" build all
sed -i '' 's/i \* i \* i/i * i * i + 0/' ropes/src/Ropes/Table.hs
same_again() { "$fhc" build all -v2 >"$tmp/out" 2>&1 && ! grep "Compiling Ropes.Spliced" "$tmp/out" && cat "$tmp/out"; }
check "a module whose splices give the same with changed code isn't compiled" 0 "Ropes.Spliced: splices give the same again" same_again
keep same; "$fhc" clean; "$fhc" build all >"$tmp/out" 2>&1
check "its files are what they would be otherwise" 0 "" bash -c "for f in dyn_hi dyn_o; do cmp '$tmp/same/ropes-0.3-inplace/Ropes/Spliced.'\$f $out/ropes-0.3-inplace/Ropes/Spliced.\$f || exit 1; done"
sed -i '' 's/+ 0/+ 0 + 0/; s/^import Language.Haskell.TH$/&; import Ropes.Literate ()/' ropes/src/Ropes/Table.hs
check "it is if that code may need other modules now" 0 "Compiling Ropes.Spliced" "$fhc" build all
check "whose code its interface names" 0 "^1$" grep -ac "Ropes/Literate.dyn_o" $out/ropes-0.3-inplace/Ropes/Spliced.dyn_hi
sed -i '' 's/; import Ropes.Literate ()//; s/i \* i \* i + 0 + 0/i * i/; s/(table, other)/(table)/; /^other = ()$/d' ropes/src/Ropes/Table.hs
sed -i '' 's/LENGTH 40/LENGTH 42/' ropes/include/length.h
check "a changed header reaches CPP" 0 "Compiling Ropes.Macros" "$fhc" build all
sed -i '' 's/LENGTH 42/LENGTH 40/' ropes/include/length.h
echo "wrong = not 'x'" >>ropes/strands/Ropes/Strand.hs
check "GHC words an error, with the path from the project's directory" 1 "^ropes/strands/Ropes/Strand.hs:[0-9:-]+: error: \[GHC-83865\]" "$fhc" build all
check "the broken component is named" 1 "Failed to build" "$fhc" build all
sed -i '' '$d' ropes/strands/Ropes/Strand.hs
check "the build is good again" 0 "!rror" "$fhc" build all
sed -i '' '1s/^/{-# OPTIONS_GHC -Wunused-matches #-} /' ropes/strands/Ropes/Strand.hs; echo "waste x = ()" >>ropes/strands/Ropes/Strand.hs
warned() { "$fhc" build all >"$tmp/out" 2>&1 && ! grep "^GHC compiles" "$tmp/out" && cat "$tmp/out"; }
check "a warning needs no GHC, and has the path from the project's directory" 0 "^ropes/strands/Ropes/Strand.hs:[0-9]+:7: warning: \[GHC-40910\] \[-Wunused-matches\]$" warned
sed -i '' '1s/^{-# OPTIONS_GHC -Wunused-matches #-} //; $d' ropes/strands/Ropes/Strand.hs

# `script` gives a program a terminal.
at_terminal() { TERM=xterm script -q /dev/null "$@" </dev/null | tr -d '\r' | grep $'\e'; }
same_colours() { at_terminal "$fhc" build all | sed 's|ropes/src|src|' >"$tmp/colours"; (cd ropes && at_terminal ghc -fno-code src/Ropes/Calls.hs) | diff "$tmp/colours" - && cat "$tmp/colours"; }
echo "wrong = not 'x'" >>ropes/src/Ropes/Calls.hs
check "at a terminal errors have GHC's colours" 0 "31merror" same_colours
sed -i '' '$d' ropes/src/Ropes/Calls.hs

# What is new in an interface concerns only the modules that see it. The others get its hashes, so their interface files are those of a build from nothing.
cat >ropes/src/Ropes/Asked.hs <<'END'
{-# LANGUAGE PatternSynonyms, TypeFamilies #-}
module Ropes.Asked where
data Asked = Asked Int
another :: Int
another = 5
pattern Any :: Asked
pattern Any <- Asked _
infixr 5 :|
pattern (:|) :: Int -> [Int] -> [Int]
pattern x :| xs = x : xs
class Long a where { type Length a; long :: a -> Length a }
instance Long Int where { type Length Int = Int; long = id }
instance {-# OVERLAPPABLE #-} Long a => Long [a] where { type Length [a] = [Length a]; long = map long }
instance Long [Int] where { type Length [Int] = [Length Int]; long = map long }
longer :: Int -> Length Int
longer n = long (n + 1)
END
cat >ropes/src/Ropes/Asks.hs <<'END'
{-# LANGUAGE TemplateHaskell #-}
{-# OPTIONS_GHC -Wincomplete-patterns #-}
-- | Its splices use names that don't stand here.
module Ropes.Asks (count, five, six, seven) where
import Language.Haskell.TH
import Language.Haskell.TH.Syntax (lift)
import Ropes.Asked
import Ropes.Table
count, five :: Int
count = $(do Just n <- lookupTypeName ("As" ++ "ked"); TyConI (DataD _ _ _ _ cs _) <- reify n; lift (length cs))
five = $(varE (mkName ("ano" ++ "ther")))
six :: Asked -> [Length Int]
six a = case a of Any -> long (6 :| 6 :| [])
seven :: Integer
seven = toInteger (longer 6)
END
sed -i '' 's/^import Ropes.End$/import Ropes.End; import Ropes.Asks ()/' ropes/src/Ropes.hs
check "a pattern synonym alone doesn't cover a type" 0 "Wincomplete-patterns" "$fhc" build all
# The modules that a build compiles
compiled() { "$fhc" build all -v2 >"$tmp/out" 2>&1; code=$?; grep -o '\] Compiling [A-Za-z0-9.]*' "$tmp/out" | sed 's/.* //' | sort | tr '\n' ' '; [ $code = 0 ] || cat "$tmp/out"; return $code; }
sed -i '' 's/(table)/(table, unseen)/' ropes/src/Ropes/Table.hs; printf 'unseen :: Int\nunseen = 1\n' >>ropes/src/Ropes/Table.hs
check "a new function concerns only its module" 0 "^Ropes.Table $" compiled
printf 'more :: Int\nmore = 1\n' >>ropes/src/Ropes/Asked.hs
check "also if splices ask about another name there" 0 "^Ropes.Asked $" compiled
printf '\nunseen :: Int\nunseen = 1\n' >>ropes/src/Ropes/Macros.hs; sed -i '' 's/(ropeLength)/(ropeLength, unseen)/' ropes/src/Ropes/Macros.hs
check "one that exports the whole module is compiled, and those that import that one aren't" 0 "^Ropes Ropes.Macros $" compiled
sed -i '' 's/^data Knot = .*/& | Tight/' ropes/src/Ropes/Knot.hs
check "a changed type concerns those that use it" 0 "^Climb Ropes Ropes.End (Ropes.End )?Ropes.Knot $" compiled
sed -i '' 's/(Knot (..), knots)/(Knot (..), knots, loose)/' ropes/src/Ropes/Knot.hs; printf '\nloose :: Int\nloose = 1\n' >>ropes/src/Ropes/Knot.hs
check "a new function doesn't concern another package that uses the module, nor one that exports the whole of another module" 0 "^Ropes.Knot $" compiled
sed -i '' 's/^loose :: Int$/loose :: Integer/' ropes/src/Ropes/Knot.hs
check "nor does another type of something that it doesn't use" 0 "^Ropes.Knot $" compiled
keep seen; "$fhc" clean; "$fhc" build all >"$tmp/out" 2>&1; keep anew
for f in $(cd "$tmp/anew" && find . -name '*.dyn_hi*' | sort); do cmp "$tmp/seen/$f" "$tmp/anew/$f" || echo "$f differs"; done >"$tmp/differ" 2>&1
check "the interface files are those of a build from nothing" 0 "" bash -c "cat '$tmp/differ'; test ! -s '$tmp/differ'"
sed -i '' 's/^data Asked = .*/& | More/' ropes/src/Ropes/Asked.hs
check "a splice that asks about a type sees that it has changed" 0 "^Ropes.Asked Ropes.Asks $" compiled
# `ghc --make` misses all of these.
printf '{-# COMPLETE Any #-}\n' >>ropes/src/Ropes/Asked.hs
check "a COMPLETE pragma reaches the modules that match on the type" 0 "Ropes.Asked Ropes.Asks " compiled
check "and takes their warnings away" 0 "!Wincomplete-patterns" cat "$tmp/out"
sed -i '' 's/{-# OVERLAPPABLE #-} //' ropes/src/Ropes/Asked.hs
check "instances that may no longer overlap are an error where they are used" 1 "Overlapping instances for Long \[Int\]" compiled
sed -i '' 's/^instance Long a/instance {-# OVERLAPPABLE #-} Long a/; s/^infixr 5/infixl 5/' ropes/src/Ropes/Asked.hs
check "so is a pattern synonym with another fixity" 1 "Ropes/Asks.hs:.*GHC-83865" compiled
sed -i '' 's/^infixl 5/infixr 5/; s/Length Int = Int; long = id/Length Int = Bool; long = even/' ropes/src/Ropes/Asked.hs
check "and an associated type that is another one now" 1 "No instance for .Integral Bool" compiled
sed -i '' 's/Length Int = Bool; long = even/Length Int = Int; long = id/' ropes/src/Ropes/Asked.hs
sed -i '' 's/unseen)/unseen, another)/' ropes/src/Ropes/Table.hs; printf 'another :: Int\nanother = 1\n' >>ropes/src/Ropes/Table.hs
check "a name that a splice makes can become ambiguous" 1 "Ambiguous occurrence" compiled
sed -i '' 's/, another)/)/' ropes/src/Ropes/Table.hs
check "and be right again" 0 "" compiled
sed -i '' 's/; import Ropes.Asks ()//' ropes/src/Ropes.hs; rm ropes/src/Ropes/Ask*.hs
sed -i '' 's/(table, unseen)/(table)/; /^unseen/d; /^another/d' ropes/src/Ropes/Table.hs
sed -i '' 's/, unseen)/)/; /^unseen/d' ropes/src/Ropes/Macros.hs; sed -i '' '$d' ropes/src/Ropes/Macros.hs
sed -i '' 's/ | Tight$//; s/, loose)/)/; /^loose/d' ropes/src/Ropes/Knot.hs; sed -i '' '$d' ropes/src/Ropes/Knot.hs
for f in Table Macros Knot; do cmp "$here/exact/ropes/src/Ropes/$f.hs" ropes/src/Ropes/$f.hs || { echo "FAILED  $f.hs isn't what it was"; failures=$((failures + 1)); }; done

# The splices of these modules run code of the second one, and none of the first: the third and the last module's `size`, and the fourth one's `kind`.
printf 'module Ropes.Deeper (deeper) where\ndeeper :: Int\ndeeper = 1\n' >ropes/src/Ropes/Deeper.hs
printf 'module Ropes.Deep (size, kind, more) where\nimport Ropes.Deeper\nsize, kind, more :: Int\nsize = 2\nkind = 1\nmore = deeper\n' >ropes/src/Ropes/Deep.hs
cat >ropes/src/Ropes/Link1.hs <<'END'
{-# LANGUAGE TemplateHaskell #-}
module Ropes.Link1 (one) where
import Language.Haskell.TH.Syntax (lift)
import Ropes.Deep
one :: Int
one = $(lift size)
END
cat >ropes/src/Ropes/Link2.hs <<'END'
{-# LANGUAGE TemplateHaskell #-}
module Ropes.Link2 (two) where
import Ropes.Deep
import Ropes.Link1
two :: $(if kind == 1 then [t| Int |] else [t| Integer |])
two = fromIntegral one
END
cat >ropes/src/Ropes/Link3.hs <<'END'
{-# LANGUAGE TemplateHaskell #-}
module Ropes.Link3 (three) where
import Language.Haskell.TH.Syntax (lift)
import Ropes.Deep
import Ropes.Link2
three :: Int
three = $(lift (length (filter even [1 .. 1000000 * size]))) + fromIntegral two
END
sed -i '' 's/^import Ropes.End$/import Ropes.End; import Ropes.Link3 ()/' ropes/src/Ropes.hs
"$fhc" build all >/dev/null 2>&1
sed -i '' 's/^deeper = 1/deeper = 1 + 0/' ropes/src/Ropes/Deeper.hs
check "splices don't run again for code that only other functions use" 0 "^Ropes.Deeper $" compiled
check "none at all" 0 "^3$" grep -c "Ropes.Link[123]: its splices can't run what has changed" "$tmp/out"
sed -i '' 's/^size = 2/size = 1 + 1/' ropes/src/Ropes/Deep.hs
check "splices give the same with changed code of a module far below" 0 "^Ropes.Deep $" compiled
check "those that can run it run again" 0 "^2$" grep -c "Ropes.Link[13]: splices give the same again" "$tmp/out"
check "and the others don't" 0 "Ropes.Link2: its splices can't run what has changed" cat "$tmp/out"
printf 'unseen :: Int\nunseen = size + kind\n' >>ropes/src/Ropes/Deep.hs
check "nor do any with a new function that they can't run" 0 "^Ropes.Deep $" compiled
check "none of them" 0 "^3$" grep -c "Ropes.Link[123]: its splices can't run what has changed" "$tmp/out"
sed -i '' 's/^kind = 1/kind = 2/' ropes/src/Ropes/Deep.hs
check "one that makes something else now concerns those above it" 0 "^Ropes.Deep Ropes.Link2 Ropes.Link3 $" compiled
check "and not one that can't run it" 0 "Ropes.Link1: its splices can't run what has changed" cat "$tmp/out"
keep seen; "$fhc" clean; "$fhc" build all >"$tmp/out" 2>&1; keep anew
for f in $(cd "$tmp/anew" && find . -name 'Link*.dyn_hi' -o -name 'Deep.dyn_hi' | sort); do cmp "$tmp/seen/$f" "$tmp/anew/$f" || echo "$f differs"; done >"$tmp/differ" 2>&1
check "their interface files are those of a build from nothing, too" 0 "" bash -c "cat '$tmp/differ'; test ! -s '$tmp/differ'"
sed -i '' 's/; import Ropes.Link3 ()//' ropes/src/Ropes.hs; rm ropes/src/Ropes/Deep*.hs ropes/src/Ropes/Link?.hs

mkdir ropes/src/Extra; echo "module Extra.More where" >ropes/src/Extra/More.hs
sed -i '' 's/^import Ropes.End$/import Ropes.End; import Extra.More ()/' ropes/src/Ropes.hs
check "a new module is compiled" 0 "Compiling Extra.More" "$fhc" build all
sed -i '' 's/; import Extra.More ()//' ropes/src/Ropes.hs; rm -r ropes/src/Extra
"$fhc" build all >/dev/null 2>&1
check "the files of a removed module go" 1 "" test -e $out/ropes-0.3-inplace/Extra/More.dyn_hi
keep again

# The same places, or the paths in the files would differ.
"$fhc" clean
check "GHC can compile every module by itself" 0 "Linking" env FHC_COMPILER=ghc-modules "$fhc" build all
keep ghc
check "that program runs too" 0 "^\[4,3,1\]$" env FHC_COMPILER=ghc-modules "$fhc" run climb
for one in ours again; do
    # Numbers in local labels may differ, and so may the hashes of object files, which are in the interfaces of modules whose splices ran them.
    check "all interface files are GHC's ($one)" 0 "" compare $one '*.dyn_hi*' 'shown() { ghc --show-iface "$1" | grep -v "^addDependentFile .*dyn_o\|^  interface hash:"; }; cmp -s "$1" "$2" || { shown "$1" | grep "^addDependentFile"; diff <(shown "$1") <(shown "$2"); }'
    check "all object files have GHC's symbols ($one)" 0 "" compare $one '*.dyn_o' 'diff <(nm -gj "$1") <(nm -gj "$2") && diff <(size "$1" | cut -f 1-5) <(size "$2" | cut -f 1-5)'
done

# With cabal one run of GHC compiles the library, and `End` comes before `Early`. By then GHC has the module itself, so that is what an import of its hs-boot file means.
printf 'module Ropes.Early (early) where\nimport {-# SOURCE #-} Ropes.End\nearly :: End -> Int\nearly = ends\n' >ropes/src/Ropes/Early.hs
sed -i '' 's/^import Ropes.End$/import Ropes.End; import Ropes.Early ()/' ropes/src/Ropes.hs
hash_in() { ghc --show-iface "$out/ropes-0.3-inplace/Ropes/$1.dyn_hi" | sed -n "s/^$2 \([0-9a-f]*\).*/\1/p"; }
at_hand() { "$fhc" build all && [ "$(hash_in Early 'import .*:Ropes.End')" = "$(hash_in End '  ABI hash:')" ]; }
check "an import of an hs-boot file means the module if GHC has compiled that before" 0 "Compiling Ropes.Early" at_hand
sed -i '' 's/; import Ropes.Early ()//' ropes/src/Ropes.hs; rm ropes/src/Ropes/Early.hs

# GHC would need a library of the unit whose code a splice runs; its object files are enough for fhc.
sed -i '' 's/^module Climb/{-# LANGUAGE TemplateHaskell #-}\nmodule Climb/; s/show total,/show total, $(pure (LitE (StringL (show total)))),/; s/^import Ropes (total)/import Language.Haskell.TH (Exp (..), Lit (..)); import Ropes (total)/' climb/src/Climb.hs
sed -i '' 's/base, ropes, ropes:strands/base, ropes, ropes:strands, template-haskell/' climb/climb.cabal
check "a splice can run code of another package" 0 "!^GHC compiles this project" "$fhc" build all
one_total() { [ "$("$fhc" run climb | head -2 | sort -u | grep -c .)" = 1 ]; }
check "and gets its value" 0 "" one_total

# All code is loaded that an object file refers to, whether the splice can run it or not, and the interface names these files.
printf 'module Ropes.Lone (lone) where\nlone :: Int\nlone = 1\n' >ropes/src/Ropes/Lone.hs
printf 'module Ropes.Plain (plain, other) where\nimport Ropes.Lone\nplain, other :: Int\nplain = 5\nother = 1\n' >ropes/src/Ropes/Plain.hs
mkdir climb/src/Climb
printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Climb.Count (count) where\nimport Language.Haskell.TH.Syntax (lift)\nimport Ropes.Plain (plain)\ncount :: Int\ncount = $(lift plain)\n' >climb/src/Climb/Count.hs
sed -i '' 's/^import Ropes.Strand$/import Ropes.Strand; import Climb.Count ()/' climb/src/Climb.hs
sed -i '' 's/^  exposed-modules:    Ropes$/  exposed-modules:    Ropes Ropes.Plain/' ropes/ropes.cabal
other() { sed -i '' "s/^other = .*/other = $1/" ropes/src/Ropes/Plain.hs; "$fhc" build all -v2; }
# What a splice can run is looked up when such code changes for the first time, here by the changes to 2 and to `lone + 0`.
"$fhc" build all >/dev/null 2>&1
other 2 >"$tmp/out" 2>&1
check "the splices of another package run again if nobody knows what they can run" 0 "Climb.Count: splices give the same again" cat "$tmp/out"
check "they don't for another function's code in the same file" 0 "Climb.Count: its splices can't run what has changed" other 4
for value in lone 3; do
    other $value >"$tmp/out" 2>&1; keep seen; "$fhc" clean; "$fhc" build all >/dev/null 2>&1; keep anew
    check "they do if it refers to other files now (other = $value)" 0 "The splices of Climb.Count run again: .*Plain.dyn_o refers to code of other modules now" cat "$tmp/out"
    check "and the interface names the right ones" 0 "" cmp "$tmp/seen/climb-1-inplace/Climb/Count.dyn_hi" "$tmp/anew/climb-1-inplace/Climb/Count.dyn_hi"
    check "$([ $value = lone ] && echo with || echo without) the file of the function's module" $([ $value = lone ]; echo $?) "" grep -q "Lone.dyn_o" "$tmp/seen/climb-1-inplace/Climb/Count.dyn_hi"
    other "$value + 0" >/dev/null 2>&1
done
sed -i '' 's/; import Climb.Count ()//' climb/src/Climb.hs; sed -i '' 's/ Ropes.Plain$//' ropes/ropes.cabal; rm -r climb/src/Climb ropes/src/Ropes/Lone.hs ropes/src/Ropes/Plain.hs
"$fhc" build all >/dev/null 2>&1

sed -i '' 's/^total = /total = 1 + /' ropes/src/Ropes.hs
check "changed code reaches the splices of other packages" 0 "Compiling Climb" "$fhc" build all
check "which get the new value" 0 "" one_total
sed -i '' 's/^module Climb/{-# OPTIONS_GHC -fregs-graph #-}\nmodule Climb/' climb/src/Climb.hs
check "GHC compiles such a module alone if it has to" 0 "^GHC compiles climb/src/Climb.hs: " "$fhc" build all
check "and gets the value too" 0 "" one_total
sed -i '' 's/^total = /total = 1 + /' ropes/src/Ropes.hs
check "changed code reaches the splices that GHC runs" 0 "Compiling Climb" "$fhc" build all
check "which get the new value" 0 "" one_total

# An option of a component that only GHC knows.
sed -i '' 's/^  main-is: .*/&\n  ghc-options:      -fregs-graph/' climb/climb.cabal
by_ghc() { python3 -I -c 'import json; print(*sorted(m["unit"].split("-")[0] + ":" + m["name"] for m in json.load(open("dist-newstyle/fhc/exact/notes.json"))["modules"] if m["refused"]))'; }
check "GHC compiles a component with such an option" 0 "^GHC compiles climb-1-inplace-climb: it is compiled with -fregs-graph\.$" "$fhc" build all
check "and fhc the others" 0 "^climb:Climb climb:Main ropes:Ropes.Fast$" by_ghc
printf '\n-- a comment\n' >>climb/exe/Main.hs
check "the next builds don't say it again" 0 "!^GHC compiles" "$fhc" build all
sed -i '' '/^  ghc-options:      -fregs-graph$/d' climb/climb.cabal
"$fhc" build all >/dev/null 2>&1
check "fhc compiles it again without the option" 0 "^climb:Climb ropes:Ropes.Fast$" by_ghc

# A module with splices starts as soon as the interfaces are there, and waits for the code that its splices need. That of 2000 functions takes a while.
{ echo "module Ropes.Long where"; for i in $(seq 2000); do echo "long$i :: Int -> Int"; echo "long$i n = if n > $i then n * $i else long$i (n + $i)"; done; } >ropes/src/Ropes/Long.hs
printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Ropes.Short where\nimport Language.Haskell.TH.Syntax (lift)\nimport Ropes.Long (long7)\nshort :: Int\nshort = $(lift (long7 8))\n' >ropes/src/Ropes/Short.hs
sed -i '' 's/^import Ropes.End$/import Ropes.End; import Ropes.Short ()/' ropes/src/Ropes.hs
# Now and then the machine has the code ready first. Then it is made anew.
waits_for_code() {
    local n
    for n in 1 2 3 4 5; do
        "$fhc" build all -v2 >$tmp/waits.txt 2>&1 || { cat $tmp/waits.txt; return 1; }
        grep -qE "Ropes.Short: .* and for code [0-9]{4,} us$" $tmp/waits.txt && break
        printf 'other%s :: Int\nother%s = %s\n' $n $n $n >>ropes/src/Ropes/Long.hs
    done
    cat $tmp/waits.txt
}
check "a splice waits for code that is still being made" 0 "Ropes.Short: .* and for code [0-9]{4,} us$" waits_for_code
sed -i '' '1s/^/{-# OPTIONS_GHC -fregs-graph #-}/' ropes/src/Ropes/Short.hs; printf 'more :: Int\nmore = 1\n' >>ropes/src/Ropes/Long.hs
check "and so does GHC" 0 "^GHC compiles ropes/src/Ropes/Short.hs: it asks for -fregs-graph" "$fhc" build all
printf 'most :: Int\nmost = 2\n' >>ropes/src/Ropes/Long.hs
check "also when it gets the module at once" 0 "Compiling Ropes.Short" "$fhc" build all
# Neither fhc's code generator nor GHC's can do this. By then others wait for the module's code, because its interface was there.
cat >ropes/src/Ropes/Long.hs <<'END'
{-# LANGUAGE MagicHash, UnboxedTuples #-}
module Ropes.Long where
import GHC.Exts
long7 :: Int -> Int
long7 (I# n) = case unpackFloatX4# (broadcastFloatX4# (int2Float# n)) of (# a, _, _, _ #) -> I# (float2Int# a)
END
sed -i '' '1s/^{-# OPTIONS_GHC -fregs-graph #-}//' ropes/src/Ropes/Short.hs
for lanes in 1 8; do
    "$fhc" build all -v2 -j$lanes >"$tmp/out" 2>&1; code=$?
    check "a module waits in vain for code that can't be made (-j$lanes)" 0 "Compiling Ropes.Short" cat "$tmp/out"
    check "GHC says why, and the build ends" 1 "^\s+SIMD vector instructions require the LLVM back-end" bash -c "cat '$tmp/out'; exit $code"
    check "the module that waited isn't left to GHC" 0 "!GHC compiles ropes/src/Ropes/Short.hs" cat "$tmp/out"
    echo "-- again" >>ropes/src/Ropes/Long.hs
done
printf 'module Ropes.Long where\nlong7 :: Int -> Int\nlong7 = (* 7)\n' >ropes/src/Ropes/Long.hs
check "then the build is good again" 0 "Compiling Ropes.Short" "$fhc" build all

# The splices of two packages run at the same time, each in the directory of its package: they wait for each other, and read a file that only that directory has.
# If they do input or output, their threads are there, too; then they take turns.
meeting() { # MODULE ME THE-OTHER PACKAGE
    cat <<END
{-# LANGUAGE TemplateHaskell #-}
module $1 (met, read') where
import Control.Concurrent
import Control.Exception
import Language.Haskell.TH.Syntax (lift, runIO)
import System.IO.Unsafe (unsafePerformIO)
met, read' :: String
met = \$(
  let wait :: Int -> IO String
      wait n = try (readFile "$tmp/meet/$3") >>= \r -> case r of
        Right _ -> pure "together in "
        Left e | n == 0 -> pure (const "alone in " (e :: IOException))
               | otherwise -> threadDelay 10000 >> wait (n - 1)
  in lift (unsafePerformIO (writeFile "$tmp/meet/$2" "" >> ((++) <\$> wait 1000 <*> ((!! 1) . lines <\$> readFile "$4.cabal")))))
read' = \$(lift =<< runIO (do
  v <- newEmptyMVar
  _ <- forkIO (readFile "$4.cabal" >>= \s -> putMVar v ("read by a thread: " ++ lines s !! 2))
  takeMVar v))
END
}
mkdir "$tmp/meet"; meeting Ropes.Here a b ropes >ropes/src/Ropes/Here.hs; meeting Here b a climb >climb/src/Here.hs
sed -i '' 's/^import Ropes.End/import Ropes.Here (); &/' ropes/src/Ropes.hs; sed -i '' 's/^import Ropes.Strand$/&; import Here ()/' climb/src/Climb.hs
check "splices of two packages" 0 "!^GHC compiles .*Here.hs" "$fhc" build all
check "run at the same time, each in its own directory" 0 "^together in name: +climb;together in name: +ropes;$" bash -c "cat $out/*/Here.dyn_o $out/*/Ropes/Here.dyn_o | grep -ao '[a-z]* in name: *[a-z]*' | sort -u | tr '\n' ';'"
check "and so do threads that they start" 0 "^read by a thread: version: +0.3;read by a thread: version: +1;$" bash -c "cat $out/*/Here.dyn_o $out/*/Ropes/Here.dyn_o | grep -ao 'read by a thread: version: *[0-9.]*' | sort -u | tr '\n' ';'"

# A splice that ends the server that runs it, the first time or the first two times.
cat >ropes/src/Ropes/Stop.hs <<'END'
module Ropes.Stop (stop) where
import Foreign.C (CInt (..))
foreign import ccall "_exit" exit :: CInt -> IO ()
stop :: FilePath -> Int -> IO Int
stop file times = do
  appendFile file "x"
  n <- length <$> readFile file
  if n <= times then 0 <$ exit 1 else pure n
END
shaky() { # TIMES
    rm -f "$tmp/stops"
    printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Ropes.Shaky where\nimport Language.Haskell.TH.Syntax (lift, runIO)\nimport Ropes.Stop (stop)\nshaky :: Int\nshaky = $(runIO (stop "%s" %s) >>= lift)\n' "$tmp/stops" $1 >ropes/src/Ropes/Shaky.hs
}
sed -i '' 's/^import Ropes.Here/import Ropes.Shaky (); &/' ropes/src/Ropes.hs
shaky 1; "$fhc" build all >"$tmp/out" 2>&1; code=$?
check "a module is compiled again if the server for its splices stops" $code "Compiling Ropes.Shaky" cat "$tmp/out"
check "by fhc" 0 "!^GHC compiles" cat "$tmp/out"
shaky 2
check "GHC gets it if the second one stops, too" 0 "^GHC compiles ropes/src/Ropes/Shaky.hs: .*the splice server stopped" "$fhc" build all
sed -i '' 's/IO Int$/IO Integer/; s/pure n/pure (toInteger n)/' ropes/src/Ropes/Stop.hs
"$fhc" build all >"$tmp/out" 2>&1; code=$?
check "but not in the next build" $code "Compiling Ropes.Shaky" cat "$tmp/out"
check "which fhc does itself" 0 "!^GHC compiles" cat "$tmp/out"

sed -i '' 's/^  main-is:.*/&\n  ghc-options: -fwrite-ide-info -hiedir=.hie -haddock/' climb/climb.cabal
sed -i '' 's/^  hs-source-dirs:     src$/&\n  ghc-options:        -fwrite-ide-info/' ropes/ropes.cabal
usual=$(echo "$PWD"/dist-newstyle/build/*/ghc-*)/ropes-0.3/build/extra-compilation-artifacts/hie
"$fhc" build all >"$tmp/out" 2>&1
check "files for editors are where the options want them, or where cabal has them" 0 "" ls climb/.hie/Main.hie $usual/Ropes/Knot.hie $usual/Ropes/End.hie-boot
places() { python3 -I "$root/tests/ghc/hie.py" "$1" | grep "$2"; }
check "they say where names of the same package are declared" 0 "src/Ropes/Calls.hs" places $usual/Ropes.hie "Ropes.Calls.*pulled"
mkdir "$tmp/hie"; cp climb/.hie/Main.hie $usual/Ropes/Calls.hie "$tmp/hie"; rm -r climb/.hie
sed -i '' 's/^sumTo .*/&\n/' ropes/src/Ropes/Fast.hs
check "they come back with the next module that is compiled" 0 "climb/.hie/Main.hie" bash -c "'$fhc' build all >/dev/null 2>&1; ls climb/.hie/Main.hie"
"$fhc" clean; FHC_COMPILER=ghc-modules "$fhc" build all >"$tmp/out" 2>&1
for f in climb/.hie/Main.hie $usual/Ropes/Calls.hie; do check "GHC writes the same bytes into ${f##*/}" 0 "" cmp $f "$tmp/hie/${f##*/}"; done
check "fhc's fast compiler says that it doesn't write them" 0 "it ignores -fwrite-ide-info and -haddock of exe:climb" env FHC_COMPILER=own "$fhc" build all
[ $failures = 0 ] && echo "All checks passed." || { echo "$failures checks failed."; exit 1; }
