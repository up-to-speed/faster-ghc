"""Puts tools/config.site into our cabal, which hands it to the `configure` scripts of packages.

    python3 -I tools/gen_site.py > src/cabal/setup/site.blood
"""
import os

text = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "config.site")).read()
hashes = "#"
while '"' + hashes in text: hashes += "#"
print("""// Made by tools/gen_site.py from tools/config.site.
namespace fhc.cabal

/// Makes a script that autoconf has written ask the C compiler many questions at once.
const SITE: str = r%s"%s"%s

test "the script for configure is the one in tools" { provide { std.sys.Host } { assert std.sys.Fs.read_text("tools/config.site")? == SITE } }""" % (hashes, text, hashes))
