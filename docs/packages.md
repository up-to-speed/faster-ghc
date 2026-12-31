# Packages from Hackage

**fhc has to build other people's code as GHC does.** `tests/packages/snapshot.py` tests that with the packages of a Stackage snapshot, about 3,000 in versions that fit each other and
GHC 9.8.4. The program writes the tables below: what it has found so far.

<!-- the platforms, written by tests/packages/snapshot.py report --write -->
| | macOS on arm64 |
|---|---|
| packages tried | 3,184 |
| built with fhc | 3,135 |
| that only cabal with GHC builds | 0 |
| modules compared with `ghc -c` | 44,860 |
| both files the same, byte for byte | 44,860 |
| the same but for numbers in names that nobody sees | 0 |
| different | 0 |
| plans compared with cabal's | 611 |
| other plans than cabal's | 0 |
<!-- end of the platforms -->

## The packages of a Stackage snapshot

Each package is a project of its own. In this order:

1. fhc builds all its components from nothing, with test suites, benchmarks and `optimization: False`. What the package needs from the snapshot, fhc builds, too.
2. GHC compiles every module that fhc has compiled. It does so as `ghc -O0 -c` does, and both files, `.hi` and `.o`, have to be the same in every byte. To save time GHC starts
   only once for a component and compiles every module in a copy of itself (`tests/packages/forks.hs`). Where modules import each other in a circle, it gets the interfaces that
   `ghc --make` would have used: that of the `hs-boot` file for every module that wasn't compiled yet, whichever it asks for. For packages that are also among the most popular
   ones, that is the comparison in [popular.md](popular.md).
3. The test suites run. One that fails, or that takes more than a minute, runs again as GHC builds it, and has to do the same there. If it only takes too long and all modules are the
   same, it doesn't run again.
4. The real cabal plans the project, and has to choose the same versions and flags. `tests/packages/plans.py` asks that about all packages of the snapshot, without building them.

The packages that the most others need come first. A package that cabal and GHC can't build on this Mac either, say because a C library is missing, isn't held against fhc.

## The Mac in detail

<!-- written by tests/packages/snapshot.py report --write -->
fhc has tried all 3,184 packages in lts-23.28. For 116 of them it takes the description of a package as it was first published, because on Hackage somebody has changed its version bounds since Stackage built these versions together.

| Packages | |
|---|---|
| built with fhc | 3,135 |
| .. where GHC compiled nothing | 3,021 |
| .. which fhc left to cabal | 76 |
| .. with these components | 3,074 libraries, 44 sublibraries, 439 programs, 2,108 test suites, 368 benchmarks |
| built by cabal with GHC, but not by fhc | 0 |
| that nobody can build here | 49 |
| time for all components of one: half of them take less than | 0.1 s |
| 19 of 20 take less than | 1.5 s |

| Modules of these packages | |
|---|---|
| all, with tests and benchmarks | 45,056 |
| compiled by GHC | 173 |
| compared with `ghc -c` | 44,860, from 3,115 packages |
| .. that `ghc -c` refuses, though `ghc --make` compiles them, so there is nothing to compare | 2 |
| .. for which GHC itself writes other files each time, because a splice asks for the time or for random numbers | 20 |
| both files the same, byte for byte | 44,860 |
| the same but for numbers in names that nobody sees | 0 |
| different | 0 |

| Plans | |
|---|---|
| compared with cabal's | 611 |
| the same | 611 |

### Modules that GHC compiled

| Reason | Modules | Packages | For example |
|---|---|---|---|
| it asks for -fplugin GHC.TypeLits.KnownNat.Solver | 46 | 7 | clash-prelude-1.8.2 |
| it asks for -fplugin GHC.TypeLits.Normalise | 18 | 6 | clash-prelude-1.8.2 |
| type checker: a splice that uses addCorePlugin | 16 | 4 | generic-optics-2.2.1.0 |
| it asks for -fplugin Test.Inspection.Plugin | 12 | 6 | generic-lens-2.2.2.0 |
| it is compiled with -fplugin Polysemy.Plugin | 12 | 1 | polysemy-plugin-0.4.5.3 |
| it asks for -fplugin Test.Tasty.AutoCollect.ConvertTest | 11 | 2 | persistent-mtl-0.5.1 |
| it asks for -fplugin GHC.TypeLits.Extra.Solver | 9 | 1 | clash-prelude-1.8.2 |
| it asks for -ddump-simpl | 7 | 3 | clash-prelude-1.8.2 |
| it asks for -fplugin Test.Tasty.Inspection.Plugin | 6 | 4 | infinite-list-0.1.2 |
| it is compiled with -fplugin Rattus.Plugin | 6 | 1 | Rattus-0.5.1.1 |
| options: -fplugin Rattus.Plugin (:0:0) | 6 | 1 | Rattus-0.5.1.1 |
| it asks for -fplugin GHC.TypeLits.Presburger | 4 | 2 | ghc-typelits-presburger-0.7.4.2 |
| it asks for -fplugin Plugin.TypeCheck.Nat.Simple | 4 | 2 | ranged-list-0.1.2.1 |
| it asks for -fplugin Data.Type.Natural.Presburger.MinMaxSolver | 3 | 2 | sized-1.1.0.2 |
| it is compiled with -fplugin Debug.Breakpoint | 3 | 1 | breakpoint-0.1.5.0 |
| type checker: a splice that asks for more than fhc knows: reifyModule: no interface | 2 | 1 | clash-prelude-1.8.2 |
| fast-builder-0.1.5.0-inplace-aeson is compiled with -g | 1 | 1 | fast-builder-0.1.5.0 |
| it asks for -ddump-rule-rewrites | 1 | 1 | concise-0.1.0.1 |
| it asks for -fhpc | 1 | 1 | inspection-testing-0.5.0.3 |
| it asks for -fplugin Effectful.Plugin | 1 | 1 | effectful-plugin-1.1.0.4 |
| it asks for -fplugin RecordDotPreprocessor | 1 | 1 | record-dot-preprocessor-0.2.17 |
| it is compiled with -fhpc | 1 | 1 | xml-picklers-0.3.6 |
| it is compiled with -finfo-table-map | 1 | 1 | wherefrom-compat-0.1.1.1 |
| options: -ddump-simpl (:0:0) | 1 | 1 | Agda-2.7.0.1 |
| type checker: a splice that uses addCorePlugin (test/FusionSpec.hs:44:21) | 1 | 1 | polysemy-1.9.2.0 |

### What fhc left to cabal

| Reason | Packages | For example |
|---|---|---|
| has build-type Custom | 58 | Agda-2.7.0.1 |
| has build-type Configure | 8 | X11-1.10.3 |
| GI/Cairo/Render/Matrix.chs needs a preprocessor fhc doesn't run | 1 | gi-cairo-render-0.1.2 |
| Sound/File/Sndfile/Interface.chs needs a preprocessor fhc doesn't run | 1 | hsndfile-0.8.0 |
| lib/Control/Distributed/MPI.chs needs a preprocessor fhc doesn't run | 1 | mpi-hs-0.7.3.1 |
| src/Bindings/NFC.chs needs a preprocessor fhc doesn't run | 1 | nfc-0.1.1 |
| src/Codec/Compression/BZip/Common.chs needs a preprocessor fhc doesn't run | 1 | bz2-1.0.1.2 |
| src/Codec/Compression/Heatshrink/Internal.chs needs a preprocessor fhc doesn't run | 1 | heatshrink-0.1.0.0 |
| src/Exomizer/Extern/Args.chs needs a preprocessor fhc doesn't run | 1 | exomizer-1.0.0 |
| src/Kafka/Internal/RdKafka.chs needs a preprocessor fhc doesn't run | 1 | hw-kafka-client-5.3.0 |
| src/NanoVG/Internal.chs needs a preprocessor fhc doesn't run | 1 | nanovg-0.8.1.0 |
| the project asks for -fhpc | 1 | xml-picklers-0.3.6 |

### What nobody can build here

| Reason | Packages | For example |
|---|---|---|
| a library for `pkg-config` is missing | 14 | alsa-pcm-0.6.1.1 |
| its C code doesn't compile on a Mac | 10 | discount-0.1.1 |
| no plan fits this Mac | 6 | Win32-notify-0.3.0.3 |
| a C library is missing | 5 | alsa-core-0.5.0.1 |
| its C libraries want another version of each other | 3 | gi-gdk4-4.0.10 |
| its Haskell code doesn't compile | 3 | OrderedBits-0.0.2.0 |
| a C header is missing | 2 | btrfs-0.2.1.0 |
| a program is missing, such as `mysql_config` | 2 | cuda-0.11.0.1 |
| it isn't for macOS | 2 | lzma-clib-5.2.2 |
| its `configure` step fails | 2 | gi-gtksource-3.0.30 |
<!-- end -->

## Projects from GitHub

`tests/packages/projects.py` works on well-known projects as their authors do. In a clone of each, fhc plans the project (and so does the real cabal), builds all its packages with their test suites
and everything from Hackage below them, and builds it again. Then the module that most others import gets one more function, and fhc builds a third time. The times are from the four slow cores of an M4 Max, on which other tests ran, too.

<!-- written by tests/packages/projects.py report --write -->
| Project | Packages | Units in the plan | The plan is cabal's | Modules | .. by GHC | First build | Next build | A function more in | .. compiles | .. takes |
|---|---|---|---|---|---|---|---|---|---|---|
| [aeson](https://github.com/haskell/aeson/tree/f8e9b7a11a00) | 6 | 110 | yes | 130 | 0 | 69.5 s | 0.1 s | `Data.Aeson` | 1 module | 1.0 s |
| [dhall-haskell](https://github.com/dhall-lang/dhall-haskell/tree/b56f28c0517c) | 10 | 338 | yes | 201 | 0 | 235.2 s | 0.1 s | `Dhall.Core` | 1 module | 2.0 s |
| [hledger](https://github.com/simonmichael/hledger/tree/2d86ae6e4462) | 4 | 319 | yes | 178 | 0 | 340.6 s | 1.6 s | `Hledger` | 1 module | 1.1 s |
| [persistent](https://github.com/yesodweb/persistent/tree/25c180968b07) | 8 | 250 | yes | 180 | 0 | 376.4 s | 0.2 s | `Init` | 1 module | 3.0 s |
| [servant](https://github.com/haskell-servant/servant/tree/a91a19d7028e) | 41 | 347 | yes | 291 | 0 | 980.7 s | 0.2 s | `Servant.API` | 2 modules | 40.6 s |
| [shellcheck](https://github.com/koalaman/shellcheck/tree/d41442190ed3) | 1 | 80 | yes | 30 | 0 | 125.6 s | 0.2 s | `ShellCheck.Interface` | 1 module | 1.9 s |
| [wai](https://github.com/yesodweb/wai/tree/f454905d22bb) | 12 | 205 | yes | 470 | 0 | 251.7 s | 0.1 s | `Network.Wai` | 1 module | 2.8 s |
| [yesod](https://github.com/yesodweb/yesod/tree/3842c9cc6eb9) | 14 | 290 | yes | 277 | 0 | 212.5 s | 0.1 s | `Yesod.Core` | 2 modules | 0.8 s |
<!-- end of the projects -->

### Commit after commit

**Whoever pulls every change of Cubix gets the same files as from a build from nothing, in a third of the time.** `tests/packages/history.py` takes the last commits of a project that change
something to build, and builds each on top of the last build. Right after each build another one must find nothing to do. Then it builds the same commit from nothing in the same place: exit code,
messages, plan, interfaces and object files must be the same, and what fhc refuses GHC must refuse for the same mistakes. The times are from the slow cores, too.

<!-- written by tests/packages/history.py report --write -->
| Project | Commits | .. that nobody can build | Modules | .. compiled for a commit | Time for a commit | .. for 95 % of them at most | From nothing | Files compared | .. that differ |
|---|---|---|---|---|---|---|---|---|---|
| [cubix](https://github.com/cubix-framework/cubix) | 40 | 17 | 252 | 5 | 1.0 s | 6.2 s | 3.0 s | 8,178 | 0 |
<!-- end of the histories -->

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

## Options of cabal

`tests/packages/options.py` tries every option that `cabal build --help` lists, with values that show what it does: once with the original cabal and once with fhc. Both have to end in the same
way, say the same and leave the same files, and so has the program that they build: it prints what options can change.

<!-- written by tests/packages/options.py --table --write -->
**fhc builds with 137 of the 178 options that `cabal build --help` lists**, and leaves the command to cabal if one of the others is given. The result is the same but for 4 of the samples, which are named below.

| Left to cabal | Why |
|---|---|
| `-h`, `--help`, `--ghcjs`, `--uhc`, `--haskell-suite`, `--with-hc-pkg`, `-p`, `--enable-library-profiling`, `--enable-static`, `--enable-executable-static`, `--enable-profiling`, `--enable-profiling-shared`, `--enable-executable-profiling`, `--profiling-detail`, `--enable-build-info`, `--enable-split-objs`, `--package-db`, `--ipid`, `--cid`, `--instantiate-with`, `--enable-coverage`, `--enable-library-coverage`, `--enable-relocatable`, `--coverage-for`, `--with-PROG`, `--PROG-options`, `--cabal-lib-version`, `--enable-documentation`, `--doc-index-file`, `--dry-run`, `--only-download`, `--build-summary`, `--build-log`, `--remote-build-reporting`, `--report-planning-failure`, `--enable-per-component`, `--disable-per-component`, `--run-tests`, `--haddock-for-hackage`, `--test-fail-when-no-test-suites`, `--only-configure` | an option that fhc lacks |

- `--gcc-options=-DSIZE=(`: another message.
- `--ld-options=-Wl,-nonsense`: another message.

Different on purpose:

- `--disable-library-vanilla`: cabal then links programs with a static library that it has not made; fhc makes none in any case.
- `--ghc-options=-nonsense`: cabal notices while it configures that GHC has no such option, as its last line says; fhc notices when it compiles.
<!-- end of options -->

## Try it yourself

    export FHC_SNAPSHOT_PLACE=/tmp/fhc-snapshot
    tests/packages/snapshot.py fetch                                # the packages and the index of Hackage: 1.5 GB
    tests/packages/snapshot.py run --compare --tests --plan         # works for a minute, and goes on there the next time
    tests/packages/snapshot.py run --compare --tests aeson          # one package
    tests/packages/snapshot.py run --compare --most 40              # at most 40 modules of each package
    tests/packages/plans.py run --minutes 60                        # has fhc and cabal plan packages
    tests/packages/snapshot.py report

    tests/packages/projects.py fetch shellcheck                     # one of the projects from GitHub, and the packages it needs
    tests/packages/projects.py run shellcheck
    tests/packages/history.py fetch shellcheck                      # its last thirty commits
    tests/packages/history.py run shellcheck

**Each package has a sandbox**, because it is other people's programs: they reach no other computer, write only to their own folder, don't see your home folder, and can end only processes in the same
sandbox. They have 8 GB of memory, and one minute for a test suite. They can start servers, but can't reach one that ran before: tests of a
database's clients delete what they find. The sandbox is macOS's. Elsewhere there is none, so `run --tests` refuses to start there while a database listens at its usual port.

Several `run` can work side by side. The results are a file for each package, so a run that was stopped goes on where it was. `run --again failed` tries those once more that failed with another fhc, and `run --keep NAME`
leaves a package's folder with all logs.
