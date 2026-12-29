"""stack.py OUT [LINES]: prints the stack that `STACK=TEXT timeline OUT ..` has noted, the innermost function first, each with the exported function that it stands in or behind."""
import bisect, functools, re, subprocess, sys


@functools.cache
def functions(library):
    """The exported functions of a library by address"""
    out = []
    for line in subprocess.run(['nm', '-gnU', library], capture_output=True, text=True, errors='replace').stdout.splitlines():
        words = line.split()
        if len(words) == 3 and words[1] in 'Tt': out.append((int(words[0], 16), plain(words[2])))
    return out


def plain(symbol):
    """GHC's encoding of a name undone, without the package"""
    name = re.sub(r'^_?([a-z0-9A-Z]+?)(zm[0-9zi]+)?(zminplace)?_(?=[A-Z])', '', symbol)
    return re.sub(r'z(.)', lambda m: {'i': '.', 'u': '_', 'd': '$', 'h': '#', 'm': '-', 'q': "'", 'z': 'z'}.get(m[1], m[0]), name.removesuffix('_info'))


def main():
    last, times = None, 0
    for line in open(sys.argv[1], encoding='utf8', errors='replace'):
        if not line.startswith('\tstack\t'): continue
        what, at, library = [*line[7:].split(None, 2), '', ''][:3]
        all_ = functions(library.strip()) if library else []
        i = bisect.bisect(all_, (int(at, 16), '\xff')) - 1 if all_ else -1
        text = f'{what:5} {all_[i][1]} + {int(at, 16) - all_[i][0]}' if i >= 0 else f'{what:5} {at}'
        if text == last: times += 1; continue
        if times: print(f'      ({times} more of these)')
        print(text)
        last, times = text, 0


main()
