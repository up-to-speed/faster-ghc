"""Writes src/cabal/tool/license_texts.blood, the licenses that `cabal init` puts into new packages.

    gen_licenses.py CABAL-INSTALL/src/Distribution/Client/Init/Licenses.hs > src/cabal/tool/license_texts.blood

CABAL-INSTALL is the source of cabal-install 3.14.1.0.
"""
import ast, re, sys

# A function of the original, and the licenses in SPDX's names that have its text
FUNCTIONS = [
    ("bsd2", ["BSD-2-Clause"]), ("bsd3", ["BSD-3-Clause"]), ("apache20", ["Apache-2.0"]), ("mit", ["MIT"]), ("mpl20", ["MPL-2.0"]), ("isc", ["ISC"]),
    ("gplv2", ["GPL-2.0-only", "GPL-2.0-or-later"]), ("gplv3", ["GPL-3.0-only", "GPL-3.0-or-later"]),
    ("lgpl21", ["LGPL-2.1-only", "LGPL-2.1-or-later"]), ("lgpl3", ["LGPL-3.0-only", "LGPL-3.0-or-later"]), ("agplv3", ["AGPL-3.0-only", "AGPL-3.0-or-later"]),
]

def text_of(source, name):
    """The text that a function gives, with @YEAR@ and @AUTHOR@ in the places of its arguments"""
    body = re.search(r"^%s\b[^\n]*=\n  unlines\n    \[ (.*?)\n    \]\n" % name, source, re.M | re.S).group(1)
    lines = []
    for item in body.split("\n    , "):
        line = ""
        for part in re.findall(r'"(?:[^"\\]|\\.)*"|\w+', item):
            line += ast.literal_eval(part) if part[0] == '"' else {"year": "@YEAR@", "authors": "@AUTHOR@"}[part]
        lines.append(line + "\n")
    return "".join(lines)

source = open(sys.argv[1]).read()
print("//! Written by tools/gen_licenses.py from the source of cabal-install 3.14.1.0. Don't edit.\nnamespace fhc.cabal\n")
print("/// The text of a license by its name in SPDX, if `init` knows it.\nfn license_text(id: str, author: str, year: str) -> Option<str> {\n    let text = match id {")
texts = []
for name, ids in FUNCTIONS:
    text = text_of(source, name)
    assert text.isascii() and '"#' not in text and len(text) > 500, name
    texts.append((name, text))
    print("        %s => LICENSE_%s," % (" | ".join('"%s"' % i for i in ids), name.upper()))
print("        _ => return .None,\n    }")
print('    .Some(if text.contains("@YEAR@") { text.replace("@YEAR@", year).replace("@AUTHOR@", author) } else { text.clone() })\n}')
for name, text in texts: print('\npriv const LICENSE_%s: str = r#"%s"#' % (name.upper(), text))
