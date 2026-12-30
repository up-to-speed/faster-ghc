#!/bin/bash
# Links programs with fhc's own linker and with Apple's `ld`, compares the two and runs them. First C programs with
# everything that a C compiler writes, then those that must be left to `ld`, and Haskell programs if GHC is on PATH.
set -e
cd "$(dirname "$0")/../.."
here=$PWD/tests/link
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
. tools/env.sh
blood build fhc.linktool.main -o "$tmp/link" --dev > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
sdk=/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk
apple=(/Library/Developer/CommandLineTools/usr/bin/ld -arch arm64 -platform_version macos 14.0 14.0 -syslibroot $sdk -w -dead_strip_dylibs)
failed=0

# both NAME WORDS..: links with both linkers, compares, and runs both.
both() {
    name=$1; shift
    "${apple[@]}" -o "$tmp/$name.apple" "$@" && "$tmp/link" -o "$tmp/$name.own" "$@" || { echo "$name: can't be linked"; failed=1; return; }
    alike $name
}

# alike NAME: compares what the two made, and runs both.
alike() {
    name=$1
    said=$(python3 -I "$here/same.py" "$tmp/$name.apple" "$tmp/$name.own") || failed=1
    echo "$name: $said"
    codesign -v "$tmp/$name.own" || failed=1
    for who in apple own; do
        code=0
        "$tmp/$name.$who" > "$tmp/$who.out" 2>&1 || code=$?
        echo "exit $code" >> "$tmp/$who.out"
    done
    cmp "$tmp/apple.out" "$tmp/own.out" || { cat "$tmp/own.out"; failed=1; }
}

# unfit WHY WORDS..: must refuse, for that reason, and write nothing.
unfit() {
    why=$1; shift
    said=$("$tmp/link" "$@" -o "$tmp/unfit" 2>&1) && { echo "links what it shouldn't: $why"; failed=1; }
    case "$said" in *"$why"*) ;; *) echo "expected \"$why\", but it says \"$said\""; failed=1;; esac
    [ ! -e "$tmp/unfit" ] || { echo "leaves a file: $why"; failed=1; }
}

cd "$tmp"
for o in 0 1 2; do
    for f in main other; do /usr/bin/cc -target arm64-apple-macos14 -O$o -fcommon -c -o $f$o.o "$here/$f.c"; done
    both c-O$o main$o.o other$o.o -lSystem
done
/usr/bin/cc -target arm64-apple-macos14 -c -o distances0.o "$here/distances.s"; /usr/bin/cc -target arm64-apple-macos14 -c -o distances1.o "$here/distances.c"
both distances distances1.o distances0.o -lSystem
for f in threads threads_other; do /usr/bin/cc -target arm64-apple-macos14 -c -o $f.o "$here/$f.c"; done
both threads threads.o threads_other.o -lSystem
# Objective-C without classes has nothing that C hasn't.
/usr/bin/cc -target arm64-apple-macos14 -x objective-c -O2 -fcommon -c -o objective.o "$here/main.c"
both objective-c objective.o other2.o -lSystem
for f in weak missing twice; do /usr/bin/cc -target arm64-apple-macos14 -fno-common -c -o $f.o "$here/$f.c"; done
printf '#include <stdexcept>\nint main() { throw std::runtime_error("x"); }\n' > throws.cc
/usr/bin/c++ -target arm64-apple-macos14 -c -o throws.o throws.cc
/usr/bin/cc -target arm64-apple-macos14 -g -c -o debug.o "$here/other.c"
mkdir archive
echo "not an object" > text.o
head -c 2000 main0.o > short.o
unfit "it has a weak symbol" weak.o -lSystem
printf '#import <objc/NSObject.h>\n@interface A : NSObject\n@end\n@implementation A\n@end\n' > class.m
/usr/bin/cc -target arm64-apple-macos14 -c -o class.o class.m
unfit "it has a section __TEXT,__objc_classname" main0.o other0.o class.o -lobjc -lSystem
unfit "it has information for debuggers" main0.o debug.o -lSystem
unfit "no library has _nowhere" missing.o -lSystem
# The C library has this one only for Intel's processors.
echo 'int only_intel(double) __asm("___isnan"); int main(void) { return only_intel(1.0); }' > intel.c
/usr/bin/cc -target arm64-apple-macos14 -c intel.c
unfit "no library has ___isnan" intel.o -lSystem
unfit "_other_value is defined twice" twice.o other0.o -lSystem
unfit "it has " throws.o -lc++ -lSystem
unfit "it isn't an object file for this machine" text.o -lSystem
unfit "it is cut off" short.o -lSystem
unfit "it can't be read" nothing.o -lSystem
unfit "there is no library nothing" main0.o other0.o -lnothing -lSystem
unfit "it doesn't know the option -dead_strip" -dead_strip main0.o other0.o -lSystem
unfit "it has no main" other0.o -lSystem

# Of a library's object files a program gets those that it needs, from an archive or by name.
ar -cr archive/libother.a missing.o other0.o
both archive main0.o -Larchive -lother -lSystem
"${apple[@]}" -o spare.apple main0.o -Larchive -lother -lSystem && "$tmp/link" -spare missing.o -spare other0.o -o spare.own main0.o -lSystem && alike spare || failed=1
unfit "it isn't an object file for this machine" -spare text.o main0.o other0.o -lSystem
echo '__attribute__((weak)) int chosen(void) { return 0; }' > chosen.c; echo 'int chosen(void); int main(void) { return chosen(); }' > chooses.c
for f in chosen chooses; do /usr/bin/cc -target arm64-apple-macos14 -c $f.c; done
ar -cr archive/libweak.a chosen.o; ar -crS archive/libbare.a other0.o; cp text.o archive/libtext.a
unfit "it has a weak symbol" -Larchive chooses.o -lweak -lSystem
unfit "libbare.a: it has no table of names" -Larchive main0.o -lbare -lSystem
unfit "libtext.a: it isn't an archive" -Larchive main0.o -ltext -lSystem

python3 -I "$here/broken.py" "$tmp/link" 300 1 main0.o other0.o -lSystem || failed=1
python3 -I "$here/broken.py" "$tmp/link" 300 1 archive/libother.a main0.o -lSystem || failed=1
echo 'int early; __attribute__((constructor)) static void f(void) { early = 1; } int main(void) { return !early; }' > early.c
/usr/bin/cc -target arm64-apple-macos14 -c early.c
{ "$tmp/link" -o early early.o -lSystem && ./early; } || { echo "a function doesn't run before main"; failed=1; }
# Cocoa passes on AppKit, that Foundation, and that CoreFoundation, which has this one. Apple's `ld` names CoreFoundation itself in the program, so the two aren't compared.
echo 'const void *CFStringCreateWithCString(const void *, const char *, unsigned); long CFStringGetLength(const void *); int main(void) { return CFStringGetLength(CFStringCreateWithCString(0, "four", 0x600)) != 4; }' > passed.c
/usr/bin/cc -target arm64-apple-macos14 -c passed.c
{ "$tmp/link" -o passed passed.o -framework Cocoa -lSystem && ./passed; } || { echo "a name that a framework passes on isn't found"; failed=1; }
unfit "no library has _nowhere" missing.o -framework Cocoa -lSystem

if command -v ghc > /dev/null; then
    # haskell NAME WORDS..: compiles NAME.hs with GHC, and says what GHC tells the C compiler to tell the linker, and where
    # the libraries are for the program.
    haskell() {
        name=$1; shift
        mkdir "$name"
        ghc -v -keep-tmp-files -tmpdir "$name" -outputdir "$name" -O0 -dynamic -package containers "$@" "$here/$name.hs" -o "$name/whole" > "$name/log" 2>&1
        echo $(linked "$name/log") -lSystem
    }
    # linked LOG: the linker's words in what `ghc -v` has printed.
    linked() {
        python3 -I - "$1" <<'P'
import sys
for w in open(sys.argv[1]).read().split('*** Linker:\n')[1].split('\n')[0].split():
    if w.startswith('-Wl,') and w.split(',')[1] in ('-u', '-U', '-undefined', '-search_paths_first'): print(*w.split(',')[1:])
    elif w.startswith('-L'): print(w, '-rpath', w[2:])
    elif w.startswith('-l') or w.endswith('.o'): print(w)
P
    }
    both haskell $(haskell Main)
    words=$(haskell Runs -threaded)
    both runs $words
    # With GHC's static libraries. `ld` puts their parts in another order, so only what the program says is compared.
    mkdir static
    ghc -v -keep-tmp-files -tmpdir static -outputdir static -O0 -package containers -threaded "$here/Runs.hs" -o static/whole > static/log 2>&1
    "$tmp/link" -o static/own $(linked static/log | sed 's/-rpath [^ ]*//g') -lSystem && codesign -v static/own || { echo "static libraries can't be linked"; failed=1; }
    code=0
    static/own > static/out 2>&1 || code=$?
    echo "exit $code" >> static/out
    cmp apple.out static/out && echo "static: the same output" || { cat static/out; failed=1; }
    # The same with all packages in one library.
    libraries=$(python3 -I - $words <<'P'
import glob, os, sys
dirs = [w[2:] for w in sys.argv[1:] if w.startswith('-L')]
print(*(next(f for f in (f'{d}/lib{w[2:]}.dylib' for d in dirs) if os.path.exists(f)) for w in sys.argv[1:] if w.startswith('-lHS')))
P
)
    archives=$(for l in $libraries; do name=$(basename "$l"); find "$(dirname "$l")" -name "${name%-ghc*}.a"; done)
    mkdir -p shelf/packages
    "${apple[@]}" -dylib -fixup_chains -exported_symbol _hs_init -install_name @rpath/packages.dylib -o raw -all_load $archives $(tr ' ' '\n' <<< "$words" | grep -E '^-(L|l[^H])') &&
        "$tmp/link" -pack raw shelf/packages $libraries && "$tmp/link" -bundle shelf/packages -o bundled $words || { echo "a bundle can't be made"; failed=1; }
    codesign -v shelf/packages/packages.dylib bundled || failed=1
    otool -L bundled | grep -q "@rpath/packages/packages.dylib" && ! otool -L bundled | grep -q libHS || { echo "the program doesn't use the bundle"; failed=1; }
    code=0
    ./bundled > bundled.out 2>&1 || code=$?
    echo "exit $code" >> bundled.out
    cmp apple.out bundled.out && echo "bundled: the same output" || { cat bundled.out; failed=1; }
    # Without one of its packages it must load all others from their own libraries too.
    mkdir shelf/fewer; cp shelf/packages/pack* shelf/packages/places shelf/fewer; grep -v containers shelf/packages/parts > shelf/fewer/parts
    "$tmp/link" -bundle shelf/fewer -o fewer $words && ! otool -L fewer | grep -q packages.dylib && otool -L fewer | grep -q libHSbase || { echo "two copies of a package"; failed=1; }
fi
[ $failed = 0 ] && echo "fhc's linker does what ld does."
exit $failed
