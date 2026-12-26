"""Packs every version of a generator's template files into a Blood source file.

    python3 -I tools/gen_templates.py NAMESPACE "WHAT IT IS" LICENSE NAME VERSION=FILE .. [-- NAME VERSION=FILE ..] .. > OUT

NAME's text in the i-th version is the concatenation of its pieces that have bit i set.
"""
import difflib
import sys


def weave(texts):
    """Lines of all versions in one order, each with the set of versions it belongs to."""
    woven = []
    last = None
    for v, text in enumerate(texts):
        lines = text.splitlines(keepends=True)
        if last is None:
            woven = [[line, 1] for line in lines]
        else:
            at = [i for i, (_, mask) in enumerate(woven) if mask >> v - 1 & 1]
            matcher = difflib.SequenceMatcher(None, [woven[i][0] for i in at], lines, autojunk=False)
            inserts = {}
            for tag, i1, i2, j1, j2 in matcher.get_opcodes():
                if tag == "equal":
                    for i in at[i1:i2]:
                        woven[i][1] |= 1 << v
                elif j2 > j1:
                    inserts[at[i1] if i1 < len(at) else len(woven)] = [[line, 1 << v] for line in lines[j1:j2]]
            woven = [x for i in range(len(woven) + 1) for x in inserts.get(i, []) + woven[i:i + 1]]
        last = v
    return woven


def pieces(texts):
    out = []
    for line, mask in weave(texts):
        if out and out[-1][0] == mask:
            out[-1][1] += line
        else:
            out.append([mask, line])
    for v, text in enumerate(texts):
        assert "".join(t for mask, t in out if mask >> v & 1) == text
    return out


def raw(text):
    hashes = "#"
    while '"' + hashes in text:
        hashes += "#"
    return f'r{hashes}"{text}"{hashes}'


def main():
    namespace, what, license_file, *rest = sys.argv[1:]
    print(f"/// {what}\n/// Made by tools/gen_templates.py.\n///")
    for line in open(license_file).read().rstrip().splitlines():
        print(f"/// {line}".rstrip())
    print(f"namespace {namespace}")
    groups = [[]]
    for arg in rest:
        if arg == "--":
            groups.append([])
        else:
            groups[-1].append(arg)
    for name, *files in groups:
        texts = [open(f.split("=", 1)[1], newline="").read() for f in files]
        found = pieces(texts)
        print(f"\n/// For versions {', '.join(f.split('=', 1)[0] for f in files)}")
        print(f"priv const {name}: [fhc.haskell.Piece; {len(found)}] = [")
        for mask, text in found:
            print(f"    fhc.haskell.Piece {{ versions: {mask}, text: {raw(text)} }},")
        print("]")


main()
