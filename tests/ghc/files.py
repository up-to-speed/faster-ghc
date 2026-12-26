"""For tests/steps.py: objects, libraries and programs are compared byte for byte, too."""


class Machine:
    """The names of files with machine code: those with these endings, and programs, which have none"""

    def __contains__(self, name):
        return name.endswith((".o", ".obj", ".dyn_o", ".p_o", ".dylib", ".a", ".out")) or "." not in name


NAMES = Machine()


def text(data):
    # steps.py says only `program` of a file that begins like one.
    return b"code: " + data
