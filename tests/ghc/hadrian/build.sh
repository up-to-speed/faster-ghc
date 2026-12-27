#!/bin/sh
# build.sh TREE HADRIAN PLACE ARGS..: builds GHC 9.8.4 with Hadrian and our tools.
#
# TREE     a configured GHC tree, whose configuration names the real tools
# HADRIAN  the program
# PLACE    a directory of its own for what this keeps: the tools' caches, the commands (commands.jsonl), Hadrian's output (build.log)
# ARGS     targets and options for Hadrian, such as `-j8 --flavour=quickest _build/stage0/bin/ghc`
#
# GHC names the real GHC 9.8.4 (its `bin/ghc`), OURS our program `fhc`, which is `ghc`, `ghc-pkg` and `hsc2hs`, too. With ORIGINAL=1 the real GHC does all the work.
# SHAKE_DATA is the folder with shake's data files, if HADRIAN doesn't know it.
# WITHOUT is an option that no `ghc` gets to see, such as -haddock.
#
# STAGE1 says who does the work of the programs that Hadrian makes in `_build/stage0/bin` and then builds with:
#   ours       our programs. What our `ghc` leaves to the real one goes to the compiler that was made.
#   installed  $GHC, with the settings of the compiler that was made. That is the same compiler, but faster, because it was built with optimization.
#   (nothing)  these programs themselves
set -e
tree=$(cd "$1" && pwd -P); hadrian=$2; place=$3; shift 3
mkdir -p "$place/home" "$place/bin"
place=$(cd "$place" && pwd -P)
real=$(dirname "$GHC")
# The packages' `configure` scripts ask the C compiler many questions at once.
site=$(cd "$(dirname "$0")/../../.." && pwd -P)/tools/config.site
config=$tree/hadrian/cfg/system.config
printf '#!/bin/sh\nexec "%s" --as-ghc-pkg "$@"\n' "$OURS" > "$place/bin/ghc-pkg"
printf '#!/bin/sh\nexec "%s" --as-ghc "$@"\n' "$OURS" > "$place/bin/ghc"
program=$place/bin/ghc; pkg=$place/bin/ghc-pkg; compiler="\"$OURS\" --as-ghc"
if [ -n "$ORIGINAL" ]; then program=$GHC; pkg=$real/ghc-pkg; compiler="\"$GHC\""; site=; fi
rm -rf "$place/answers"
mkdir "$place/answers"
if [ -n "$WITHOUT$STAGE1" ]; then
    WITHOUT=${WITHOUT:--without-nothing}
    cat > "$place/bin/ghc" <<END
#!/bin/sh
for a; do shift; [ "\$a" = "$WITHOUT" ] || set -- "\$@" "\$a"; done
case "$STAGE1 \$* " in
"ours "*" -o _build/stage0/bin/ghc "* | "installed "*" -o _build/stage0/bin/ghc "*) made=_build/stage0/bin/ghc ;;
"ours "*" -o _build/stage0/bin/ghc-pkg "*) made=_build/stage0/bin/ghc-pkg ;;
"ours "*" -o _build/stageBoot/bin/hsc2hs "*) made=_build/stageBoot/bin/hsc2hs ;;
*) exec $compiler "\$@" ;;
esac
$compiler "\$@" || exit
mv \$made \$made.real
"$place/bin/stand-in" \$made > \$made
chmod +x \$made
END
    cat > "$place/bin/stand-in" <<END
#!/bin/sh
# stand-in PROGRAM: prints a script that does the work of a program that Hadrian has made
case $STAGE1:\$1 in
ours:*/ghc) run="FHC_GHC=$tree/\$1.real exec \"$OURS\" --as-ghc" ;;
# Hadrian gives these two all words that the scripts of an installed GHC would add. fhc takes nothing from such scripts if it knows of no GHC.
ours:*) run="unset FHC_GHC; FHC_FOR_GHC=1 exec \"$OURS\" --as-\${1##*/}" ;;
installed:*) run="exec $GHC -B$tree/_build/stage0/lib" ;;
esac
printf '#!/bin/sh\nfor a; do shift; [ "\$a" = "$WITHOUT" ] || set -- "\$@" "\$a"; done\n%s "\$@"\n' "\$run"
END
    chmod +x "$place/bin/ghc" "$place/bin/stand-in"
    program=$place/bin/ghc
fi
chmod +x "$place/bin/ghc-pkg"
cp "$config" "$place/system.config"
trap 'cp "$place/system.config" "$config"' EXIT
trap 'exit 1' INT TERM
sed -e "s|^system-ghc *=.*|system-ghc = $program|" -e "s|^system-ghc-pkg *=.*|system-ghc-pkg = $pkg|" "$place/system.config" > "$config"
tools=$(sed -n 's|^ar *= *\(.*\)/ar$|\1|p' "$place/system.config" 2>/dev/null || true)
env -i HOME="$place/home" LANG=en_US.UTF-8 PATH="$real:$tools:/usr/bin:/bin:/usr/sbin:/sbin" hadrian_datadir="$tree/hadrian" ${SHAKE_DATA:+shake_datadir="$SHAKE_DATA"} \
    FHC_GHC="$GHC" FHC_CACHE="$place/cache" FHC_GHC_LOG="$place/commands.jsonl" FHC_GHC_WHY=1 ${site:+CONFIG_SITE="$site"} ${site:+FHC_ANSWERS="$place/answers"} \
    "$hadrian" --directory "$tree" "$@" > "$place/build.log" 2>&1 || { code=$?; tail -30 "$place/build.log"; echo "exit $code"; exit $code; }
tail -4 "$place/build.log"
