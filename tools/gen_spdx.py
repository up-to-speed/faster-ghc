#!/usr/bin/env python3
"""Writes src/ghc_pkg/spdx.blood: the names of licenses and exceptions that ghc-pkg 9.8.4 knows, in the
order that gives them their numbers in a package cache.

gen_spdx.py SPDX_DIR   where SPDX_DIR is Cabal-syntax/src/Distribution/SPDX of GHC's own Cabal (3.10.3.0)
"""
import pathlib
import re
import sys
import textwrap

TOP = pathlib.Path(__file__).resolve().parent.parent


def names(file, kind):
    text = file.read_text()
    order = re.findall(r"^    [=|] (\w+)", text[text.index(f"data {kind}\n"):text.index("deriving")], re.M)
    function = kind[0].lower() + kind[1:]
    shown = dict(re.findall(rf'^{function} (\w+) = "([^"]+)"', text, re.M))
    lists = text[text.index(f"{function}List LicenseListVersion_3_16"):]
    known = set(re.findall(r"^    [\[,] (\w+)", lists, re.M))
    assert set(order) == set(shown) and known <= set(order), kind
    return [("" if c in known else "-") + shown[c] for c in order]


def constant(name, doc, words):
    lines = textwrap.wrap(" ".join(words), 150, break_on_hyphens=False)
    text = "\n".join(lines)
    return f'/// {doc}\nconst {name}: str = r#"{text}"#\n'


def main():
    folder = pathlib.Path(sys.argv[1])
    out = "// Written by tools/gen_spdx.py from Distribution.SPDX.{LicenseId,LicenseExceptionId} (Cabal-syntax 3.10.3.0,\n"
    out += "// BSD-3-Clause). A name's place is its number. Names after a dash aren't in list 3.16, so no file may use them.\n"
    out += "namespace fhc.ghc_pkg\n\n"
    out += constant("LICENSES", "The licenses.", names(folder / "LicenseId.hs", "LicenseId")) + "\n"
    out += constant("EXCEPTIONS", "What may follow `WITH`.", names(folder / "LicenseExceptionId.hs", "LicenseExceptionId"))
    (TOP / "src/ghc_pkg/spdx.blood").write_text(out)


main()
