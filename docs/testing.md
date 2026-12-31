# Checking a change

**Each part of fhc is compared with the program whose place it takes, byte for byte where files come out.** What the originals say is recorded, so most tests run without them.

Put GHC 9.8.4 and cabal 3.14.1.0 on PATH, or into `tools/local.sh`, which git ignores and `tools/env.sh` reads. Say `. tools/env.sh` in bash or zsh, and run `blood check src`. Then test what you changed, or everything with `tests/all.sh`:

| Changed | Run |
|---|---|
| The driver: `src/drive`, `helper` | `src/drive/tests/run.sh`, which builds an example project in every way that fhc has; again with `FHC_COMPILER=own` and `FHC_COMPILER=ghc`, the latter also with GHC 9.6 and 9.10 on PATH; then `exact.sh`, `shared.sh` and `kept.sh` beside it |
| Which modules are compiled again | also `src/drive/tests/changes.py`: random edits of modules, headers and package descriptions, after each of which the files must be those of a build from nothing. With `--ghc`, GHC compiles instead of fhc, as in projects with another GHC than 9.8.4. `tests/packages/history.py run` does so with the last commits of projects from GitHub ([packages.md](packages.md#commit-after-commit)) |
| The exact compiler: `src/exact` | `tests/exact.sh`; [exact.md](exact.md#testing-whole-modules) says how to go on with whole packages, and [messages.md](messages.md) with warnings and errors |
| What the exact compiler reads of other modules, and when | `python3 -I tests/libraries/run.py`, again with `--option=-O`: 16,000 small modules about everything that GHC's own libraries export. The numbers in the names of an object tell whether fhc has read more, or earlier, than GHC |
| The parser: `src/lex`, `src/exact/parse` | `tests/parse/archives.py FOLDER`: both parsers read every source file of the packages that a folder has, as cabal downloads them, and must make the same tree. No package is built, so old ones that nothing can compile any more count as well; with `--words FHC` they must also refuse a file in the same words. For 9,003 archives with 190,603 files that takes two processes three and a half hours. `tests/parse/markers.py FOLDER..` does the same with line markers put at random places, which shows how each rule of the grammar puts places together |
| The optimizer and the code generator: `src/exact/simpl`, `src/exact/stgcmm` | `tests/packages/popular.py run --compare --optimized NAME..` builds packages with `fhc build -O1` and compares every file with GHC's. Most of what it finds is a type or a dictionary that fhc reads and GHC leaves alone, or the other way round: `tests/compile/optimised` has a small module for each |
| Words of errors and warnings: `src/exact/msg`, `src/parse` | `tests/errors/run.py` ([errors.md](errors.md)), then [messages.md](messages.md#tests): GHC's own test suite, and mistakes made in real modules; `tests/errors/packages.py` makes them in the packages of a Stackage snapshot |
| GHC's options: `src/exact/flags`, `src/ghc/{table,words,flags}.blood` | `tests/flags/run.py --page`: a module for each option, compiled by both, on the command line and in a pragma; it writes [flags.md](flags.md). `tests/packages/snapshot.py run --compare --with OPTION` compiles real packages with one. `tests/packages/mixed.py PROJECT` compiles each module of a project with a few options that chance picks and compares files and messages; `tests/errors/packages.py run --mixed` does so with the packages of a Stackage snapshot |
| Template Haskell: `src/exact/th`, `helper/Splice.hs` | `python3 -I tests/splices/run.py` compiles all modules with splices of GHC's test suite and our own ones |
| The fast compiler: `src/compile`, `src/tc`, `src/gen` and others | `FHC_COMPILER=own src/drive/tests/run.sh` |
| `src/cabal` | `tests/cabal/run.sh`; for the planner also `tests/packages/plans.py run`, which has cabal plan the packages of a Stackage snapshot, too |
| How the driver reads targets, or what it leaves to cabal | `tests/packages/kinds.py`: all kinds of components, targets and ways to link, compared with the real cabal; `tests/packages/options.py`: every option of `cabal build` ([packages.md](packages.md)) |
| How long builds take, on the packages that most people use | `tests/packages/popular.py run --compare --times` ([popular.md](popular.md)) |
| How builds of large projects go on | `tests/packages/projects.py run` with projects from GitHub ([packages.md](packages.md#projects-from-github)) |
| `bin/tools` | `tests/tools/run.sh` |
| `src/packages` | `tests/packages/run.sh PROJECT`, which builds the packages of a project with cabal and with fhc |
| `src/alex`, `src/cpp`, `src/ghc`, `src/ghc_pkg`, `src/happy`, `src/hsc2hs`, `src/link`, `src/shake` | `tests/NAME/run.sh` |
| What depends on the machine, on GHC's version or cabal's | `tests/platforms/run.sh` on each ([platforms.md](platforms.md)) |
| Anything that should be faster | `tests/speed/run.sh` before and after ([speed.md](speed.md#measure-before-and-after)) |

The tests start servers of fhc and end them again, but no other program: on a Mac `tests/all.sh` runs each test in a sandbox that allows signals only to its own processes.

`FHC_PROGRAM=FILE` has the driver's tests use another build than `out/fhc`. The first lines of each script say what else it can do.

**The hardest test is GHC itself.** `tools/build-ghc.sh` builds it with its own build system and our tools ([ghc.md](ghc.md#building-ghc-with-it)); the files must be those of a build with GHC's tools.
