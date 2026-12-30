#!/bin/bash
# What is kept from earlier builds must not serve when something has changed that is easy to overlook: a name that a module uses without mentioning it, a text in a type that
# isn't UTF-8 or looks like a path, a comment that a preprocessor drops, a package that was built again under the same id.
# Needs what run.sh needs. Takes about a minute.
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
fhc=${FHC_PROGRAM:-$root/out/fhc}
tmp=$(mktemp -d) && tmp=$(cd "$tmp" && pwd -P) || exit 1
export FHC_CACHE=$tmp/cache FHC_COMPILER=exact HOME=$tmp/home CABAL_DIR=$tmp/home/.cabal
mkdir -p "$HOME"
finish() { for d in "$tmp"/work/*/; do cd "$d" && "$fhc" clean; done >/dev/null 2>&1; cd /; rm -rf "${tmp:?}"; }
trap finish EXIT
failures=0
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
# project NAME MODULES [FIELD..]: a new folder with a library of these modules
project() {
    mkdir -p "$tmp/work/$1" && cd "$tmp/work/$1" || exit 1
    echo 'packages: .' >cabal.project
    printf 'cabal-version: 2.4\nname: %s\nversion: 0.1\nlibrary\n  default-language: Haskell2010\n  build-depends: base, ghc-prim, template-haskell\n  exposed-modules: %s\n' "$1" "$2" >"$1.cabal"
    shift 2; for f in "$@"; do printf '  %s\n' "$f"; done >>"$(ls ./*.cabal)"
}
# The interfaces of a build, in a folder of their own
keep() { rm -rf "${tmp:?}/$1"; mkdir "$tmp/$1"; (cd dist-newstyle/fhc/exact && find . -name '*.dyn_hi' -type f | tar -cf - -T -) | tar -C "$tmp/$1" -xf -; }
same() { [ -n "$(ls "$tmp/$1")" ] && diff -r "$tmp/$1" "$tmp/$2"; }
alone() { rm -rf dist-newstyle; FHC_SHARE=off "$fhc" build all -v0; }

# Each of these modules uses a name of A that isn't a word of its own in the text. A has them all from Names, so nothing that A declares changes.
project names "Names A Op Digit Hash Guard Pure Quotient Local" ''
cat >Names.hs <<'END2'
{-# LANGUAGE MagicHash #-}
module Names where
(∘) :: (b -> c) -> (a -> b) -> a -> c
f ∘ g = \x -> f (g x)
x, y :: Int
x = 1
y = 2
f# :: Int -> Int -> Int
f# = (+)
END2
exports() { printf 'module A (own%s) where\nimport Names\nimport Control.Monad (guard)\nimport Data.Ratio (Ratio)\nown :: Int\nown = 1\n' "$1" >A.hs; }
exports ', (∘), x, y, f#, guard, pure, Ratio'
change_hash() { printf '{-# LANGUAGE MagicHash #-}\n' | cat - A.hs >A.new && mv A.new A.hs; }
change_hash
printf 'module Op where\nimport A\nk :: Int -> Int\nk = succ∘pred\n' >Op.hs
printf 'module Digit where\nimport A\nk :: Int\nk = max 1x\n' >Digit.hs
printf '{-# LANGUAGE MagicHash #-}\nmodule Hash where\nimport A\nk :: Int\nk = f#y 1\n' >Hash.hs
printf '{-# LANGUAGE MonadComprehensions, RebindableSyntax #-}\nmodule Guard where\nimport Prelude\nimport A\nk :: Maybe Int -> Maybe Int\nk m = [ n | n <- m, n > 2 ]\n' >Guard.hs
printf '{-# LANGUAGE ApplicativeDo, RebindableSyntax #-}\nmodule Pure where\nimport Prelude hiding (pure)\nimport Control.Monad (join)\nimport A\nk :: Maybe Int -> Maybe Int -> Maybe Int\nk a b = do { n <- a; m <- b; let { s = n + m }; return s }\n' >Pure.hs
# GHC gives this type, `guard` and `pure` a number in an interface instead of their text.
printf 'module Quotient where\nimport A\nk :: Ratio Int -> Int\nk _ = 1\n' >Quotient.hs
printf 'module Local where\nimport A\nk :: Int\nk = own\n' >Local.hs
check "a module with names that A passes on" 0 "!rror" "$fhc" build all
exports ', y'; change_hash
errors='^(Op|Digit|Hash|Guard|Pure|Quotient)\.hs:[0-9]+:[0-9-]+: error'
ghcs() { ghc -v0 -XHaskell2010 -fkeep-going -outputdir "$tmp/objects" --make Op Digit Hash Guard Pure Quotient 2>&1 | grep -Eo "$errors" | sort -u | tr '\n' ' '; }
check "without them GHC refuses all six that use one" 0 "^Digit.hs:4:[0-9-]+: error Guard.hs:.* Hash.hs:.* Op.hs:4:9: error Pure.hs:.*error Quotient.hs:.*error $" ghcs
# After an error fhc begins no other module, so each has its turn as the only one that is wrong.
wrong() {
    local m n
    for m in Digit Guard Hash Op Pure Quotient; do
        mkdir "$tmp/aside"
        for n in Digit Guard Hash Op Pure Quotient; do [ $n = $m ] || { cp -p $n.hs "$tmp/aside"; printf 'module %s where\n' $n >$n.hs; }; done
        "$fhc" build all >"$tmp/out" 2>&1 && echo "$m.hs is accepted"; grep -Eo "$errors" "$tmp/out" | sort -u
        mv "$tmp"/aside/* .; rmdir "$tmp/aside"
    done | tr '\n' ' '
}
check "and so does fhc" 0 "^$(ghcs)$" wrong
rm -rf dist-newstyle
check "also when nothing but the shared modules is left" 0 "^$(ghcs)$" wrong

# A program can be a function that its module only imports.
project start "Lib" ''
printf 'executable run\n  default-language: Haskell2010\n  build-depends: base, start\n  main-is: Main.hs\n' >>start.cabal
printf 'module Lib (main, other) where\nmain :: IO ()\nmain = print 1\nother :: Int\nother = 2\n' >Lib.hs
printf 'import Lib\n' >Main.hs
check "a program whose function is imported" 0 "^1$" "$fhc" run -v0 exe:run
sed 's/(main, other)/(other)/' Lib.hs >Lib.new && mv Lib.new Lib.hs; printf 'also :: IO ()\nalso = main\n' >>Lib.hs
check "and isn't there any more" 1 "The IO action .main. is not defined in module .Main." "$fhc" build all

# Texts in types with characters that UTF-8 lacks, and some that look like the marks for folders in shared modules. The header has the interface name a path, which has to move.
project texts "Key Use" ''
echo '#define NUMBER 1' >number.h
printf '{-# LANGUAGE CPP, DataKinds #-}\nmodule Key where\n#include "number.h"\ntype Key = "a\\0b"\ntype Half = "\\xD800"\ntype Mark = "\\SOHroot\\SOH/number.h"\nnumber :: Int\nnumber = NUMBER\n' >Key.hs
printf '{-# LANGUAGE DataKinds, TypeOperators #-}\nmodule Use where\nimport Key\nimport Data.Type.Equality\nkey :: Key :~: "a\\0b"\nkey = Refl\nhalf :: Half :~: "\\xD800"\nhalf = Refl\nmark :: Mark :~: "\\SOHroot\\SOH/number.h"\nmark = Refl\n' >Use.hs
"$fhc" build all -v0; alone; cp -R . ../texts2; cd ../texts2 || exit 1; alone; keep texts-alone
rm -rf dist-newstyle; echo '-- changed' >>Use.hs
build() { "$fhc" build all >"$tmp/out" 2>&1; local code=$?; cat "$tmp/out"; return $code; }
check "what sees odd texts in types of a module from another folder can be compiled" 0 "Compiling Use" build
check "and that module isn't" 0 "!Compiling Key" cat "$tmp/out"
sed -i.bak '$d' Use.hs; rm Use.hs.bak; "$fhc" build all -v0; keep texts-shared
check "its interface is that of a build from nothing" 0 "" same texts-alone texts-shared
# A path in a type that is also that of a header: GHC keeps such a text once. Where the header lies elsewhere there are two, in another order.
project path "Path" ''
echo '#define NUMBER 1' >number.h
printf '{-# LANGUAGE CPP, DataKinds #-}\nmodule Path where\n#include "number.h"\ntype Path = "%s"\nnumber :: Int\nnumber = NUMBER\n' "$PWD/number.h" >Path.hs
"$fhc" build all -v0; rm -rf dist-newstyle; cp -R . ../path2; cd ../path2 || exit 1; "$fhc" build all -v0; keep path-shared; alone; keep path-alone
check "nor does a path in a type change" 0 "" same path-alone path-shared

# An interface has the hash of the file itself, not of what a preprocessor makes of it.
project given "Given" ''
printf '#!/bin/sh\ngrep -v "^-- dropped" "$2" >"$3"\n' >drop.sh; chmod +x drop.sh
printf '{-# OPTIONS_GHC -F -pgmF ./drop.sh #-}\nmodule Given where\n-- dropped: one\nx :: Int\nx = 1\n' >Given.hs
"$fhc" build all -v0; sed -i.bak 's/one$/two/' Given.hs; rm Given.hs.bak
"$fhc" build all -v0; keep given-shared; alone; keep given-alone
check "a comment that a preprocessor drops changes the hash of the source" 0 "" same given-alone given-shared

# What a package's splices find when it is built decides about its interface, and its id doesn't tell.
mkdir -p "$tmp/dep/dep-0.1"; cd "$tmp/dep" || exit 1
printf 'cabal-version: 2.4\nname: dep\nversion: 0.1\nlibrary\n  default-language: Haskell2010\n  build-depends: base, template-haskell\n  exposed-modules: Dep\n' >dep-0.1/dep.cabal
printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Dep where\nimport Language.Haskell.TH\nimport Language.Haskell.TH.Syntax\ndep :: $(conT . mkName =<< fmap (head . lines) (runIO (readFile "%s")))\ndep = minBound\n' "$tmp/dep/type" >dep-0.1/Dep.hs
echo Int >type; COPYFILE_DISABLE=1 tar -czf dep-0.1.tar.gz dep-0.1
project user "User" ''
sed -i.bak 's/base,/base, dep,/' user.cabal; rm user.cabal.bak; echo "packages: $tmp/dep/dep-0.1.tar.gz" >>cabal.project
printf 'module User where\nimport Dep\nuser :: String\nuser = show dep\n' >User.hs
check "a project with a package" 0 "!rror" "$fhc" build all
conf() { find "$FHC_CACHE" "$HOME" -name 'dep-0.1*.conf' | head -1; }
first=$(conf); keep user-first
echo Bool >"$tmp/dep/type"; rm -rf dist-newstyle "${FHC_CACHE:?}"/store "${FHC_CACHE:?}"/*/store
check "the package is built again" 0 "!rror" "$fhc" build all
check "under the same id" 0 "^$first$" conf
"$fhc" build all -v0; keep user-second; mv "$FHC_CACHE/modules" "$tmp/modules"; mv "$FHC_CACHE/packs" "$tmp/packs"; alone; keep user-alone
check "and its new interface counts" 0 "" same user-alone user-second
check "which isn't the old one" 1 "differ" same user-first user-second
[ $failures = 0 ] && echo "All checks passed." || { echo "$failures checks failed."; exit 1; }
