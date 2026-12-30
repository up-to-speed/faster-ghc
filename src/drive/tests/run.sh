#!/bin/bash
# Builds the example project beside this script in all the ways fhc has, and checks what comes out.
# Needs ghc and cabal on PATH, and fhc built: `blood build fhc.main -o out/fhc`.
# Usage: run.sh [WORD]    runs the checks whose names contain WORD, after those they rely on
# FHC_COMPILER chooses the compiler, as for fhc. It is `ghc` where fhc has no compiler of its own: with another GHC than 9.8.4, and on Windows.
{ # bash reads all of this before it runs anything, so the file can be edited meanwhile.
here=$(cd "$(dirname "$0")" && pwd)
fhc=${FHC_PROGRAM:-$here/../../../out/fhc}
tmp=$(mktemp -d) || exit 1
umask 022
only=${1:-}
export FHC_CACHE=${FHC_CACHE:-$tmp/cache}
# A home folder of their own: cabal and fhc write logs, stores and caches there. It has a copy of the package index.
mkdir -p "$tmp/home/.cache/cabal" "$tmp/home/.config"
mac() { [ "$(uname)" = Darwin ]; }
if [ -d "$HOME/.cache/cabal/packages" ]; then
    if mac; then cp -cR "$HOME/.cache/cabal/packages" "$tmp/home/.cache/cabal/packages"; else cp -R "$HOME/.cache/cabal/packages" "$tmp/home/.cache/cabal/packages"; fi
fi
export HOME=$tmp/home
# Packages are optimized behind a build only where that is tested.
export FHC_PACKAGES=plain
cp -R "$here/project" "$tmp/project"
chmod +x "$tmp/project/shapes/nested/discover.sh"
export PATH=$PATH:$tmp/project/shapes/nested
cd "$tmp/project" || exit 1
finish() { "$fhc" clean; rm -rf "$tmp"; }
trap finish EXIT
failures=0
# Whether fhc's own compilers can do the work of this GHC
ported() {
    [ "$(ghc --numeric-version)" = 9.8.4 ] || return 1
    case "$(ghc --print-target-platform)" in aarch64-apple-darwin | x86_64-apple-darwin | aarch64-*-linux* | x86_64-*-linux*) ;; *) return 1 ;; esac
}
ported || export FHC_COMPILER=ghc

# check NAME EXIT-STATUS PATTERN COMMAND…: PATTERN has to match the output; `!X` means X must not.
check() {
    local name=$1 want=$2 pattern=$3 out code
    shift 3
    case "$name" in *"$only"*) ;; *) "$@" >/dev/null 2>&1; return ;; esac
    out=$("$@" 2>&1); code=$?
    # Where Rosetta translates them, GHC's programs say this now and then, in the middle of a line.
    case "$out" in *"Ticker: poll failed"*) out=$(perl -0pe 's/\S+: Ticker: poll failed: Interrupted system call: Interrupted system call\s//g' <<<"$out") ;; esac
    local good=1
    [ "$code" = "$want" ] || good=0
    if [ "${pattern#!}" != "$pattern" ]; then grep -Eq -- "${pattern#!}" <<<"$out" && good=0
    else grep -Eq -- "$pattern" <<<"$out" || good=0; fi
    if [ $good = 1 ]; then echo "ok      $name"; else
        failures=$((failures + 1))
        echo "FAILED  $name: exit status $code, wanted $want and /$pattern/ in:"
        sed 's/^/        /' <<<"$out" | tail -${LINES_SHOWN:-15}
    fi
}
# edit FILE FROM TO: replaces text and remembers how it was
edit() { cp "$1" "$tmp/before"; edited=$1; sed "s/$2/$3/" "$tmp/before" >"$1"; cmp -s "$1" "$tmp/before" && echo "FAILED  nothing to edit in $1"; }
undo() { cp "$tmp/before" "$edited"; }
# stop SIGNAL TEXT: ends those servers of this test whose command line has TEXT. The program of such a server is in the test's own cache. Nothing else may end here: an empty TEXT
# is in the command line of every process that the user has. The list of processes is asked for only once: pkill asks each process for its arguments, and many such questions while
# processes start have brought macOS to a halt.
stop() {
    local servers
    if [ -z "$2" ] || [ -z "$FHC_CACHE" ]; then echo "FAILED  there is no server to stop"; failures=$((failures + 1)); return 1; fi
    servers=$(ps -axo pid=,args= | awk -v place="$FHC_CACHE/servers/" -v text="$2" 'index($2, place) == 1 && index($0, text) && $1 > 1 { print $1 }')
    [ -z "$servers" ] || kill "$1" $servers
}
# Whether fhc's server works with this GHC. With others cabal and GHC do everything themselves.
served() { case "$(ghc --numeric-version)" in 9.6.* | 9.8.* | 9.10.* | 9.12.* | 9.14.*) ;; *) return 1 ;; esac; }
# code NAME: what follows "error:" in GHC's messages, as a pattern. Before 9.6 no error had such a name, and in 9.6 that of a missing module has none.
code() { case "$(ghc --numeric-version) $1" in 9.4.* | 9.6.*\ GHC-87110) ;; *) echo " \\[$1\\]" ;; esac; }
# change FILE SCRIPT…: sed that writes into the file, which each system has its own option for
change() { cp "$1" "$tmp/unchanged"; local file=$1; shift; sed "$@" "$tmp/unchanged" >"$file"; }

internal=shapes/src/Data/Shape/Internal.hs
# Something cabal fetched, and a cp like GNU's, which refuses macOS's options.
mkdir -p dist-newstyle/src/fetched "$tmp/gnu"
printf '#!/bin/sh\nexit 1\n' >"$tmp/gnu/cp"; chmod +x "$tmp/gnu/cp"
check "a first build compiles everything" 0 "Linking .*shapely" env FHC_PLANNER=cabal "PATH=$tmp/gnu:$PATH" "$fhc" build all
[ $failures = 0 ] || exit 1
check "cabal's git checkouts are reused" 0 "" test -d dist-newstyle/fhc/cabal/src/fetched
# Only fhc's own planner says where files would be installed, and what settings say about each package.
plan() { python3 -I -c 'import json; bare = lambda x: {k: bare(v) for k, v in x.items() if k not in ("time", "dirs", "sense", "settings")} if isinstance(x, dict) else [bare(v) for v in x] if isinstance(x, list) else x; print(json.dumps(bare(json.load(open("dist-newstyle/fhc/plan.json"))), indent=1))'; }
plan >"$tmp/plan"
# `other` is a compiler that isn't used here.
other=ghc
case "$FHC_COMPILER" in
    ghc) other=own object=o0/shapes-0.2.1-inplace/Data/Shape/Internal.o;;
    own) object=o0/shapes-0.2.1-inplace/own/Data.Shape.Internal.o;;
    *) object=exact/shapes-0.2.1-inplace/Data/Shape/Internal.dyn_o;;
esac
check "object files get the usual permissions" 0 "^-rw-r--r--" ls -l dist-newstyle/fhc/$object
check "a second build has nothing to do" 0 "^Up to date$" "$fhc" build all
# Another program has the lock until fhc has said something, for 20 s at most.
perl -MFcntl=:flock -e 'open F, ">>", $ARGV[0]; flock F, LOCK_EX; open G, ">", $ARGV[1]; close G; for (1 .. 400) { last if -s $ARGV[2]; select undef, undef, undef, 0.05 }' \
    dist-newstyle/fhc/lock "$tmp/held" "$tmp/said" &
while [ ! -e "$tmp/held" ]; do sleep 0.02; done
check "a build says that it waits for another one" 0 "^fhc: waiting for another fhc" bash -c 'set -o pipefail; "$1" build all 2>&1 | tee "$2"' - "$fhc" "$tmp/said"
echo "-- a comment" >>$internal
check "a package compiles while another one that hides modules isn't wanted" 0 "!rror" "$fhc" build shapes
check "test suites pass" 0 "Test suite app-test: PASS" "$fhc" test all
edit $internal "Circle r -> circle r" "Circle r -> 'x'"
check "GHC words the first error, and the file is named from the project's directory" 1 "^$internal:[0-9:-]+: error:$(code GHC-83865)" "$fhc" build all
undo
[ "$FHC_COMPILER" = ghc ] || check "GHC's server isn't needed" 1 "" test -e dist-newstyle/fhc/server
check "a program writes a suite's main module, and a splice finds its own file" 0 "^(/.*/)?test/PlaceCase.hs has 11 lines" "$fhc" test found --test-show-details=streaming
# GHC doesn't look for them either.
if [ "$FHC_COMPILER" != ghc ]; then
    printf 'module NewCase (run) where\nrun :: IO ()\nrun = putStrLn "the new case runs"\n' >shapes/nested/test/NewCase.hs
    check "such a program sees new files" 0 "^the new case runs" "$fhc" test found --test-show-details=streaming
    rm shapes/nested/test/NewCase.hs
    "$fhc" test found >/dev/null
fi
check "test options reach the suite" 1 'arguments: ."fail"' "$fhc" test shapes-test --test-options=fail
check "a failing suite is named" 1 "Tests failed for test:shapes-test from shapes-0.2.1" "$fhc" test shapes-test --test-options=fail
check "a suite's output can be left out" 0 "!data files: ok" "$fhc" test shapes-test --test-show-details=failures
# A test suite that needs something that isn't there: cabal builds the rest, unless somebody asks for the tests.
mkdir "$tmp/hopeless"
cat >"$tmp/hopeless/hopeless.cabal" <<'END'
cabal-version: 2.4
name: hopeless
version: 0.1
library
  exposed-modules: Hopeless
  build-depends: base
  default-language: Haskell2010
test-suite never
  type: exitcode-stdio-1.0
  main-is: Never.hs
  build-depends: base, hopeless, directory < 1
  default-language: Haskell2010
END
printf 'module Hopeless where\nhope :: Int\nhope = 0\n' >"$tmp/hopeless/Hopeless.hs"
hopeless() { (cd "$tmp/hopeless" && "$fhc" "$@"); }
check "a package is built without test suites that nothing fits" 0 "Compiling Hopeless" hopeless build all
check "that isn't planned anew each time" 0 "^Up to date$" hopeless build all
check "with cabal's words for those who want the tests" 1 "because the solver picked a plan that does not include the test suites" hopeless test all
check "or insist on them" 1 "Error: \[Cabal-7107\]" hopeless build all --enable-tests
check "and they change nothing" 0 "^Up to date$" hopeless build all
hopeless clean
# Two suites that wait for each other: only if both run at once does either pass.
mkdir "$tmp/pair"
cat >"$tmp/pair/pair.cabal" <<'END'
cabal-version: 2.4
name: pair
version: 0.1
test-suite ping
  type: exitcode-stdio-1.0
  main-is: Meet.hs
  build-depends: base, directory
  default-language: Haskell2010
test-suite pong
  type: exitcode-stdio-1.0
  main-is: Meet.hs
  build-depends: base, directory
  default-language: Haskell2010
END
cat >"$tmp/pair/Meet.hs" <<'END'
module Main where
import Control.Concurrent (threadDelay)
import Control.Monad (unless)
import System.Directory (doesFileExist)
import System.Environment (getProgName)
import System.Exit (exitFailure)
import System.IO
main :: IO ()
main = do
  me <- getProgName
  putStrLn (me ++ " starts")
  hFlush stdout
  writeFile (me ++ ".here") ""
  let other = if me == "ping" then "pong" else "ping"
      wait :: Int -> IO Bool
      wait 0 = pure False
      wait n = do { there <- doesFileExist (other ++ ".here"); if there then pure True else threadDelay 100000 >> wait (n - 1) }
  met <- wait 100
  hPutStrLn stderr (me ++ (if met then " meets " else " misses ") ++ other)
  putStrLn (me ++ " ends")
  unless met exitFailure
END
pair() { (cd "$tmp/pair" && rm -f ./*.here && "$fhc" "$@" 2>&1; echo "exit $?") | tr '\n' ' '; }
"$fhc" build all --enable-tests --project-dir="$tmp/pair" >/dev/null 2>&1
meeting="Test suite ping: RUNNING... ping starts ping meets pong ping ends Test suite ping: PASS .*Test suite pong: RUNNING... pong starts pong meets ping pong ends Test suite pong: PASS .*exit 0"
check "suites run at the same time, and what they print doesn't mix" 0 "$meeting" pair test all
check "also if it is shown as it comes" 0 "$meeting" pair test all --test-show-details=streaming
(cd "$tmp/pair" && "$fhc" clean)
check "a program runs with arguments" 0 "^hello$" "$fhc" run shapely -- hello
check "C files find the headers of other packages in the project" 0 "^twice 18.0$" "$fhc" run shapely
check "-v0 prints only the program's output" 0 "!Up to date" "$fhc" run -v0 shapely -- hello
platform=$(ghc --print-target-platform)
place=dist-newstyle/build/${platform%%-*}-$(if mac; then echo osx; else echo linux; fi)/ghc-$(ghc --numeric-version)/app-1.0
check "list-bin names the place where cabal puts the program" 0 "/$place/x/shapely/build/shapely/shapely$" "$fhc" list-bin shapely
program=$place/x/shapely/build/shapely
check "the program is there" 0 "^hello$" $program/shapely hello
mkdir -p $program/shapely-tmp $place/x/shapely/cache
rm $program/shapely; touch $program/shapely $program/shapely-tmp/{Main,Other}.dyn_o $place/x/shapely/cache/build
check "a program that cabal has built since gives way to it" 0 "^hello$" "$fhc" run shapely hello
check "and cabal builds it again if asked" 0 "^(Main.hi )?Other.dyn_o( config registration)?$" echo $(ls $program/shapely-tmp $place/x/shapely/cache | grep -v :)
check "and the plan where cabal puts it" 0 "$PWD/$place/t/app-test/build/app-test/app-test\"" cat dist-newstyle/cache/plan.json
"$fhc" test app-test --test-show-details=streaming >/dev/null
check "a suite's log is where cabal puts it, with all that the suite printed" 0 "^Test suite app-test: RUNNING... shapes .* hello  Test suite app-test: PASS Test suite logged to: " tr '\n' ' ' <$place/t/app-test/test/app-1.0-app-test.log
check "and its result for programs, as cabal writes it" 0 '^PackageLog .package = PackageIdentifier .pkgName = PackageName "app", pkgVersion = mkVersion .1,0.., .* testResult = Pass., logFile = "/.*/app-1.0-app-test.log"' cat $place/t/app-test/test/app-1.0.log
# GHCi loads GHC's own kind of files, and only the exact compiler makes those.
ask() { local words=$1; shift; printf '%s\n' "$words" | "$fhc" repl "$@"; }
if [ -z "$FHC_COMPILER" ]; then
    check "GHCi loads the object files that are there" 0 "^Data.Shape.Internal .*Internal.dyn_o" ask ":show modules" lib:shapes
    check "and compiles nothing again" 0 "!Compiling|interpreted" ask ":show modules" lib:shapes
    check "GHCi starts in the package's directory" 0 "/shapes$" ask ":!pwd" lib:shapes
    check "GHCi interprets the main module of a program" 0 "Main .*interpreted" ask ":show modules" shapely
    check "and runs it" 0 "^hello$" ask ":main hello" shapely
    check "GHCi says nothing of modules if it gets none" 0 "!compiled module" ask ":quit" lib:shapes --repl-no-load
    check "GHCi gets options, and no modules if asked for none" 0 "^one$" ask 'putStrLn ((\case { 1 -> "one"; _ -> "more" }) 1)' lib:shapes --repl-options=-XLambdaCase --repl-no-load
    edit $internal "Circle r -> circle r" "Circle r -> 'x'"
    ghci_errors() { ask ":show modules" lib:shapes 2>&1 | grep -c "error: \[GHC-83865\]"; }
    check "only GHCi shows the errors of its modules" 0 "^1$" ghci_errors
    check "GHCi doesn't start if something below doesn't compile" 1 "Failed to build shapes" ask ":show modules" shapely
    undo
    check "GHCi loads everything once the error is fixed" 0 "!rror|interpreted" ask ":show modules" lib:shapes
    check "GHCi runs code of the project's other libraries, and C code" 0 "^ghci> Circle 1.0: 3" ask "putStr (report [Data.Shape.Circle 1])" shapes:lib:extras
    echo "write-ghc-environment-files: always" >cabal.project.local
    "$fhc" build all >/dev/null 2>&1
    check "a project can ask for a file that tells GHC about its packages" 0 "^package-id shapes-0.2.1-inplace-extras$" cat .ghc.environment.*
    check "with it GHC loads the project's libraries" 0 "^Circle 1.0: 3" ghc -e 'putStr (Data.Shape.Extras.report [Data.Shape.Circle 1])'
    rm cabal.project.local .ghc.environment.*
    "$fhc" build all >/dev/null 2>&1
    # An editor's language server sends a file and a script in GHC's place, which hands everything on except a session: it notes the words of that.
    printf '#!/bin/sh\nif [ "$1" = --interactive ]; then pwd >"$NOTES"; printf "%%s\\n" "$@" >>"$NOTES"; else exec ghc "$@"; fi\n' >"$tmp/editors-ghc"
    chmod +x "$tmp/editors-ghc"
    export NOTES=$tmp/notes
    for_editor() { "$fhc" --builddir="$tmp/for-editor" v2-repl --with-compiler "$tmp/editors-ghc" --with-hc-pkg ghc-pkg "$PWD/$1" && sed -n "$2" "$NOTES"; }
    noted() { local words=(); while IFS= read -r w; do words+=("$w"); done < <(sed 1,2d "$NOTES"); (cd "$(head -1 "$NOTES")" && ghc "${words[@]}" "$@"); }
    check "an editor gets the session of a file's component" 0 "/project/app$" for_editor app/exe/Main.hs 1p
    check "with a program's main file, not to be interpreted" 0 "/project/app/exe/Main.hs$" for_editor app/exe/Main.hs '$p'
    check "its words are good after fhc has ended" 0 "^hello$" noted -e ":main hello"
    check "also those of a library with C code" 0 "^Data.Shape.Greeting$" for_editor shapes/src/Data/Shape/Greeting.hs '/^Data/p'
    check "whose modules GHC finds" 0 "^Circle 1.0$" noted -e "Data.Shape.Circle 1"
    check "a file stands for its component when it is built, too" 0 "!GHC|cabal" "$fhc" build shapes/src/Data/Shape.hs
    check "about a file that no component has cabal says that it is no script" 1 "Cabal-7121" "$fhc" build shapes/nested/discover.sh
fi
# A GHC whose programs run on another machine. No fhc has a part in such a project yet, nor has its port of cabal.
mkdir -p "$tmp/other"
cat >"$tmp/other/wasm32-wasi-ghc" <<END
#!/bin/sh
[ "\$1" = --info ] || exec "$(command -v ghc)" "\$@"
"$(command -v ghc)" --info | sed 's/"cross compiling","NO"/"cross compiling","YES"/; s/"target platform string","[^"]*"/"target platform string","wasm32-unknown-wasi"/'
END
printf '#!/bin/sh\n[ "$*" = --numeric-version ] && echo 3.14.1.0 || echo "the real cabal gets: $*"\n' >"$tmp/other/cabal"
chmod +x "$tmp/other/wasm32-wasi-ghc" "$tmp/other/cabal"
wasm() { env "PATH=$tmp/other:$PATH" "$fhc" --builddir="$tmp/for-wasm" build all -w wasm32-wasi-ghc; }
check "a project for another machine is left to cabal" 0 "^the real cabal gets: --builddir=.* build all -w wasm32-wasi-ghc$" wasm
check "with the reason" 0 "leaving this to cabal: .*/wasm32-wasi-ghc compiles for another machine, wasm32-unknown-wasi" wasm
check "an unknown target is an error" 1 "Cannot build the package nonsense, it is not in this project" "$fhc" build nonsense

echo "-- a comment" >>$internal
check "a comment recompiles one module" 0 "!Compiling Data.Shape " "$fhc" build all
if ported; then
    check "another compiler compiles everything again" 0 "Compiling Data.Shape " env FHC_COMPILER=$other "$fhc" build all
    check "and this one still has what it made" 0 "!Compiling" "$fhc" build all
fi
if [ "$FHC_COMPILER" = ghc ] && served; then
    interfaces() { find dist-newstyle/fhc/o0 -name '*.hi' | sort; }
    before=$(interfaces)
    rm -r dist-newstyle/fhc/o0
    "$fhc" test all >/dev/null 2>&1; "$fhc" build all >/dev/null 2>&1
    check "GHC's server writes again what somebody has deleted" 0 "!^<" diff <(echo "$before") <(interfaces)
fi

shapely=$(readlink "$("$fhc" list-bin shapely)")
relink() { rm "$shapely"; echo "-- once more" >>$internal; "$fhc" build all; }
libraries() { if mac; then otool -L "$1"; else readelf -d "$1"; fi; }
# Another process makes one library of all packages, and the next build that links uses it. Only fhc's own linker does so.
if mac; then
bundled() {
    for _ in $(seq 60); do
        FHC_BUNDLE=always relink >/dev/null || return 1
        libraries "$shapely" | grep packages.dylib && return
        sleep 1
    done
    return 1
}
check "programs load their packages as one library" 0 "^.@rpath/[0-9a-f]+/packages.dylib" bundled
check "programs run with it" 0 "^hello$" "$fhc" run shapely -- hello
check "test suites pass with it" 0 "Test suite app-test: PASS" "$fhc" test all
check "with it there is nothing to do" 0 "^Up to date$" "$fhc" build all
library=$(libraries "$shapely" | sed -n 's|.*@rpath/\(.*\)/packages.dylib.*|\1|p')
# Another one that waits for its turn would make it again.
for _ in $(seq 90); do ps -Ao command= | grep -q "[-]-bundle .*$(basename "$tmp")" || break; sleep 1; done
mv "$FHC_CACHE/bundles/$library" "$tmp/library"
check "a program that nobody builds goes on working when the cache has lost its library" 0 "^hello$" "$shapely" hello
check "a program whose library is gone is linked again" 0 "Linking" "$fhc" build shapely
check "and runs" 0 "^hello$" "$fhc" run shapely -- hello
mv "$tmp/library" "$FHC_CACHE/bundles/$library"
fi
export FHC_BUNDLE=off
check "programs can do without it" 0 "Linking" relink
check "then they load each package's own library" 0 "libHS(base|ghc-internal)-" libraries "$shapely"
if mac; then
# A devenv shell points DEVELOPER_DIR to a folder of Nix without a compiler, and the first clang on PATH doesn't find its own headers.
in_devenv() { rm -rf "$FHC_CACHE/start"; cp "$tmp/gnu/cp" "$tmp/gnu/clang"; DEVELOPER_DIR=$tmp/gnu PATH=$tmp/gnu:$PATH relink; }
served && check "in a devenv shell a program links that is the first with its runtime options" 0 "Linking" in_devenv
fi
unset FHC_BUNDLE

edit $internal "Circle r -> circle r" "Circle r -> 'x'"
check "a type error is reported" 1 "^$internal:[0-9:-]+: error:$(code GHC-83865)" "$fhc" build all
check "the broken component is named" 1 "Failed to build shapes-0.2.1" "$fhc" build all
embedded=shapes/src/Data/Shape/Embedded.hs
cp $embedded "$tmp/embedded"; echo "wrong = not 'x'" >>$embedded
errors() { "$fhc" build all 2>&1 | grep -Ec ": error:( |$)"; }
check "one build shows the errors of modules that don't import each other" 0 "^2$" errors
cp "$tmp/embedded" $embedded
check "check finds a type error" 1 "error:$(code GHC-83865)" "$fhc" check all
undo
check "check passes once it is fixed" 0 "!rror" "$fhc" check all
check "a fixed error leaves a good build" 0 "area: ok" "$fhc" test shapes-test
edit shapes/include/area.h 40 41
check "a changed header reaches hsc2hs" 1 "limit: FAILED" "$fhc" test shapes-test
undo
shape=shapes/src/Data/Shape.hs; cp $shape "$tmp/shape"; cp $internal "$tmp/internal"
more() { echo "#define SHAPES_MORE $1" >shapes/include/more.h; }
more 3; change $shape -e 's/^versionText ::/#include "more.h"\
&/' -e 's/SHAPES_EXTRA/SHAPES_MORE/'
check "a module gets the headers that it includes" 0 "cpp: ok" "$fhc" test shapes-test
more 4; echo "more = 'x'" >>$internal
check "a header that changes together with a module reaches CPP" 1 "cpp: FAILED" "$fhc" test shapes-test
more 3; echo "wrong = not 'x'" >>$internal
"$fhc" build all >/dev/null 2>&1
cp "$tmp/internal" $internal
check "a header that changed before a failed build reaches CPP" 0 "cpp: ok" "$fhc" test shapes-test
cp "$tmp/shape" $shape; rm shapes/include/more.h
edit shapes/cbits/area.c 3.0 4.0
check "a changed C file is compiled" 1 "area: FAILED" "$fhc" test shapes-test
undo
edit shapes/cbits/area.c return retrun
on_one_line() { "$fhc" build all >"$tmp/out" 2>&1; local code=$?; tr '\n' ' ' <"$tmp/out"; return $code; }
check "an error in C code is shown, with the component" 1 "area.c:[0-9]+:[0-9]+: .*retrun.* Failed to build shapes-0.2.1 .which is required by exe:shapely from app-1.0.\\." on_one_line
undo
# GHC itself names whole paths, and the last component.
if [ "$FHC_COMPILER" != ghc ]; then
edit $internal "^foreign import" "import Data.Shape (); foreign import"
check "modules that import each other in a circle are named" 1 " Module graph contains a cycle: +module ‘Data.Shape’ .shapes/src/Data/Shape.hs. +imports module ‘Data.Shape.Internal’ .$internal. +which imports module ‘Data.Shape’ .shapes/src/Data/Shape.hs. +Error: .Cabal-7125. Failed to build shapes-0.2.1 .which is required by exe:shapely from app-1.0.\\. *$" on_one_line
GHC_NO_UNICODE=1 check "and with ASCII quotes, if GHC would print those" 1 "module \`Data.Shape' .shapes/src/Data/Shape.hs. +imports module \`Data.Shape.Internal'" on_one_line
undo
edit app/app.cabal "base, app$" "base, app, directory, unix|  ghc-options: -Wunused-packages -Werror"
tr '|' '\n' <app/app.cabal >"$tmp/app.cabal"; cp "$tmp/app.cabal" app/app.cabal; echo "-- a comment for this" >>shapes/extras/Data/Shape/Extras.hs
check "a component with packages that it must not have is named, and the others are compiled" 1 "Compiling Data.Shape.Extras .*<no location info>: error: \[GHC-42258\] \[-Wunused-packages, Werror=unused-packages\] .* - directory-1[0-9.]+ .exposed by flag -package-id directory-.* - unix-2.* Failed to build exe:shapely from app-1.0\\. *$|<no location info>: error: \[GHC-42258\].*Compiling Data.Shape.Extras .* Failed to build exe:shapely from app-1.0\\. *$" on_one_line
undo
fi
# A module that nobody lists may import the one that cabal writes. Then the file of another one goes, and what imports it is as it was.
mkdir "$tmp/lost"; (cd "$tmp/lost" && printf 'cabal-version: 3.0\nname: p\nversion: 0.1\nlibrary\n  exposed-modules: Here\n  other-modules: Gone\n  build-depends: base\n  default-language: Haskell2010\n' >p.cabal
echo "module Gone where" >Gone.hs; printf 'module Here where\nimport Gone ()\nimport Paths_p ()\n' >Here.hs)
lost() { (cd "$tmp/lost" && "$fhc" build all); }
check "the module that cabal writes needs no place in the list" 0 "Compiling Here" lost
rm "$tmp/lost/Gone.hs"; edit "$tmp/lost/p.cabal" "  other-modules: Gone" ""
check "a module is compiled again when the file of one that it imports is gone" 1 "Here.hs:2:1: error:$(code GHC-87110)" lost
# A file that wasn't there takes the place of another one: a plain one beside a literate one, or one in a source folder that comes first.
mkdir -p "$tmp/found/one" "$tmp/found/two"
printf 'cabal-version: 3.0\nname: p\nversion: 0.1\nexecutable p\n  main-is: Main.hs\n  other-modules: Words\n  hs-source-dirs: one two\n  build-depends: base\n  default-language: Haskell2010\n' >"$tmp/found/p.cabal"
printf 'module Main where\nimport Words\nmain :: IO ()\nmain = putStrLn it\n' >"$tmp/found/one/Main.hs"
printf '> module Words where\n> it :: String\n> it = "literate in two"\n' >"$tmp/found/two/Words.lhs"
found() { (cd "$tmp/found" && "$fhc" run -v0 p); }
check "a literate module in a second source folder" 0 '^literate in two$' found
printf 'module Words where\nit :: String\nit = "plain in two"\n' >"$tmp/found/two/Words.hs"
check "a new file beside it takes its place" 0 '^plain in two$' found
sed 's/in two/in one/' "$tmp/found/two/Words.hs" >"$tmp/found/one/Words.hs"
check "and one in the first folder the place of both" 0 '^plain in one$' found
rm "$tmp/found/one/Words.hs"
check "until it is gone" 0 '^plain in two$' found
printf '> module Main where\n> import Words\n> main :: IO ()\n> main = putStrLn ("literate, " ++ it)\n' >"$tmp/found/two/Main.lhs"; edit "$tmp/found/p.cabal" "Main.hs" "Main.lhs"
check "a program's own file is the one that its description names, whatever comes first" 0 '^literate, plain in two$' found
# With --keep-going fhc builds, and runs, what doesn't need what can't be built. All that failed stands together at the end.
mkdir -p "$tmp/going/"{src,bad,app,late,good,sad}; cd "$tmp/going" || exit 1
part() { printf '%s\n  hs-source-dirs: %s\n  build-depends: %s\n  default-language: Haskell2010\n' "$1" "$2" "$3"; }
suite=$'\n  type: exitcode-stdio-1.0\n  main-is: Main.hs'
{ printf 'cabal-version: 3.0\nname: p\nversion: 1.0\n'; part $'library\n  exposed-modules: Lib' src base; part $'library broken\n  exposed-modules: Bad' bad base; part $'executable app\n  main-is: Main.hs' app "base, p"
    part "test-suite late$suite" late "base, p:broken"; part "test-suite good$suite" good "base, p"; part "test-suite sad$suite" sad "base, p"; } >p.cabal
printf 'module Lib where\nlib :: Int\nlib = 1\n' >src/Lib.hs; printf 'module Bad where\nbad :: Int\nbad = "no"\n' >bad/Bad.hs; printf 'module Main where\nimport Bad\nmain :: IO ()\nmain = print bad\n' >late/Main.hs
printf 'module Main where\nimport Lib\nmain :: IO ()\nmain = print lib\n' | tee app/Main.hs >good/Main.hs; printf 'module Main where\nimport Lib\nmain :: IO ()\nmain = print lib >> fail "sad"\n' >sad/Main.hs
broken='Error: \[Cabal-7125\] Failed to build lib:broken from p-1\.0 \(which is required by test:late from p-1\.0\)\.'
going() { "$fhc" "$@" >"$tmp/out" 2>&1; local code=$?; tr '\n' ' ' <"$tmp/out"; return $code; }
check "what doesn't need the broken library is built" 1 "Bad.hs:3:7: error.*Linking .*$broken *\$" going build all --enable-tests --keep-going
check "and can be run" 0 '^1$' sh -c 'dist-newstyle/build/*/*/p-1.0/x/app/build/app/app'
check "its suites run, and what failed stands at the end" 1 "Test suite good: PASS.*$broken Tests failed for test:sad from p-1\.0\. *\$" going test all --keep-going
check "without the option none runs" 1 "!Test suite" going test all
printf 'packages: .\nkeep-going: True\n' >cabal.project
check "unless the project file says so" 1 "Test suite good: PASS" going test all
# A main file that isn't there, a C library that isn't there and a program that can't be linked. `ends` shows what comes after the last message about them.
perl -0pi -e 's/(test-suite late.*?main-is: )Main(.*?), p:broken/$1Nope$2/s; s/hs-source-dirs: good/$&\n  extra-libraries: nothere/; s/hs-source-dirs: sad/$&\n  ld-options: -lnowhere/' p.cabal
ends() { going "$@" | sed 's/.*Error: \[Cabal-7125\]//'; return "${PIPESTATUS[0]}"; }
check "nor does one that can't even be configured, found or linked" 1 "^ Failed to build lib:broken from p-1\.0\. Failed to build test:good from p-1\.0\. The failure occurred during the configure step\. Failed to build test:late from p-1\.0\. Failed to build test:sad from p-1\.0\. *\$" ends build all --enable-tests
check "and what is fine is built" 0 '^1$' sh -c 'rm -rf dist-newstyle; "$0" build all --enable-tests >/dev/null 2>&1; dist-newstyle/build/*/*/p-1.0/x/app/build/app/app' "$fhc"
# If only what is to run can't be built, cabal says no more than what is wrong there.
printf 'module Main where\nmain :: IO ()\nmain = 1\n' >app/Main.hs
check "cabal says no more if only the program to run is broken" 1 "!Failed to build" going run app
check "nor does it if it goes on elsewhere" 1 "!Failed to build" going run app --keep-going
check "but it does if that is to be built" 1 "Error: \[Cabal-7125\] Failed to build exe:app from p-1\.0\. *\$" going build exe:app
printf 'module Lib where\nlib :: Int\nlib = "no"\n' >src/Lib.hs
check "or if a library is broken" 1 "Error: \[Cabal-7125\] Failed to build p-1\.0 \(which is required by exe:app from p-1\.0\)\. *\$" going run app
# Compilers look for C libraries in the folders of LIBRARY_PATH after all others. A linker by itself doesn't, and fhc's own one shouldn't leave such a program to GHC.
if mac; then
mkdir -p "$tmp/far/lib"; cd "$tmp/far" || exit 1
printf 'int far(void) { return 7; }\n' >far.c; cc -shared -o lib/libfar.dylib -install_name "$tmp/far/lib/libfar.dylib" far.c
printf 'cabal-version: 2.4\nname: far\nversion: 1\nexecutable far\n  main-is: Far.hs\n  build-depends: base\n  extra-libraries: far\n  default-language: Haskell2010\n' >far.cabal
printf 'foreign import ccall "far" far :: IO Int\nmain :: IO ()\nmain = far >>= print\n' >Far.hs; printf 'packages: .\n' >cabal.project
check "fhc's own linker finds a C library through LIBRARY_PATH" 0 '!leaves' env "LIBRARY_PATH=$tmp/none:$tmp/far/lib" "$fhc" build -v
check "and the program runs" 0 '^7$' sh -c 'dist-newstyle/build/*/*/far-1/x/far/build/far/far'
fi
# With many C libraries it takes half a second to ask pkg-config about all of them, which a plan needs if a package says `pkgconfig-depends`. Other projects get to know the answer, until a file changes.
mkdir -p "$tmp/pc/"{bin,known,one,two}; cd "$tmp/pc" || exit 1
cat >bin/pkg-config <<'END'
#!/bin/sh
here=$(cd "$(dirname "$0")/.." && pwd)
case $1 in
  --version) echo 0.29.2 ;;
  --variable*) echo "$here/known" ;;
  --list-all) echo asked >>"$here/log"; echo "thing    Thing - a thing" ;;
  --modversion) sed -n 's/^Version: //p' "$here/known/thing.pc" ;;
  *) echo ;;
esac
END
chmod +x bin/pkg-config; printf 'Name: thing\nDescription: a thing\nVersion: 1.5\n' >known/thing.pc
for p in one two; do
    printf 'cabal-version: 2.4\nname: %s\nversion: 1\nlibrary\n  exposed-modules: M\n  build-depends: base\n  pkgconfig-depends: thing >= 1.2\n  default-language: Haskell2010\n' $p >$p/$p.cabal
    printf 'module M where\n' >$p/M.hs; printf 'packages: .\n' >$p/cabal.project
done
with_thing() { (cd "$1" && PATH=$tmp/pc/bin:$PATH "$fhc" build all) && echo "asked $(grep -c . log) times"; }
check "a package with a C library that pkg-config knows is built" 0 '^asked 1 times$' with_thing one
check "and pkg-config isn't asked again for the next project" 0 '^asked 1 times$' with_thing two
printf 'Name: thing\nDescription: a thing\nVersion: 1.15\n' >known/thing.pc; rm -r two/dist-newstyle
check "but it is once it knows another version" 0 '^asked 2 times$' with_thing two
# What the project's settings say about programs, tools and suites. alex is a script here that makes a module of the words it gets. A folder is meant from the package's folder on, and
# what is said about a package by its name counts more than the command line.
mkdir -p "$tmp/told/tools" "$tmp/told/p/"{app,inc}; cd "$tmp/told" || exit 1
cat >tools/alex <<'END'
#!/bin/sh
[ "$1" = --version ] && { echo "Alex version 3.5.1, (c) 2003 Chris Dornan and Simon Marlow"; exit; }
words=
while [ $# -gt 0 ]; do case "$1" in -o) out=$2; shift ;; -*) words="$words $1" ;; esac; shift; done
printf 'module Lexer where\ntold :: String\ntold = "%s"\n' "$words" >"$out"
END
printf '#!/bin/sh\necho "wrapped: ${1##*/} with ${p_datadir##*/told/}"; exec "$@"\n' >tools/wrapper; chmod +x tools/alex tools/wrapper
cat >cabal.project <<END
packages: ./p
extra-prog-path: $tmp/told/tools
test-options: --all=\$pkgid
test-show-details: failures
program-options
  alex-options: --all
package p
  alex-options: --own
  hsc2hs-options: --define=TOLD=5
  gcc-options: -DALSO=6
  extra-include-dirs: inc
  ld-options: -Wl,-rpath,/told/by/settings
  test-options: --suite=\$test-suite
  test-log: told-\$test-suite-\$result.log
  benchmark-options: --for=\$benchmark
if impl(ghc >= 9)
  package p
    ghc-options: -DCONDITION=8
END
cat >p/p.cabal <<'END'
cabal-version: 3.0
name: p
version: 1.0
common all
  build-depends: base
  default-language: Haskell2010
executable p
  import: all
  main-is: Main.hs
  hs-source-dirs: app
  other-modules: Lexer, Size
test-suite t
  import: all
  type: exitcode-stdio-1.0
  main-is: Words.hs
benchmark b
  import: all
  type: exitcode-stdio-1.0
  main-is: Words.hs
END
echo "-- for alex" >p/app/Lexer.x; echo "#define HEADER 7" >p/inc/told.h
printf 'module Size where\nsize, also :: Int\nsize = #{const TOLD}\nalso = #{const ALSO}\n' >p/app/Size.hsc
printf '{-# LANGUAGE CPP #-}\nmodule Main (main) where\nimport Lexer\nimport Size\n#include "told.h"\nmain :: IO ()\nmain = putStrLn (told ++ " " ++ show [size, also, HEADER, CONDITION])\n' >p/app/Main.hs
printf 'import System.Environment\nmain :: IO ()\nmain = getArgs >>= putStrLn . ("told " ++) . unwords\n' >p/Words.hs
loads_from() { [ "$(otool -l "$("$fhc" list-bin p)" | grep -c "path /told/by/settings ")" = 1 ]; }
check "settings say what tools are told, and where they and headers are" 0 "^ -g --all --own \[5,6,7,8\]$" "$fhc" run -v0 p
check "so does the command line" 0 "^ -g --all --more --own \[5,6,7,8\]$" "$fhc" run -v0 p --alex-options=--more
mac && check "and settings what the linker is told" 0 "" loads_from
check "settings say how to show what a suite prints" 0 "!^told" "$fhc" test all
check "unless the command line does, and what suites are told" 0 "^told --all=p-1.0 --more --suite=t$" "$fhc" test all --test-show-details=direct --test-options=--more
check "a suite's log has the name that they give it" 0 "/p-1.0/t/t/test/told-t-pass.log$" find dist-newstyle/build -name "told-*"
check "a program that starts suites, and where their package has its data" 0 "^wrapped: t with \./p/\.$" "$fhc" test all --test-show-details=direct --test-wrapper="$tmp/told/tools/wrapper"
check "benchmarks have options of their own" 0 "^told --more=osx --for=b$|^told --more=linux --for=b$" "$fhc" bench all --benchmark-options='--more=$os'
cd "$tmp/project" || exit 1
needed() { echo "-- needed" >>$internal; "$fhc" build --only-dependencies "$@" | grep -o "^ - [a-z]*-" | sort -u | tr '\n' ' '; }
check "only what a target needs can be built" 0 "^ - app-  - shapes- $" needed shapely
check "what cabal doesn't take is refused in its words" 1 "invalid argument to option .--jobs.: The jobs value should be a" "$fhc" build --jobs=many
check "so is a folder that isn't there" 1 "^The given project directory .nowhere. does not exist" "$fhc" build --project-dir=nowhere
edit shapes/data/names.txt circle triangle
check "a changed data file reaches splices" 1 "embedded: ok" "$fhc" test shapes-test
undo
# Somebody else could have made the folder in /tmp that is named after the user. This one is ours, but not closed to others.
open=/tmp/fhc-${tmp##*/}
in_open_folder() { mkdir -m 755 "$open"; USER=${tmp##*/} FHC_SHARE=off "$fhc" build all; rmdir "$open" && ls "$FHC_CACHE/servers"; }
served && check "servers don't meet in a folder that is open to others" 0 "^t?[0-9a-f]{12}" in_open_folder
stop -TERM "$FHC_CACHE/servers/"
# Everything is up to date before each of these edits, so that nothing else can have the splice's module compiled again.
"$fhc" test shapes-test >/dev/null 2>&1
edit shapes/src/Data/Shape/Greeting.hs 'replicate n' 'replicate (n + 1)'
check "changed code reaches the splices that run it" 1 "greeted: FAILED" "$fhc" test shapes-test
undo
"$fhc" test shapes-test >/dev/null 2>&1
edit shapes/src/Data/Shape/Greeting.hs 'What a splice' 'What one splice'
# GHC's server numbers labels on from one compilation to the next, so there the object file differs even then.
[ "$FHC_COMPILER" = ghc ] || check "another comment there has no splice run again" 0 "!Compiling Data.Shape.Embedded" "$fhc" build shapes
undo
if [ "$FHC_COMPILER" != ghc ]; then
    # The server for splices has this compiler's code of `Greeting` in memory when the other one's arrives.
    other=own; [ "$FHC_COMPILER" = own ] && other=exact
    "$fhc" build shapes >/dev/null 2>&1
    check "splices run what the compiler in use has made" 0 "!GHC compiles|[Tt]akes over" env FHC_COMPILER=$other FHC_SHARE=off "$fhc" build shapes
fi
edit shapes/shapes.cabal DSHAPES_EXTRA=3 DSHAPES_EXTRA=4
check "a changed .cabal file changes options" 1 "cpp: FAILED" "$fhc" test shapes-test
undo
check "all is well after undoing the edits" 0 "limit: ok" "$fhc" test shapes-test
edit shapes/shapes.cabal "exposed-modules: Data.Shape.Extras" "exposed-modules: Data.Shape.Extras, Data.Shape.More"
echo "module Data.Shape.More where { more :: Int; more = 1 }" >shapes/extras/Data/Shape/More.hs
check "a new module is compiled" 0 "Compiling .*Data.Shape.More" "$fhc" build all
undo
edit shapes/extras/Data/Shape/Extras.hs "^import Data.Shape$" "import Data.Shape; import Data.Shape.More ()"
check "a module that isn't listed is compiled with a warning" 0 "^ +These modules are needed for compilation but not listed in your .cabal file's other-modules for ‘shapes-0.2.1-inplace-extras’ :$" "$fhc" build all
undo; rm shapes/extras/Data/Shape/More.hs
check "a removed module is forgotten" 0 "!rror" "$fhc" build all

check "packages that no module needs are named" 0 "^      - text-[0-9.]+ .exposed by flag -package-id text-" "$fhc" build lib:shapes --ghc-options=-Wunused-packages
if [ "$FHC_COMPILER" != own ]; then
    echo "unused = 'x'" >>$internal
    check "a warning names its own flag, and no group of flags" 0 "warning: (\[GHC-40910\] )?\[-Wunused-top-binds\]$" "$fhc" build lib:shapes --ghc-options=-Wunused-top-binds
    change $internal '$d'
fi
check "a forced build compiles everything" 0 "Compiling .*Data.Shape.Embedded" "$fhc" build all --ghc-options=-fforce-recomp
check "a build after a forced one has nothing to do" 0 "^Up to date$" "$fhc" build all
check "-O1 works" 0 "area: ok" "$fhc" test shapes-test -O1
check "-O1 leaves the -O0 build alone" 0 "^Up to date$" "$fhc" build all
if served; then stop -KILL "$(cat dist-newstyle/fhc/server)"; fi
echo "-- another comment" >>$internal
check "a killed server is replaced" 0 "Compiling .*Data.Shape.Internal" "$fhc" build all
echo "-- one more comment" >>$internal
check "GHC works without a server" 0 "Compiling .*Data.Shape.Internal" env FHC_SERVER=off "$fhc" build shapes
# Words that no build before has had: what fhc's own compiler has made of others is still in its cache.
edit shapes/data/names.txt circle hexagon
check "and compiles again what read a changed data file" 0 "Compiling .*Data.Shape.Embedded" env FHC_SERVER=off "$fhc" build shapes
undo
edit $internal "Circle r -> circle r" "Circle r -> 'x'"
check "GHC reports a type error without a server" 1 "error:$(code GHC-83865)" env FHC_SERVER=off "$fhc" build shapes
undo
echo "-- the last comment" >>$internal
both() { "$fhc" build all & "$fhc" build all; local first=$?; wait $! && return $first; }
check "two builds at once take turns" 0 "^Up to date$" both
"$fhc" clean; rm -rf dist-newstyle/fhc
check "clean takes the links to programs away" 1 "" test -L $program/shapely
check "a build after clean compiles everything" 0 "Compiling .*Data.Shape.Embedded" env FHC_SHARE=off "$fhc" build all
case $(cabal --numeric-version) in 3.10.3.0 | 3.1[2468].*)
    check "fhc plans without cabal" 1 "" test -d dist-newstyle/fhc/cabal/src
    check "fhc's plan is cabal's" 0 "" diff "$tmp/plan" <(plan) ;;
esac
shim=$here/../../../bin/cabal
# It starts out/fhc. If FHC_PROGRAM is another, that has something to do, and says -O0 where cabal says -O1.
check "the shim builds with fhc" 0 "^Up to date$|^Build profile: .* -O0$" "$shim" build all
check "the shim leaves the rest to cabal" 0 "^cabal-install version" "$shim" --version
mkdir -p "$tmp/pulled/"{bin,helper,out}; cp "$shim" "${shim%cabal}fhc" "$tmp/pulled/bin"; touch "$tmp/pulled/helper/Splice.hs"
printf '#!/bin/sh\necho "fhc gets: $*"\n' >"$tmp/pulled/out/fhc"; chmod +x "$tmp/pulled/out/fhc"
check "the shims say nothing if fhc was built last" 0 "!tools/build.sh" "$tmp/pulled/bin/cabal" build
touch -t 202601010000 "$tmp/pulled/out/fhc"
for name in cabal fhc; do
    check "bin/$name says that fhc is older than its helper programs" 0 "run .*/pulled/tools/build.sh$" "$tmp/pulled/bin/$name" build
    check "and goes on" 0 "^fhc gets: .*build$" "$tmp/pulled/bin/$name" build
done
mkdir "$tmp/same"; printf '#!/bin/sh\n[ "$*" = --numeric-version ] && echo 3.14.1.0 || echo "cabal gets: $*"\n' >"$tmp/same/cabal"; chmod +x "$tmp/same/cabal"
check "fhc's own cabal stands in for the same version" 0 "!cabal gets" env "PATH=$tmp/same:$PATH" "$fhc" path --store-dir
check "the real cabal has the other commands" 0 "^cabal gets: user-config diff$" env "PATH=$tmp/same:$PATH" "$fhc" user-config diff
# Scripts and links of the user's with the name cabal or ghc that start fhc, or its stand-in. fhc took some for the real cabal, and they started each other without end.
mkdir "$tmp/direct" "$tmp/around" "$tmp/as-ghc"; ln -s "$shim" "$tmp/link-to-shim"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$fhc" >"$tmp/direct/cabal"
printf '#!/bin/sh\nfor file in "%s"; do "$file" "$@"; done\n' "$tmp/link-to-shim" >"$tmp/around/cabal"
printf '#!/bin/sh\nexec "%s" --as-ghc "$@"\n' "$fhc" >"$tmp/as-ghc/ghc"; chmod +x "$tmp/direct/cabal" "$tmp/around/cabal" "$tmp/as-ghc/ghc"
mkdir "$tmp/link"; ln -s "$fhc" "$tmp/link/cabal"
for way in direct around link; do
    check "a script that starts fhc isn't taken for cabal ($way)" 0 "^Up to date$|^Build profile: .* -O0$" env "PATH=$tmp/$way:$PATH" cabal build all
    check "what fhc leaves to cabal goes to the next one ($way)" 0 "^cabal gets: user-config diff$" env "PATH=$tmp/$way:$tmp/same:$PATH" cabal user-config diff
    check "if there is no other, fhc says so ($way)" 1 "no cabal was found on the PATH" env "PATH=$tmp/$way:/usr/bin:/bin" cabal user-config diff
done
check "with fhc switched off the stand-in and such a script stop soon" 127 "is a script that starts this one again" env FHC=off "PATH=$tmp/around:$PATH" cabal user-config diff
check "a script that starts fhc isn't taken for GHC" 0 "^Up to date$" env "PATH=$tmp/as-ghc:$PATH" "$fhc" build all
check "nor by fhc's ghc" 0 "^The Glorious Glasgow Haskell Compilation System, version 9" env "PATH=$tmp/as-ghc:$PATH" ghc --version
check "twenty that wait for each other are too many" 1 "wait for each other" env FHC_DEPTH=20 "$fhc" build all
mkdir "$tmp/newer"; sed s/3.14.1.0/3.16.1.0/ "$tmp/same/cabal" >"$tmp/newer/cabal"; chmod +x "$tmp/newer/cabal"
newer() { PATH=$tmp/newer:$PATH "$fhc" build all && grep -o '"cabal-version":"[0-9.]*"' dist-newstyle/fhc/cabal/cache/plan.json; }
check "fhc plans like another version of cabal" 0 '^"cabal-version":"3.16.1.0"$' newer
check "and only plans in its place" 0 "^cabal gets: path --store-dir$" env "PATH=$tmp/newer:$PATH" "$fhc" path --store-dir

# What fhc can't build goes to cabal: here a script that plans with the real one and otherwise only
# says what it was asked.
printf '#!/bin/sh\ncase " $* " in *" --dry-run "*) exec "%s" "$@";; esac\necho "cabal gets: $*"\n' "$(command -v cabal)" >"$tmp/gnu/cabal"
chmod +x "$tmp/gnu/cabal"; rm "$tmp/gnu/cp"
printf '\nforeign-library ffi\n  type: native-shared\n  build-depends: base\n  other-modules: Ffi\n  hs-source-dirs: ffi\n  default-language: Haskell2010\n' >>app/app.cabal
mkdir app/ffi; echo "module Ffi where" >app/ffi/Ffi.hs
check "cabal builds a foreign library, and only that" 0 "^cabal gets: build app:flib:ffi$" env "PATH=$tmp/gnu:$PATH" "$fhc" build all
check "fhc still builds the rest" 0 "!cabal gets" env "PATH=$tmp/gnu:$PATH" "$fhc" build shapes shapely
printf '#!/bin/sh\necho /another/ghc\n' >"$tmp/another-ghc"; chmod +x "$tmp/another-ghc"
check "cabal gets an editor's session with another GHC" 0 "^cabal gets: --builddir=x v2-repl --with-compiler $tmp/another-ghc --with-hc-pkg ghc-pkg lib:shapes$" env "PATH=$tmp/gnu:$PATH" "$fhc" --builddir=x v2-repl --with-compiler "$tmp/another-ghc" --with-hc-pkg ghc-pkg lib:shapes
check "cabal gets options fhc lacks" 0 "^cabal gets: build all --enable-profiling$" env "PATH=$tmp/gnu:$PATH" "$fhc" build all --enable-profiling

# Packages that no store has. One is a dependency of the other and has a loop of modules, C code, a splice, a program that the other
# needs while it is compiled, a data file, assembler code with options, and asks for optimization, in its .cabal file and in a module.
# It needs a third one, which cabal's store has.
mkdir -p "$tmp/packages/rope-1.0/"{src/Rope,cbits,data,tool} "$tmp/packages/knot-1.0" "$tmp/packages/tie" "$tmp/packages/strand-1.0" "$tmp/strands"; cd "$tmp/packages" || exit 1
printf 'BSD\n' | tee rope-1.0/LICENSE strand-1.0/LICENSE >knot-1.0/LICENSE
printf 'forty-two\n' >rope-1.0/data/word.txt
cat >rope-1.0/rope.cabal <<'END'
cabal-version: 3.0
name: rope
version: 1.0
license: BSD-3-Clause
license-file: LICENSE
data-dir: data
data-files: word.txt
library
  hs-source-dirs: src
  exposed-modules: Rope, Rope.Knot
  other-modules: Rope.End, Rope.Table, Paths_rope
  autogen-modules: Paths_rope
  build-depends: base, template-haskell, strand
  c-sources: cbits/rope.c
  if arch(aarch64)
    asm-sources: cbits/four.S
    asm-options: -DFOUR=4
  include-dirs: cbits
  install-includes: rope.h
  ghc-options: -O2
  default-language: Haskell2010
executable twice
  main-is: Twice.hs
  hs-source-dirs: tool
  build-depends: base
  default-language: Haskell2010
END
printf '#define ROPE 36\nint rope(int);\nint four(void);\n' >rope-1.0/cbits/rope.h
printf '#include "rope.h"\n#ifndef __aarch64__\nint four(void) { return 4; }\n#endif\nint rope(int n) { return ROPE + four() + n; }\n' >rope-1.0/cbits/rope.c
printf '#ifdef __APPLE__\n#define four _four\n#endif\n\t.text\n\t.globl four\n\t.p2align 2\nfour:\n\tmov w0, #FOUR\n\tret\n' >rope-1.0/cbits/four.S
cat >rope-1.0/src/Rope.hs <<'END'
{-# LANGUAGE ForeignFunctionInterface, TemplateHaskell #-}
module Rope (rope, word, table) where
import Paths_rope (getDataFileName)
import Rope.Table (squares)
foreign import ccall "rope" rope :: Int -> Int
word :: IO String
word = getDataFileName "word.txt" >>= fmap (head . lines) . readFile
table :: [Int]
table = $(squares 3)
END
# `End` has the constructors of `Side` from `Knot`, too. That is where `ghc -c` finds the instance of the hs-boot file twice.
printf 'module Rope.Knot (module Rope.Knot, Side (..)) where\nimport {-# SOURCE #-} Rope.End\nimport Strand\ndata Knot = Knot End | Loose\nknots :: Knot -> Int\nknots Loose = none\nknots (Knot e) = 1 + ends e\n' >rope-1.0/src/Rope/Knot.hs
printf 'module Rope.End where\nimport Rope.Knot\ndata End = End Knot\nends :: End -> Int\nends (End k) = knots k\ndata Side = Near | Far\ninstance Show Side where\n  show Near = "near"\n  show Far = "far"\nother :: Side -> Side\nother Near = Far\nother Far = Near\n' >rope-1.0/src/Rope/End.hs
printf 'module Rope.End where\ndata End\nends :: End -> Int\ndata Side = Near | Far\ninstance Show Side\n' >rope-1.0/src/Rope/End.hs-boot
printf '{-# OPTIONS_GHC -O2 -ddump-simpl #-}\nmodule Rope.Table where\nimport Language.Haskell.TH\nsquares :: Integer -> Q Exp\nsquares n = pure (ListE [LitE (IntegerL (i * i)) | i <- [1 .. n]])\n' >rope-1.0/src/Rope/Table.hs
printf 'import System.Environment\nmain :: IO ()\nmain = do\n  [_, from, to] <- getArgs\n  text <- readFile from\n  writeFile to (concatMap (\\c -> if c == (toEnum 64) then "2 *" else [c]) text)\n' >rope-1.0/tool/Twice.hs
cat >knot-1.0/knot.cabal <<'END'
cabal-version: 2.4
name: knot
version: 1.0
license: BSD-3-Clause
license-file: LICENSE
library
  exposed-modules: Knot
  build-depends: base, rope
  build-tool-depends: rope:twice
  default-language: Haskell2010
END
printf '{-# OPTIONS_GHC -F -pgmF twice #-}\nmodule Knot (knot, word, table) where\nimport Rope\nimport Rope.Knot\nknot :: Int\nknot = knots Loose + @ rope 1\n' >knot-1.0/Knot.hs
# Without the variable macOS adds a file `._rope.cabal`.
pack() { for p in "$@"; do COPYFILE_DISABLE=1 tar czf $p.tar.gz $p; done; }
printf 'cabal-version: 2.4\nname: strand\nversion: 1.0\nlicense: BSD-3-Clause\nlicense-file: LICENSE\nlibrary\n  exposed-modules: Strand\n  build-depends: base\n  default-language: Haskell2010\n' >strand-1.0/strand.cabal
printf 'module Strand where\nnone :: Int\nnone = 0\n' >strand-1.0/Strand.hs
pack rope-1.0 knot-1.0 strand-1.0
printf 'packages: ., ../packages/strand-1.0.tar.gz\n' >../strands/cabal.project
printf 'cabal-version: 2.4\nname: strands\nversion: 1\nlibrary\n  build-depends: base, strand\n  default-language: Haskell2010\n' >../strands/strands.cabal
(cd ../strands && FHC_PACKAGES=cabal "$fhc" build all >log 2>&1) || { echo "FAILED  cabal builds a package for its store"; cat ../strands/log; }
printf 'packages: strand-1.0.tar.gz, tie, rope-1.0.tar.gz, knot-1.0.tar.gz\n' >cabal.project
printf 'cabal-version: 2.4\nname: tie\nversion: 1\nexecutable tie\n  main-is: Tie.hs\n  build-depends: base, knot\n  default-language: Haskell2010\n' >tie/tie.cabal
printf 'import Knot\nmain :: IO ()\nmain = word >>= \\w -> print (knot, w, table)\n' >tie/Tie.hs
"$fhc" build all -v2 >log 2>&1
# Where fhc can't generate code it builds one package after another, as cabal does, except on a Mac.
if served && mac || ported; then check "fhc builds packages that no store has" 0 "^\[3 of 3\] knot-1.0$" cat log
else check "fhc builds packages that no store has, as cabal does" 0 "^ *Completed +knot-1.0 \(lib\)$" cat log; fi
ported && check "GHC compiles only the module with a preprocessor of its own" 0 "^fhc compiled 7 of 8 modules" cat log
check "a program runs with them" 0 '^\(82,"forty-two",\[1,4,9\]\)$' "$fhc" run tie
check "then there is nothing to do" 0 "^Up to date$" "$fhc" build all
rm -rf dist-newstyle/fhc
check "another build finds them in the store" 0 "!Building 3" "$fhc" build all
# Unless told otherwise, fhc also builds them with optimization, behind the first build, and goes over to those when all are there.
optimized() { for _ in $(seq 1200); do grep -q '"end":"[a-z]' dist-newstyle/fhc/optimizing.json 2>/dev/null && break; sleep 0.1; done; cat dist-newstyle/fhc/optimizing.*; }
later() { FHC_PACKAGES= "$fhc" "$@"; }
later build all >/dev/null 2>&1
served && check "another process optimizes them" 0 '"end":"done"' optimized
served && check "then the project is compiled with those" 0 "^The packages that fhc has built are optimized now.*" later build all
check "for once" 0 "^Up to date$" later build all
check "and the program does the same" 0 '^\(82,"forty-two",\[1,4,9\]\)$' later run tie
rm -rf dist-newstyle/fhc
check "a new folder takes them at once" 0 "!optimized|Building 3" later build all
printf 'knots :: Knot -> String\n' >>rope-1.0/src/Rope/Knot.hs; pack rope-1.0
check "a package that doesn't compile is an error" 1 "^src/Rope/Knot.hs:[0-9]+:1: error:" "$fhc" build all
check "in cabal's words" 1 "^Failed to build rope-1.0" "$fhc" build all
printf 'module Rope.Knot where\nimport Strand\ndata Knot = Loose\nknots :: Knot -> Int\nknots Loose = none\n' >rope-1.0/src/Rope/Knot.hs
sed -i.bak 's/Rope.End, //' rope-1.0/rope.cabal; printf 'extra :: Int\nextra = knots 1\n' >>knot-1.0/Knot.hs; pack rope-1.0 knot-1.0
# GHC names its copy of the text that the module's own preprocessor made, fhc the module.
check "also if it needs packages from both stores" 1 "(\.hspp|Knot\.hs):[0-9:]+ error:$(code GHC-39999)" "$fhc" build all

# All libraries that a component needs can be there while a program that its build runs isn't.
mkdir -p "$tmp/turned" "$tmp/packages/turner-1.0"; cd "$tmp/packages" || exit 1
printf 'cabal-version: 2.4\nname: turner\nversion: 1.0\nexecutable turner\n  main-is: Turner.hs\n  build-depends: base\n  default-language: Haskell2010\n' >turner-1.0/turner.cabal
printf 'import System.Environment\nmain :: IO ()\nmain = do\n  [_, from, to] <- getArgs\n  text <- readFile from\n  writeFile to (text ++ "turned = 7\\n")\n' >turner-1.0/Turner.hs
pack turner-1.0; cd "$tmp/turned" || exit 1
printf 'packages: ., ../packages/turner-1.0.tar.gz\n' >cabal.project
printf 'cabal-version: 2.4\nname: turned\nversion: 1\nexecutable turned\n  main-is: Main.hs\n  build-depends: base\n  build-tool-depends: turner:turner\n  default-language: Haskell2010\n' >turned.cabal
printf '{-# OPTIONS_GHC -F -pgmF turner #-}\nmodule Main where\nmain :: IO ()\nmain = print turned\nturned :: Int\n' >Main.hs
only() { { "$fhc" build --only-dependencies all 2>&1 | grep -o turner-1.0 | sort -u; "$fhc" build --only-dependencies all 2>&1; find dist-newstyle -name turned -type f; } | tr '\n' ' '; }
check "packages from elsewhere can be built without the project" 0 "^turner-1.0 Up to date $" only
check "a package with nothing but a program for the build is built, too" 0 "^7$" "$fhc" run -v0 turned
# A module can ask for the versions of the tools that cabal knows and its component names. And a package can have a `Setup.hs` of its own that needs more than GHC's packages:
# here one from cabal's store and one from fhc's. What the package's tests need is of no interest.
mkdir -p "$tmp/packages/cpphs-1.20.3" "$tmp/packages/bench-1.0" "$tmp/packages/made-1.0"; cd "$tmp/packages" || exit 1
printf 'cabal-version: 2.4\nname: cpphs\nversion: 1.20.3\nexecutable cpphs\n  main-is: Main.hs\n  build-depends: base\n  default-language: Haskell2010\n' >cpphs-1.20.3/cpphs.cabal
printf 'main :: IO ()\nmain = putStrLn "cpphs 1.20.3"\n' >cpphs-1.20.3/Main.hs
printf 'cabal-version: 2.4\nname: bench\nversion: 1.0\nlibrary\n  exposed-modules: Bench\n  build-depends: base\n  default-language: Haskell2010\n' >bench-1.0/bench.cabal
printf 'module Bench (word) where\nword :: String\nword = "eight"\n' >bench-1.0/Bench.hs
printf 'cabal-version: 2.4\nname: made\nversion: 1.0\nbuild-type: Custom\ncustom-setup\n  setup-depends: base, Cabal, bench, strand\nlibrary\n  exposed-modules: Made\n  build-depends: base\n  default-language: Haskell2010\n' >made-1.0/made.cabal
printf 'test-suite unit\n  type: exitcode-stdio-1.0\n  main-is: Unit.hs\n  build-depends: base, nobody-needs-this\n  default-language: Haskell2010\n' >>made-1.0/made.cabal
printf 'import Bench\nimport Distribution.Simple\nimport Strand\nmain :: IO ()\nmain = writeFile "Made.hs" ("module Made where\\n" ++ word ++ " :: Int\\n" ++ word ++ " = " ++ show (none + 8) ++ "\\n") >> defaultMain\n' >made-1.0/Setup.hs
printf 'module Made where\n' >made-1.0/Made.hs
pack cpphs-1.20.3 bench-1.0 made-1.0; cd "$tmp/turned" || exit 1
printf 'packages: ., ../packages/turner-1.0.tar.gz, ../packages/cpphs-1.20.3.tar.gz, ../packages/bench-1.0.tar.gz, ../packages/made-1.0.tar.gz, ../packages/strand-1.0.tar.gz\n' >cabal.project
sed -i.bak 's/build-depends: base/&, made/; s/turner:turner/&, cpphs:cpphs/' turned.cabal
{ printf '{-# LANGUAGE CPP #-}\n'; sed 's/print turned/print (turned, eight, new)/' Main.hs | awk '{ print } /^module/ { print "import Made" } /^main =/ { print "new :: Bool\n#if MIN_TOOL_VERSION_cpphs(1,20,0) && !MIN_TOOL_VERSION_cpphs(1,21,0)\nnew = True\n#else\nnew = False\n#endif" }'; } >Main.new && mv Main.new Main.hs
check "a package with a Setup.hs that needs libraries, and the version of a tool" 0 "^\(7,8,True\)$" env FHC_GHC_LOG="$tmp/calls" "$fhc" run -v0 turned
# Its Setup calls fhc by the name `ghc`.
if ported && [ "${FHC_COMPILER:-}" != ghc ]; then
    check "whose modules fhc compiles as well" 0 '"why":"",.*"--make".*"Made"' cat "$tmp/calls"
fi
# Cabal asks the other programs of GHC for their versions whenever such a package is configured. They are started for that only once.
printf '#!/bin/sh\necho started >>"%s/asked"\ncase $1 in --version) echo "asked 1.0";; *) echo "$*"; exit 3;; esac\n' "$tmp" >"$tmp/asked.sh"; chmod +x "$tmp/asked.sh"
asks() { for i in 1 2; do "$fhc" --as-tool "$tmp/asked.sh" --version; done; "$fhc" --as-tool "$tmp/asked.sh" a "b c"; echo "$?"; wc -l <"$tmp/asked"; }
check "which is told the versions of GHC's other programs" 0 '^asked 1.0 asked 1.0 a b c 3 2 $' eval 'asks | tr "\n" " " | sed "s/  */ /g"'
# Such a package can take minutes. Whoever needs other packages goes on meanwhile: this one's Setup waits until the other project is done, and complains if that takes too long.
mkdir -p "$tmp/patient" "$tmp/hasty" "$tmp/packages/tardy-1.0" "$tmp/packages/brisk-1.0"; cd "$tmp/packages" || exit 1
printf 'cabal-version: 2.4\nname: tardy\nversion: 1.0\nbuild-type: Custom\ncustom-setup\n  setup-depends: base, Cabal, directory\nlibrary\n  exposed-modules: Tardy\n  build-depends: base\n  default-language: Haskell2010\n' >tardy-1.0/tardy.cabal
printf 'module Tardy where\nnumber :: Int\nnumber = 1\n' >tardy-1.0/Tardy.hs
printf 'import Control.Concurrent\nimport Control.Monad\nimport Distribution.Simple\nimport System.Directory\nmain :: IO ()\nmain = writeFile "%s/began" "" >> wait 200 >> defaultMain\nwait :: Int -> IO ()\nwait n = do\n  over <- doesFileExist "%s/over"\n  unless over $ if n == 0 then writeFile "%s/late" "" else threadDelay 100000 >> wait (n - 1)\n' "$tmp" "$tmp" "$tmp" >tardy-1.0/Setup.hs
printf 'cabal-version: 2.4\nname: brisk\nversion: 1.0\nlibrary\n  exposed-modules: Brisk\n  build-depends: base\n  default-language: Haskell2010\n' >brisk-1.0/brisk.cabal
printf 'module Brisk where\nnumber :: Int\nnumber = 2\n' >brisk-1.0/Brisk.hs
pack tardy-1.0 brisk-1.0
for name in patient:tardy hasty:brisk; do
    cd "$tmp/${name%%:*}" || exit 1
    printf 'packages: ., ../packages/%s-1.0.tar.gz\n' "${name#*:}" >cabal.project
    printf 'cabal-version: 2.4\nname: %s\nversion: 1\nexecutable %s\n  main-is: Main.hs\n  build-depends: base, %s\n  default-language: Haskell2010\n' "${name%%:*}" "${name%%:*}" "${name#*:}" >"${name%%:*}.cabal"
    printf 'import %s\nmain :: IO ()\nmain = print number\n' "$(sed 's/^t/T/;s/^b/B/' <<<"${name#*:}")" >Main.hs
done
beside() {
    (cd "$tmp/patient" && exec "$fhc" run -v0 patient) >"$tmp/patient.log" 2>&1 &
    for _ in $(seq 600); do [ -e "$tmp/began" ] && break; sleep 0.1; done
    echo "$("$fhc" run -v0 hasty) $([ -e "$tmp/late" ] && echo late)"
    touch "$tmp/over"; wait $!; cat "$tmp/patient.log"
}
check "a package whose Setup.hs takes long holds nobody up" 0 '^2 1 $' eval 'beside | tr "\n" " " | sed "s/  */ /g"'

# fhc has alex and happy inside, and makes the project's grammars with them if a package of the same version would. The programs of these packages make a module that is wrong.
mkdir -p "$tmp/summed" "$tmp/packages/happy-2.1.7" "$tmp/packages/happy-9.1"; cd "$tmp/packages" || exit 1
for v in 2.1.7 9.1; do
    printf 'cabal-version: 2.4\nname: happy\nversion: %s\nexecutable happy\n  main-is: Main.hs\n  build-depends: base\n  default-language: Haskell2010\n' $v >happy-$v/happy.cabal
    printf 'import System.Environment\nmain :: IO ()\nmain = do\n  [_, _, _, to] <- getArgs\n  writeFile to "module Sum (total) where\\ntotal :: [Int] -> Int\\ntotal _ = 0\\n"\n' >happy-$v/Main.hs
done
pack happy-2.1.7 happy-9.1; cd "$tmp/summed" || exit 1
printf 'packages: ., ../packages/happy-2.1.7.tar.gz\n' >cabal.project
printf 'cabal-version: 2.4\nname: summed\nversion: 1\nexecutable summed\n  main-is: Main.hs\n  other-modules: Sum\n  build-depends: base, array\n  build-tool-depends: happy:happy\n  default-language: Haskell2010\n' >summed.cabal
printf '{\nmodule Sum (total) where\n}\n%%name total\n%%tokentype { Int }\n%%error { error "no sum" }\n%%token n { $$ }\n%%%%\nTotal : { 0 } | Total n { $1 + $2 }\n' >Sum.y
printf 'import Sum\nmain :: IO ()\nmain = print (total [1, 2, 3])\n' >Main.hs
check "fhc has the happy that a component asks for" 0 '^6$' "$fhc" run -v0 summed
change cabal.project 's/2.1.7/9.1/'
check "and calls a package's program if that is of another version" 0 '^0$' "$fhc" run -v0 summed
change cabal.project 's/9.1.tar.gz/2.1.7/'
check "or belongs to the project" 0 '^0$' "$fhc" run -v0 summed
"$fhc" clean
# Several .hsc files are converted at the same time.
mkdir -p "$tmp/sizes"; cd "$tmp/sizes" || exit 1
printf 'packages: .\n' >cabal.project
printf 'cabal-version: 2.4\nname: sizes\nversion: 1\nexecutable sizes\n  main-is: Main.hs\n  other-modules: A, B, C\n  build-depends: base\n  include-dirs: .\n  default-language: Haskell2010\n' >sizes.cabal
for m in A B C; do printf '#include "size.h"\nmodule %s where\nsize%s :: Int\nsize%s = #{const SIZE_%s}\n' $m $m $m $m >$m.hsc; done
printf '#define SIZE_A 1\n#define SIZE_B 2\n#define SIZE_C 3\n' >size.h
printf 'import A\nimport B\nimport C\nmain :: IO ()\nmain = print [sizeA, sizeB, sizeC]\n' >Main.hs
check "each of several .hsc files gets its own values" 0 '^\[1,2,3\]$' "$fhc" run -v0 sizes
change size.h 's/2$/20/'
check "a header that has changed reaches them" 0 '^\[1,20,3\]$' "$fhc" run -v0 sizes
change B.hsc 's/SIZE_B/SIZE_D/'
check "and a mistake in one is told as hsc2hs does" 1 'B.hsc:4' "$fhc" build sizes
change B.hsc 's/SIZE_D/SIZE_C/'
check "until it is repaired" 0 '^\[1,3,3\]$' "$fhc" run -v0 sizes
"$fhc" clean

# A program can see how the compiler names a module's file: in call stacks, with __FILE__, and in splices. cabal gives GHC the folders as the description writes them, and `.` if it names none.
# It gives it the names of modules, too, and GHC takes `Top` for the file `Top.hs` if that is there.
mkdir -p "$tmp/names/"{Data,more/Data,app/more}; cd "$tmp/names" || exit 1
printf 'cabal-version: 2.4\nname: names\nversion: 1\n' >names.cabal
printf '%s\n  build-depends: base, template-haskell%s\n  default-language: Haskell2010\n  %s\n  %s\n' library "" "exposed-modules: Data.Plain, Top" "" \
    "library more" "" "exposed-modules: Data.More" "hs-source-dirs: ./more/" \
    "executable names" ", names, more" "main-is: Main.hs" $'hs-source-dirs: app/more, app\n  other-modules: Near' >>names.cabal
names() {
    printf '{-# LANGUAGE CPP, TemplateHaskell #-}\nmodule %s where\nimport GHC.Stack\nimport Language.Haskell.TH\nimport Language.Haskell.TH.Syntax (lift)\n' "$1"
    printf '%s :: [String]\n%s = [__FILE__, $(location >>= lift . loc_filename), called]\ncalled :: HasCallStack => String\ncalled = concat [srcLocFile l | (_, l) <- getCallStack callStack]\n' "$2" "$2"
}
names Data.Plain plain >Data/Plain.hs; names Top top >Top.hs; names Data.More more >more/Data/More.hs; names Near near >app/Near.hs
{ names Main here; printf 'main :: IO ()\nmain = putStrLn (unwords (plain ++ top ++ more ++ near ++ here))\n'; } | sed 's/^import GHC.Stack/&\nimport Data.Plain (plain)\nimport Top (top)\nimport Data.More (more)\nimport Near (near)/' >app/Main.hs
three() { echo "$1 $1 $1"; }
# GHC itself, which gets whole paths from fhc, and the fast compiler name some differently.
[ "$FHC_COMPILER" = ghc ] || [ "$FHC_COMPILER" = own ] || check "programs see the names of files that cabal gives GHC" 0 "^$(three ./Data/Plain.hs) $(three Top.hs) $(three ./more/Data/More.hs) $(three app/Near.hs) $(three app/Main.hs)\$" "$fhc" run -v0 names
"$fhc" clean; cd "$tmp/turned" || exit 1

# A package from elsewhere can use one of the project's packages. No store can have it, so cabal builds it with the project, and so does fhc. Options for the project's own packages don't
# concern it.
mkdir -p "$tmp/guests/"{core,app} "$tmp/packages/guest-1.0/src"; cd "$tmp/packages" || exit 1
printf 'cabal-version: 2.4\nname: guest\nversion: 1.0\nlibrary\n  exposed-modules: Guest\n  hs-source-dirs: src\n  build-depends: base, core\n  default-language: Haskell2010\n' >guest-1.0/guest.cabal
printf 'executable mark\n  main-is: Mark.hs\n  build-depends: base, guest\n  default-language: Haskell2010\n' >>guest-1.0/guest.cabal
printf '{-# LANGUAGE CPP #-}\nmodule Guest (guest) where\nimport Core\nguest :: String\nguest = "guest of " ++ core\n#ifdef EVERY\n  ++ ", every"\n#endif\n#ifdef OWN\n  ++ ", own"\n#endif\n' >guest-1.0/src/Guest.hs
printf 'import Guest\nimport System.Environment\nmain :: IO ()\nmain = do\n  [_, from, to] <- getArgs\n  text <- readFile from\n  writeFile to (text ++ "mark = " ++ show guest ++ "\\n")\n' >guest-1.0/Mark.hs
pack guest-1.0; cd "$tmp/guests" || exit 1
printf 'packages: core app ../packages/guest-1.0.tar.gz\nprogram-options\n  ghc-options: -DOWN\npackage *\n  ghc-options: -DEVERY\n' >cabal.project
printf 'cabal-version: 2.4\nname: core\nversion: 1\nlibrary\n  exposed-modules: Core\n  build-depends: base\n  default-language: Haskell2010\n' >core/core.cabal
printf 'module Core (core) where\ncore :: String\ncore = "core"\n' >core/Core.hs
printf 'cabal-version: 2.4\nname: app\nversion: 1\nexecutable app\n  main-is: Main.hs\n  other-modules: Marked\n  build-depends: base, guest\n  build-tool-depends: guest:mark\n  default-language: Haskell2010\n' >app/app.cabal
printf '{-# LANGUAGE CPP #-}\nmodule Main (main) where\nimport Guest\nimport Marked\nmain :: IO ()\nmain = print (guest, mark == guest\n#ifdef OWN\n  , "own"\n#endif\n  )\n' >app/Main.hs
printf '{-# OPTIONS_GHC -F -pgmF mark #-}\nmodule Marked (mark) where\nmark :: String\n' >app/Marked.hs
# GHC doesn't notice that a program named by `-pgmF` has changed.
fits=True; [ "$FHC_COMPILER" = ghc ] && fits='(True|False)'
check "a package from elsewhere that uses the project's is built by fhc" 0 "!leaving .* to cabal$(served && echo '|rror')" "$fhc" build all -v2
check "with the options for all packages" 0 '^\("guest of core, every",True,"own"\)$' "$fhc" run -v0 app
printf 'module Core (core) where\ncore :: String\ncore = "a new core"\n' >core/Core.hs
check "a change in the project's package reaches it" 0 "^\(\"guest of a new core, every\",$fits,\"own\"\)$" "$fhc" run -v0 app
check "a build after that has nothing to do" 0 '!Compiling' "$fhc" build all
printf 'module Core (core) where\ncore :: Int\ncore = 1\n' >core/Core.hs
check "what no longer fits is an error in its files" 1 "guest-1.0/src/Guest.hs:5:[0-9]+: error:$(code GHC-83865)" "$fhc" build all
check "in cabal's words" 1 '^Failed to build guest-1.0' "$fhc" build all
printf 'module Core (core) where\ncore :: String\ncore = "core"\n' >core/Core.hs
sed -i.bak 's/guest of/new guest of/' "$tmp/packages/guest-1.0/src/Guest.hs"; (cd "$tmp/packages" && pack guest-1.0)
check "a new archive is unpacked" 0 "^\(\"new guest of core, every\",$fits,\"own\"\)$" "$fhc" run -v0 app
rm -rf dist-newstyle/fhc/cabal/src
check "and so is one whose files are gone" 0 "^\(\"new guest of core, every\",$fits,\"own\"\)$" "$fhc" run -v0 app
# A repository has its archive, which nobody has fetched yet. The server ends when it is asked to, but at the latest after a minute.
mkdir -p "$tmp/web/"{package,guest/1.0}; cp "$tmp/packages/guest-1.0.tar.gz" "$tmp/web/package"; cp "$tmp/packages/guest-1.0/guest.cabal" "$tmp/web/guest/1.0"; (cd "$tmp/web" && tar czf 00-index.tar.gz guest)
cat >"$tmp/serve.py" <<'END'
import functools, http.server, socketserver, sys, threading
# Not an HTTPServer: that asks for this machine's name first, which can take half a minute.
server = socketserver.ThreadingTCPServer(('127.0.0.1', 0), functools.partial(http.server.SimpleHTTPRequestHandler, directory=sys.argv[1]))
print(server.server_address[1], flush=True)
end = threading.Timer(60, server.shutdown)
end.daemon = True
end.start()
server.serve_forever()
END
python3 -I "$tmp/serve.py" "$tmp/web" >"$tmp/port" 2>"$tmp/web.log" & web=$!
for _ in {1..100}; do [ -s "$tmp/port" ] && break; sleep 0.1; done
printf 'packages: core app\nrepository web\n  url: http://127.0.0.1:%s/\n  secure: False\nactive-repositories: web\n' "$(cat "$tmp/port")" >cabal.project
fetched() { (unset http_proxy HTTP_PROXY all_proxy ALL_PROXY; "$fhc" update web >/dev/null 2>&1; "$fhc" build all -v2); }
check "its archive is fetched if it isn't there" 0 "!leaving .* to cabal$(served && echo '|rror')" fetched
check "once" 0 '^1$' grep -c "GET /package/guest-1.0.tar.gz" "$tmp/web.log"
check "and has what it should have" 0 '^\("new guest of core",(True|False)\)$' "$fhc" run -v0 app
[ "${web:-0}" -gt 1 ] && kill "$web"

# A package with a `Setup.hs` of its own is cabal's. That doesn't make the others so.
# Neither does one with nothing to build.
mkdir -p "$tmp/hooked/"{plain,fancy,idle}; cd "$tmp/hooked" || exit 1
printf 'packages: plain fancy idle\n' >cabal.project
printf 'cabal-version: 2.4\nname: idle\nversion: 1\nexecutable idle\n  main-is: Main.hs\n  buildable: False\n  default-language: Haskell2010\n' >idle/idle.cabal
printf 'cabal-version: 2.4\nname: plain\nversion: 1\nlibrary\n  exposed-modules: Plain\n  hs-source-dirs: src\n  build-depends: base\n  default-language: Haskell2010\n' >plain/plain.cabal
printf 'executable plain\n  main-is: Main.hs\n  build-depends: base, plain\n  default-language: Haskell2010\n' >>plain/plain.cabal
mkdir plain/src; printf 'module Plain where\nplain :: Int\nplain = 5\n' >plain/src/Plain.hs; printf 'import Plain\nmain :: IO ()\nmain = print plain\n' >plain/Main.hs
printf 'cabal-version: 2.4\nname: fancy\nversion: 1\nbuild-type: Custom\ncustom-setup\n  setup-depends: base, Cabal\nlibrary\n  exposed-modules: Fancy\n  build-depends: base\n  default-language: Haskell2010\n' >fancy/fancy.cabal
printf 'import Distribution.Simple\nmain :: IO ()\nmain = writeFile "Fancy.hs" "module Fancy where\\nfancy :: Int\\nfancy = 6\\n" >> defaultMain\n' >fancy/Setup.hs
printf 'module Fancy where\n' >fancy/Fancy.hs
check "a package with a Setup.hs doesn't concern a program that doesn't need it" 0 "!leaving .* to cabal" "$fhc" run -v2 plain
check "nor the build of its package" 0 "!leaving .* to cabal" "$fhc" build plain -v2
check "a build of everything leaves it to cabal" 0 "^fhc: leaving the rest to cabal: fancy has build-type Custom.$" "$fhc" build all
check "which builds only that" 0 "^fancy$" sh -c 'ls dist-newstyle/build/*/ghc-*/*/build/*.hi dist-newstyle/build/*/ghc-*/*/noopt/build/*.hi 2>/dev/null | sed "s,.*/,,; s/.hi$//" | tr A-Z a-z'
printf 'module Plain where\nplain :: Bool\nplain = 5\n' >plain/src/Plain.hs
check "it gets nothing to do if the rest doesn't compile" 1 "!leaving .* to cabal" "$fhc" build all
printf 'module Plain where\nplain :: Int\nplain = 5\n' >plain/src/Plain.hs
for n in plain fancy; do
    printf 'test-suite %s-test\n  type: exitcode-stdio-1.0\n  main-is: Test.hs\n  hs-source-dirs: test\n  build-depends: base, %s\n  default-language: Haskell2010\n' $n $n >>$n/$n.cabal
    mkdir $n/test; printf 'main :: IO ()\nmain = putStrLn "tested"\n' >$n/test/Test.hs
done
printf 'test-suite other-test\n  type: exitcode-stdio-1.0\n  main-is: Test.hs\n  hs-source-dirs: test\n  build-depends: base\n  default-language: Haskell2010\n' >>fancy/fancy.cabal
passed() { "$fhc" test "$@" >log 2>&1; local code=$?; sed -n 's/^Test suite \(.*\): PASS$/\1/p' log | tr '\n' ' '; grep "to cabal" log; return $code; }
check "its tests are cabal's, and those of the others fhc's" 0 '^plain-test fancy-test other-test fhc: leaving the rest to cabal: fancy has build-type Custom\.$' passed all
check "cabal runs only the suites that were asked for" 0 '^plain-test other-test fhc: leaving the rest to cabal: fancy has build-type Custom\.$' passed plain-test fancy:test:other-test

# cabal builds a package at once if its description is in an old format. fhc builds each of its components, as for other packages, under the names that cabal gives them.
mkdir -p "$tmp/old/"{src,app}; cd "$tmp/old" || exit 1
printf 'packages: .\n' >cabal.project
printf 'Name: old\nVersion: 1.0\nCabal-Version: >= 1.6\nBuild-Type: Simple\nLibrary\n  Build-Depends: base\n  Hs-Source-Dirs: src\n  Exposed-Modules: Old\n' >old.cabal
printf 'module Old (old) where\nold :: Int -> String\nold n = "old " ++ show n\n' >src/Old.hs
for p in one two; do
    printf 'Executable %s\n  Build-Depends: base\n  Hs-Source-Dirs: app, src\n  Main-Is: %s.hs\n  Other-Modules: Old\n' $p $p >>old.cabal
    printf 'module Main (main) where\nimport Old\nmain :: IO ()\nmain = putStrLn (old (length "%s"))\n' $p >app/$p.hs
done
check "a package whose description is in an old format is built by fhc" 0 "!leaving .* to cabal$(served && echo '|rror')" "$fhc" build all -v2
check "each of its programs can be run" 0 '^old 3$' "$fhc" run -v0 two
plan >"$tmp/plan"
FHC_PLANNER=cabal "$fhc" build all >/dev/null 2>&1; rm dist-newstyle/fhc/plan.json; FHC_PLANNER=cabal "$fhc" build all >/dev/null 2>&1
check "cabal's own plan has the same units" 0 "^same$" sh -c 'cmp "$1" "$2" && echo same' sh "$tmp/plan" <(plan)
"$fhc" clean

# A module can come through another package that passes it on (`reexported-modules`), and under another name (`mixins`).
mkdir -p "$tmp/passed/"{low/Low,high,app}; cd "$tmp/passed" || exit 1
printf 'packages: low high app\n' >cabal.project
described() { printf 'cabal-version: 3.0\nname: %s\nversion: 1.0\n%s\n  default-language: Haskell2010\n  build-depends: base, ' $1 "$2"; } # NAME KIND; the last field goes on
{ described low library; printf 'base\n  exposed-modules: Low, Low.Other, Low.Prelude\n'; } >low/low.cabal
printf 'module Low where\nlow :: Int\nlow = 1\n' >low/Low.hs
printf 'module Low.Other where\nother :: Int\nother = 2\n' >low/Low/Other.hs
printf 'module Low.Prelude (module Prelude, say) where\nsay :: String -> IO ()\nsay = putStrLn\n' >low/Low/Prelude.hs
{ described high library; printf 'low\n  exposed-modules: High\n  reexported-modules: Low, low:Low.Other as High.Other\n'; } >high/high.cabal
printf 'module High where\nhigh :: Int\nhigh = 3\n' >high/High.hs
{ described app 'executable app'; printf 'high\n  main-is: Main.hs\n'; } >app/app.cabal
printf 'module Main where\nimport High\nimport High.Other\nimport Low\nmain :: IO ()\nmain = putStrLn ("sum " ++ show (toInteger low + toInteger other + toInteger high))\n' >app/Main.hs
check "a program uses modules that a library passes on" 0 '^sum 6$' "$fhc" run -v0 app
change low/Low.hs 's/Int/Integer/; s/= 1/= 70000000000000000000000/'
check "and is compiled again if they change" 0 '^sum 70000000000000000000005$' "$fhc" run -v0 app
{ described app 'executable app'; printf 'high, low\n  main-is: Main.hs\n  mixins: base hiding (Prelude), low (Low as Under, Low.Prelude as Prelude), high hiding (Low)\n'; } >app/app.cabal
printf 'module Main where\nimport High\nimport High.Other\nimport Under\nmain :: IO ()\nmain = say ("sum " ++ show (toInteger low + toInteger other + toInteger high))\n' >app/Main.hs
check "mixins give modules other names" 0 '^sum 70000000000000000000005$' "$fhc" run -v0 app
[ "$FHC_COMPILER" = ghc ] || check "without cabal" 0 '!leaving .* to cabal|rror' "$fhc" build all -v2
change low/Low.hs 's/^low = 7/low = 8/'
check "and changes behind them count" 0 '^sum 80000000000000000000005$' "$fhc" run -v0 app
printf 'module Front (module Under) where\nimport Under\n' >app/Front.hs; change app/app.cabal 's/^  main-is: .*/&\n  other-modules: Front/'
change app/Main.hs 's/^import Under/import Front/'; "$fhc" build all >/dev/null 2>&1
printf 'more :: Int\nmore = 1\n' >>low/Low.hs; change app/Main.hs 's/toInteger low/toInteger more/'
check "a module that passes one on by its new name has what is new in it" 0 '^sum 6$' "$fhc" run -v0 app
change app/app.cabal '/other-modules/d'; change app/Main.hs 's/^import Front/import Low/; s/toInteger more/toInteger low/'
check "the old names are gone" 1 "^(app/)?Main.hs:4:1: error:$(code GHC-87110)" "$fhc" build all
change app/Main.hs 's/^import Low/import Under/'; "$fhc" build all >/dev/null 2>&1
change low/Low/Prelude.hs 's/putStrLn/putStrLn . ("so " ++)/'
check "a change in a Prelude of the project reaches modules that don't name it" 0 '^so sum 80000000000000000000005$' "$fhc" run -v0 app
change high/high.cabal 's/High.Other$/High.Other, base:Data.List as High.List/'
change app/Main.hs 's/^import High$/&\nimport High.List (sort)/; s/"sum "/(sort "sum ")/'
check "a library passes on a module of a package that isn't the project's" 0 '^so  msu8' "$fhc" run -v0 app
change high/high.cabal 's/base:Data.List as High.List/base:Data.Char as High.List/'
# GHC keeps what it has compiled if both modules are in the same package.
[ "$FHC_COMPILER" = ghc ] || check "if that is another one, those that import it notice" 1 "^app/Main.hs:3:19: error: \\[GHC-61689\\]" "$fhc" build all
change high/high.cabal 's/base:Data.Char as High.List/base:Data.List as High.List/'
change low/low.cabal 's/Low, Low.Other,/Low,/; $s/$/\n  other-modules: Low.Other/'; change high/high.cabal 's/, low:Low.Other as High.Other//'
printf 'module Main where\nimport Low\nimport Low.Other\nmain :: IO ()\nmain = print (toInteger low + toInteger other)\n' >app/Main.hs; change app/app.cabal '/mixins/d'
check "a module that its package hides can't be imported" 1 "hidden module in the package .low-1.0" "$fhc" build all
change low/low.cabal 's/Low, /Low, Low.Other, /; /other-modules/d'
check "once it is offered it can" 0 '^80000000000000000000002$' "$fhc" run -v0 app
change low/low.cabal 's/Low, Low.Other,/Low,/; $s/$/\n  other-modules: Low.Other/'
check "and not when it is hidden again, though the file that imports it hasn't changed" 1 "hidden module in the package .low-1.0" "$fhc" build all
"$fhc" clean; cd "$tmp/project" || exit 1

# A program of the project is there before the component whose build runs it, here to make a module.
mkdir -p "$tmp/tools/"{twice/app,made}; cd "$tmp/tools" || exit 1
printf 'packages: twice made\n' >cabal.project
{ described twice library; printf 'base\n  exposed-modules: Twice\nexecutable twice\n  default-language: Haskell2010\n  hs-source-dirs: app\n  main-is: Main.hs\n  build-depends: base, twice\n'; } >twice/twice.cabal
printf 'module Twice where\nby :: String\nby = "2 *"\n' >twice/Twice.hs
printf 'import System.Environment\nimport Twice\nmain :: IO ()\nmain = do\n  [_, from, to] <- getArgs\n  readFile from >>= writeFile to . concatMap (\\c -> if c == toEnum 64 then by else [c])\n' >twice/app/Main.hs
{ described made 'executable made'; printf 'base\n  main-is: Main.hs\n  other-modules: Made\n  build-tool-depends: twice:twice\n'; } >made/made.cabal
printf '{-# OPTIONS_GHC -F -pgmF twice #-}\nmodule Made where\nmade :: Int\nmade = @ 21\n' >made/Made.hs
printf 'import Made\nmain :: IO ()\nmain = print made\n' >made/Main.hs
check "fhc check has a program of the project ready when another package needs it" 0 'Compiling Made' "$fhc" check made
check "a build has it, too" 0 '^42$' "$fhc" run -v0 made
if ported && [ "$FHC_COMPILER" != ghc ]; then
change twice/Twice.hs 's/2/3/'
check "a change to it reaches what it makes" 0 '^63$' "$fhc" run -v0 made
fi
check "then there is nothing to do" 0 '^Up to date$' "$fhc" build all
change twice/Twice.hs 's/^by = /by = 1 : /'
check "nothing is built that needs it while it doesn't compile" 1 '^Failed to build twice-1.0 \(which is required by exe:made from made-1.0\)' "$fhc" build all
"$fhc" clean; cd "$tmp/project" || exit 1

# File names ignore case on a Mac: `import Shop` finds the program's own file `shop.hs`. GHC says that this has another module, and looks no further into it.
if mac; then
mkdir -p "$tmp/shop/"{src,app}; cd "$tmp/shop" || exit 1
printf 'packages: .\n' >cabal.project
{ described shop library; printf 'base\n  exposed-modules: Shop\n  hs-source-dirs: src\nexecutable shop\n  default-language: Haskell2010\n  hs-source-dirs: app\n  main-is: shop.hs\n  build-depends: base, shop\n'; } >shop.cabal
printf 'module Shop where\nopen :: Bool\nopen = True\n' >src/Shop.hs
printf 'module Main where\nimport Shop\nmain :: IO ()\nmain = print open\n' >app/shop.hs
check "a program's own file isn't taken for a module that it imports" 1 'app/Shop.hs:1:[18]: error:( .GHC-28623.)? +File name does not match module name: +Saw +: ‘Main’ +Expected: ‘Shop’' on_one_line
cd "$tmp/project" || exit 1
fi

# A document with code in it: the package names the program that takes the code out, as markdown-unlit does. All modules of its library go through another program.
mkdir -p "$tmp/document/bin"; cd "$tmp/document" || exit 1
printf 'packages: .\n' >cabal.project
{ described document library; printf 'base\n  exposed-modules: Lib\n  ghc-options: -F -pgmF=same\ntest-suite readme\n  type: exitcode-stdio-1.0\n  default-language: Haskell2010\n  main-is: README.lhs\n  build-depends: base, document\n  ghc-options: -pgmL=fences -optL haskell\n'; } >document.cabal
printf 'module Lib where\nlib :: Int\nlib = 1\n' >Lib.hs
printf '# Title\n\n> no code\n\n```haskell\nimport Lib\nmain :: IO ()\nmain = print lib\n```\n' >README.lhs
printf '#!/bin/sh\nawk -v start="\\`\\`\\`$1" -v name="$3" '"'"'!on && $0 == start { on = 1; print "#line " (NR + 1) " \\"" name "\\""; next } on && /^```/ { on = 0 } on { print }'"'"' "$4" >"$5"\n' >bin/fences
printf '#!/bin/sh\ncp "$2" "$3"\n' >bin/same; chmod +x bin/*; before_document=$PATH; PATH=$PATH:$tmp/document/bin
check "the code of a document is compiled" 0 '^1$' "$fhc" run -v0 test:readme
change Lib.hs 's/Int/Integer/; s/= 1/= 20000000000000000000000/'
check "and again when the type of something changes that it imports" 0 '^20000000000000000000000$' "$fhc" run -v0 test:readme
[ -n "$FHC_COMPILER" ] || check "fhc compiles it itself" 0 '!GHC compiles|rror' "$fhc" build all --enable-tests -v2
change README.lhs 's/print lib/print lob/'
check "a mistake is shown where it stands in the document" 1 '^README.lhs:8:14: error' "$fhc" build all --enable-tests
PATH=$before_document
"$fhc" clean; cd "$tmp/project" || exit 1

# The imports of a module can stand in a C header.
mkdir -p "$tmp/included/src"; cd "$tmp/included" || exit 1
printf 'packages: .\n' >cabal.project
{ described included 'executable included'; printf 'containers\n  hs-source-dirs: src\n  include-dirs: src\n  main-is: Main.hs\n  other-modules: Below, Words\n'; } >included.cabal
printf '#ifndef WITHOUT_WORDS\nimport Words\n#endif\nimport Below\n' >src/imports.h
printf '{-# LANGUAGE CPP #-}\nmodule Main where\n#include "imports.h"\nmain :: IO ()\nmain = putStrLn (word ++ show (toInteger below))\n' >src/Main.hs
printf 'module Below where\nbelow :: Int\nbelow = 1\n' >src/Below.hs
printf 'module Words where\nword :: String\nword = "number "\n' >src/Words.hs
check "a module gets the imports that stand in a header" 0 '^number 1$' "$fhc" run -v0 included
change src/Below.hs 's/Int/Integer/; s/= 1/= 20000000000000000000000/'
[ -n "$FHC_COMPILER" ] || check "fhc compiles it itself" 0 '!GHC compiles|rror' "$fhc" build all -v2
check "what changes in those modules reaches it" 0 '^number 20000000000000000000000$' "$fhc" run -v0 included
# A macro can name a module, or a part of its name. Options for the C compiler can be among those for GHC.
{ printf 'executable named\n  default-language: Haskell2010\n  default-extensions: CPP\n  cpp-options: -DSUITE=Deep.Below -DPART=Inside\n  ghc-options: -optc=-DSIZE=8\n  c-sources: named/size.c\n  build-depends: base\n  hs-source-dirs: named\n  main-is: Main.hs\n  other-modules: Deep.Below, Deep.Inside\n'; } >>included.cabal
mkdir -p named/Deep; printf 'module Main where\nimport SUITE (below)\nimport Deep.PART (inside)\nforeign import ccall "size" size :: Int -> Int\nmain :: IO ()\nmain = putStrLn (below ++ inside ++ show (size 1))\n' >named/Main.hs
printf 'module Deep.Inside where\ninside :: String\ninside = ", in part, "\n' >named/Deep/Inside.hs
printf '#ifndef SIZE\n#error nobody says what SIZE is\n#endif\nlong size(long n) { return n * SIZE; }\n' >named/size.c
printf 'module Deep.Below where\nbelow :: String\nbelow = "named by a macro"\n' >named/Deep/Below.hs
[ -n "$FHC_COMPILER" ] || check "fhc finds a module that a macro names" 0 '!GHC compiles|rror' "$fhc" build named -v2
check "a macro can name a module that is imported, and GHC's options concern C files, too" 0 '^named by a macro, in part, 8$' "$fhc" run -v0 named
"$fhc" clean; cd "$tmp/project" || exit 1

if [ "$FHC_COMPILER" = ghc ]; then
# fhc's helpers don't compile with every GHC there will be. Then cabal and GHC do what fhc can't do without them: build missing packages, read
# package descriptions, and go from one package's folder to the next for splices that read files.
mkdir -p "$tmp/unknown/project/"{first,second} "$tmp/unknown/lone-1.0"; cp -R "${FHC_HOME:-$(dirname "$fhc")/..}/helper" "$tmp/unknown/helper"; cd "$tmp/unknown" || exit 1
for h in Server Compile Describe; do echo 'newer = 1 + "x"' >>helper/$h.hs; done
unknown() { env FHC_HOME="$tmp/unknown" "$fhc" "$@"; }
printf 'BSD\n' >lone-1.0/LICENSE; printf 'module Lone where\nlone :: Int\nlone = 3\n' >lone-1.0/Lone.hs
printf 'cabal-version: 2.4\nname: lone\nversion: 1.0\nlicense: BSD-3-Clause\nlicense-file: LICENSE\nlibrary\n  exposed-modules: Lone\n  build-depends: base\n  default-language: Haskell2010\n' >lone-1.0/lone.cabal
pack lone-1.0; cd project || exit 1
printf 'packages: first, second, ../lone-1.0.tar.gz\n' >cabal.project
printf 'cabal-version: 2.4\nname: first\nversion: 1\nlibrary\n  exposed-modules: First\n  build-depends: base, template-haskell\n  default-language: Haskell2010\n' >first/first.cabal
printf 'cabal-version: 2.4\nname: second\nversion: 1\nexecutable second\n  main-is: Second.hs\n  build-depends: base, template-haskell, first, lone\n  default-language: Haskell2010\n' >second/second.cabal
named() { printf '{-# LANGUAGE TemplateHaskell #-}\nmodule %s where\nimport Language.Haskell.TH\nimport Language.Haskell.TH.Syntax\n%s\nname :: String\nname = $(addDependentFile "name.txt" >> runIO (readFile "name.txt") >>= stringE . head . lines)\n' "$@"; }
named First '' >first/First.hs; echo one >first/name.txt
named Main 'import qualified First
import Lone
main :: IO ()
main = print (First.name, name, lone)' >second/Second.hs; echo two >second/name.txt
check "GHC compiles a package without fhc's helpers" 0 "Compiling First" unknown build first
check "then there is nothing to do" 0 "^Up to date$" unknown build first
unknown build all >log 2>&1; code=$?
check "cabal builds missing packages if fhc's program for them doesn't compile" 0 "^Building 1 packages .* with cabal: lone-1.0$" cat log
check "cabal compiles what reads files in several folders" 0 "^fhc: leaving this to cabal: splices of several packages read files" cat log
check "and gets it right" 0 "exit 0 ..one.,.two.,3.$" echo "exit $code $(dist-newstyle/build/*/*/second-1/x/second/build/second/second)"
# Somebody has deleted fhc's folder, and where cabal puts the program is only a link to one that is gone.
rm dist-newstyle/fhc/plan.json
place=$(echo dist-newstyle/build/*/*/second-1/x/second)
rm -r "$place"/{cache/build,build/second}; mkdir "$place/build/second"; ln -s "$(pwd -P)/dist-newstyle/fhc/o0/gone" "$place/build/second/second"
check "cabal builds everything if fhc can't read the package descriptions" 0 "leaving this to cabal: fhc's program that reads package descriptions" env FHC_PLANNER=cabal FHC_HOME="$tmp/unknown" "$fhc" build all
check "also a program with a link to one that is gone in its place" 0 "^..one.,.two.,3.$" "$place/build/second/second"
fi
cd "$tmp/project" || exit 1

# A build must not take the whole machine. Here it gets 1 GB: one module has a splice that never stops, and one has more white space
# than fits into the memory of one of fhc's 40 compilers.
mkdir -p "$tmp/memory/src"; cd "$tmp/memory" || exit 1
export FHC_MEMORY=1
names=$(for i in $(seq 39); do echo "M$i"; echo "module M$i where" >"src/M$i.hs"; done)
{ echo "module Big where"; yes "$(printf '%80s' '')" | head -c 30000000; } >src/Big.hs
endless() { printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Endless where\nx :: Int\nx = $(let xs = 1 : map (+ 1) xs in [| %s |])\n' "$1" >src/Endless.hs; }
endless 'const 1 $(if last xs > (0 :: Int) then [| () |] else [| () |])'
echo "packages: ." >cabal.project
printf 'cabal-version: 2.4\nname: memory\nversion: 1\ncommon all\n  build-depends: base, template-haskell\n  default-language: Haskell2010\n' >memory.cabal
printf 'library\n  import: all\n  hs-source-dirs: src\n  exposed-modules: %s\n' "Big $(echo $names)" >>memory.cabal
printf 'library endless\n  import: all\n  hs-source-dirs: src\n  exposed-modules: Endless\n' >>memory.cabal
check "GHC compiles what is too much for fhc's own compiler" 0 "!rror" "$fhc" build lib:memory -j40
check "a splice that never stops is an error" 1 "^Error: GHC used up the (1 GB|512 MB) of memory it may have while compiling src/Endless.hs|^[[:space:]]*heap overflow$" "$fhc" build endless
endless 1
check "the next build is fine" 0 "Compiling Endless" "$fhc" build all
if ported; then
# Two modules that fit into the memory for all exact compilers one after the other, but not together.
for m in Large Larger; do
    { echo "module $m where"; for i in $(seq 300); do echo "data R$i = R$i { a$i :: Int, b$i :: [R$i], c$i :: Maybe Bool } | S$i Int | T$i deriving (Show, Read, Eq, Ord)"; done; } >src/$m.hs
done
printf 'library large\n  import: all\n  hs-source-dirs: src\n  exposed-modules: Large Larger\n' >>memory.cabal
large() { env FHC_COMPILER=exact FHC_SHARE=off "$fhc" build large -v2 -j2; }
check "a module that doesn't fit beside another is compiled alone" 0 "^Large(r)? is compiled again, alone: .* 512 MB" large
echo "-- changed" >>src/Large.hs; echo "-- changed" >>src/Larger.hs
check "and at once in the next build, never by GHC" 0 "!compiled again|GHC compiles" large
fi
"$fhc" clean; unset FHC_MEMORY; cd "$tmp/project" || exit 1
[ $failures = 0 ] && echo "All checks passed." || { echo "$failures checks failed."; exit 1; }
}
