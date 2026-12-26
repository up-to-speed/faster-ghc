"""Random Ninja files with random changes: does our shake do the same as the original?

    python3 -I tests/shake/random_graphs.py PLACE ORIGINAL OURS SEED COUNT [ROUNDS]

Makes COUNT projects below PLACE, each from its own seed (SEED, SEED+1, ..), and runs both programs in them ROUNDS times (8), with
changes in between. Compares output, exit status, all files, and the database without its times. Prints each difference and how
to see it again.
"""
import os
import random
import re
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import database

RULES = """rule cat
  command = cat $in > $out
rule cp
  command = cp $in $out
rule both
  command = cat $in > $one; echo two >> $two
rule keep
  command = cat $in | head -1 > $out.new; if cmp -s $out.new $out; then rm $out.new; else mv $out.new $out; fi
  description = KEEP $out
rule dep
  command = cat $in > $out; echo "$out: $uses" > $out.d
  depfile = $out.d
rule gcc
  command = cat $in > $out; echo "$out: $uses" > $out.d
  depfile = $out.d
  deps = gcc
rule msvc
  command = cat $in > $out; for u in $uses; do echo "Note: including file: $$u"; done
  deps = msvc
rule resp
  command = cat `cat $out.rsp` > $out
  rspfile = $out.rsp
  rspfile_content = $in
rule fail
  command = echo no >&2; exit 2
rule none
  command = cat $in > /dev/null
pool small
  depth = 1
pool big
  depth = 3
"""


def statements(r, sources):
    """The build statements of a project, as lists of lines. Each one may use the sources and what others before it make."""
    made, names, out = [], [], []
    for i in range(r.randint(3, 16)):
        there = sources + made + names
        some = lambda n: r.sample(there, min(len(there), r.randint(0, n)))
        kind = r.choice(["cat"] * 5 + ["cp", "both", "both", "keep", "keep", "dep", "gcc", "msvc", "resp", "phony", "phony", "fail" if r.random() < 0.3 else "cat", "none" if r.random() < 0.3 else "cat"])
        files = [r.choice(["o%d", "d/o%d", "d/e/o%d", "./o%d", "d/../o%d"]) % i]
        inputs = some(4)
        if kind == "cp":
            inputs = [r.choice(sources + made)]
        if kind == "both":
            files.append("t%d" % i)
        if kind == "phony":
            files = ["all%d" % i]
        if not inputs and kind != "phony":
            inputs = [r.choice(sources)]
        line = "build " + " ".join(files) + ": " + kind + "".join(" " + f for f in inputs)
        if r.random() < 0.3:
            line += " | " + " ".join(some(2))
        if r.random() < 0.3:
            line += " || " + " ".join(some(3))
        lines = [line]
        if kind == "both":
            lines += ["  one = " + files[0], "  two = " + files[1]]
        if kind in ("dep", "gcc", "msvc"):
            lines.append("  uses = " + " ".join(f for f in some(3) if f not in names))
        if kind != "phony" and r.random() < 0.15:
            lines.append("  pool = " + r.choice(["small", "big", "console"]))
        out.append(lines)
        (names if kind == "phony" else made).extend(files)
    if r.random() < 0.3 and made:
        out.append(["default " + " ".join(r.sample(made + names, min(len(made + names), r.randint(1, 3))))])
    return out, made, names


OPTIONS = [[], [], [], [], ["-V"], ["-q"], ["-k"], ["-k"], ["--lint"], ["--lint", "-k"], ["--digest"], ["--digest-and"], ["--digest-or"], ["--digest-and-input"], ["-B"],
           ["--rebuild=d/**"], ["--rebuild=*1"], ["--skip=o2"], ["--skip=d/**"], ["--rule-version=2"], ["--skip-commands"], ["--live=live"], ["-s"]]


def files_of(top):
    out = {}
    for at, dirs, files in os.walk(top):
        for f in files:
            path = os.path.join(at, f)
            name = os.path.relpath(path, top)
            if name.endswith(".lock"):
                continue
            with open(path, "rb") as h:
                data = h.read()
            out[name] = database.text(data) if name.endswith(".database") else data
    return out


def main():
    place, original, ours, seed, count, *more = sys.argv[1:]
    rounds = int(more[0]) if more else 8
    programs = [os.path.realpath(original), os.path.realpath(ours)]
    os.makedirs(place, exist_ok=True)
    env = {"HOME": os.path.realpath(place), "PATH": "/usr/bin:/bin", "LANG": "en_US.UTF-8"}
    runs = wrong = 0
    for s in range(int(seed), int(seed) + int(count)):
        r = random.Random(s)
        tops = [os.path.join(place, w) for w in ("original", "ours")]
        for t in tops:
            shutil.rmtree(t, ignore_errors=True)
            os.makedirs(t)
        sources = ["s%d" % i for i in range(r.randint(2, 6))]
        story, clock = [], 1_000_000_000

        def put(name, text):
            for t in tops:
                with open(os.path.join(t, name), "w") as f:
                    f.write(text)
                os.utime(os.path.join(t, name), (clock, clock))
            story.append(f"write {name}: {text!r}" if name != "build.ninja" else "write build.ninja:\n" + text)

        for f in sources:
            put(f, f + "\n")
        graph, made, names = statements(r, sources)
        ninja = lambda: put("build.ninja", RULES + "".join("\n".join(lines) + "\n" for lines in graph))
        ninja()
        for round in range(rounds):
            for _ in range(0 if round == 0 else r.choice([0, 1, 1, 1, 2, 3])):
                clock += 10
                what = r.random()
                if what < 0.45:
                    put(r.choice(sources), r.choice(["one\n", "two\n", "one\nmore\n", "x" * r.randint(1, 5) + "\n"]))
                elif what < 0.55:
                    f = r.choice(sources)
                    for t in tops:
                        if os.path.exists(os.path.join(t, f)):
                            os.utime(os.path.join(t, f), (clock, clock))
                    story.append(f"touch {f}")
                elif what < 0.8 and made:
                    f = os.path.normpath(r.choice(made))
                    if r.random() < 0.6:
                        for t in tops:
                            if os.path.exists(os.path.join(t, f)):
                                os.remove(os.path.join(t, f))
                        story.append(f"rm {f}")
                    elif all(os.path.exists(os.path.join(t, f)) for t in tops):
                        put(f, "mine\n")
                elif what < 0.85:
                    f = r.choice(sources)
                    for t in tops:
                        if os.path.exists(os.path.join(t, f)):
                            os.remove(os.path.join(t, f))
                    story.append(f"rm {f}")
                else:
                    i = r.randrange(len(graph))
                    if r.random() < 0.5 and len(graph) > 1 and not graph[i][0].startswith("build all"):
                        graph[i] = [graph[i][0] + r.choice(["", " " + r.choice(sources)])] + graph[i][1:]
                    else:
                        r.shuffle(graph)
                    ninja()
            words = ["-j1"] + r.choice(OPTIONS) + (r.sample(made + names + sources, r.randint(1, 3)) if r.random() < 0.4 else [])
            story.append("shake " + " ".join(words))
            said = []
            for t, p in zip(tops, programs):
                try:
                    x = subprocess.run([p, *words], cwd=t, env=env, stdin=subprocess.DEVNULL, capture_output=True, timeout=120)
                    text = x.stdout + b"\n-- stderr\n" + x.stderr + b"\n-- status %d\n" % x.returncode
                except subprocess.TimeoutExpired:
                    text = b"never ends"
                text = re.sub(rb"mod=0x[0-9A-F]+", b"mod=TIME", text)
                said.append({"what is said": text, **files_of(t)})
            runs += 1
            bad = [n for n in sorted(set(said[0]) | set(said[1])) if said[0].get(n) != said[1].get(n)]
            if bad:
                wrong += 1
                print(f"== seed {s}, round {round}: {', '.join(bad)}")
                print("\n".join(story[-6:]) if len(story) > 6 else "\n".join(story))
                for n in bad[:2]:
                    for w, side in zip(("original", "ours"), said):
                        v = side.get(n)
                        print(f"-- {w}: {n}\n" + (v.decode("utf-8", "replace") if isinstance(v, bytes) else str(v)))
                break
    print(f"{runs - wrong} of {runs} runs the same, in {count} projects")
    sys.exit(1 if wrong else 0)


main()
