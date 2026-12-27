"""Compares two builds of GHC, file by file.

    compare.py THEIRS OURS [--shown N]
    compare.py --list BUILD > FILE

THEIRS and OURS are two `_build` folders made by build.sh from the same tree:
one with the original's tools, one with ours. For each kind of file it says
how many are the same byte for byte, and names the first N that aren't.
Notes of Hadrian and Cabal are counted apart: they hold times, the load of
the machine, or the paths of the tools, so they differ in any case.

A build takes 3 GB. `--list` writes down its files with their checksums, and
such a list can stand for the folder.
"""

import concurrent.futures
import hashlib
import os
import sys
from collections import defaultdict


def files_below(top):
    """The names of all files. A link to a folder is none."""
    for folder, folders, names in os.walk(top):
        folders.sort()
        for name in names:
            yield os.path.relpath(os.path.join(folder, name), top)


def checksum(path):
    if os.path.islink(path):
        return hashlib.sha256(("link " + os.readlink(path)).encode()).hexdigest()
    with open(path, "rb") as file:
        return hashlib.sha256(file.read()).hexdigest()


def checksums(top):
    """Each file of a build or of a list with its checksum, by name. Where the file system ignores case, the program that comes first decides how a folder is written, so names are compared without case."""
    if os.path.isfile(top):
        with open(top) as file:
            pairs = [line.rstrip("\n").split("  ", 1)[::-1] for line in file]
    else:
        names = list(files_below(top))
        with concurrent.futures.ThreadPoolExecutor(4) as pool:
            pairs = zip(names, pool.map(lambda name: checksum(os.path.join(top, name)), names))
    return {name.lower(): (name, digest) for name, digest in pairs}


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
    if words[:1] == ["--list"]:
        for name, digest in sorted(checksums(words[1]).values()):
            print(f"{digest}  {name}")
        return 0
    shown = 5
    if "--shown" in words:
        at = words.index("--shown")
        shown = int(words[at + 1])
        del words[at : at + 2]
    theirs, ours = words
    a, b = checksums(theirs), checksums(ours)
    same, other = defaultdict(int), defaultdict(list)
    for name in sorted(set(a) & set(b)):
        kind = kind_of(name)
        if a[name][1] == b[name][1]:
            same[kind] += 1
        else:
            other[kind].append(name)
    notes = same.pop("(notes)", 0), len(other.pop("(notes)", []))
    for kind in sorted(set(same) | set(other)):
        print(f"{same[kind]:5d} of {same[kind] + len(other[kind]):5d} the same  {kind}")
        for name in other[kind][:shown]:
            print(f"        {a[name][0]}")
    for title, one, two in (("only theirs", a, b), ("only ours", b, a)):
        missing = sorted(set(one) - set(two))
        if missing:
            print(f"{len(missing)} {title}:")
            for name in missing[: 4 * shown]:
                print(f"        {one[name][0]}")
    different = sum(map(len, other.values()))
    print(f"{sum(same.values())} files the same, {different} not; of {sum(notes)} notes with times and paths {notes[1]} differ")
    return 1 if different or set(a) != set(b) else 0


sys.exit(main(sys.argv[1:]))
