"""Where the tests of cabal find programs, and the homes they use instead of the user's.

The environment can name other programs: CABAL (the original), OURS (the program to test), MOCK (the stand-in for GHC's
tools) and GHC. Everything the tests write goes to one folder, WORK, wherever this tree is: the original's answers depend on
its name, because cabal puts hashes of paths into names, sorts by paths and breaks lines at 80 columns. So only one tree can
run these tests at a time, and the others wait. CABAL_TEST_WORK names another folder, for tests without recorded answers.
As a program this removes WORK, unless another test needs it.
"""
import fcntl, hashlib, os, re, shutil, subprocess, sys, time

sys.dont_write_bytecode = True
# Without links in the path: the answers were recorded that way.
HERE = os.path.dirname(os.path.realpath(__file__))
TREE = os.path.dirname(os.path.dirname(HERE))
CABAL = os.environ.get("CABAL") or shutil.which("cabal")
GHC = os.environ.get("GHC") or shutil.which("ghc")
OURS = os.environ.get("OURS", TREE + "/out/cabal")
MOCK = os.environ.get("MOCK", TREE + "/out/mock")
WORK = os.path.realpath(os.environ.get("CABAL_TEST_WORK", "/tmp/fhc-cabal-suite"))

# Copies that take no room, where the file system can do that
COPY = ["/bin/cp", "-cp"] if sys.platform == "darwin" else ["/bin/cp", "-p", "--reflink=auto"]

def mark():
    """Stands for the files of these tests."""
    total = hashlib.sha256()
    for d, dirs, files in os.walk(HERE):
        dirs[:] = sorted(x for x in dirs if x != "__pycache__")
        for f in sorted(files):
            with open(os.path.join(d, f), "rb") as data: total.update(f.encode() + hashlib.sha256(data.read()).digest())
    return total.hexdigest()[:12]

# The folder with the answers of the original. The recorded ones are those of a Mac with Apple silicon. For another machine, STEPS_ANSWERS names a folder that keeps those of the cabal there:
# each test asks it when there is nothing yet for these tests.
ANSWERS = os.path.join(os.environ["STEPS_ANSWERS"], "cabal-" + mark()) if os.environ.get("STEPS_ANSWERS") else HERE

def without_ticker(text):
    """The same without what GHC's programs say now and then, in the middle of a line, where Rosetta translates them."""
    return re.sub(r"\S{1,200}: Ticker: poll failed: Interrupted system call: Interrupted system call\s", "", text) if "Ticker: poll failed" in text else text

def alone(lock):
    """Whether no other test has the lock. If so, nobody else gets it from now on."""
    try: fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError: return False
    return True

def enter():
    """Waits until no other tree works in WORK, and empties it if another one did. Gives the open file that keeps others out."""
    lock = open(WORK + ".lock", "a+")
    while True:
        # Tests of one tree can run at the same time.
        fcntl.flock(lock, fcntl.LOCK_SH)
        lock.seek(0)
        if lock.read() == TREE and os.path.isdir(WORK): return lock
        if alone(lock):
            shutil.rmtree(WORK, ignore_errors=True)
            os.mkdir(WORK, 0o700)
            lock.seek(0)
            lock.truncate()
            lock.write(TREE)
            lock.flush()
        else:
            fcntl.flock(lock, fcntl.LOCK_UN)
            time.sleep(0.2)

entered = enter()

# nix wraps the original in a script that changes PATH.
inner = os.path.join(os.path.dirname(os.path.realpath(CABAL)), ".cabal-wrapped")
if os.path.exists(inner): CABAL = inner

USERS = os.path.expanduser("~/.cache/cabal/packages/hackage.haskell.org")
INDEX = ".cache/cabal/packages/hackage.haskell.org"
# The answers were recorded with an index of this size. Only ever something is added to it.
INDEX_SIZE = 1047488000

def hackage():
    """The folder with packages from Hackage that some tests use, each unpacked as NAME-VERSION/NAME-VERSION. These tests are left out without it."""
    folder = os.environ.get("HACKAGE") or os.environ.get("W", "") + "/hackage"
    if os.path.isdir(folder): return folder
    print("%s: left out, because HACKAGE names no folder with packages" % os.path.basename(sys.argv[0]))
    sys.exit(0)

def clone(a, b):
    os.makedirs(os.path.dirname(b), exist_ok=True)
    subprocess.run([*COPY, a, b], check=True)

def make_home(home, url="http://hackage.haskell.org/", archives=()):
    """A home directory with cabal's own default configuration and a copy of the package index, which takes no room on the
    disk. The copy comes from the user's cache, which is only read. ARCHIVES (NAME-VERSION) come from there or from Hackage."""
    shutil.rmtree(home, ignore_errors=True)
    os.makedirs(home)
    subprocess.run([CABAL, "user-config", "init"], env={"HOME": home, "PATH": "/usr/bin:/bin"}, stdout=subprocess.DEVNULL, check=True)
    config = home + "/.config/cabal/config"
    text = open(config).read()
    assert "  url: http://hackage.haskell.org/" in text
    open(config, "w").write(text.replace("  url: http://hackage.haskell.org/", "  url: " + url))
    for f in ("01-index.tar", "01-index.cache", "01-index.tar.gz", "01-index.tar.idx", "01-index.timestamp", "mirrors.json", "root.json", "snapshot.json", "timestamp.json"):
        if f != "01-index.tar.gz" or os.path.exists(os.path.join(USERS, f)): clone(os.path.join(USERS, f), os.path.join(home, INDEX, f))
    tar = os.path.join(home, INDEX, "01-index.tar")
    if os.path.getsize(tar) != INDEX_SIZE:
        with open(tar, "r+b") as f:
            f.truncate(INDEX_SIZE - 1024)
            f.seek(0, 2)
            f.write(bytes(1024))
        # Our program makes these anew.
        for f in ("01-index.cache", "01-index.tar.idx"): os.remove(os.path.join(home, INDEX, f))
    for a in archives: archive(home, a)
    return home

def archive(home, name):
    """Puts a package's archive into a home's cache."""
    n, v = name.rsplit("-", 1)
    to = os.path.join(home, INDEX, n, v, name + ".tar.gz")
    if os.path.exists(to): return
    users = os.path.join(USERS, n, v, name + ".tar.gz")
    if os.path.exists(users): return clone(users, to)
    os.makedirs(os.path.dirname(to), exist_ok=True)
    subprocess.run(["curl", "-sSfL", "-o", to, "https://hackage.haskell.org/package/%s/%s.tar.gz" % (name, name)], check=True)

def home():
    """The home that most tests use. It has no archives, so a program that wants to build a package from Hackage fails."""
    h = WORK + "/home"
    with open(WORK + "/home.lock", "w") as lock:
        # run.sh starts several tests at once. The first one makes the home.
        fcntl.flock(lock, fcntl.LOCK_EX)
        if not os.path.exists(h + "/done"):
            make_home(h)
            open(h + "/done", "w").close()
    return h

def environment(home, tools=()):
    """What the programs may know: nothing of the user's."""
    return {"HOME": home, "PATH": ":".join([*tools, "/usr/bin", "/bin"]), **({} if sys.platform == "darwin" else {"LANG": "C.UTF-8"})}

def digest(data): return hashlib.sha256(data if isinstance(data, bytes) else data.encode()).hexdigest()[:16]

if __name__ == "__main__" and alone(entered): shutil.rmtree(WORK)
