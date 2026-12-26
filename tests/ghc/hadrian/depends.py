"""Runs the `ghc -M` commands of a recorded Hadrian build again with our ghc and compares the rules with those that the original wrote.

usage: depends.py TREE RECORD OURS [PART..]      only the packages whose paths contain one of the PARTs

TREE is the GHC tree in which `record.sh` left the original's `.dependencies.mk`, RECORD the recording (`.jsonl`, or packed `.gz`).
"""
import difflib, gzip, json, os, pathlib, subprocess, sys, tempfile, time

tree, record, ours = pathlib.Path(sys.argv[1]).resolve(), sys.argv[2], os.path.abspath(sys.argv[3])
parts = sys.argv[4:]
ghc = pathlib.Path(os.environ["GHC"]).resolve().parent.parent / "lib/ghc-9.8.4/lib"
opened = gzip.open(record, "rt") if record.endswith(".gz") else open(record)
last = {}
for line in opened:
    call = json.loads(line)
    if call["kind"] == "deps" and "-M" in call["args"] and call["role"].startswith("ghc"):
        last[call["args"][call["args"].index("-dep-makefile") + 1]] = call
same, took = 0, 0.0


def own_part(text):
    """Without the lines that Hadrian itself adds at the end, for containers."""
    end = b"# DO NOT DELETE: End of Haskell dependencies\n"
    return text[: text.index(end) + len(end)]


place = pathlib.Path(tempfile.mkdtemp(prefix="depends."))
env = {"HOME": str(place), "PATH": "/usr/bin:/bin", "FHC_GHC": os.environ["GHC"], "FHC_GHC_ONLY": "1", "FHC_GHC_WHY": "1", "FHC_CACHE": os.environ.get("FHC_CACHE", str(place / "cache"))}
for name, call in last.items():
    if parts and not any(p in name for p in parts):
        continue
    expected = tree / name
    if not expected.is_file():
        print("not there:", name)
        continue
    out = place / "rules.mk"
    out.unlink(missing_ok=True)
    library = ghc if call["role"] == "ghc0" else tree / "_build/stage0/lib"
    words = ["-B%s" % library] + [str(out) if w == name else w for w in call["args"]]
    start = time.monotonic()
    done = subprocess.run([ours] + words, cwd=tree, env=env, capture_output=True, text=True)
    took += time.monotonic() - start
    if done.returncode == 0 and out.is_file() and out.read_bytes() == own_part(expected.read_bytes()):
        same += 1
        continue
    print("DIFFERENT:", name, "code", done.returncode, (done.stdout + done.stderr)[:600].strip())
    if out.is_file():
        lines = list(difflib.unified_diff(expected.read_text().splitlines(), out.read_text().splitlines(), "original", "ours", lineterm="", n=0))
        print("\n".join(line[:240] for line in lines[: int(os.environ.get("SHOWN", "12"))]))
        print(len(lines), "lines differ")
print("%d of %d the same, %.1f s" % (same, len([n for n in last if not parts or any(p in n for p in parts)]), took))
for path in sorted(place.rglob("*"), reverse=True):
    path.rmdir() if path.is_dir() else path.unlink()
place.rmdir()
