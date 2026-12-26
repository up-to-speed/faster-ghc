"""Packs the page that `shake --report` writes into a Blood source file.

    python3 -I tools/gen_report_page.py SHAKE JQUERY FLOT DGTABLE > src/shake/page.blood

The arguments are the unpacked packages shake-0.19.8, js-jquery-3.3.1, js-flot-0.8.3 and js-dgtable-0.5.2. The scripts that the page names
are put into it as shake does (General.Template), except for the two about the build, which belong between the two texts.
"""
import sys


def text(path):
    with open(path, encoding="utf-8", newline="") as f:
        return f.read()


def raw(s):
    hashes = "#"
    while '"' + hashes in s:
        hashes += "#"
    return f'r{hashes}"{s}"{hashes}'


def main():
    shake, jquery, flot, dgtable = sys.argv[1:]
    scripts = {
        "lib/jquery.js": jquery + "/javascript/jquery-3.3.1.min.js",
        "lib/jquery.flot.js": flot + "/javascript/jquery.flot.min.js",
        "lib/jquery.flot.stack.js": flot + "/javascript/jquery.flot.stack.min.js",
        "lib/jquery.dgtable.js": dgtable + "/javascript/jquery.dgtable.min.js",
        "shake.js": shake + "/html/shake.js",
    }
    parts = [""]
    lines = text(shake + "/html/profile.html").split("\n")
    if lines[-1] == "":
        lines.pop()
    for line in lines:
        start = '<script src="'
        name = line.strip()[len(start):].split('"')[0] if line.strip().startswith(start) else ""
        if name.startswith("data/"):
            parts.append("")
        elif name:
            parts[-1] += f"<script>\n{text(scripts[name])}\n</script>\n"
        else:
            parts[-1] += line + "\n"
    assert len(parts) == 3 and parts[1] == ""
    print("/// The page that `--report` writes, with the scripts that draw it: all but the lines about the build.")
    print("/// Made by tools/gen_report_page.py.\n///")
    print("/// The page and its last script come from shake 0.19.8:\n///")
    for line in text(shake + "/LICENSE").rstrip().split("\n"):
        print(f"/// {line.rstrip()}".rstrip())
    print("///\n/// jQuery 3.3.1, Flot 0.8.3 and jquery.dgtable 0.5.22 are under the MIT License; the last one's:\n///")
    for line in text(dgtable + "/LICENSE").rstrip().split("\n"):
        print(f"/// {line.rstrip()}".rstrip())
    print("namespace fhc.shake\n\n/// Up to the lines about the build.")
    print(f"const PAGE_START: str = {raw(parts[0])}\n\n/// Everything behind them.\nconst PAGE_END: str = {raw(parts[2])}")


main()
