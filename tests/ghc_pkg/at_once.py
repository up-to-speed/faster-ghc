"""Whether several of our ghc-pkg can change one database at the same time, and whether ours waits for another program that has locked it.
The original itself forgets units that others add while it waits, if it finds the cache older than one of the units: so it isn't among those.

    at_once.py OURS GHC_DIR WORK

OURS is a copy of GHC's wrapper script that starts our program.
"""
import fcntl, os, shutil, struct, subprocess, sys

ours, ghc, work = os.path.abspath(sys.argv[1]), sys.argv[2], os.path.abspath(sys.argv[3])
original = ghc + "/bin/ghc-pkg-9.8.4"
NUMBER = 24

def registration(name):
    """Starts to register a unit with this name."""
    with open("%s/%s.conf" % (work, name), "w") as f: f.write("name: %s\nversion: 1\nid: %s-1\nkey: %s-1\n" % (name, name, name))
    return subprocess.Popen([ours, "--package-db=" + work + "/db", "register", "--force", "%s/%s.conf" % (work, name)], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

def hold(file):
    """Locks a file as programs compiled by GHC do."""
    if sys.platform == "linux": fcntl.fcntl(file, fcntl.F_OFD_SETLK, struct.pack("hhqqi4x", fcntl.F_WRLCK, os.SEEK_SET, 0, 0, 0))
    else: fcntl.flock(file, fcntl.LOCK_EX)

def main():
    shutil.rmtree(work, ignore_errors=True)
    os.makedirs(work)
    subprocess.run([original, "init", work + "/db"], check=True)
    failed = 0
    running = [registration("u%d" % i) for i in range(NUMBER)]
    texts = [p.communicate()[0] for p in running]
    there = subprocess.run([original, "--package-db=" + work + "/db", "list", "--simple-output"], capture_output=True, text=True).stdout.split()
    lost = [i for i in range(NUMBER) if running[i].returncode != 0 or "u%d-1" % i not in there]
    if lost:
        failed += 1
        print("%d of %d units that were registered at once are not there: %s\n%s" % (len(lost), NUMBER, lost, texts[lost[0]]))
    with open(work + "/db/package.cache.lock", "r+") as file:
        hold(file)
        late = registration("u%d" % NUMBER)
        try:
            print("ours doesn't wait for one who has the database:", late.communicate(timeout=1)[0])
            failed += 1
        except subprocess.TimeoutExpired: pass
    text = late.communicate()[0]
    if late.returncode != 0:
        failed += 1
        print("ours fails after it waited: " + text)
    print("%d units registered at once, and one after it waited: %s" % (NUMBER, "%d FAILED" % failed if failed else "ok"))
    sys.exit(1 if failed else 0)

main()
