"""broken.py LINKER COUNT SEED OBJECT WORDS..: links with COUNT damaged copies of an object file. The linker may
refuse one or link it, but must not crash."""
import os, random, struct, subprocess, sys

linker, count, seed, path, words = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4], sys.argv[5:]
good = open(path, 'rb').read()
rng = random.Random(seed)
# Damage is most interesting where the file describes itself: the header, the relocations and the symbols.
spots, at = [(0, 32 + struct.unpack_from('<I', good, 20)[0])], 32
for _ in range(struct.unpack_from('<I', good, 16)[0]):
    kind, size = struct.unpack_from('<II', good, at)
    if kind == 0x19:
        for k in range(struct.unpack_from('<I', good, at + 64)[0]):
            start, n = struct.unpack_from('<II', good, at + 72 + 80 * k + 56)
            spots.append((start, start + 8 * n))
    if kind == 0x2:
        symbols, n, names, length = struct.unpack_from('<4I', good, at + 8)
        spots += [(symbols, symbols + 16 * n), (names, names + length)]
    at += size
spots = [s for s in spots if s[1] > s[0]]
results = {}
for i in range(count):
    bad = bytearray(good)
    for _ in range(rng.choice((1, 1, 2, 5))):
        start, end = rng.choice(spots)
        k = rng.randrange(start, end)
        if rng.random() < 0.5:
            bad[k] = rng.randrange(256)
        else:
            k = min(k // 4 * 4, len(bad) - 4)
            struct.pack_into('<I', bad, k, rng.choice((0, 1, 0xffffffff, 0x7fffffff, 0x80000000, rng.randrange(1 << 32), struct.unpack_from('<I', bad, k)[0] + rng.choice((-1, 1, 8)) & 0xffffffff)))
    if rng.random() < 0.1:
        del bad[rng.randrange(len(bad)):]
    open('broken.o', 'wb').write(bad)
    r = subprocess.run([linker, '-o', 'broken', 'broken.o'] + words, capture_output=True, text=True)
    if r.returncode not in (0, 1) or 'trap' in r.stderr:
        print(f'crash with damage {i} of seed {seed}: {r.stderr[:300]}')
        os.rename('broken.o', f'crash{i}.o')
        results['crashed'] = results.get('crashed', 0) + 1
    else:
        said = 'linked' if r.returncode == 0 else 'refused'
        results[said] = results.get(said, 0) + 1
print(', '.join(f'{n} {k}' for k, n in sorted(results.items())))
sys.exit('crashed' in results)
