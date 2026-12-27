"""For tests/steps.py: objects, libraries and programs are compared byte for byte, too."""

import bisect
import importlib.util
import os

HERE = os.path.dirname(os.path.realpath(__file__))


def script(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


each = script("each", os.path.dirname(HERE) + "/packages/each.py")
hie = script("hie", HERE + "/hie.py")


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


def loose(data):
    """What `ghc --make` and `ghc -c` have in common. The numbers in local names, and with them the order of the references in a table,
    depend on what GHC did before in the same process; ours are always those of `ghc -c`. Of programs and libraries this leaves the names that they share."""
    if data[:3] == b"HIE":
        return "\n".join(hie.Hie(data, loose=True).text_lines()).encode()
    if data[:4] != b"\xcf\xfa\xed\xfe":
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
