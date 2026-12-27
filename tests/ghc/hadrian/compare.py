"""Compares two builds of GHC, file by file.

    compare.py THEIRS OURS [--shown N]

THEIRS and OURS are two `_build` folders made by build.sh from the same tree:
one with the original's tools, one with ours. For each kind of file it says
how many are the same byte for byte, and names the first N that aren't.
Notes of Hadrian and Cabal are counted apart: they hold times, the load of
the machine, or the paths of the tools, so they differ in any case.
"""

import hashlib
import os
import sys
from collections import defaultdict


def files_below(top):
    """All files by name. Where the file system ignores case, the program that comes first decides how a folder is written, so names are compared without case."""
    found = {}
    for folder, folders, names in os.walk(top):
        folders.sort()
        for name in names:
            path = os.path.join(folder, name)
            found[os.path.relpath(path, top).lower()] = path
    return found


def content(path):
    if os.path.islink(path):
        return ("link " + os.readlink(path)).encode()
    with open(path, "rb") as file:
        return file.read()


def is_note(name):
    base = os.path.basename(name)
    return base.startswith("stamp-") or base in ("setup-config", "config.log", ".shake.database", "package.cache")


def kind_of(name):
    base = os.path.basename(name)
    if is_note(name):
        return "(notes)"
    if "." not in base.lstrip("."):
        return "(no extension)"
    return "." + base.rsplit(".", 1)[1]


def main(words):
    shown = 5
    if "--shown" in words:
        at = words.index("--shown")
        shown = int(words[at + 1])
        del words[at : at + 2]
    theirs, ours = words
    a, b = files_below(theirs), files_below(ours)
    same, other = defaultdict(int), defaultdict(list)
    for name in sorted(set(a) & set(b)):
        kind = kind_of(name)
        if hashlib.sha256(content(a[name])).digest() == hashlib.sha256(content(b[name])).digest():
            same[kind] += 1
        else:
            other[kind].append(name)
    notes = same.pop("(notes)", 0), len(other.pop("(notes)", []))
    for kind in sorted(set(same) | set(other)):
        print(f"{same[kind]:5d} of {same[kind] + len(other[kind]):5d} the same  {kind}")
        for name in other[kind][:shown]:
            print(f"        {os.path.relpath(a[name], theirs)}")
    for title, top, one, two in (("only theirs", theirs, a, b), ("only ours", ours, b, a)):
        missing = sorted(set(one) - set(two))
        if missing:
            print(f"{len(missing)} {title}:")
            for name in missing[: 4 * shown]:
                print(f"        {os.path.relpath(one[name], top)}")
    different = sum(map(len, other.values()))
    print(f"{sum(same.values())} files the same, {different} not; of {sum(notes)} notes with times and paths {notes[1]} differ")
    return 1 if different or set(a) != set(b) else 0


sys.exit(main(sys.argv[1:]))
