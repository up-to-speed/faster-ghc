#!/bin/bash
# Compares our constraint solver with GHC's: `solve.sh [export.py's options] PACKAGE..`
#
# The constraints are those that GHC's type checker leaves for the end of each group of declarations. Compared are the evidence for each and the
# values of all unification variables. Everything from other modules is read from interface files. Needs `out/stages`, `out/hi-tool`,
# `out/hi/builtin.things` and `out/hi/index.txt` (see docs/hi.md). OPTIONS go to `out/hi-tool solve`: `--show N`, `--print`.
# With STAGE=deriving it compares what deriving gives instead: instances, their code, renamed, and the order of the names in it.
cd "$(dirname "$0")/../.."
ulimit -s 65520
root=$PWD
stage=${STAGE:-solve}
one=$(mktemp)
trap 'rm -f "$one"' EXIT
cat > "$one" <<END
#!/bin/bash
find o -name '*.hi' -o -name '*.hi-boot' > o/homes
exec perl -e 'alarm 60; exec @ARGV' $root/out/hi-tool $root/out/hi/builtin.things $stage $root/out/hi/index.txt o/homes $OPTIONS "\$@"
END
chmod +x "$one"
python3 -I tools/oracle/stages/export.py --out out/export-$stage --stage $stage "$@" -- "$one"
