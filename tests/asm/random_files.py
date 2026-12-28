"""random_files.py AS CC COUNT DIR [linux]: assembles COUNT files from forms.py with CC and with AS, and compares
the objects. Instructions CC refuses are left out. With `linux`, CC is a GCC whose assembler is GNU as."""
import os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

ours, cc, count, folder, system = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5:]
forms = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'forms.py')


def make(seed):
    text = subprocess.run([sys.executable, '-I', forms, str(seed), '60'] + system, capture_output=True, text=True, check=True).stdout
    lines = text.split('\n')
    path = os.path.join(folder, 'random%d' % seed)
    while True:
        with open(path + '.s', 'w') as f: f.write('\n'.join(lines))
        r = subprocess.run([cc, '-c', path + '.s', '-o', path + '.o'], capture_output=True, text=True)
        if r.returncode == 0: return path + '.s'
        bad = {int(n) for n in re.findall(r'\.s:(\d+):(?:\d+:)? [Ee]rror:', r.stderr)}
        if not bad: sys.exit(r.stderr)
        lines = [l for i, l in enumerate(lines, 1) if i not in bad]


with ThreadPoolExecutor(8) as pool: files = list(pool.map(make, range(1, count + 1)))
sys.exit(subprocess.run([ours] + ['--' + s for s in system] + ['--compare'] + files).returncode)
