"""Says how two object files of the same module differ.

    objects.py THEIRS OURS      two files, or two folders (all .o files that differ)

An object made by GHC names its local labels by numbers that depend on all
that the compiler did before. For each pair this says whether the two are the
same but for those numbers; if so, by how much ours are off: a constant
distance means that something was missed or done too much before the first
label, a growing one that it happens again and again.
"""

import os
import re
import struct
import sys

DIGITS = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
LOCAL = re.compile(rb"^_L([a-zA-Z])([0-9a-zA-Z]+)(_[a-z_]+)?$")
INNER = re.compile(rb"_([a-zA-Z])([0-9a-zA-Z]+)(?=_(?:info|closure|entry|bytes|srt|ret)|$)")


def number(text):
    n = 0
    for c in text.decode():
        n = n * 62 + DIGITS.index(c)
    return n


class Object:
    def __init__(self, path):
        b = self.bytes = open(path, "rb").read()
        self.sections, self.symbols = [], []
        count = struct.unpack_from("<I", b, 16)[0]
        at = 32
        for _ in range(count):
            command, size = struct.unpack_from("<II", b, at)
            if command == 0x19:
                sections = struct.unpack_from("<I", b, at + 64)[0]
                for i in range(sections):
                    s = at + 72 + 80 * i
                    addr, length, offset, align, reloff, nreloc, flags = struct.unpack_from("<QQIIIII", b, s + 32)
                    zero = flags & 0xFF == 1
                    self.sections.append((b[s : s + 16], addr, b"" if zero else b[offset : offset + length], align, flags, [struct.unpack_from("<iI", b, reloff + 8 * j) for j in range(nreloc)]))
            elif command == 2:
                symoff, nsyms, stroff, _ = struct.unpack_from("<IIII", b, at + 8)
                for i in range(nsyms):
                    strx, kind, section, desc, value = struct.unpack_from("<IBBHQ", b, symoff + 16 * i)
                    end = b.index(b"\0", stroff + strx)
                    self.symbols.append((b[stroff + strx : end], kind, section, desc, value))
            at += size


def compare(theirs, ours):
    a, b = Object(theirs), Object(ours)
    if a.bytes == b.bytes:
        return "the same"
    if len(a.sections) != len(b.sections) or len(a.symbols) != len(b.symbols):
        return f"DIFFERENT: {len(a.symbols)} and {len(b.symbols)} symbols, {[len(s[2]) for s in a.sections]} and {[len(s[2]) for s in b.sections]} bytes"
    offs, first = [], None
    names = {}
    for x, y in zip(a.symbols, b.symbols):
        if x[1:] != y[1:]:
            return f"DIFFERENT: symbol {x} and {y}"
        if x[0] == y[0]:
            continue
        # The numbers may stand anywhere in a name: `_Lr12_info`, `_Module_zdwfoo_s12_closure`
        p, q = re.split(rb"([a-zA-Z][0-9a-zA-Z]+)", x[0]), re.split(rb"([a-zA-Z][0-9a-zA-Z]+)", y[0])
        if len(p) != len(q):
            return f"DIFFERENT: symbol {x} and {y}"
        for u, v in zip(p, q):
            if u != v:
                if u[:1] != v[:1] or names.setdefault(u, v) != v:
                    return f"DIFFERENT: symbol {x} and {y}"
                off = number(v[1:]) - number(u[1:])
                offs.append(off)
                if first is None:
                    first = (x[0].decode(), y[0].decode())
    for s, t in zip(a.sections, b.sections):
        if s != t:
            return f"DIFFERENT: section {s[0]}"
    if not offs:
        return "DIFFERENT: only outside of the sections and symbols"
    return f"numbers {first[0]} {first[1]}, {len(offs)} times, off by {min(offs)} to {max(offs)}"


def main(words):
    one, two = words
    if os.path.isfile(one):
        print(compare(one, two))
        return
    found = []
    for folder, _, names in os.walk(one):
        for name in names:
            path = os.path.join(folder, name)
            other = os.path.join(two, os.path.relpath(path, one))
            if name.endswith(".o") and os.path.exists(other):
                text = compare(path, other)
                if text != "the same":
                    found.append((text.startswith("DIFFERENT"), os.path.relpath(path, one), text))
    for bad, name, text in sorted(found):
        print(f"{name}: {text}")
    print(f"{sum(1 for x in found if not x[0])} the same but for numbers, {sum(1 for x in found if x[0])} different")


main(sys.argv[1:])
