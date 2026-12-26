"""Shows a file `.shake.database` as text, without times: those of files, and those that rules and commands took.

    database.py FILE..
"""
import struct, sys

# Files of these names are compared as this text (see STEPS_READER in tests/steps.py).
NAMES = {".shake.database"}

def word(b, at): return struct.unpack_from("<I", b, at)[0]

def chunks(b):
    """The whole chunks, and what is left after them."""
    out, at = [], 0
    while at + 4 <= len(b) and at + 4 + word(b, at) <= len(b):
        out.append(b[at + 4:at + 4 + word(b, at)])
        at += 4 + word(b, at)
    return out, b[at:]

def names(b):
    n = word(b, 0)
    at, out = 4 + 4 * n, []
    for i in range(n):
        out.append(b[at:at + word(b, 4 + 4 * i)].decode(errors="replace"))
        at += word(b, 4 + 4 * i)
    return out

def value(b):
    time, size, content = struct.unpack("<III", b)
    return "time=%s size=%d hash=%x" % (time if time < 2 else "T", size, content)

def result(kind, b):
    if kind == "FileQ":
        if not b: return "none"
        head, rest = b[:-20], b[-20:]
        return ("forward " if head == b"\0" else "") + "version=%d %s" % (struct.unpack("<q", rest[:8])[0], value(rest[8:]))
    if kind == "FilesQ": return "version=%d %s" % (struct.unpack("<q", b[:8])[0], " | ".join(value(b[i:i + 12]) for i in range(8, len(b), 12)) or "none")
    return repr(b)

def record(b, kinds):
    kind, id = struct.unpack_from("<HI", b)
    kind = kinds[kind].rsplit(".", 1)[1] if kind < len(kinds) else "kind %d" % kind
    parts, at = [], 6
    for i in range(2):
        parts.append(b[at + 4:at + 4 + word(b, at)])
        at += 4 + word(b, at)
    built, changed, took = struct.unpack_from("<IIf", b, at)
    at += 12
    groups = ["%s" % (list(struct.unpack("<%dI" % (len(g) // 4), g))) for g in chunks(b[at + 4:at + 4 + word(b, at)])[0]]
    traces = [t[8:].decode("latin-1") for t in chunks(b[at + 4 + word(b, at):])[0]]
    key = names(parts[0]) if kind == "FilesQ" else parts[0].decode("latin-1")
    return "%d %s %r: %s; built %d, changed %d%s; depends %s; traces %r" % (id, kind, key, result(kind, parts[1]), built, changed, "" if took else ", no time", " ".join(groups), traces)

def text(data):
    all, rest = chunks(data)
    out, kinds = [], []
    for i, c in enumerate(all):
        try:
            if i == 1: kinds = names(c)
            out.append("version %r" % c if i == 0 else "kinds %s" % " ".join(kinds) if i == 1 else record(c, kinds))
        except (struct.error, IndexError, ValueError): out.append("damaged %r" % c)
    if rest: out.append("rest %r" % rest)
    return ("\n".join(out) + "\n").encode()

if __name__ == "__main__":
    for f in sys.argv[1:]: sys.stdout.write(text(open(f, "rb").read()).decode())
