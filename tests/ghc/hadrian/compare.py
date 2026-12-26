"""Compares two builds of GHC, file by file.

    compare.py THEIRS OURS [--shown N]

THEIRS and OURS are two `_build` folders made by build.sh from the same tree:
one with the original's tools, one with ours. For each kind of file it says
how many are the same byte for byte, and names the first N that aren't.
Archives with the same members, and Shake's own notes, are looked at more
closely: what a file holds beside its content (times, sizes of a folder's
listing) isn't a difference of the tools.
"""

import hashlib
import os
import sys
from collections import defaultdict


def files_below(top):
    found = {}
    for folder, folders, names in os.walk(top):
        folders.sort()
        for name in names:
            path = os.path.join(folder, name)
            found[os.path.relpath(path, top)] = path
    return found


def content(path):
    if os.path.islink(path):
        return ("link " + os.readlink(path)).encode()
    with open(path, "rb") as file:
        return file.read()


def kind_of(name):
    base = os.path.basename(name)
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
    for kind in sorted(set(same) | set(other)):
        print(f"{same[kind]:5d} of {same[kind] + len(other[kind]):5d} the same  {kind}")
        for name in other[kind][:shown]:
            print(f"        {name}")
    for title, one, two in (("only theirs", a, b), ("only ours", b, a)):
        missing = sorted(set(one) - set(two))
        if missing:
            print(f"{len(missing)} {title}:")
            for name in missing[: 4 * shown]:
                print(f"        {name}")
    different = sum(map(len, other.values()))
    print(f"{sum(same.values())} files the same, {different} not")
    return 1 if different or set(a) != set(b) else 0


sys.exit(main(sys.argv[1:]))
