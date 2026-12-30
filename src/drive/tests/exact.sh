#!/bin/bash
# The exact compiler in the driver: its files and those of `ghc -c` for the project `exact` must be the same, and each must take the other's.
# Needs what run.sh needs.
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
fhc=${FHC_PROGRAM:-$root/out/fhc}
# Not in the temporary folder that GHC sees: what lies there is missing in its interface files.
tmp=$(if [ -d /private/var ]; then mktemp -d; else mktemp -d /var/tmp/fhc.XXXXXX; fi) && tmp=$(cd "$tmp" && pwd -P) || exit 1
# Without shared modules: with them, a second run of this test would find what the first one compiled.
export FHC_CACHE=${FHC_CACHE:-$tmp/cache} FHC_COMPILER=exact FHC_SHARE=off
# A home folder of their own: cabal and fhc write logs, stores and caches there. It has a copy of the package index.
mkdir -p "$tmp/home/.cache/cabal" "$tmp/home/.config"
mac() { [ "$(uname)" = Darwin ]; }
if [ -d "$HOME/.cache/cabal/packages" ]; then cp $(mac && echo -c) -R "$HOME/.cache/cabal/packages" "$tmp/home/.cache/cabal/packages"; fi
# change SCRIPT FILE: edits a file in place.
change() { if mac; then sed -i '' "$@"; else sed -i "$@"; fi; }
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
# The interface and object files that a build left, in a folder of their own.
keep() { rm -rf "$tmp/$1"; mkdir "$tmp/$1"; (cd $out && find . -name '*.dyn_*' ! -name '*.splices' ! -name '*.runs' -type f >"$tmp/kept" && tar -cf - -T "$tmp/kept" | tar -xf - -C "$tmp/$1"); }
# compare KEPT PATTERN COMMAND: runs a command on each of GHC's files $1 and the one in KEPT, $2. There have to be as many of both.
compare() {
    local one=$1 pattern=$2 files
    files=$(cd "$tmp/ghc" && find . -name "$pattern" | sort)
    [ "$files" ] && [ "$files" = "$(cd "$tmp/$one" && find . -name "$pattern" | sort)" ] || { echo "not the same files"; return 1; }
    for f in $files; do bash -c "$3" compare "$tmp/ghc/$f" "$tmp/$one/$f" || { echo "$f"; return 1; }; done
}

arch=$(ghc --info | sed -n 's/.*"target arch","\([^"]*\)".*/\1/p')
# For x86-64 fhc leaves modules that ask for optimization to GHC: `Quick` here.
asked=1 quick=; if [ "$arch" = ArchX86_64 ]; then asked=2 quick=' ropes:Ropes.Quick'; fi
# known NAME …: a check of what fhc knows about the code that splices can run. It looks into object files only on Macs with Apple silicon; elsewhere the splices run again.
known() { if mac && [ "$arch" = ArchAArch64 ]; then check "$@"; fi; }
# Whether a thread can have a directory of its own: some containers forbid that.
apart() { mac || perl -e 'exit(syscall($ARGV[0], 0x200) != 0)' $(if [ "$arch" = ArchX86_64 ]; then echo 272; else echo 97; fi); }

FHC_GHC_LOG=$tmp/calls "$fhc" build all >"$tmp/first" 2>&1; code=$?
check "a first build works" 0 "Linking" bash -c "cat '$tmp/first'; exit $code"
[ -e "$tmp/cache" ] && check "fhc compiles the program that runs splices itself, without GHC" 0 '"why":""' grep -h '"Splice\.hs"' "$tmp/calls"
check "GHC compiles the module that asks for what only GHC has" 0 "^GHC compiles ropes/src/Ropes/Fast.hs: it asks for -fregs-graph\.$" cat "$tmp/first"
check "and no others, although one has splices" 0 "^$asked$" grep -c "^GHC compiles" "$tmp/first"
check "a module that asks for -O2 gets it" 0 "Quick_zdwmean" nm $out/ropes-0.3-inplace/Ropes/Quick.dyn_o
check "C code of foreign declarations gets its header" 0 "ropes_pull" grep -r --include=Calls_stub.h ropes_pull dist-newstyle/fhc
check "no server is needed" 1 "" test -e dist-newstyle/fhc/server
check "the program runs" 0 "^\[4,3,1\]$" "$fhc" run climb
check "hs-boot files get their files" 0 "" ls $out/ropes-0.3-inplace/Ropes/End.dyn_hi-boot $out/ropes-0.3-inplace/Ropes/End.dyn_o-boot
check "then there is nothing to do" 0 "^Up to date$" "$fhc" build all
keep ours

echo "-- a comment" >>ropes/src/Ropes/Table.hs
check "what splices ran and what depends on it by its interface only: a comment changes neither" 0 "!Compiling Ropes.Spliced" "$fhc" build all
change 's/(table)/(table, other)/; s/^-- a comment$/other = ()/' ropes/src/Ropes/Table.hs
at_once() { "$fhc" build all >"$tmp/out" && grep "Compiling Ropes.Fast .*\[by GHC\]$" "$tmp/out" && ! grep "^GHC compiles" "$tmp/out"; }
check "GHC gets its modules at once when only their imports have changed" 0 "" at_once
change 's/i \* i/i * i * i/' ropes/src/Ropes/Table.hs
check "changed code reaches the splices that run it" 0 "Compiling Ropes.Spliced" "$fhc" build all
change 's/i \* i \* i/i * i * i + 0/' ropes/src/Ropes/Table.hs
same_again() { "$fhc" build all -v2 >"$tmp/out" 2>&1 && ! grep "Compiling Ropes.Spliced" "$tmp/out" && cat "$tmp/out"; }
check "a module whose splices give the same with changed code isn't compiled" 0 "Ropes.Spliced: splices give the same again" same_again
keep same; "$fhc" clean; "$fhc" build all >"$tmp/out" 2>&1
check "its files are what they would be otherwise" 0 "" bash -c "for f in dyn_hi dyn_o; do cmp '$tmp/same/ropes-0.3-inplace/Ropes/Spliced.'\$f $out/ropes-0.3-inplace/Ropes/Spliced.\$f || exit 1; done"
change 's/+ 0/+ 0 + 0/; s/^import Language.Haskell.TH$/&; import Ropes.Literate ()/' ropes/src/Ropes/Table.hs
check "it is if that code may need other modules now" 0 "Compiling Ropes.Spliced" "$fhc" build all
check "whose code its interface names" 0 "^1$" grep -ac "Ropes/Literate.dyn_o" $out/ropes-0.3-inplace/Ropes/Spliced.dyn_hi
change 's/; import Ropes.Literate ()//; s/i \* i \* i + 0 + 0/i * i/; s/(table, other)/(table)/; /^other = ()$/d' ropes/src/Ropes/Table.hs
change 's/LENGTH 40/LENGTH 42/' ropes/include/length.h
check "a changed header reaches CPP" 0 "Compiling Ropes.Macros" "$fhc" build all
change 's/LENGTH 42/LENGTH 40/' ropes/include/length.h
echo "wrong = not 'x'" >>ropes/strands/Ropes/Strand.hs
check "GHC words an error, with the path from the project's directory" 1 "^ropes/strands/Ropes/Strand.hs:[0-9:-]+: error: \[GHC-83865\]" "$fhc" build all
check "the broken component is named" 1 "Failed to build" "$fhc" build all
change '$d' ropes/strands/Ropes/Strand.hs
check "the build is good again" 0 "!rror" "$fhc" build all
change '1s/^/{-# OPTIONS_GHC -Wunused-matches #-} /' ropes/strands/Ropes/Strand.hs; echo "waste x = ()" >>ropes/strands/Ropes/Strand.hs
warned() { "$fhc" build all >"$tmp/out" 2>&1 && ! grep "^GHC compiles" "$tmp/out" && cat "$tmp/out"; }
check "a warning needs no GHC, and has the path from the project's directory" 0 "^ropes/strands/Ropes/Strand.hs:[0-9]+:7: warning: \[GHC-40910\] \[-Wunused-matches\]$" warned
change '1s/^{-# OPTIONS_GHC -Wunused-matches #-} //; $d' ropes/strands/Ropes/Strand.hs

# `script` gives a program a terminal.
at_terminal() { if mac; then TERM=xterm script -q /dev/null "$@"; else TERM=xterm script -qec "$(printf '%q ' "$@")" /dev/null; fi </dev/null | tr -d '\r' | grep $'\e'; }
same_colours() { at_terminal "$fhc" build all | sed 's|ropes/src|src|' >"$tmp/colours"; (cd ropes && at_terminal ghc -fno-code src/Ropes/Calls.hs) | diff "$tmp/colours" - && cat "$tmp/colours"; }
echo "wrong = not 'x'" >>ropes/src/Ropes/Calls.hs
check "at a terminal errors have GHC's colours" 0 "31merror" same_colours
change '$d' ropes/src/Ropes/Calls.hs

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
change 's/^import Ropes.End$/import Ropes.End; import Ropes.Asks ()/' ropes/src/Ropes.hs
check "a pattern synonym alone doesn't cover a type" 0 "Wincomplete-patterns" "$fhc" build all
# The modules that a build compiles
compiled() { "$fhc" build all -v2 >"$tmp/out" 2>&1; code=$?; grep -o '\] Compiling [A-Za-z0-9.]*' "$tmp/out" | sed 's/.* //' | sort | tr '\n' ' '; [ $code = 0 ] || cat "$tmp/out"; return $code; }
change 's/(table)/(table, unseen)/' ropes/src/Ropes/Table.hs; printf 'unseen :: Int\nunseen = 1\n' >>ropes/src/Ropes/Table.hs
check "a new function concerns only its module" 0 "^Ropes.Table $" compiled
printf 'more :: Int\nmore = 1\n' >>ropes/src/Ropes/Asked.hs
check "also if splices ask about another name there" 0 "^Ropes.Asked $" compiled
printf '\nunseen :: Int\nunseen = 1\n' >>ropes/src/Ropes/Macros.hs; change 's/(ropeLength)/(ropeLength, unseen)/' ropes/src/Ropes/Macros.hs
check "one that exports the whole module is compiled, and those that import that one aren't" 0 "^Ropes Ropes.Macros $" compiled
change 's/^data Knot = .*/& | Tight/' ropes/src/Ropes/Knot.hs
check "a changed type concerns those that use it" 0 "^Climb Ropes Ropes.End (Ropes.End )?Ropes.Knot $" compiled
change 's/(Knot (..), knots)/(Knot (..), knots, loose)/' ropes/src/Ropes/Knot.hs; printf '\nloose :: Int\nloose = 1\n' >>ropes/src/Ropes/Knot.hs
check "a new function doesn't concern another package that uses the module, nor one that exports the whole of another module" 0 "^Ropes.Knot $" compiled
change 's/^loose :: Int$/loose :: Integer/' ropes/src/Ropes/Knot.hs
check "nor does another type of something that it doesn't use" 0 "^Ropes.Knot $" compiled
keep seen; "$fhc" clean; "$fhc" build all >"$tmp/out" 2>&1; keep anew
for f in $(cd "$tmp/anew" && find . -name '*.dyn_hi*' | sort); do cmp "$tmp/seen/$f" "$tmp/anew/$f" || echo "$f differs"; done >"$tmp/differ" 2>&1
check "the interface files are those of a build from nothing" 0 "" bash -c "cat '$tmp/differ'; test ! -s '$tmp/differ'"
change 's/^data Asked = .*/& | More/' ropes/src/Ropes/Asked.hs
check "a splice that asks about a type sees that it has changed" 0 "^Ropes.Asked Ropes.Asks $" compiled
# `ghc --make` misses all of these.
printf '{-# COMPLETE Any #-}\n' >>ropes/src/Ropes/Asked.hs
check "a COMPLETE pragma reaches the modules that match on the type" 0 "Ropes.Asked Ropes.Asks " compiled
check "and takes their warnings away" 0 "!Wincomplete-patterns" cat "$tmp/out"
change 's/{-# OVERLAPPABLE #-} //' ropes/src/Ropes/Asked.hs
check "instances that may no longer overlap are an error where they are used" 1 "Overlapping instances for Long \[Int\]" compiled
change 's/^instance Long a/instance {-# OVERLAPPABLE #-} Long a/; s/^infixr 5/infixl 5/' ropes/src/Ropes/Asked.hs
check "so is a pattern synonym with another fixity" 1 "Ropes/Asks.hs:.*GHC-83865" compiled
change 's/^infixl 5/infixr 5/; s/Length Int = Int; long = id/Length Int = Bool; long = even/' ropes/src/Ropes/Asked.hs
check "and an associated type that is another one now" 1 "No instance for .Integral Bool" compiled
change 's/Length Int = Bool; long = even/Length Int = Int; long = id/' ropes/src/Ropes/Asked.hs
change 's/unseen)/unseen, another)/' ropes/src/Ropes/Table.hs; printf 'another :: Int\nanother = 1\n' >>ropes/src/Ropes/Table.hs
check "a name that a splice makes can become ambiguous" 1 "Ambiguous occurrence" compiled
change 's/, another)/)/' ropes/src/Ropes/Table.hs
check "and be right again" 0 "" compiled
change 's/; import Ropes.Asks ()//' ropes/src/Ropes.hs; rm ropes/src/Ropes/Ask*.hs
change 's/(table, unseen)/(table)/; /^unseen/d; /^another/d' ropes/src/Ropes/Table.hs
change 's/, unseen)/)/; /^unseen/d' ropes/src/Ropes/Macros.hs; change '$d' ropes/src/Ropes/Macros.hs
change 's/ | Tight$//; s/, loose)/)/; /^loose/d' ropes/src/Ropes/Knot.hs; change '$d' ropes/src/Ropes/Knot.hs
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
change 's/^import Ropes.End$/import Ropes.End; import Ropes.Link3 ()/' ropes/src/Ropes.hs
"$fhc" build all >/dev/null 2>&1
change 's/^deeper = 1/deeper = 1 + 0/' ropes/src/Ropes/Deeper.hs
check "splices don't run again for code that only other functions use" 0 "^Ropes.Deeper $" compiled
known "none at all" 0 "^3$" grep -c "Ropes.Link[123]: its splices can't run what has changed" "$tmp/out"
change 's/^size = 2/size = 1 + 1/' ropes/src/Ropes/Deep.hs
check "splices give the same with changed code of a module far below" 0 "^Ropes.Deep $" compiled
check "those that can run it run again" 0 "^2$" grep -c "Ropes.Link[13]: splices give the same again" "$tmp/out"
known "and the others don't" 0 "Ropes.Link2: its splices can't run what has changed" cat "$tmp/out"
printf 'unseen :: Int\nunseen = size + kind\n' >>ropes/src/Ropes/Deep.hs
check "nor do any with a new function that they can't run" 0 "^Ropes.Deep $" compiled
known "none of them" 0 "^3$" grep -c "Ropes.Link[123]: its splices can't run what has changed" "$tmp/out"
change 's/^kind = 1/kind = 2/' ropes/src/Ropes/Deep.hs
check "one that makes something else now concerns those above it" 0 "^Ropes.Deep Ropes.Link2 Ropes.Link3 $" compiled
known "and not one that can't run it" 0 "Ropes.Link1: its splices can't run what has changed" cat "$tmp/out"
keep seen; "$fhc" clean; "$fhc" build all >"$tmp/out" 2>&1; keep anew
for f in $(cd "$tmp/anew" && find . -name 'Link*.dyn_hi' -o -name 'Deep.dyn_hi' | sort); do cmp "$tmp/seen/$f" "$tmp/anew/$f" || echo "$f differs"; done >"$tmp/differ" 2>&1
check "their interface files are those of a build from nothing, too" 0 "" bash -c "cat '$tmp/differ'; test ! -s '$tmp/differ'"
change 's/; import Ropes.Link3 ()//' ropes/src/Ropes.hs; rm ropes/src/Ropes/Deep*.hs ropes/src/Ropes/Link?.hs

mkdir ropes/src/Extra; echo "module Extra.More where" >ropes/src/Extra/More.hs
change 's/^import Ropes.End$/import Ropes.End; import Extra.More ()/' ropes/src/Ropes.hs
check "a new module is compiled" 0 "Compiling Extra.More" "$fhc" build all
change 's/; import Extra.More ()//' ropes/src/Ropes.hs; rm -r ropes/src/Extra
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
change 's/^import Ropes.End$/import Ropes.End; import Ropes.Early ()/' ropes/src/Ropes.hs
hash_in() { ghc --show-iface "$out/ropes-0.3-inplace/Ropes/$1.dyn_hi" | sed -n "s/^$2 \([0-9a-f]*\).*/\1/p"; }
at_hand() { "$fhc" build all && [ "$(hash_in Early 'import .*:Ropes.End')" = "$(hash_in End '  ABI hash:')" ]; }
check "an import of an hs-boot file means the module if GHC has compiled that before" 0 "Compiling Ropes.Early" at_hand
change 's/; import Ropes.Early ()//' ropes/src/Ropes.hs; rm ropes/src/Ropes/Early.hs

# GHC would need a library of the unit whose code a splice runs; its object files are enough for fhc.
change 's/^module Climb/{-# LANGUAGE TemplateHaskell #-}\nmodule Climb/; s/show total,/show total, $(pure (LitE (StringL (show total)))),/; s/^import Ropes (total)/import Language.Haskell.TH (Exp (..), Lit (..)); import Ropes (total)/' climb/src/Climb.hs
change 's/base, ropes, ropes:strands/base, ropes, ropes:strands, template-haskell/' climb/climb.cabal
check "a splice can run code of another package" 0 "!^GHC compiles this project" "$fhc" build all
one_total() { [ "$("$fhc" run climb | head -2 | sort -u | grep -c .)" = 1 ]; }
check "and gets its value" 0 "" one_total

# All code is loaded that an object file refers to, whether the splice can run it or not, and the interface names these files.
printf 'module Ropes.Lone (lone) where\nlone :: Int\nlone = 1\n' >ropes/src/Ropes/Lone.hs
printf 'module Ropes.Plain (plain, other) where\nimport Ropes.Lone\nplain, other :: Int\nplain = 5\nother = 1\n' >ropes/src/Ropes/Plain.hs
mkdir climb/src/Climb
printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Climb.Count (count) where\nimport Language.Haskell.TH.Syntax (lift)\nimport Ropes.Plain (plain)\ncount :: Int\ncount = $(lift plain)\n' >climb/src/Climb/Count.hs
change 's/^import Ropes.Strand$/import Ropes.Strand; import Climb.Count ()/' climb/src/Climb.hs
change 's/^  exposed-modules:    Ropes$/  exposed-modules:    Ropes Ropes.Plain/' ropes/ropes.cabal
other() { change "s/^other = .*/other = $1/" ropes/src/Ropes/Plain.hs; "$fhc" build all -v2; }
# What a splice can run is looked up when such code changes for the first time, here by the changes to 2 and to `lone + 0`.
"$fhc" build all >/dev/null 2>&1
other 2 >"$tmp/out" 2>&1
check "the splices of another package run again if nobody knows what they can run" 0 "Climb.Count: splices give the same again" cat "$tmp/out"
known "they don't for another function's code in the same file" 0 "Climb.Count: its splices can't run what has changed" other 4
for value in lone 3; do
    other $value >"$tmp/out" 2>&1; keep seen; "$fhc" clean; "$fhc" build all >/dev/null 2>&1; keep anew
    check "they do if it refers to other files now (other = $value)" 0 "The splices of Climb.Count run again: .*Plain.dyn_o refers to code of other modules now" cat "$tmp/out"
    check "and the interface names the right ones" 0 "" cmp "$tmp/seen/climb-1-inplace/Climb/Count.dyn_hi" "$tmp/anew/climb-1-inplace/Climb/Count.dyn_hi"
    check "$([ $value = lone ] && echo with || echo without) the file of the function's module" $([ $value = lone ]; echo $?) "" grep -q "Lone.dyn_o" "$tmp/seen/climb-1-inplace/Climb/Count.dyn_hi"
    other "$value + 0" >/dev/null 2>&1
done
change 's/; import Climb.Count ()//' climb/src/Climb.hs; change 's/ Ropes.Plain$//' ropes/ropes.cabal; rm -r climb/src/Climb ropes/src/Ropes/Lone.hs ropes/src/Ropes/Plain.hs
"$fhc" build all >/dev/null 2>&1

change 's/^total = /total = 1 + /' ropes/src/Ropes.hs
check "changed code reaches the splices of other packages" 0 "Compiling Climb" "$fhc" build all
check "which get the new value" 0 "" one_total
change 's/^module Climb/{-# OPTIONS_GHC -fregs-graph #-}\nmodule Climb/' climb/src/Climb.hs
check "GHC compiles such a module alone if it has to" 0 "^GHC compiles climb/src/Climb.hs: " "$fhc" build all
check "and gets the value too" 0 "" one_total
change 's/^total = /total = 1 + /' ropes/src/Ropes.hs
check "changed code reaches the splices that GHC runs" 0 "Compiling Climb" "$fhc" build all
check "which get the new value" 0 "" one_total

# An option of a component that only GHC knows.
change 's/^  main-is: .*/&\n  ghc-options:      -fregs-graph/' climb/climb.cabal
by_ghc() { python3 -I -c 'import json; print(*sorted(m["unit"].split("-")[0] + ":" + m["name"] for m in json.load(open("dist-newstyle/fhc/exact/notes.json"))["modules"] if m["refused"]))'; }
check "GHC compiles a component with such an option" 0 "^GHC compiles climb-1-inplace-climb: it is compiled with -fregs-graph\.$" "$fhc" build all
check "and fhc the others" 0 "^climb:Climb climb:Main ropes:Ropes.Fast$quick$" by_ghc
printf '\n-- a comment\n' >>climb/exe/Main.hs
check "the next builds don't say it again" 0 "!^GHC compiles" "$fhc" build all
change '/^  ghc-options:      -fregs-graph$/d' climb/climb.cabal
"$fhc" build all >/dev/null 2>&1
check "fhc compiles it again without the option" 0 "^climb:Climb ropes:Ropes.Fast$quick$" by_ghc

# A module with splices starts as soon as the interfaces are there, and waits for the code that its splices need. That of 2000 functions takes a while.
{ echo "module Ropes.Long where"; for i in $(seq 2000); do echo "long$i :: Int -> Int"; echo "long$i n = if n > $i then n * $i else long$i (n + $i)"; done; } >ropes/src/Ropes/Long.hs
printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Ropes.Short where\nimport Language.Haskell.TH.Syntax (lift)\nimport Ropes.Long (long7)\nshort :: Int\nshort = $(lift (long7 8))\n' >ropes/src/Ropes/Short.hs
change 's/^import Ropes.End$/import Ropes.End; import Ropes.Short ()/' ropes/src/Ropes.hs
# Now and then the machine has the code ready first. Then both modules are changed. If it were only the first, fhc would look at its code before it compiles the second.
waits_for_code() {
    local n
    for n in 1 2 3 4 5; do
        "$fhc" build all -v2 >$tmp/waits.txt 2>&1 || { cat $tmp/waits.txt; return 1; }
        grep -qE "Ropes.Short: .* and for code [0-9]{4,}, " $tmp/waits.txt && break
        change "s/^long7 n = if n > 7 then n \* [0-9]*/long7 n = if n > 7 then n * $((n + 7))/" ropes/src/Ropes/Long.hs
        change "s/long7 [0-9]*/long7 $((n + 8))/" ropes/src/Ropes/Short.hs
    done
    cat $tmp/waits.txt
}
check "a splice waits for code that is still being made" 0 "Ropes.Short: .* and for code [0-9]{4,}, " waits_for_code
change '1s/^/{-# OPTIONS_GHC -fregs-graph #-}/' ropes/src/Ropes/Short.hs; printf 'more :: Int\nmore = 1\n' >>ropes/src/Ropes/Long.hs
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
change '1s/^{-# OPTIONS_GHC -fregs-graph #-}//' ropes/src/Ropes/Short.hs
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
change 's/^import Ropes.End/import Ropes.Here (); &/' ropes/src/Ropes.hs; change 's/^import Ropes.Strand$/&; import Here ()/' climb/src/Climb.hs
check "splices of two packages" 0 "!^GHC compiles .*Here.hs" "$fhc" build all
apart && check "run at the same time, each in its own directory" 0 "^together in name: +climb;together in name: +ropes;$" bash -c "cat $out/*/Here.dyn_o $out/*/Ropes/Here.dyn_o | grep -ao '[a-z]* in name: *[a-z]*' | sort -u | tr '\n' ';'"
check "and so do threads that they start" 0 "^read by a thread: version: +0.3;read by a thread: version: +1;$" bash -c "cat $out/*/Here.dyn_o $out/*/Ropes/Here.dyn_o | grep -ao 'read by a thread: version: *[0-9.]*' | sort -u | tr '\n' ';'"

# A splice that ends the server that runs it, the first time or the first three times.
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
change 's/^import Ropes.Here/import Ropes.Shaky (); &/' ropes/src/Ropes.hs
shaky 1; "$fhc" build all >"$tmp/out" 2>&1; code=$?
check "a module is compiled again if the server for its splices stops" $code "Compiling Ropes.Shaky" cat "$tmp/out"
check "by fhc" 0 "!^GHC compiles" cat "$tmp/out"
shaky 3
check "GHC gets it if the next two stop, too" 0 "^GHC compiles ropes/src/Ropes/Shaky.hs: .*the splice server stopped" "$fhc" build all
change 's/IO Int$/IO Integer/; s/pure n/pure (toInteger n)/' ropes/src/Ropes/Stop.hs
"$fhc" build all >"$tmp/out" 2>&1; code=$?
check "but not in the next build" $code "Compiling Ropes.Shaky" cat "$tmp/out"
check "which fhc does itself" 0 "!^GHC compiles" cat "$tmp/out"

change 's/^  main-is:.*/&\n  ghc-options: -fwrite-ide-info -hiedir=.hie -haddock/' climb/climb.cabal
change 's/^  hs-source-dirs:     src$/&\n  ghc-options:        -fwrite-ide-info/' ropes/ropes.cabal
usual=$(echo "$PWD"/dist-newstyle/build/*/ghc-*)/ropes-0.3/build/extra-compilation-artifacts/hie
"$fhc" build all >"$tmp/out" 2>&1
check "files for editors are where the options want them, or where cabal has them" 0 "" ls climb/.hie/Main.hie $usual/Ropes/Knot.hie $usual/Ropes/End.hie-boot
places() { python3 -I "$root/tests/ghc/hie.py" "$1" | grep "$2"; }
check "they say where names of the same package are declared" 0 "src/Ropes/Calls.hs" places $usual/Ropes.hie "Ropes.Calls.*pulled"
mkdir "$tmp/hie"; cp climb/.hie/Main.hie $usual/Ropes/Calls.hie "$tmp/hie"; rm -r climb/.hie
change 's/^sumTo .*/&\n/' ropes/src/Ropes/Fast.hs
check "they come back with the next module that is compiled" 0 "climb/.hie/Main.hie" bash -c "'$fhc' build all >/dev/null 2>&1; ls climb/.hie/Main.hie"
"$fhc" clean; FHC_COMPILER=ghc-modules "$fhc" build all >"$tmp/out" 2>&1
for f in climb/.hie/Main.hie $usual/Ropes/Calls.hie; do check "GHC writes the same bytes into ${f##*/}" 0 "" cmp $f "$tmp/hie/${f##*/}"; done
check "fhc's fast compiler says that it doesn't write them" 0 "it ignores -fwrite-ide-info and -haddock of exe:climb" env FHC_COMPILER=own "$fhc" build all

# Code that runs while a module is compiled can be in modules of another package that it doesn't import: a plugin, and what an imported module reaches only by an hs-boot file.
"$fhc" clean; mkdir -p "$tmp/parts/parts/src/Parts" "$tmp/parts/user"; cd "$tmp/parts" || exit 1
echo 'packages: parts user' >cabal.project
printf 'cabal-version: 2.2\nname: parts\nversion: 1\nlibrary\n  default-language: Haskell2010\n  hs-source-dirs: src\n  build-depends: base, ghc\n  exposed-modules: Parts.Plugin Parts.Words Parts.Low Parts.High\n' >parts/parts.cabal
printf 'cabal-version: 2.2\nname: user\nversion: 1\nexecutable user\n  default-language: Haskell2010\n  build-depends: base, parts, template-haskell\n  main-is: Main.hs\n  other-modules: Here There\n' >user/user.cabal
cat >parts/src/Parts/Plugin.hs <<'END'
module Parts.Plugin (plugin) where
import GHC.Plugins
import Parts.Words (saying)
plugin :: Plugin
plugin = defaultPlugin { installCoreToDos = \_ passes -> passes <$ putMsgS ("the plugin says " ++ saying) }
END
printf 'module Parts.Words (saying) where\nsaying :: String\nsaying = "yes"\n' >parts/src/Parts/Words.hs
printf 'module Parts.High where\nhigh :: Integer\n' >parts/src/Parts/High.hs-boot
printf 'module Parts.High (high, higher) where\nimport Parts.Low (low)\nhigh, higher :: Integer\nhigh = 41\nhigher = low\n' >parts/src/Parts/High.hs
printf 'module Parts.Low (low) where\nimport {-# SOURCE #-} Parts.High (high)\nlow :: Integer\nlow = high + 1\n' >parts/src/Parts/Low.hs
printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Here where\nimport Language.Haskell.TH\nimport Parts.Low\nhere :: Integer\nhere = $(litE (integerL low))\n' >user/Here.hs
sed 's/Here/There/; s/^here/there/; 1s/^/{-# OPTIONS_GHC -fregs-graph #-}/' user/Here.hs >user/There.hs
printf '{-# OPTIONS_GHC -fplugin=Parts.Plugin #-}\nmodule Main (main) where\nimport Here\nimport There\nmain :: IO ()\nmain = print (here, there)\n' >user/Main.hs
check "GHC loads a plugin of the project" 0 "^the plugin says yes$" "$fhc" build all
check "splices run code behind an hs-boot file of another package, in both compilers" 0 "^\(42,42\)$" "$fhc" run user
change 's/yes/no/' parts/src/Parts/Words.hs
check "a plugin whose code has changed runs again" 0 "^the plugin says no$" "$fhc" build all
change 's/41/42/' parts/src/Parts/High.hs
check "and so do those splices" 0 "^\(43,43\)$" "$fhc" run user
check "one GHC for the whole project can't load it, so cabal builds that" 0 "leaving this to cabal: user-1-inplace-user asks for the plugin Parts.Plugin of parts-1-inplace" env FHC_COMPILER=ghc "$fhc" build all

# A module that imports its own names from another one, which has them from its hs-boot file. GHC 9.8 looks up what they are, and then `ghc -c` finds the instances of that file twice.
"$fhc" clean; mkdir -p "$tmp/twice"; cd "$tmp/twice" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 2.2\nname: twice\nversion: 1\nexecutable twice\n  default-language: Haskell2010\n  build-depends: base\n  main-is: Main.hs\n  other-modules: Size Names\n' >twice.cabal
printf 'module Size where\ndata Size = Small | Large\ninstance Show Size\n' >Size.hs-boot
printf 'module Names (Size (..), name) where\nimport {-# SOURCE #-} Size (Size (..))\nname :: Size -> String\nname Small = "small"\nname s = show s\n' >Names.hs
printf '{-# OPTIONS_GHC -fregs-graph #-}\nmodule Size where\nimport Names\ndata Size = Small | Large\ninstance Show Size where\n  show Small = name Small\n  show Large = "large"\n' >Size.hs
printf 'module Main (main) where\nimport Size\nmain :: IO ()\nmain = print [Small, Large]\n' >Main.hs
check "GHC compiles the whole project if it can't compile a module by itself" 0 "^GHC compiles this project: Size.hs: .ghc -c. finds the instances of its hs-boot file twice\.$" "$fhc" build all
check "and the program runs" 0 "^\[small,large\]$" "$fhc" run twice
change 1d Size.hs
check "fhc compiles that module" 0 "!GHC compiles|by GHC" "$fhc" build all

# A name that only an option brings into a module: when another module exports it, too, there are two.
"$fhc" clean; mkdir -p "$tmp/given"; cd "$tmp/given" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 2.2\nname: given\nversion: 1\nexecutable given\n  default-language: Haskell2010\n  build-depends: base\n  main-is: Main.hs\n  other-modules: Here There\n  cpp-options: -DGIVEN=other\n' >given.cabal
printf 'module Here (one) where\none, other :: Int\none = 1\nother = 2\n' >Here.hs
printf 'module There (other) where\nother :: Int\nother = 3\n' >There.hs
printf '{-# LANGUAGE CPP #-}\nmodule Main (main) where\nimport Here\nimport There\nmain :: IO ()\nmain = print (one + GIVEN)\n' >Main.hs
check "an option for CPP brings a name into a module" 0 "^4$" "$fhc" run given
change 's/(one)/(one, other)/' Here.hs
check "and that module is compiled again when the name is exported a second time" 1 "Ambiguous occurrence .other." "$fhc" build all

# Packages that a unit trusts. It can import from them even if it doesn't say that it depends on them.
"$fhc" clean; mkdir -p "$tmp/trusting"; cd "$tmp/trusting" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 2.2\nname: trusting\nversion: 1\nexecutable trusting\n  default-language: Haskell2010\n  build-depends: base, containers\n  main-is: Main.hs\n  ghc-options: -fpackage-trust -trust=base -trust=containers -trust array\n' >trusting.cabal
printf '{-# LANGUAGE Safe #-}\nmodule Main (main) where\nimport Data.Array\nimport Data.Map (fromList, toList)\nmain :: IO ()\nmain = print (toList (fromList (assocs (listArray (1, 2 :: Int) "ab"))))\n' >Main.hs
"$fhc" run trusting >"$tmp/out" 2>&1; code=$?
check "a unit imports from packages that it trusts" $code "^\[\(1,'a'\),\(2,'b'\)\]$" cat "$tmp/out"
check "and fhc compiles that module itself" 0 "!GHC compiles|by GHC" cat "$tmp/out"
change 's/ -trust=containers//' trusting.cabal
check "it doesn't import from others" 1 "The package \(containers-[0-9.]*\) the module resides in isn't trusted\.$" "$fhc" build all
check "which GHC says, too" 1 "The package \(containers-[0-9.]*\) the module resides in isn't trusted\.$" env FHC_COMPILER=ghc-modules "$fhc" build all

# Splices that call C code of the project. The modules don't wait for that, so the first try only shows that a splice needs it.
"$fhc" clean; mkdir -p "$tmp/native/app"; cd "$tmp/native" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 2.2\nname: native\nversion: 1\nlibrary\n  default-language: Haskell2010\n  build-depends: base\n  exposed-modules: Native\n  c-sources: scaled.c\n' >native.cabal
printf 'executable uses\n  default-language: Haskell2010\n  build-depends: base, native, template-haskell\n  hs-source-dirs: app\n  main-is: Uses.hs\n' >>native.cabal
echo 'long scaled(long n) { return 2 * n; }' >scaled.c
printf 'module Native (scaled) where\nforeign import ccall "scaled" scaled :: Int -> Int\n' >Native.hs
printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Main (main) where\nimport Language.Haskell.TH\nimport Native\nmain :: IO ()\nmain = print $(litE (integerL (toInteger (scaled 21))))\n' >app/Uses.hs
"$fhc" run uses >"$tmp/out" 2>&1; code=$?
check "a splice calls C code of the project" $code "^42$" cat "$tmp/out"
check "and fhc compiles that module itself" 0 "!^GHC compiles" cat "$tmp/out"
change 's/2 \*/3 */' scaled.c; change 's/21/21 + 0/' app/Uses.hs
check "the next splice calls the C code of then" 0 "^63$" "$fhc" run uses
"$fhc" clean; cp app/Uses.hs app/More.hs
for i in 1 2 3; do printf 'executable more%s\n  default-language: Haskell2010\n  build-depends: base, native, template-haskell\n  hs-source-dirs: app\n  main-is: More.hs\n' $i >>native.cabal; done
check "splices of several modules call it at the same moment" 0 "!GHC compiles|by GHC|rror" "$fhc" build all

# C code that includes a header which GHC makes from a module. It has to wait for the modules, also if only another header names that one.
"$fhc" clean; mkdir -p "$tmp/exports/Gives" "$tmp/exports/c"; cd "$tmp/exports" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 2.2\nname: exports\nversion: 1\nexecutable exports\n  default-language: Haskell2010\n  build-depends: base\n  main-is: Main.hs\n  other-modules: Gives.Twice\n  c-sources: c/size.c\n' >exports.cabal
printf 'module Gives.Twice (size) where\nimport Data.Int\nforeign import ccall "size" size :: Int -> Int\nforeign export ccall twice :: Int -> Int\ntwice :: Int -> Int\ntwice = (* 2)\n' >Gives/Twice.hs
echo '#include "Gives/Twice_stub.h"' >c/size.h
printf '#include "size.h"\nlong size(long n) { return twice(n) + sizeof twice(n); }\n' >c/size.c
printf 'module Main (main) where\nimport Gives.Twice\nmain :: IO ()\nmain = print (size 20)\n' >Main.hs
"$fhc" run exports -v2 >"$tmp/out" 2>&1; code=$?
check "C code waits for the header of a module that exports functions" $code "^48$" cat "$tmp/out"
check "fhc builds it itself" 0 "!to cabal|by GHC" cat "$tmp/out"
change 's/twice :: Int -> Int/twice :: Int32 -> Int32/' Gives/Twice.hs
check "it is compiled again when the header has changed" 0 "^44$" "$fhc" run exports
check "then there is nothing to do" 0 "^Up to date$" "$fhc" build all
"$fhc" clean

# What options want to see of splices: on standard output, or in files where cabal has GHC put them.
"$fhc" clean
mkdir -p "$tmp/dumps/src"; cd "$tmp/dumps" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 2.2\nname: dumps\nversion: 1\nlibrary\n  default-language: Haskell2010\n  hs-source-dirs: src\n  build-depends: base, template-haskell\n  exposed-modules: Shown Filed\n' >dumps.cabal
cat >src/Shown.hs <<'END'
{-# LANGUAGE TemplateHaskell #-}
{-# OPTIONS_GHC -ddump-splices #-}
module Shown where
import Language.Haskell.TH
$(do x <- newName "x"
     runIO (putStrLn "the splice says this")
     pure [FunD (mkName "same") [Clause [VarP x] (NormalB (VarE x)) []]])
three :: $(conT ''Int)
three = same $([| 1 + 2 |])
END
# The second imports the first: modules that are compiled at the same moment can get each other's lines.
sed 's/-ddump-splices/-ddump-splices -ddump-to-file -dth-dec-file/; s/Shown/Filed/; s/three/four/; s/^import .*/&; import Shown ()/' src/Shown.hs >src/Filed.hs
dumps() { cat "$tmp/dumps"/dist-newstyle/build/*/ghc-*/dumps-1/build/src/Filed."$1" | sed 's/x_[0-9A-Za-z]*/x_N/g'; }
"$fhc" build all >"$tmp/out" 2>&1; code=$?
shown() { sed -n '/^src\/Shown/,$p' "$tmp/out" | grep -v '^the splice\|\] Compiling ' | sed 's/x_[0-9A-Za-z]*/x_N/g'; }
check "a dump shows what splices have become" $code '^    \[\| 1 \+ 2 \|\] ======> \(1 \+ 2\)$' shown
check "after what the splice itself prints" 0 "^the splice says this$" bash -c "grep -B1 '^src/Shown.hs:(5,2)' '$tmp/out' | head -1"
check "fhc makes it" 0 "!GHC compiles|by GHC" cat "$tmp/out"
check "a dump that goes to a file is where cabal has GHC put it" 0 "^src/Filed.hs:8:10-21: Splicing type conT ''Int ======> Int$" dumps dump-splices
check "a file with the declarations that splices have made" 0 "^same x_N = x_N$" dumps th.hs
all_dumps() { shown; dumps dump-splices; dumps th.hs; }
all_dumps >"$tmp/own"; rm -r dist-newstyle; FHC_COMPILER=ghc "$fhc" build all >"$tmp/out" 2>&1; all_dumps >"$tmp/ghcs"
check "GHC dumps the same" 0 "" diff "$tmp/ghcs" "$tmp/own"
check "and leaves nothing beside the sources" 0 "^Filed.hs Shown.hs $" bash -c "ls src | tr '\n' ' '"
change 's/^three = .*/three = $(stringE "3")/' src/Shown.hs
check "the dump is also there if the module is wrong" 1 '======> "3"$' "$fhc" build all
# Modules that print at the same moment. On macOS a descriptor is closed for a moment when another file takes its place.
"$fhc" clean; mkdir "$tmp/loud"; cd "$tmp/loud" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 3.0\nname: loud\nversion: 1\nlibrary\n  default-language: GHC2021\n  build-depends: base, template-haskell\n  exposed-modules: Loud1 Loud2 Loud3 Loud4 Loud5 Loud6 Loud7 Loud8\n' >loud.cabal
for i in 1 2 3 4 5 6 7 8; do
    printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Loud%s where\nimport Language.Haskell.TH\nimport System.IO\n' $i >Loud$i.hs
    for j in 1 2 3 4 5 6 7 8 9; do printf 'x%s :: Int\nx%s = $(runIO (hPutStrLn stderr "####################") >> [| %s |])\n' $j $j $j >>Loud$i.hs; done
done
loud() { "$fhc" build all >"$tmp/out" 2>&1 || tail -n 5 "$tmp/out"; tr -cd '#' <"$tmp/out" | wc -c; }
check "splices that print at the same moment don't harm each other" 0 "^ *1440$" loud
# One process compiles several modules, each as if it were the only one. When the type of `t` is known, GHC goes on with `Has "_2"` and `Has "_1"` in the order in which this module has said
# `_2` and `_1`. The module before it says them the other way round.
"$fhc" clean; mkdir "$tmp/texts"; cd "$tmp/texts" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 3.0\nname: texts\nversion: 1\nlibrary\n  default-language: GHC2021\n  build-depends: base\n  exposed-modules: Fields Before After\n' >texts.cabal
cat >Fields.hs <<'END'
{-# LANGUAGE DataKinds, FunctionalDependencies #-}
module Fields where
import GHC.TypeLits (Symbol)
data Label (l :: Symbol) = Get
class Has l x t | l t -> x where get :: Label l -> t -> x
instance Show a => Has "_1" a (a, b) where get _ (a, _) = a
instance Show b => Has "_2" b (a, b) where get _ (_, b) = b
_1 :: Has "_1" x t => t -> x
_1 = get (Get @"_1")
_2 :: Has "_2" x t => t -> x
_2 = get (Get @"_2")
class Pair t a b | t -> a b, a b -> t where pair :: a -> b -> t
instance Pair (a, b) a b where pair a b = (a, b)
apply :: (t -> c) -> t -> c
apply f = f
END
printf 'module Before where\nimport Fields\nboth :: (Show a, Show b) => (a, b) -> (a, b)\nboth t = (_1 t, _2 t)\n' >Before.hs
printf 'module After where\nimport Before ()\nimport Fields\nswapped :: (Show a, Show b) => a -> b -> (b, a)\nswapped a b = apply (\\t -> (_2 t, _1 t)) (pair a b)\n' >After.hs
check "what a process has compiled before doesn't show in a module" 0 "object same 3$" bash -c "'$fhc' build -v0 -j1 && python3 -I '$root/tests/packages/each.py' '$tmp/texts'"

# GHC knows its package `template-haskell` where nothing depends on it, and `ghc-prim` in a package that depends on nothing at all.
mkdir -p "$tmp/bare"; "$fhc" clean; cd "$tmp/bare" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 3.0\nname: bare\nversion: 1\nlibrary\n  default-language: Haskell2010\n  build-depends: base\n  exposed-modules: Bare\nlibrary alone\n  default-language: Haskell2010\n  default-extensions: NoImplicitPrelude\n  exposed-modules: Alone\n  hs-source-dirs: alone\n' >bare.cabal
printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Bare where\none :: Int\none = 1\n$(pure [])\ntwo :: Int\ntwo = one + one\n' >Bare.hs
mkdir alone; printf 'module Alone where\ndata Two a = Two a a\nfirst :: Two a -> a\nfirst (Two a _) = a\n' >alone/Alone.hs
check "a splice needs no dependency on template-haskell, and a module none at all" 0 "!GHC compiles|rror" "$fhc" build all -v2
check "their files are GHC's" 0 "object same 2$" python3 -I "$root/tests/packages/each.py" "$tmp/bare"

# GHC runs the C preprocessor before the program after `-pgmF`, and nothing over what that program makes. The interface has the hash of the file itself.
mkdir -p "$tmp/both"; "$fhc" clean; cd "$tmp/both" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 3.0\nname: both\nversion: 1\nexecutable both\n  default-language: Haskell2010\n  build-depends: base\n  main-is: Main.hs\n  other-modules: Both Gone Kept Note\n' >both.cabal
printf '#!/bin/sh\nsed -e "s/@answer/42/" -e "s/^-- @cpp/{-# LANGUAGE CPP #-}/" -e "/^-- note/d" "$2" >"$3"\n' >turn; chmod +x turn
printf 'import Both\nimport Gone\nimport Kept\nimport Note\nmain :: IO ()\nmain = print (both, place, which, gone, kept, note)\n' >Main.hs
printf '#define MORE 7\n' >more.inc
cat >Both.hs <<'END'
{-# LANGUAGE CPP #-}
{-# OPTIONS_GHC -F -pgmF ./turn #-}
module Both where
#include "more.inc"
#if MIN_VERSION_base(4,10,0)
import Data.List (sortOn)
#else
import Nowhere (sortOn)
#endif
both :: Int
both = @answer
place :: String
place = __FILE__
which :: [Int]
which = sortOn negate [1, __LINE__, MORE]
END
printf '{-# LANGUAGE CPP #-}\n#ifdef NEVER\n{-# OPTIONS_GHC -F -pgmF ./turn #-}\n#endif\nmodule Gone where\ngone :: String\ngone = "@answer"\n' >Gone.hs
printf -- '-- @cpp\n{-# OPTIONS_GHC -F -pgmF ./turn #-}\nmodule Kept where\nkept, __LINE__ :: Int\nkept = __LINE__ + @answer\n__LINE__ = 1\n' >Kept.hs
printf '{-# OPTIONS_GHC -F -pgmF ./turn #-}\nmodule Note where\n-- note 1\nnote :: Int\nnote = @answer\n' >Note.hs
check "a program gets what the C preprocessor made of a module" 0 '^\(42,"Both.hs",\[15,7,1\],"@answer",43,42\)$' "$fhc" run -v0 both
check "their files are GHC's" 0 "object same 5$" python3 -I "$root/tests/packages/each.py" "$tmp/both"
change 's/note 1/note 2/' Note.hs
check "and so they are after a change that the program drops" 0 "interface same 5, object same 5$" bash -c "'$fhc' build -v0 && python3 -I '$root/tests/packages/each.py' '$tmp/both'"
check "GHC compiles none of them" 0 "!GHC compiles|rror" bash -c "'$fhc' clean && '$fhc' build -v2"

# `-pgmP` names another C preprocessor, with its first words: for a package or in a pragma. It replaces the one of GHC's settings and its flags.
mkdir -p "$tmp/swap"; "$fhc" clean; cd "$tmp/swap" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 3.0\nname: swap\nversion: 1\nexecutable swap\n  default-language: Haskell2010\n  build-depends: base\n  main-is: Main.hs\n  other-modules: Given Named Plain\n  ghc-options: -pgmP "./swap first" -optP-DMORE=7\n' >swap.cabal
printf '#!/bin/sh\nword=$1; shift; for out; do :; done\ncc -E -undef -traditional "$@" && sed "s/@word/$word/" "$out" >"$out.new" && mv "$out.new" "$out"\n' >swap; chmod +x swap
printf 'import Given\nimport Named\nimport Plain\nmain :: IO ()\nmain = print (given, named, plain)\n' >Main.hs
printf '{-# LANGUAGE CPP #-}\nmodule Given where\n#if MIN_VERSION_base(4,10,0) && defined(__GLASGOW_HASKELL__)\ngiven :: (String, Int, Int)\ngiven = ("@word", MORE, __LINE__)\n#endif\n' >Given.hs
printf '{-# LANGUAGE CPP #-}\n{-# OPTIONS_GHC "-pgmP./swap second" -optP-DOTHER #-}\nmodule Named where\n#ifdef OTHER\nnamed :: String\nnamed = "@word"\n#endif\n' >Named.hs
printf 'module Plain where\nplain :: String\nplain = "@word"\n' >Plain.hs
check "another C preprocessor reads the modules" 0 '^\(\("first",7,5\),"second","@word"\)$' "$fhc" run -v0 swap
check "their files are GHC's" 0 "object same 4$" python3 -I "$root/tests/packages/each.py" "$tmp/swap"
check "GHC compiles none of them" 0 "!GHC compiles|rror" bash -c "'$fhc' clean && '$fhc' build -v2"

# Another fhc that cleans up the cache may not know that somebody still needs a package's interface files there.
lost() ( mkdir "$tmp/lost" && ln -s "$FHC_CACHE"/* "$tmp/lost" && rm -rf "$tmp/lost/packs" "$tmp/lost/servers"; export FHC_CACHE=$tmp/lost; "$fhc" clean && "$fhc" build -v0; rm "$tmp"/lost/packs/*.pack && "$fhc" clean && "$fhc" build -v2 )
check "interface files that are gone from the cache are put there again" 0 "!GHC compiles|rror" lost
# Several agents may start at the same moment, each in a project of its own. None may delete what another one is about to use.
many() {
    for d in array bytestring containers directory filepath mtl parsec process text unix; do
        mkdir -p "$tmp/many/$d"; echo 'packages: .' >"$tmp/many/$d/cabal.project"; echo 'module One where' >"$tmp/many/$d/One.hs"
        printf 'cabal-version: 3.0\nname: one\nversion: 1\nlibrary\n  default-language: Haskell2010\n  build-depends: base, %s\n  exposed-modules: One\n' $d >"$tmp/many/$d/one.cabal"
        (cd "$tmp/many/$d" && FHC_CACHE=$tmp/many/cache "$fhc" build >log 2>&1) &
    done
    wait; cat "$tmp"/many/*/log | grep -i 'GHC compiles\|error'; echo "$(cat "$tmp"/many/*/log | grep -c 'Compiling One') compiled"
}
check "ten builds that start at once with an empty cache don't disturb each other" 0 "^10 compiled$" many
check "GHC compiles none of them" 0 "!GHC compiles" cat "$tmp"/many/*/log

# The folder in /tmp for servers isn't closed to others here, so they go into the cache. The path of the first one is too long for a socket; the second one's name isn't ASCII.
mkdir -p "$tmp/far"; "$fhc" clean; cd "$tmp/far" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 3.0\nname: far\nversion: 1\nlibrary\n  default-language: Haskell2010\n  build-depends: base\n  exposed-modules: Far\n' >far.cabal
printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Far where\nfar :: Int\nfar = $([| 1 + 1 |])\n' >Far.hs
# in_cache FOLDER WHERE [TEMPORARY]: builds with a cache that has the same helpers, and with that folder for temporary files, and shows what is then in the folder WHERE.
in_cache() ( mkdir -p "$1" && ln -s "$FHC_CACHE"/* "$1" && rm -f "$1/servers"; open=/tmp/fhc-${tmp##*/}; mkdir -m 755 "$open"; export FHC_CACHE=$1 USER=${tmp##*/} TMPDIR=${3:-$tmp}; "$fhc" build >"$tmp/out" 2>&1; grep "GHC compiles\|by GHC" "$tmp/out" || ls $2; "$fhc" clean; rmdir "$open" )
check "splices run where the path of the cache is long" 0 "^t[0-9a-f]{12}$" in_cache "$tmp/far/$(printf 'a-long-name-%.0s' 1 2 3 4 5)" "$tmp/fhc-????????"
deep=$tmp/farther/$(printf 'a-long-name-%.0s' 1 2 3 4 5)
check "and where that for temporary files is long, too" 0 "^door-[0-9a-f]{12}$" in_cache "$deep" dist-newstyle/fhc "$deep"
check "and where its name isn't ASCII" 0 "^t[0-9a-f]{12}$" in_cache "$tmp/Zwölf" "$tmp/Zwölf/servers"

# The sandboxes of coding agents often allow no sockets, and files only in the project. The program for splices is reached through pipes in the project then, and what the cache lacks is kept there, too.
mkdir -p "$tmp/boxed/cache"; "$fhc" clean; cd "$tmp/boxed" || exit 1
echo 'packages: .' >cabal.project
printf 'cabal-version: 3.0\nname: boxed\nversion: 1\nlibrary\n  default-language: Haskell2010\n  build-depends: base\n  exposed-modules: Boxed\nexecutable boxed\n  default-language: Haskell2010\n  main-is: Main.hs\n  hs-source-dirs: app\n  build-depends: base, boxed\n' >boxed.cabal
printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Boxed where\nboxed :: Int\nboxed = $([| 1 + 1 |])\n' >Boxed.hs
mkdir app; printf 'module Main where\nimport Boxed\nmain = print boxed\n' >app/Main.hs
ln -s "$FHC_CACHE"/* cache; rm -f cache/packs cache/start cache/servers; chmod 500 cache
in_box() { FHC_SOCKETS=off FHC_CACHE=$tmp/boxed/cache "$fhc" "$@" 2>&1; }
check "splices run where no program can listen at a socket" 0 "!GHC compiles|by GHC|rror" in_box build all
check "their server listens at a pipe in the project" 0 "^door-[0-9a-f]{12}$" bash -c "ls dist-newstyle/fhc | grep -x 'door-[0-9a-f]*'"
check "what a cache lacks that can't be written is in the project" 0 "^packs start $" bash -c "ls dist-newstyle/fhc/cache | tr '\n' ' '"
server=$(cat dist-newstyle/fhc/splicer.pid); change 's/1 + 1/20 + 1/' Boxed.hs
check "the next build finds all of that" 0 "^21$" in_box run -v0 boxed
check "and the same server" 0 "^$server$" cat dist-newstyle/fhc/splicer.pid
# The first message has the environment in it. macOS wakes nobody who waits for a message that fills a pipe at once.
export FILL=$(printf 'x%.0s' {1..70000}); change 's/20 + 1/21 + 1/' Boxed.hs
check "a message comes through that is larger than a pipe" 0 "!GHC compiles|by GHC|rror" in_box build all
unset FILL; change 's/21 + 1/30 + 1/' Boxed.hs
check "a build outside has a server at a socket" 0 "/t[0-9a-f]{12}$" bash -c "'$fhc' build all -v0 && cat dist-newstyle/fhc/splicer"
# In a container whose first process waits for nobody, an ended process stays, as a zombie.
ended() { for _ in 1 2 3 4 5 6 7 8 9 10; do kill -0 "$1" 2>/dev/null && [ "$(cut -d' ' -f3 "/proc/$1/stat" 2>/dev/null)" != Z ] || { echo ended; return; }; sleep 0.1; done; }
"$fhc" clean; check "fhc clean ends the server at the pipe, too" 0 "^ended$" ended "$server"
at_once() { in_box build all -v0; in_box clean; sleep 1; ls dist-newstyle/fhc | tr '\n' ' '; }
check "and one that is just starting" 0 "^cabal lock $" at_once
cat >Stop.hs <<'END'
module Stop (stop) where
import Foreign.C (CInt (..))
foreign import ccall "_exit" exit :: CInt -> IO ()
stop :: FilePath -> IO Int
stop file = do
  appendFile file "x"
  n <- length <$> readFile file
  if n == 1 then 0 <$ exit 1 else pure n
END
change 's/exposed-modules: Boxed/exposed-modules: Boxed Stop/; s/depends: base$/depends: base, template-haskell/' boxed.cabal
printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Boxed where\nimport Language.Haskell.TH.Syntax (lift, runIO)\nimport Stop (stop)\nboxed :: Int\nboxed = $(runIO (stop "%s") >>= lift)\n' "$tmp/stopped" >Boxed.hs
check "a module is compiled again if the server at the pipe stops" 0 "!GHC compiles|by GHC|rror" in_box build all
check "by another server" 0 "^2$" in_box run -v0 boxed
in_box clean >/dev/null
chmod 700 cache
# The server outlives the shell that started it. A shell of nix takes its folder for temporary files with it.
printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Boxed where\nboxed :: Int\nboxed = $([| 1 + 1 |])\n' >Boxed.hs
mkdir "$tmp/shell"; TMPDIR=$tmp/shell "$fhc" build all -v0; rm -r "$tmp/shell"; change 's/1 + 1/40 + 2/' Boxed.hs
check "a server outlives the folder for temporary files that it began with" 0 "!GHC compiles|by GHC|rror" "$fhc" build all
# Something listens at the server's socket, but hangs up on everybody. All these modules meet it at once, and one of them has to replace it for all.
socket=$(cat dist-newstyle/fhc/splicer); "$fhc" clean; change 's/40 + 2/50 + 2/' Boxed.hs
for n in {1..9}; do printf '{-# LANGUAGE TemplateHaskell #-}\nmodule M%s where\nm :: Int\nm = $([| %s + 1 |])\n' $n $n >M$n.hs; done
change 's/exposed-modules: Boxed Stop/& M1 M2 M3 M4 M5 M6 M7 M8 M9/' boxed.cabal
python3 -I -c 'import socket, sys
s = socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.listen(9)
while True: s.accept()[0].close()' "$socket" & other=$!
for _ in {1..50}; do [ -S "$socket" ] && break; sleep 0.1; done
check "another server is started if one only hangs up" 0 "!GHC compiles|by GHC|rror" "$fhc" build all
[ "${other:-0}" -gt 1 ] && kill "$other" 2>/dev/null
"$fhc" clean

# Packages about things that once differed only in a build: there the driver compiles many modules in one process, and its messages have the words of `ghc --make`.
for package in waiting splices documented; do
    cp -R "$here/whole/$package" "$tmp/$package"; cd "$tmp/$package" || exit 1
    "$fhc" build all >"$tmp/out" 2>&1
    check "all files of the package '$package' are GHC's" 0 "^[0-9]+ modules: interface same [0-9]+, object same [0-9]+$" python3 -I "$root/tests/packages/each.py" .
    "$fhc" clean
done

[ $failures = 0 ] && echo "All checks passed." || { echo "$failures checks failed."; exit 1; }
