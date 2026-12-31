#!/bin/bash
# Small projects for single cases, each beside what GHC and cabal do with it.
# Needs what run.sh needs.
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
fhc=${FHC_PROGRAM:-$root/out/fhc}
tmp=$(mktemp -d) && tmp=$(cd "$tmp" && pwd -P) || exit 1
export FHC_CACHE=$tmp/cache FHC_COMPILER=exact FHC_SHARE=off FHC_PACKAGES=plain HOME=$tmp/home CABAL_DIR=$tmp/home/.cabal COPYFILE_DISABLE=1
mkdir -p "$HOME/.cabal"
finish() { for d in "$tmp"/*/dist-newstyle "$tmp"/*/*/dist-newstyle; do [ -d "$d" ] && (cd "$d/.." && "$fhc" clean); done; rm -rf "${tmp:?}"; }
trap finish EXIT
failures=0
# is NAME WANTED GOT
is() {
    if [ "$2" = "$3" ]; then echo "ok      $1"; else
        failures=$((failures + 1)); echo "FAILED  $1: wanted <, got >"; diff <(echo "$2") <(echo "$3") | head -30 | sed 's/^/        /'
    fi
}
# has NAME PATTERN GOT
has() { if grep -Eq -- "$2" <<<"$3"; then echo "ok      $1"; else failures=$((failures + 1)); echo "FAILED  $1: no /$2/ in"; sed 's/^/        /' <<<"$3" | tail -15; fi; }
# package NAME KIND DEPENDS [FIELD]: a folder with a package of one component. KIND is `library` with a module `NAME` in capitals, or `executable NAME`.
package() {
    local first="main-is: Main.hs"; [ "$2" = library ] && first="exposed-modules: $(tr a-z A-Z <<<"$1")"
    mkdir -p "$1"
    printf 'cabal-version: 2.4\nname: %s\nversion: 0.1\n%s\n  %s\n  build-depends: base%s\n  default-language: Haskell2010\n  %s\n' "$1" "$2" "$first" "$3" "$4" >"$1/$1.cabal"
}
fresh() { mkdir -p "$tmp/$1" && cd "$tmp/$1" || exit 1; echo "packages: ${2:-*/*.cabal}" >cabal.project; }
# both NAME PROGRAM [OPTION..]: fhc's program has to say what cabal's does.
both() {
    local name=$1 program=$2 theirs ours; shift 2
    theirs=$(cabal build "$program" --offline -v0 --builddir="$tmp/theirs" "$@" 2>&1 && "$(find "$tmp/theirs" -type f -name "$program" -perm -100 | head -1)" 2>&1)
    ours=$("$fhc" build "$program" -v0 "$@" 2>&1 && "$("$fhc" list-bin "$program")" 2>&1)
    [ "$theirs" ] || theirs="something from cabal"
    is "$name" "$theirs" "$ours"; rm -rf "${tmp:?}/theirs"
}

# ---- GHCi gets what the last build of its kind was made from ----
fresh repl; package l library ""; package e "executable e" ", l"
value() { printf 'module L where\nl :: Int\nl = %s\n' "$1" >l/L.hs; }
ask() { echo 'print L.l' | "$fhc" repl e -v0 2>&1 | grep -o '[0-9]*$' | tail -1; }
printf 'import L\nmain = print l\n' >e/Main.hs
value 1; "$fhc" build all -v0; is "GHCi has a library" 1 "$(ask)"
value 2; "$fhc" build all -O1 -v0; value 1
has "a build that is up to date stays so after another kind" "Up to date" "$("$fhc" build all 2>&1)"
is "GHCi after a build with -O1 of other text" 1 "$(ask)"
value 3; "$fhc" typecheck all >/dev/null 2>&1; value 1
is "GHCi after a check of other text" 1 "$(ask)"
echo "write-ghc-environment-files: always" >>cabal.project; "$fhc" build all -v0
value 4; "$fhc" build all -O1 -v0; value 1; "$fhc" build all -v0
echo 'import L; main = print l' >T.hs; is "GHC's environment file after a build with -O1 of other text" 1 "$(ghc -v0 -e main T.hs 2>&1)"

# ---- Commas and quotes in options ----
fresh options; package o "executable o" ""; cd o || exit 1; echo "packages: ." >cabal.project
printf '{-# LANGUAGE CPP #-}\nmain = print [LIST]\n' >Main.hs
both "a comma in --ghc-options" o --ghc-options=-DLIST=1,2
both "quotes in --ghc-options" o '--ghc-options="-DLIST=3, 4" -Wno-tabs'
printf 'main = print 1\n' >Main.hs
if [ "$(uname)" = Darwin ]; then both "commas for the linker" o --ghc-options=-optl-Wl,-rpath,/some/where; fi
printf '#!/bin/sh\necho "main = putStrLn \\"<$4>\\"" >"$3"\n' >convert.sh; chmod +x convert.sh
echo '{-# OPTIONS_GHC -F -pgmF ./convert.sh -optF a,b #-}' >Main.hs; both "a comma in a pragma" o
echo '{-# OPTIONS_GHC -F -pgmF ./convert.sh "-optFa b" #-}' >Main.hs; both "a string in a pragma" o

# ---- The main module among the other modules ----
# cabal takes it out for old descriptions, whichever file it is in. GHC gets it twice for newer ones and refuses it.
fresh mains
other_main() {
    mkdir -p "$1"
    printf 'cabal-version: %s\nname: %s\nversion: 0.1\nbuild-type: Simple\nexecutable %s\n  main-is: %s\n  other-modules: Main, Low\n  build-depends: base\n  default-language: Haskell2010\n' "$2" "$1" "$1" "$3" >"$1/$1.cabal"
    printf 'module Low where\nlow :: Int\nlow = 1\n' >"$1/Low.hs"
    # The main module of another program, which this one can't compile
    printf 'module Main where\nimport Data.Map\nmain = print empty\n' >"$1/Main.hs"
    printf 'module Main where\nimport Low\nmain :: IO ()\nmain = putStrLn "%s has $low"\n' "$1" >"$1/$3"
}
other_main old 1.12 Main.hs; other_main older 1.10 Driver.hs; other_main new 2.4 Main.hs; other_main newer 3.0 Driver.hs
for p in old older new newer; do
    theirs=$(cabal build "$p" --offline -v1 --builddir="$tmp/theirs" 2>&1; "$(find "$tmp/theirs" -type f -name "$p" -perm -100 | head -1)" 2>&1); ours=$("$fhc" build "$p" -v1 2>&1; "$("$fhc" list-bin "$p")" 2>&1)
    spoken() { grep -A 1 'orkaround\|GHC-29235\|defined in\| has ' <<<"$1" | grep -v '^\[\|^--\|^Error'; }
    is "Main among the other modules of $p" "$(spoken "$theirs")" "$(spoken "$ours")"
done

# ---- A preprocessor that writes nothing ----
fresh silent .; package s "executable s" ""; mv s/s.cabal .
printf '#!/bin/sh\nif grep -q skip "$2"; then exit 0; fi\ncat "$2" >"$3"\n' >convert.sh; chmod +x convert.sh
printf '{-# OPTIONS_GHC -F -pgmF ./convert.sh #-}\nmain = print 1\n' >Main.hs
"$fhc" build -v0; echo "-- skip" >>Main.hs
text=$("$fhc" build -v1 2>&1); has "a build fails if a preprocessor writes nothing" "^1 .*hspp: .*does not exist" "$? $(tr '\n' ' ' <<<"$text")"
text=$("$fhc" --as-ghc -c Main.hs 2>&1); has "so does fhc ghc" "^1 .*hspp: .*does not exist" "$? $(tr '\n' ' ' <<<"$text")"

# ---- A package from a database of the project ----
fresh database; mkdir made; cd made || exit 1; here=$PWD id=foo-0.1 end=so; [ "$(uname)" = Darwin ] && end=dylib
printf 'module Foo where\nfoo :: Int\nfoo = 7\n' >Foo.hs
ghc -v0 -dynamic-too -this-unit-id $id -c Foo.hs; ar -qc libHS$id.a Foo.o 2>/dev/null
ghc -v0 -dynamic -shared -this-unit-id $id Foo.dyn_o -o libHS$id-ghc9.8.4.$end $([ $end = dylib ] && echo "-optl-Wl,-install_name,$here/libHS$id-ghc9.8.4.$end")
cat >foo.conf <<END
name: foo
version: 0.1
visibility: public
id: $id
key: $id
abi: $(ghc --abi-hash -this-unit-id $id Foo)
exposed: True
exposed-modules: Foo
import-dirs: $here
library-dirs: $here
dynamic-library-dirs: $here
hs-libraries: HS$id
depends: $(ghc-pkg field base id --simple-output)
END
ghc-pkg init ../db; ghc-pkg --package-db ../db update foo.conf -v0; cd .. || exit 1
package d "executable d" ", foo"; mv d/d.cabal .
printf 'packages: .\npackage-dbs: clear, global, %s/db\n' "$PWD" >cabal.project; printf 'import Foo\nmain = print foo\n' >Main.hs
"$fhc" build -v0 >out 2>&1; is "a package from a database of the project" 7 "$(grep -v "^fhc: leaving this to cabal: foo-0.1 is in a package database of the project" out; find dist-newstyle -type f -name d -perm -100 -exec {} \; -quit)"

# ---- Before version 1.8 of the format every component sees the packages that any of them names ----
fresh whole; mkdir o; printf 'module O where\no :: Int\no = 5\n' >o/O.hs; printf 'import O\nmain = print o\n' >o/Main.hs
printf 'name: o\nversion: 0.1\nbuild-type: Simple\ncabal-version: >= 1.2\n\nlibrary\n  exposed-modules: O\n\nexecutable whole\n  main-is: Main.hs\n  other-modules: O\n  build-depends: base\n' >o/o.cabal
both "a library that names no packages in an old description" whole all

# ---- A data file that two patterns name, and that nobody may write to ----
fresh data; mkdir foo-0.1; echo "some words" >foo-0.1/words.txt; chmod 444 foo-0.1/words.txt
printf 'cabal-version: 2.4\nname: foo\nversion: 0.1\ndata-files: *.txt, words.txt\n\nlibrary\n  exposed-modules: FOO\n  other-modules: Paths_foo\n  autogen-modules: Paths_foo\n  build-depends: base\n  default-language: Haskell2010\n' >foo-0.1/foo.cabal
printf 'module FOO where\nimport Paths_foo\nfoo :: IO String\nfoo = getDataFileName "words.txt" >>= readFile\n' >foo-0.1/FOO.hs
tar czf foo-0.1.tar.gz foo-0.1; package p "executable p" ", foo"; printf 'import FOO\nmain = foo >>= putStr\n' >p/Main.hs
# Not with `both`: fhc would take the package that cabal has built.
echo "packages: p foo-0.1.tar.gz" >cabal.project; is "a data file that two patterns name" "some words" "$("$fhc" build p -v0 2>&1 && "$("$fhc" list-bin p)")"

# ---- An hs-boot file that no import leads to ----
# GHC compiles it if it lies beside its module. In a package, the module then has what the file promises to others.
fresh promises; package q "executable q" "" "other-modules: Low"
printf 'module Low where\nlow :: Int\nlow = 1\n' >q/Low.hs; printf 'module Low where\nlow :: Itn\n' >q/Low.hs-boot; printf 'import Low\nmain = print low\n' >q/Main.hs
# fhc writes the names of files as the project's folder sees them.
said() { grep -v '^Error\|^$' <<<"$1" | sed 's,^q/,,'; }
is "a mistake in an hs-boot file that nobody imports" "$(said "$(cabal build q --offline -v0 --builddir="$tmp/theirs" 2>&1)")" "$(said "$("$fhc" build q -v0 2>&1)")"
mkdir foo-0.1; printf 'cabal-version: 2.4\nname: foo\nversion: 0.1\n\nlibrary\n  exposed-modules: Shape, Tell\n  build-depends: base\n  default-language: Haskell2010\n' >foo-0.1/foo.cabal
printf 'module Shape where\nnewtype Shape = Square Int\ninstance Show Shape where show (Square n) = "a square of " ++ show n\n' >foo-0.1/Shape.hs
printf 'module Shape where\ndata Shape\ninstance Show Shape\n' >foo-0.1/Shape.hs-boot
printf 'module Tell where\nimport {-# SOURCE #-} Shape\ntell :: Shape -> String\ntell s = "It is " ++ show s\n' >foo-0.1/Tell.hs
tar czf foo-0.1.tar.gz foo-0.1; package p "executable p" ", foo"; printf 'import Shape\nimport Tell\nmain = putStrLn (tell (Square 2))\n' >p/Main.hs
echo "packages: p foo-0.1.tar.gz" >cabal.project; is "an instance that a package's hs-boot file promises" "It is a square of 2" "$("$fhc" build p -v0 2>&1 && "$("$fhc" list-bin p)" 2>&1)"
# cabal copies such a file to beside what a preprocessor makes of the module.
fresh generated; package g "executable g" "" "other-modules: Low, High"
printf 'module Low where\nimport High\n#define SEVEN 7\nlow :: Int\nlow = high (#const SEVEN)\n' >g/Low.hsc; printf 'module Low where\nlow :: Int\n' >g/Low.hs-boot
printf 'module High where\nimport {-# SOURCE #-} Low\nhigh :: Int -> Int\nhigh n = if n > 100 then n + length [low | n < 0] else high (n * 3)\n' >g/High.hs; printf 'import Low\nmain = print low\n' >g/Main.hs
both "an hs-boot file beside a module for hsc2hs" g
FHC_COMPILER=ghc both "an hs-boot file beside a module for hsc2hs, with GHC" g

# ---- What a package says to unlit, and headers among its C sources ----
fresh words; package l "executable l" "" "ghc-options: -optL -q"; sed 's/main-is: .*/main-is: README.lhs/' l/l.cabal >l/new && mv l/new l/l.cabal
printf 'Text right beside the program:\n> main = print 1\nand after it.\n' >l/README.lhs; both "-optL -q for a program without blank lines around it" l
package c "executable c" "" "c-sources: seven.c seven.h"
printf '#include "seven.h"\nint seven(void) { return SEVEN; }\n' >c/seven.c; printf '#define SEVEN 7\nint seven(void);\n' >c/seven.h
printf 'foreign import ccall seven :: IO Int\nmain = seven >>= print\n' >c/Main.hs; both "a header among the C sources" c

# ---- Ctrl-C while packages are built ----
fresh interrupted; package foo library ""; package bar library ", foo"
printf 'module FOO where\nfoo :: Int\nfoo = 7\n' >foo/FOO.hs
printf '#!/bin/sh\nsleep 6\ncat "$2" >"$3"\n' >slow.sh; chmod +x slow.sh
printf '{-# OPTIONS_GHC -F -pgmF %s/slow.sh #-}\nmodule BAR where\nimport FOO\nbar :: Int\nbar = foo\n' "$PWD" >bar/BAR.hs
for n in foo bar; do mv $n $n-0.1; tar czf $n-0.1.tar.gz $n-0.1; done
package p "executable p" ", foo, bar"; package q "executable q" ", foo" "ghc-options: -ddump-types"
printf 'packages: . ../foo-0.1.tar.gz ../bar-0.1.tar.gz\n' >p/cabal.project; printf 'import BAR\nmain = print bar\n' >p/Main.hs
printf 'packages: . ../foo-0.1.tar.gz\n' >q/cabal.project; printf 'import FOO\nmain = print foo\n' >q/Main.hs
python3 -I - "$fhc" >stopped <<'END'
import os, signal, subprocess, sys, time
# A shell lets its background jobs ignore the signal, and programs inherit that.
signal.signal(signal.SIGINT, signal.default_int_handler)
# The program leads a group of its own, and only that group gets the signal. Until `wait` its number is its own.
p = subprocess.Popen([sys.argv[1], 'build', '-v1'], cwd='p', stdout=open('p.log', 'w'), stderr=subprocess.STDOUT, start_new_session=True)
first = False
for _ in range(400):
    time.sleep(.05)
    first = '[1 of 2]' in open('p.log').read()
    if first: break
time.sleep(1)
assert p.pid > 1 and os.getpgid(p.pid) == p.pid != os.getpgid(0)
os.killpg(p.pid, signal.SIGINT)
try:
    print(first, p.wait(timeout=20) != 0)
except subprocess.TimeoutExpired:
    # Not waited for yet, so the number is still its own.
    os.killpg(p.pid, signal.SIGKILL)
    p.wait()
    print('still running after 20 s')
END
is "Ctrl-C after the first package" "True True" "$(cat stopped)"
has "that package is as good as any other" "^7$" "$(cd q && "$fhc" build -v0 2>&1 && "$("$fhc" list-bin q)")"

[ $failures = 0 ] && echo "all right" || echo "$failures failed"
[ $failures = 0 ]
