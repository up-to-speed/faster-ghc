#!/usr/bin/env python3
"""objects.py A.o B.o: says where two object files for macOS differ: in which section, relocation or symbol first.
GHC's numbers in the names of local labels (_Lc1WQ_info) are the usual difference, so it also says whether anything else differs."""
import re, struct, sys

def read(path):
    """The sections with their address, bytes and relocations, the symbols, and the whole file."""
    data = open(path, "rb").read()
    count, = struct.unpack_from("<I", data, 16)
    at, sections, symbols = 32, {}, []
    for _ in range(count):
        command, size = struct.unpack_from("<II", data, at)
        if command == 0x19:  # LC_SEGMENT_64
            for i in range(struct.unpack_from("<I", data, at + 64)[0]):
                o = at + 72 + 80 * i
                address, length, start, _, relocations, number, _ = struct.unpack_from("<QQIIIII", data, o + 32)
                name = data[o:o + 16].rstrip(b"\0").decode()
                sections[name] = data[start:start + length], [struct.unpack_from("<iI", data, relocations + 8 * j) for j in range(number)]
        if command == 2:  # LC_SYMTAB
            start, number, names, _ = struct.unpack_from("<IIII", data, at + 8)
            for i in range(number):
                name, kind, section, more, value = struct.unpack_from("<IBBHQ", data, start + 16 * i)
                symbols.append((data[names + name:data.index(b"\0", names + name)].decode(), kind, section, more, value))
        at += size
    return sections, symbols, data

def first(xs, ys):
    """Where two sequences begin to differ, or None."""
    return next((i for i, (x, y) in enumerate(zip(xs, ys)) if x != y), None if len(xs) == len(ys) else min(len(xs), len(ys)))

def main():
    if len(sys.argv) != 3: sys.exit(__doc__)
    (a, names_a, data_a), (b, names_b, data_b) = map(read, sys.argv[1:])
    if data_a == data_b: print("the same"); return
    print(f"{len(data_a)} and {len(data_b)} bytes, {len(names_a)} and {len(names_b)} symbols")
    for name in sorted({*a, *b}):
        if name not in a or name not in b: print(f"{name}: only in {sys.argv[1 if name in a else 2]}"); continue
        for what, x, y in zip(("bytes", "relocations"), a[name], b[name]):
            at = first(x, y)
            print(f"{name}: {len(x)} {what}, " + ("the same" if at is None else f"{len(y)} in the other, different from {at:#x} on" if what == "bytes" else f"{len(y)} in the other, different from number {at} on"))
    without = lambda names: [(re.sub(r"^_L([a-z])[0-9A-Za-z]+", r"_L\1", n), *rest) for n, *rest in names]
    print("symbols: " + ("the same but for the numbers of local labels" if without(names_a) == without(names_b) else "different"))
    for x, y in [(x, y) for x, y in zip(names_a, names_b) if x != y][:6]: print("   ", x, y)
    sys.exit(1)

main()
