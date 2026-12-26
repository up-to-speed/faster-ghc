"""Measures a Ninja file with many statements: big.py PLACE STATEMENTS INPUTS NAME=PROGRAM..

Makes PLACE/NAME for each program with that many statements, each with that many inputs from the statements before it, and all files. Then it
times: the first run (with --skip-commands, so that only shake's own work counts), one that finds nothing to do, and one after a file
changed on which the last hundredth of the statements depends.
"""
import os, random, shutil, subprocess, sys, time

place, statements, inputs, *programs = sys.argv[1:]
statements, inputs = int(statements), int(inputs)

def make(top):
    shutil.rmtree(top, ignore_errors=True)
    os.makedirs(top)
    r = random.Random(1)
    with open(top + "/build.ninja", "w") as f:
        f.write("rule cat\n  command = cat $in > $out\n")
        for i in range(statements):
            names = ["d%d/o%d" % (k % 100, k) for k in (r.randrange(max(0, i - 5000), i) for _ in range(inputs))] if i > 100 else ["in"]
            if i == statements - statements // 100: names = ["late"]
            if i > statements - statements // 100: names.append("d%d/o%d" % ((statements - statements // 100) % 100, statements - statements // 100))
            f.write("build d%d/o%d: cat %s\n" % (i % 100, i, " ".join(names)))
    for d in range(100): os.makedirs(top + "/d%d" % d)
    for i in range(statements): open(top + "/d%d/o%d" % (i % 100, i), "w").close()
    for f in ("in", "late"): open(top + "/" + f, "w").close()

def run(program, top, *args):
    env = {"HOME": top, "PATH": "/usr/bin:/bin", "LANG": "en_US.UTF-8"}
    start = time.time()
    r = subprocess.run([program, *args], cwd=top, env=env, capture_output=True)
    took = time.time() - start
    if r.returncode: print(r.stderr.decode()[-500:])
    return took

for p in programs:
    name, program = p.split("=", 1)
    top = os.path.join(os.path.realpath(place), name)
    program = os.path.realpath(program)
    make(top)
    first = run(program, top, "--skip-commands", "-q")
    nothing = min(run(program, top, "-q") for _ in range(3))
    os.utime(top + "/late")
    late = run(program, top, "--skip-commands", "-q")
    print("%-10s first %.3f s, nothing to do %.3f s, a hundredth anew %.3f s; database %d kB" % (name, first, nothing, late, os.path.getsize(top + "/.shake/.shake.database") // 1000))
