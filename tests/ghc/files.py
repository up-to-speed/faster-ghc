"""For tests/steps.py: objects, libraries and programs are compared byte for byte, too."""

import bisect
import importlib.util
import os
import re
import struct

HERE = os.path.dirname(os.path.realpath(__file__))


def script(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


each = script("each", os.path.dirname(HERE) + "/packages/each.py")
hie = script("hie", HERE + "/hie.py")


MACH_O, ELF = b"\xcf\xfa\xed\xfe", b"\x7fELF"


class Machine:
    """The names of files with machine code: those with these endings, and programs, which have none. Also files for editors."""

    def __contains__(self, name):
        return name.endswith((".o", ".obj", ".dyn_o", ".p_o", ".dylib", ".a", ".out", ".hie", ".hie-boot")) or "." not in name


NAMES = Machine()


def text(data):
    # steps.py says only `program` of a file that begins like one.
    return b"code: " + data


def is_table(label, first):
    """Whether what stands at a label is a table of references (`_srt`), or a function whose references stand behind its code pointer. `shape` has shortened
    local names: `_uXy_srt` to `_u#_s#`, and `_rXy_info` to `_r#_i#`."""
    return label.endswith(b"_s#") or first.endswith((b"_info", b"_i#")) and not first.endswith((b"_con_info", b"_c#_i#"))


def number(value):
    """A number as GHC writes it into an interface: seven bits in a byte, the lowest first."""
    out = bytearray()
    while value > 127:
        out.append(value & 127 | 128)
        value >>= 7
    out.append(value)
    return bytes(out)


def read_number(data, at, signed=False):
    value = bits = 0
    while True:
        byte = data[at]
        value |= (byte & 127) << bits
        at, bits = at + 1, bits + 7
        if byte < 128:
            return (value - (1 << bits) if signed and byte & 64 else value), at


def names_of_interface(data):
    """All texts of an interface, in the order in which GHC wrote them down."""
    at = 4
    for _ in range(2):  # the version and the way, a number for each letter
        letters, at = read_number(data, at, signed=True)
        for _ in range(letters):
            _, at = read_number(data, at)
    for _ in range(2):  # the checksum of the source
        _, at = read_number(data, at)
    at = int.from_bytes(data[at + 4 : at + 8], "big")
    count, at = read_number(data, at, signed=True)
    names = []
    for _ in range(count):
        size, at = read_number(data, at, signed=True)
        names.append(data[at : at + size])
        at += size
    return names


def interface(data, checksums):
    """An interface has the checksums of the object files that the module's splices loaded, and those have numbers in their local names. Then this leaves the names
    in the interface, and what the objects are when they are compared loosely. All other interfaces stay as they are."""
    loaded = []
    for checksum, content in checksums.items():
        written = number(int.from_bytes(checksum[:8], "big")) + number(int.from_bytes(checksum[8:], "big"))
        if content[:4] in (MACH_O, ELF) and data.find(written) >= 0:
            loaded.append((data.find(written), loose("", content, {})))
    if not loaded:
        return data
    return repr((names_of_interface(data), [text for _, text in sorted(loaded)])).encode()


def loose(name, data, checksums):
    """What `ghc --make` and `ghc -c` have in common. The numbers in local names, and with them the order of the references in a table,
    depend on what GHC did before in the same process; ours are always those of `ghc -c`. Of programs and libraries this leaves the names that they share."""
    if name.endswith("hi"):
        return interface(data, checksums)
    if name and name not in NAMES:
        return data
    if data[:3] == b"HIE":
        return "\n".join(hie.Hie(data, loose=True).text_lines()).encode()
    if data[:4] == ELF:
        return loose_elf(data)
    if data[:4] != MACH_O:
        return b"code: " + data
    sections, symbols = each.shape(data)
    if data[12:16] != b"\1\0\0\0":
        return repr(sorted(s[0] for s in symbols if s[1] & 1)).encode()
    out = []
    for number, (*about, references) in enumerate(sections, 1):
        starts = sorted((s[4], s[0]) for s in symbols if s[2] == number and not s[0].startswith(b"ltmp"))
        first = {about[1] + place: target[0] for place, _, target in references if isinstance(target, tuple)}
        found = []
        for place, kind, target in references:
            at = bisect.bisect_right(starts, (about[1] + place, b"\xff")) - 1
            inside = at >= 0 and about[0].startswith(b"__data") and is_table(starts[at][1], first.get(starts[at][0], b""))
            found.append((starts[at][0] if inside else about[1] + place, kind, target))
        out.append((about, sorted(found, key=repr)))
    return repr((out, symbols)).encode()


def loose_elf(data):
    sections, symbols = each.shape(data)
    if struct.unpack_from("<H", data, 16)[0] != 1:
        # A program also says how many temporary files GHC has named before it linked: its first code comes from `ghc_N.c`, which is `g#_N.c` here.
        return repr((sorted(s[0] for s in symbols if s[1] >> 4 and s[3]), [s[0] for s in symbols if s[1] & 15 == 4 and re.fullmatch(rb"g#_\d+\.c", s[0])])).encode()
    out = []
    for name, sort, *about, inside in sections:
        if sort == 4:  # The references of another section, whose number is the second of the last ones
            of = about[-1][1]
            starts = sorted((s[4], s[0]) for s in symbols if s[3] == of and s[1] & 15 != 3)
            first = {place: target[0] for place, _, target, _ in inside}
            # The label of a table with several references isn't among the symbols here, but what it begins with is.
            tables = sorted((place, int(n[1])) for place, about in first.items() if (n := re.fullmatch(rb"stg_SRT_(\d+)_info", about)))
            found = []
            for place, kind, target, more in inside:
                at = bisect.bisect_right(tables, (place, 0)) - 1
                if at >= 0 and place <= tables[at][0] + 8 * tables[at][1]:
                    found.append((tables[at][0], kind, target, more))
                    continue
                at = bisect.bisect_right(starts, (place, b"\xff")) - 1
                table = at >= 0 and b"data" in name and is_table(starts[at][1], first.get(starts[at][0], b""))
                found.append((starts[at][0] if table else place, kind, target, more))
            inside = sorted(found, key=repr)
        out.append((name, sort, about, inside))
    # What a file only refers to is listed in the order in which it is first mentioned, and that can be in such a table.
    return repr((out, [s for s in symbols if s[3]], sorted(s for s in symbols if not s[3]))).encode()
