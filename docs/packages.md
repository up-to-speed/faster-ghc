# Packages from Hackage

**fhc has to build other people's code as GHC does.** `tests/packages/snapshot.py` tests that with the packages of a Stackage snapshot, about 3,000 in versions that fit each other and
GHC 9.8.4. The program writes the tables below: what it has found so far.

<!-- the platforms, written by tests/packages/snapshot.py report --write -->
<!-- end of the platforms -->

"Linux on x86-64" ran on a Mac with Apple silicon, whose Rosetta translates the programs.

## The packages of a Stackage snapshot

Each package is a project of its own. In this order:

1. fhc builds all its components from nothing, with test suites, benchmarks and `optimization: False`. What the package needs from the snapshot, fhc builds, too.
2. `ghc -O0 -c` compiles each module that fhc has compiled, and both files, `.hi` and `.o`, have to be the same in every byte.
3. The test suites run. One that fails, or that takes more than a minute, runs again as GHC builds it, and has to do the same there.
4. The real cabal plans the project, and has to choose the same versions and flags. `tests/packages/plans.py` asks that about all packages of the snapshot, without building them.

The packages that the most others need come first. A package that cabal and GHC can't build on this Mac either, say because a C library is missing, isn't held against fhc.

## The Mac in detail

<!-- written by tests/packages/snapshot.py report --write -->
fhc has tried 77 of the 3,184 packages in lts-23.28, those first that the most others need.

| Packages | |
|---|---|
| built with fhc | 77 |
| .. where GHC compiled nothing | 70 |
| .. which fhc left to cabal | 2 |
| .. with these components | 77 libraries, 2 sublibraries, 58 test suites, 11 benchmarks |
| built by cabal with GHC, but not by fhc | 0 |
| that nobody can build here | 0 |
| time for all components of one: half of them take less than | 0.2 s |
| 19 of 20 take less than | 5.3 s |

| Modules of these packages | |
|---|---|
| all, with tests and benchmarks | 799 |
| compiled by GHC | 9 |
| compared with `ghc -c` | 790 |
| both files the same, byte for byte | 788 |
| the same but for numbers in names that nobody sees | 2 |
| different | 0 |

| Test suites of these packages | |
|---|---|
| run | 55 |
| passed | 43 |
| failed or took too long, as they do when GHC builds them | 12 |
| did something else than when GHC builds them | 0 |

| Plans | |
|---|---|
| compared with cabal's | 75 |
| the same | 75 |

### Modules that GHC compiled

| Reason | Modules | Packages | For example |
|---|---|---|---|
| it is compiled with -fproc-alignment=64 | 4 | 1 | os-string-2.0.8 |
| it asks for -fplugin Test.Tasty.Inspection.Plugin | 3 | 2 | random-1.2.1.3 |
| it asks for -ddump-simpl | 1 | 1 | integer-conversion-0.1.1 |
| it asks for -ddump-splices | 1 | 1 | aeson-2.2.3.0 |

### What fhc left to cabal

| Reason | Packages |  | For example |
|---|---|---|---|
| has build-type Configure | 2 | 2 | network-3.2.8.0 |

### Modules that differ

| Package | Module | Interface | Object file |
|---|---|---|---|
| random-1.2.1.3 | Main | same | numbers |
| unordered-containers-0.2.20 | Util.Key | same | numbers |
<!-- end -->

## Kinds of packages, and ways to build them

`tests/packages/kinds.py` has a project with each kind of component that cabal knows, and builds it in each way that cabal has an option for. The exit codes, the errors, the list of
components and all files that people use have to be those of the real cabal and GHC, whether fhc builds the project itself or leaves it to cabal.

<!-- written by tests/packages/kinds.py --table --write -->
| Case | Commands | The same as cabal and GHC | Who did it |
|---|---|---|---|
| components | 7 | yes | by cabal: cshapes is a foreign library; listed is a test suite of type detailed |
| test suites | 6 | yes | by cabal: listed is a test suite of type detailed |
| benchmarks | 3 | yes | fhc |
| run | 9 | yes | fhc |
| other languages | 3 | yes | fhc |
| build type Configure | 4 | yes | by cabal: configured has build-type Configure; fhc doesn't know the option `--configure-option=--with-word=other` |
| build type Make | 1 | yes | by cabal: made has build-type Make |
| build type Custom | 2 | yes | by cabal: custom has build-type Custom |
| bundled libraries | 2 | yes | by cabal: bundled has build-type Custom |
| pkg-config | 4 | yes | fhc |
| Backpack | 2 | yes | by cabal: a package has signatures (Backpack) |
| modules under other names | 4 | yes | fhc |
| tools of the project | 3 | yes | fhc |
| several packages | 5 | yes | by cabal: configured has build-type Configure |
| coverage | 2 | yes | by cabal: fhc doesn't know the option `--enable-coverage` |
| source archives | 3 | yes | by cabal: fhc has no `sdist` command |
| installed programs | 2 | yes | by cabal: fhc has no `install` command |
| documentation | 1 | yes | by cabal: fhc has no `haddock` command |
| `--enable-shared` | 4 | yes | by cabal: cshapes is a foreign library |
| `--enable-static` | 4 | yes | by cabal: fhc doesn't know the option `--enable-static` |
| `--enable-executable-dynamic` | 4 | yes | by cabal: cshapes is a foreign library |
| `--enable-executable-static` | 4 | yes | by cabal: fhc doesn't know the option `--enable-executable-static` |
| `--enable-relocatable` | 4 | yes | by cabal: fhc doesn't know the option `--enable-relocatable` |
| `--enable-profiling` | 4 | yes | by cabal: fhc doesn't know the option `--enable-profiling` |
| `--enable-library-profiling` | 4 | yes | by cabal: fhc doesn't know the option `--enable-library-profiling` |
| `--disable-library-vanilla` | 4 | no, on purpose: fhc builds the programs. cabal doesn't: GHC looks for the static libraries that this option leaves out | by cabal: cshapes is a foreign library |
| `--enable-library-for-ghci` | 4 | yes | by cabal: fhc doesn't know the option `--enable-library-for-ghci` |
| `--enable-split-sections` | 4 | yes | by cabal: fhc doesn't know the option `--enable-split-sections` |
| `--enable-split-objs` | 4 | yes | by cabal: fhc doesn't know the option `--enable-split-objs` |
| `--enable-debug-info` | 4 | yes | by cabal: fhc doesn't know the option `--enable-debug-info` |
| `--disable-executable-stripping` | 4 | yes | by cabal: fhc doesn't know the option `--disable-executable-stripping` |
| `--disable-optimization` | 4 | yes | by cabal: cshapes is a foreign library |
| `-O2` | 4 | yes | by cabal: cshapes is a foreign library |
| `--ghc-options=-prof` | 4 | yes | by cabal: the project asks for -prof |
| `--ghc-options=-debug` | 4 | yes | by cabal: cshapes is a foreign library |
| `--ghc-options=-dynamic` | 4 | no, on purpose: fhc builds the programs. cabal doesn't: it looks for object files under a name that GHC doesn't give them with this option | by cabal: cshapes is a foreign library |
| `--ghc-options=-fPIC` | 4 | yes | by cabal: cshapes is a foreign library |
| `--disable-shared` | 4 | yes | by cabal: fhc doesn't know the option `--disable-shared` |
| `--enable-profiling --enable-shared` | 4 | yes | by cabal: fhc doesn't know the option `--enable-profiling` |
| `--profiling-detail=all-functions` | 4 | yes | by cabal: fhc doesn't know the option `--profiling-detail=all-functions` |
| targets of build | 42 | yes | by cabal: cshapes is a foreign library; listed is a test suite of type detailed |
| wrong targets | 12 | yes | fhc |
| targets of other commands | 45 | yes | by cabal: cshapes is a foreign library; listed is a test suite of type detailed |
<!-- end of kinds -->

## Try it yourself

    export FHC_SNAPSHOT_PLACE=/tmp/fhc-snapshot
    tests/packages/snapshot.py fetch                                # the packages and the index of Hackage: 1.5 GB
    tests/packages/snapshot.py run --compare --tests --plan         # works for a minute, and goes on there the next time
    tests/packages/snapshot.py run --compare --tests aeson          # one package
    tests/packages/plans.py run --minutes 60                        # has fhc and cabal plan packages
    tests/packages/snapshot.py report

**Each package has a sandbox**, because it is other people's programs: they reach no other computer, write only to their own folder, don't see your home folder, and can end only processes in the same
sandbox. They have 8 GB of memory, and one minute for a test suite. They can reach servers on this Mac, so `run --tests` refuses to start while a database listens at its usual port: tests of
its clients delete what they find. The sandbox is macOS's; elsewhere there is none.

Several `run` can work side by side. The results are a file for each package, so a run that was stopped goes on where it was. `run --again failed` tries those that failed once more, and `run --keep NAME`
leaves a package's folder with all logs.
