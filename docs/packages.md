# Packages from Hackage

**fhc has to build other people's code as GHC does.** `tests/packages/snapshot.py` tests that with the packages of a Stackage snapshot, about 3,000 in versions that fit each other and
GHC 9.8.4. The program writes the tables below: what it has found so far.

<!-- the platforms, written by tests/packages/snapshot.py report --write -->
| | macOS on arm64 |
|---|---|
| packages tried | 2,260 |
| built with fhc | 2,126 |
| that only cabal with GHC builds | 0 |
| modules compared with `ghc -c` | 1,771 |
| both files the same, byte for byte | 1,771 |
| the same but for numbers in names that nobody sees | 0 |
| different | 0 |
| test suites run | 84 |
| that did something else than when GHC builds them | 0 |
| plans compared with cabal's | 620 |
| other plans than cabal's | 0 |
<!-- end of the platforms -->

"Linux on x86-64" ran on a Mac with Apple silicon, whose Rosetta translates the programs.

## The packages of a Stackage snapshot

Each package is a project of its own. In this order:

1. fhc builds all its components from nothing, with test suites, benchmarks and `optimization: False`. What the package needs from the snapshot, fhc builds, too.
2. `ghc -O0 -c` compiles each module that fhc has compiled, and both files, `.hi` and `.o`, have to be the same in every byte. Where modules import each other in a circle,
   `ghc -c` gets the interfaces that `ghc --make` would have used.
3. The test suites run. One that fails, or that takes more than a minute, runs again as GHC builds it, and has to do the same there.
4. The real cabal plans the project, and has to choose the same versions and flags. `tests/packages/plans.py` asks that about all packages of the snapshot, without building them.

The packages that the most others need come first. A package that cabal and GHC can't build on this Mac either, say because a C library is missing, isn't held against fhc.

## The Mac in detail

<!-- written by tests/packages/snapshot.py report --write -->
fhc has tried 2,260 of the 3,184 packages in lts-23.28, those first that the most others need. For 63 of them it takes the description of a package as it was first published, because on Hackage somebody has changed its version bounds since Stackage built these versions together.

| Packages | |
|---|---|
| built with fhc | 2,126 |
| .. where GHC compiled nothing | 2,057 |
| .. which fhc left to cabal | 29 |
| .. with these components | 2,096 libraries, 35 sublibraries, 238 programs, 1,319 test suites, 259 benchmarks |
| built by cabal with GHC, but not by fhc | 0 |
| that nobody can build here | 134 |
| time for all components of one: half of them take less than | 0.3 s |
| 19 of 20 take less than | 4.8 s |

| Modules of these packages | |
|---|---|
| all, with tests and benchmarks | 28,892 |
| compiled by GHC | 144 |
| compared with `ghc -c` | 1,771 |
| both files the same, byte for byte | 1,771 |
| the same but for numbers in names that nobody sees | 0 |
| different | 0 |

| Test suites of these packages | |
|---|---|
| run | 84 |
| passed | 71 |
| failed or took too long, as they do when GHC builds them | 13 |
| did something else than when GHC builds them | 0 |

| Plans | |
|---|---|
| compared with cabal's | 620 |
| the same | 620 |

### Modules that GHC compiled

| Reason | Modules | Packages | For example |
|---|---|---|---|
| it asks for -fplugin GHC.TypeLits.KnownNat.Solver | 34 | 4 | clash-prelude-1.8.2 |
| it asks for -fplugin GHC.TypeLits.Normalise | 17 | 5 | clash-prelude-1.8.2 |
| type checker: a splice that uses addCorePlugin | 15 | 3 | generic-optics-2.2.1.0 |
| it asks for -fplugin Test.Inspection.Plugin | 10 | 4 | generic-lens-2.2.2.0 |
| it asks for -fplugin GHC.TypeLits.Extra.Solver | 9 | 1 | clash-prelude-1.8.2 |
| it asks for -ddump-simpl | 7 | 3 | clash-prelude-1.8.2 |
| type checker: a splice that uses a question that fhc can't answer | 7 | 1 | aeson-typescript-0.6.4.0 |
| type checker: a splice that uses addTopDecls | 7 | 2 | apecs-physics-0.4.6 |
| fhc sees an error: .. error: Could not find module | 6 | 1 | distributed-process-tests-0.5.2 |
| it asks for -fplugin Test.Tasty.Inspection.Plugin | 6 | 4 | infinite-list-0.1.2 |
| it asks for -fplugin GHC.TypeLits.Presburger | 4 | 2 | ghc-typelits-presburger-0.7.4.2 |
| fhc sees an error: .. error: .. file not found | 3 | 2 | cryptonite-openssl-0.7 |
| it is compiled with -fplugin Debug.Breakpoint | 3 | 1 | breakpoint-0.1.5.0 |
| it asks for -F | 2 | 2 | generic-arbitrary-1.0.1.2 |
| it asks for -fplugin Data.Type.Natural.Presburger.MinMaxSolver | 2 | 1 | type-natural-1.3.0.2 |
| type checker: a splice that uses reifyAnnotations | 2 | 1 | clash-prelude-1.8.2 |
| dependent-sum-0.7.2.0-inplace is compiled with -trust base | 1 | 1 | dependent-sum-0.7.2.0 |
| fast-builder-0.1.5.0-inplace-aeson is compiled with -g | 1 | 1 | fast-builder-0.1.5.0 |
| fhc sees an error: .. error: 'sysexits.h' file not found | 1 | 1 | exit-codes-1.0.0 |
| fhc sees an error: .. error: TcRnUnsolved: (GHC.Prim.~# GHC.Types.Type - (f_aHL $ (GHC.Types.List a_aHQ)) -) (known_tycon: the interface isn't there) | 1 | 1 | generic-data-functions-0.6.0 |
| it asks for -ddump-rule-rewrites | 1 | 1 | concise-0.1.0.1 |
| it asks for -fhpc | 1 | 1 | inspection-testing-0.5.0.3 |
| it asks for -fplugin Effectful.Plugin | 1 | 1 | effectful-plugin-1.1.0.4 |
| it asks for -fplugin Plugin.TypeCheck.Nat.Simple | 1 | 1 | typecheck-plugin-nat-simple-0.1.0.9 |
| it is compiled with -finfo-table-map | 1 | 1 | wherefrom-compat-0.1.1.1 |
| type checker: in a splice: no type Clash.Netlist.Types.HasIdentifierSet (no type Clash.Netlist.Types.HasIdentifierSet) | 1 | 1 | clash-lib-1.8.2 |
| type checker: known_tycon: the interface isn't there | 1 | 1 | composition-1.0.2.2 |
| type checker: no type Clash.Core.Term.Term | 1 | 1 | clash-lib-1.8.2 |

### What fhc left to cabal

| Reason | Packages |  | For example |
|---|---|---|---|
| has build-type Custom | 20 | 20 | Agda-2.7.0.1 |
| has build-type Configure | 5 | 5 | curl-1.3.8 |
| src/Codec/Compression/BZip/Common.chs needs a preprocessor fhc doesn't run | 1 | 1 | bz2-1.0.1.2 |
| src/Codec/Compression/Heatshrink/Internal.chs needs a preprocessor fhc doesn't run | 1 | 1 | heatshrink-0.1.0.0 |
| src/Exomizer/Extern/Args.chs needs a preprocessor fhc doesn't run | 1 | 1 | exomizer-1.0.0 |
| the project asks for -fhpc | 1 | 1 | xml-picklers-0.3.6 |

### What nobody can build here

| Reason | Packages |  | For example |
|---|---|---|---|
| a library for `pkg-config` is missing | 83 | 83 | Chart-cairo-1.9.4.1 |
| a C library is missing | 23 | 23 | ALUT-2.4.0.3 |
| a C header is missing | 12 | 12 | bnb-staking-csvs-0.2.2.0 |
| a package that it needs can't be built here | 7 | 7 | Clipboard-2.3.2.2 |
| no plan fits this Mac | 3 | 3 | haskoin-store-data-1.4.0 |
| a program is missing, such as `mysql_config` | 2 | 2 | mysql-0.2.1 |
| Error: setup: ******************************************************************************** The configuration process failed to locate your CUDA installation | 1 | 1 | cuda-0.11.0.1 |
| In file included from freetype2/src/gzip/ftgzip.c:73:0: error: In file included from freetype2/src/gzip/zlib.h:34:0: error: .. | 1 | 1 | freetype2-0.2.0 |
| cbits/cycles.c:55:2: error: error: Unsupported OS/architecture/compiler! 55 \| #error Unsupported OS/architecture/compiler! \| ^ \| 55 \| #error Unsupported OS/arch | 1 | 1 | gauge-0.2.5 |
| it isn't for macOS | 1 | 1 | lzma-clib-5.2.2 |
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
    tests/packages/plans.py run --minutes 60                        # has fhc and cabal plan packages
    tests/packages/snapshot.py report

    tests/packages/projects.py fetch shellcheck                     # one of the projects from GitHub, and the packages it needs
    tests/packages/projects.py run shellcheck

**Each package has a sandbox**, because it is other people's programs: they reach no other computer, write only to their own folder, don't see your home folder, and can end only processes in the same
sandbox. They have 8 GB of memory, and one minute for a test suite. They can reach servers on this Mac, so `run --tests` refuses to start while a database listens at its usual port: tests of
its clients delete what they find. The sandbox is macOS's; elsewhere there is none.

Several `run` can work side by side. The results are a file for each package, so a run that was stopped goes on where it was. `run --again failed` tries those once more that failed with another fhc, and `run --keep NAME`
leaves a package's folder with all logs.
