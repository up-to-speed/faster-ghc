"""Ends fhc's servers between two timings."""
import os, re, signal, subprocess


def end(cache):
    """Ends the servers whose programs lie in the folder `cache`, and nothing else."""
    if not cache: return
    place = os.path.realpath(cache) + os.sep
    # One question for all processes. `pkill -f` asks each of them for its arguments.
    for line in subprocess.run(['ps', '-axo', 'pid=,args='], capture_output=True, text=True).stdout.splitlines():
        pid, program = (line.split(None, 2) + ['', ''])[:2]
        if re.search(r'/(Server/Server|Splice/Splice)$', program) and os.path.realpath(program).startswith(place) and int(pid) > 1:
            try: os.kill(int(pid), signal.SIGTERM)
            except OSError: pass
