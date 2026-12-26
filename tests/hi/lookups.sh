#!/bin/bash
# Compares instance lookups and reduced type families with GHC's: `lookups.sh [export.py's options] PACKAGE..`
#
# Everything that a module's types mention is read from interface files, as in a real compilation. Needs `out/stages`, `out/hi-tool`,
# `out/hi/builtin.things` and `out/hi/index.txt` (see docs/hi.md).
cd "$(dirname "$0")/../.."
ulimit -s 65520
root=$PWD
one=$(mktemp)
trap 'rm -f "$one"' EXIT
cat > "$one" <<END
#!/bin/bash
find o -name '*.hi' > o/homes
exec $root/out/hi-tool $root/out/hi/builtin.things lookups $root/out/hi/index.txt o/homes "\$@"
END
chmod +x "$one"
python3 -I tools/oracle/stages/export.py --out out/export-lookups --stage lookups "$@" -- "$one"
