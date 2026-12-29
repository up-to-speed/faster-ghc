#!/usr/bin/env python3
"""The servers that run splices for fhc's `ghc` command.

servers.py GHC FHC_GHC      compiles modules with splices one after the other, as make and Shake do, and looks at the server: all of them share one, those that print at the
                            same moment don't harm each other, another server takes the place of one that is gone, and without a server the real GHC does the work.
                            FHC_GHC is the real GHC. With FHC_CACHE=DIR the server's program, which takes some seconds to compile, is kept there.
servers.py --stop CACHE     ends all servers that commands with FHC_CACHE=CACHE have started"""
import concurrent.futures, glob, os, re, shutil, signal, socket, subprocess, sys, tempfile, time

# Where Rosetta translates them, GHC's programs say this now and then, in the middle of a line.
TICKER = re.compile(r'\S{1,200}: Ticker: poll failed: Interrupted system call: Interrupted system call(\s|$)')


def notes(cache, name):
    return glob.glob(cache + '/ghc/splices/*/' + name)


def stop(cache):
    for note in notes(cache, 'splicer'):
        s = socket.socket(socket.AF_UNIX)
        try:
            s.connect(open(note).read())
            s.sendall(bytes([1, 0, 0, 0, 4]))   # a message of one byte: stop when nothing is left to do
        except OSError: pass
        finally: s.close()


def running(pid):
    # A process that has ended and that nobody has asked about yet still answers to a signal.
    return subprocess.run(['ps', '-o', 'state=', '-p', str(pid)], capture_output=True, text=True).stdout.strip()[:1] not in ('', 'Z')


def main():
    if sys.argv[1:2] == ['--stop']: return stop(sys.argv[2])
    ours, real = (os.path.realpath(p) for p in sys.argv[1:])
    place = os.path.realpath(tempfile.mkdtemp())
    cache = os.environ.get('FHC_CACHE', place + '/cache')
    before = notes(cache, 'splicer.pid')
    env = {'HOME': place, 'PATH': '/usr/bin:/bin', 'FHC_CACHE': cache, 'FHC_GHC': real, 'FHC_GHC_WHY': '1'}
    names = ['A', 'B', 'C']
    os.mkdir(place + '/p')
    for i, name in enumerate(names):
        with open('%s/p/%s.hs' % (place, name), 'w') as f:
            f.write('{-# LANGUAGE TemplateHaskell #-}\nmodule %s where\nimport Language.Haskell.TH\nnumber :: Int\nnumber = $(litE (integerL %d))\n' % (name, i))
    loud = ['Loud%d' % i for i in range(12)]
    for name in loud:
        with open('%s/p/%s.hs' % (place, name), 'w') as f:
            f.write('{-# LANGUAGE TemplateHaskell #-}\nmodule %s where\nimport Language.Haskell.TH\nimport System.IO\n' % name)
            for i in range(10): f.write('x%d :: Int\nx%d = $(runIO (hPutStrLn stderr "%s") >> [| %d |])\n' % (i, i, '#' * 20, i))
    failed = []

    def check(what, good, said=''):
        print(('ok      ' if good else 'FAILED  ') + what + ('' if good else ': ' + said))
        if not good: failed.append(what)

    def compiled(name, **more):
        """What the command says, and which process the server is then."""
        r = subprocess.run([ours, '-c', '-fforce-recomp', name + '.hs'], cwd=place + '/p', env=dict(env, **more), capture_output=True, text=True)
        new = [n for n in notes(cache, 'splicer.pid') if n not in before]
        return (TICKER.sub('', r.stdout + r.stderr) + ('' if r.returncode == 0 else 'exit code %d' % r.returncode)).strip(), int(open(new[0]).read()) if len(new) == 1 else 0
    try:
        answers = [compiled(name, FHC_GHC_ONLY='1') for name in names]
        said, first = answers[0]
        check('a module with splices is compiled without the real GHC', not said and first and running(first), said or 'there is no server')
        check('the next ones use the same server', all(not s and pid == first for s, pid in answers), repr(answers))
        # On macOS a descriptor is closed for a moment when another file takes its place.
        with concurrent.futures.ThreadPoolExecutor(len(loud)) as pool: heard = [s for s, _ in pool.map(lambda name: compiled(name, FHC_GHC_ONLY='1'), loud)]
        check('modules that print at the same moment do not harm each other', all('exit code' not in s for s in heard) and ''.join(heard).count('#') == 2400,
              '%d of 12 compiled, %d of 2400 characters' % (sum('exit code' not in s for s in heard), ''.join(heard).count('#')))
        # 0 would be all processes of this group.
        if first: os.kill(first, signal.SIGKILL)
        said, second = compiled('A', FHC_GHC_ONLY='1')
        check('another server takes the place of one that is gone', not said and second and second != first and running(second), said or 'there is no other server')
        said, _ = compiled('B', FHC_SERVER='off')
        check('without a server the real GHC does it', said == 'ghc: the real GHC does this: splices without a server', said)
        stop(cache)
        for _ in range(100):
            if not second or not running(second): break
            time.sleep(0.05)
        check('a server ends when it is asked to', second and not running(second), 'it runs on')
    finally:
        stop(cache)
        shutil.rmtree(place, ignore_errors=True)
    sys.exit(1 if failed else 0)


if __name__ == '__main__': main()
