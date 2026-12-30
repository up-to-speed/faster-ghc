# The most popular packages on Hackage

`tests/packages/popular.py` builds the packages that are downloaded the most, once with fhc and once with cabal and GHC. It measures how long both take, and compares each module's files with
those that GHC makes of it. The program writes the tables below. [popular.csv](popular.csv) has a line about each package.

<!-- written by tests/packages/popular.py report --write -->
**fhc builds 1,612 of the 2,000 most popular packages, half of them more than 53 times as fast as cabal with GHC**, and after a change in one module more than 48 times as fast. **50,182 of the 50,182 modules that were compared have the same files as from GHC, byte for byte**: 1,062 of them with `-O` or `-O2`, all others with `-O0`. Of the other 388, 16 are parts of GHC, 120 have no version for GHC 9.8.4, 97 can't be built with cabal and GHC on this Mac either, 1 is built by cabal with GHC only, 4 are compiled by GHC as a whole and 150 have not been tried yet.

### Files

| Packages | the first 100 | the first 500 | the first 1,000 | the first 2,000 | the first 5,000 | the first 6,000 |
|---|---|---|---|---|---|---|
| built with fhc | 89 | 433 | 829 | 1,540 | 1,540 | 1,540 |
| built with fhc by its cabal, because of a `configure` script or a `Setup.hs` | 6 | 22 | 36 | 72 | 72 | 72 |
| compiled by GHC, because fhc leaves the whole package to it | 0 | 0 | 0 | 4 | 4 | 4 |
| part of GHC, compared with GHC itself | 1 | 6 | 10 | 16 | 19 | 19 |
| no version for GHC 9.8.4 | 2 | 15 | 53 | 120 | 212 | 238 |
| neither fhc nor cabal with GHC can build it on this Mac | 2 | 14 | 38 | 97 | 97 | 97 |
| only cabal with GHC builds it | 0 | 0 | 0 | 1 | 1 | 1 |
| not tried yet | 0 | 10 | 34 | 150 | 3,055 | 4,029 |
| of the first two, built without upper bounds | 0 | 1 | 6 | 39 | 39 | 39 |
| of the first two, built without upper bounds and with mtl 2.2.2 | 2 | 4 | 4 | 8 | 8 | 8 |

| Modules of those built with fhc | the first 100 | the first 500 | the first 1,000 | the first 2,000 | the first 5,000 | the first 6,000 |
|---|---|---|---|---|---|---|
| all, with tests and benchmarks | 8,250 | 20,620 | 35,563 | 53,832 | 53,832 | 53,832 |
| compiled by GHC, because fhc leaves them to it | 4 | 122 | 146 | 192 | 192 | 192 |
| for which GHC itself writes other files each time, because a splice asks for the time or for random numbers | 0 | 2 | 2 | 6 | 6 | 6 |
| to be compared again, because the comparison itself has changed since | 0 | 717 | 1,213 | 3,451 | 3,451 | 3,451 |
| compared with `ghc -c` | 8,246 | 19,778 | 34,201 | 50,182 | 50,182 | 50,182 |
| both files the same, byte for byte | 8,246 | 19,778 | 34,201 | 50,182 | 50,182 | 50,182 |
| of those, the interface also names files of fhc with code that a splice ran (see below) | 100 | 103 | 109 | 205 | 205 | 205 |
| compared with `-O` or `-O2` | 774 | 783 | 885 | 1,062 | 1,062 | 1,062 |
| of those both files the same | 774 | 783 | 885 | 1,062 | 1,062 | 1,062 |
| source files written by `alex`, `happy`, `hsc2hs` and such programs, compared where times were taken | 39 | 42 | 42 | 82 | 82 | 82 |
| of those the same as from the original programs | 39 | 42 | 42 | 81 | 81 | 81 |
| the same but for numbers in names that nobody sees | 0 | 0 | 0 | 0 | 0 | 0 |
| different | 0 | 0 | 0 | 0 | 0 | 0 |

### Times

| 312 packages | fhc: half take less than | cabal: half take less than | fhc: 19 of 20 | cabal: 19 of 20 | fhc: all together | cabal: all together | times as fast, half of them more than |
|---|---|---|---|---|---|---|---|
| from nothing | 0.30 s | 15.0 s | 2.6 s | 48 s | 238 s | 117 min | 53 |
| after a change in one module | 0.05 s | 2.8 s | 0.20 s | 8.8 s | 36 s | 20 min | 48 |
| nothing to do | 0.01 s | 0.07 s | 0.01 s | 0.15 s | 2.4 s | 28 s | 13 |

![Build times of 312 packages: from nothing, half take cabal less than 15.0 s and fhc less than 0.30 s; after a change in one module, half take cabal less than 2.8 s and fhc less than 0.05 s.](popular.svg)

So far times have been taken of 312 of the 1,612 packages that fhc builds: first of one in eight, chosen by chance, then of the rest of the 200 most popular ones, then of the others.

The processor ran at 3.9 GHz or less for half of these packages and at 2.9 GHz or less for one in ten. A single build on a cool Mac gets up to 4.5 GHz. 15 packages were measured on battery, half of them at 2.9 GHz or less.

The times of 4 packages were taken before the last repairs of fhc; the files were compared with the last version.

From nothing, by size:

| Modules | Packages | fhc: half take less than | cabal: half take less than | times as fast: 9 of 10 more than | half more than | 1 of 10 more than |
|---|---|---|---|---|---|---|
| 1 | 7 | 0.09 s | 6.9 s | 18 | 76 | 102 |
| 2 to 3 | 23 | 0.14 s | 7.9 s | 31 | 69 | 99 |
| 4 to 10 | 54 | 0.19 s | 11.4 s | 14 | 54 | 101 |
| 11 to 30 | 113 | 0.29 s | 14.2 s | 23 | 54 | 95 |
| 31 to 100 | 77 | 0.37 s | 21 s | 20 | 48 | 91 |
| more than 100 | 37 | 0.92 s | 43 s | 17 | 42 | 78 |

With `--semaphore`, GHC compiles the modules of a component side by side, too. From nothing, half of 90 packages then take cabal less than 16.7 s, instead of 19.4 s without it and 0.35 s with fhc.

### The first 50

| | Package | Downloads | Modules | From nothing: fhc | cabal | After a change: fhc | cabal | Modules with the same files |
|---|---|---|---|---|---|---|---|---|
| 1 | git-annex-10.20250721 | 2,076 | 778 | 18.7 s | 338 s | 5.9 s | 32 s | 778 of 778 |
| 2 | pandoc-3.6 | 1,450 | 282 | 1.7 s | 102 s | 0.08 s | 6.3 s | 282 of 282 |
| 3 | ghc-lib-9.8.5.20250214 | 1,113 | 408 | 2.6 s | 97 s | 0.42 s | 6.0 s | 408 of 408 |
| 4 | ghc-lib-parser-9.8.5.20250214 | 1,070 | 441 | 4.0 s | 159 s | 0.14 s | 9.3 s | 441 of 441 |
| 5 | texmath-0.12.10.1 | 1,041 | 22 | 0.55 s | 27 s | 0.05 s | 3.4 s | 22 of 22 |
| 6 | http2-5.3.10 | 938 | 66 | 1.1 s | 20 s | 0.40 s | 3.9 s | 66 of 66 |
| 7 | warp-3.4.8 | 785 | 97 | 0.29 s | 15.0 s | 0.09 s | 4.4 s | 97 of 97 |
| 8 | persistent-sqlite-2.13.3.0 | 759 | 6 | 2.1 s | 16.9 s | 0.23 s | 5.7 s | 6 of 6 |
| 9 | aeson-2.2.3.0 | 716 | 74 | 0.81 s | 31 s | 0.04 s | 10.6 s | 74 of 74 |
| 10 | futhark-0.25.32 | 681 | 357 | 3.7 s | 138 s | 0.09 s | 5.4 s | 357 of 357 |
| 11 | crypton-1.0.4 | 607 | 196 | 6.8 s | 64 s | 0.08 s | 4.5 s | 196 of 196 |
| 12 | vulkan-3.26.4 | 602 | 974 | 7.2 s | 221 s | 0.34 s | 68 s | 974 of 974 |
| 13 | tls-2.1.1 | 600 | 88 | 0.41 s | 23 s | 0.08 s | 2.7 s | 88 of 88 |
| 14 | hspec-2.11.12 | 589 | 6 | 0.13 s | 7.4 s | 0.02 s | 1.1 s | 6 of 6 |
| 15 | network-3.2.8.0 | 567 | 34 | 6.4 s | 43 s | 1.0 s | 4.4 s | 34 of 34 |
| 16 | QuickCheck-2.14.3 | 525 | 24 | 0.34 s | 18.2 s | 0.03 s | 5.0 s | 24 of 24 |
| 17 | persistent-2.14.6.3 | 518 | 79 | 1.3 s | 35 s | 0.06 s | 16.5 s | 79 of 79 |
| 18 | lens-5.3.5 | 484 | 100 | 1.4 s | 35 s | 0.06 s | 15.1 s | 100 of 100 |
| 19 | sbv-11.0 | 482 | 375 | 4.6 s | 76 s | 0.07 s | 10.1 s | 375 of 375 |
| 20 | skylighting-0.14.5 | 482 | 165 | 0.23 s | 17.7 s | 0.04 s | 1.3 s | 165 of 165 |
| 21 | haskoin-store-1.5.16 | 464 | 17 | 0.76 s | 20 s | 0.08 s | 3.2 s | 17 of 17 |
| 22 | rattletrap-14.1.4 | 463 | 145 | 0.28 s | 24 s | 0.05 s | 3.1 s | 145 of 145 |
| 23 | hspec-core-2.11.12 | 452 | 139 | 0.48 s | 30 s | 0.13 s | 5.5 s | 139 of 139 |
| 24 | haskell-src-exts-1.23.1 | 430 | 20 | 1.0 s | 40 s | 0.04 s | 3.6 s | 20 of 20 |
| 25 | unordered-containers-0.2.20 | 428 | 22 | 0.30 s | 15.0 s | 0.05 s | 3.1 s | 22 of 22 |
| 26 | ghc-9.8.4 | 426 |  |  |  |  |  | part of GHC, compared with GHC itself |
| 27 | conduit-1.3.6.1 | 423 | 19 | 0.26 s | 16.3 s | 0.05 s | 3.4 s | 19 of 19 |
| 28 | cpsa-4.4.6 | 417 | 187 | 0.59 s | 43 s | 0.06 s | 2.1 s | 187 of 187 |
| 29 | hashable-1.4.7.0 | 413 | 10 | 0.32 s | 7.6 s | 0.06 s | 1.7 s | 10 of 10 |
| 30 | ansi-terminal-1.1.3 | 405 | 2 | 0.08 s | 6.7 s | 0.03 s | 1.3 s | 2 of 2 |
| 31 | hlint-3.8 | 404 | 63 | 0.44 s | 19.6 s | 0.09 s | 2.8 s | 63 of 63 |
| 32 | wai-extra-3.1.16 | 404 | 55 | 0.21 s | 21 s | 0.07 s | 4.5 s | 55 of 55 |
| 33 | text-2.1.1 | 402 | 55 | 0.83 s | 25 s | 0.03 s | 4.0 s | 55 of 55 |
| 34 | yesod-core-1.6.27.1 | 399 | 84 | 0.72 s | 27 s | 0.10 s | 13.6 s | 84 of 84 |
| 35 | egison-5.1.0 | 398 | 59 | 0.69 s | 30 s | 0.04 s | 3.1 s | 59 of 59 |
| 36 | dataframe-0.3.0.1 | 394 | 131 | 0.61 s | 18.9 s | 0.10 s | 3.6 s | 131 of 131 |
| 37 | scientific-0.3.8.0 | 393 | 6 | 0.17 s | 12.4 s | 0.04 s | 2.6 s | 6 of 6 |
| 38 | tagged-0.8.8 | 392 | 2 | 0.09 s | 7.6 s | 0.03 s | 1.1 s | 2 of 2 |
| 39 | http-client-0.7.19 | 390 | 30 | 0.27 s | 15.4 s | 0.12 s | 3.2 s | 30 of 30 |
| 40 | primitive-0.9.1.0 | 379 | 22 | 0.50 s | 13.9 s | 0.04 s | 3.2 s | 22 of 22 |
| 41 | tasty-1.5.3 | 376 | 25 | 0.35 s | 11.8 s | 0.24 s | 3.1 s | 25 of 25 |
| 42 | megaparsec-9.6.1 | 371 | 20 | 0.34 s | 14.4 s | 0.04 s | 2.5 s | 20 of 20 |
| 43 | hspec-discover-2.11.12 | 367 | 12 | 0.12 s | 14.3 s | 0.06 s | 4.9 s | 12 of 12 |
| 44 | tidal-1.9.5 | 356 | 46 | 0.44 s | 20 s | 0.07 s | 3.1 s | 46 of 46 |
| 45 | vector-0.13.2.0 | 351 | 67 | 2.1 s | 32 s | 0.06 s | 2.2 s | 65 of 65 |
| 46 | shake-0.19.8 | 350 | 270 | 0.71 s | 26 s | 0.05 s | 3.0 s | 270 of 270 |
| 47 | darcs-2.18.5 | 349 | 310 | 7.0 s | 120 s | 2.1 s | 19.1 s | 310 of 310 |
| 48 | th-abstraction-0.7.1.0 | 346 | 6 | 0.27 s | 13.0 s | 0.02 s | 2.6 s | 6 of 6 |
| 49 | Agda-2.7.0.1 | 345 | 436 | 13.1 s | 248 s | 4.4 s | 9.7 s | 435 of 435 |
| 50 | fast-logger-3.2.6 | 345 | 15 | 0.16 s | 12.3 s | 0.06 s | 2.7 s | 15 of 15 |

### What nobody can build here

| Reason | Packages | For example |
|---|---|---|
| its Haskell code doesn't compile | 55 | Graphalyze-0.1 |
| the Haskell code of a package that it needs doesn't compile | 14 | Plot-ho-matic-0.12.2.3 |
| a C library is missing | 8 | casadi-bindings-3.4.5.0 |
| a library for `pkg-config` is missing | 4 | gi-dbusmenugtk3-0.4.16 |
| its C code doesn't compile on a Mac | 4 | Hipmunk-5.2.0.17 |
| its `configure` step fails | 4 | beam-duckdb-0.3.2.0 |
| cabal refuses its description, which names a module twice | 2 | hat-2.9.4 |
| a C header is missing | 1 | Raincat-1.2.3 |
| a package that it needs can't be built here | 1 | bioinformatics-toolkit-0.10.0 |
| a program is missing, such as `mysql_config` | 1 | cuda-0.11.0.1 |
| cabal can't unpack it | 1 | hackport-0.9.1.0 |
| fast-xml-0.3.0.0/test/inspection/Main.hs: error: inspection testing unsuccessful expected successes: 36 expected failures: 1 unexpected successes: 1 Error: [Cab | 1 | fast-xml-0.3.0.0 |
| it refuses this GHC with `#error` | 1 | vacuum-2.2.0.0 |
| no plan fits this Mac | 1 | hlibgit2-0.18.0.16 |
<!-- end -->

## How the packages are chosen

The order is that of [Hackage's own list](https://hackage.haskell.org/packages/top), which counts downloads of the last 30 days, as it was on December 29, 2026. GHC 9.8.4 can't build the
newest version of each package, so the version is

- that of the Stackage snapshot lts-23.28, the last one for GHC 9.8.4, for a package that is in it, together with the snapshot's versions of all that it needs;
- that which came with GHC for a package that is a part of GHC, such as `containers`;
- that which cabal's solver chooses for all others, from what was on Hackage when the snapshot was made (August 17, 2025), as `cabal build NAME` does;
- that which the solver chooses from what was on Hackage on December 29, 2026, if there is none from the day of the snapshot, or if that one doesn't compile with cabal and GHC. Then it is often a
  very old one, from before people wrote bounds;
- that which the solver chooses when it ignores all upper bounds (`allow-newer: all`), if neither of these compiles. It gets the snapshot's versions of what it needs or, if it doesn't compile with
  these, those that the solver prefers;
- that which the solver chooses when it also has to take mtl 2.2.2 and transformers 0.5.6, if one doesn't compile because it takes `when`, `forM` or the like from a module such as
  `Control.Monad.State`. mtl 2.3 doesn't export these any more. Of everything else that came with GHC, it has to take the same version.

"No version for GHC 9.8.4" means that the solver finds none even then, or that the package doesn't compile without its bounds, with cabal and GHC either. Most of these packages are older than
GHC 9.8 and nobody has adapted them.

## How the times are measured

- **Both build the same components** in a new folder, with tests and benchmarks where the package can be built with them. `hspec-discover` and programs like it are on `PATH`, because
  many packages call them without saying that they need them.
- **Both build without optimization.** One package in six asks for `-O2` in its description all the same. fhc leaves that out ([using.md](using.md)), and cabal gets `-O0` as the last option, so
  that both do the same work. A module that asks for it in its source is optimized by both.
- **All that a package needs is there before the clock starts.** cabal gets the packages that fhc has built, in a package database with nothing else, so both read the same files. fhc has built
  the package once before, for the comparison of files. So the files are in memory, for cabal, too, and fhc knows already what `pkg-config` and the C compiler say about the C libraries that a
  few packages need. It keeps such answers for all projects; cabal asks each time. fhc also keeps the interfaces of those packages in one file that it reads faster. Where that is missing, a build
  takes 0.02 to 0.24 s longer, once.
- **Nothing else is there.** cabal reads the descriptions of all packages in its store for each component, GHC reads them whenever it starts, and the linker looks for each library in every folder that it gets. With
  everything that 2,000 packages need in one store, some builds took twice as long, with fhc as well. So the stores of both hold nothing but what the package needs, and all C libraries are in one
  folder, as with Homebrew.
- **Programs that make source files are there, too.** For cabal they are built with optimization, as it does by default. fhc has `happy`, `alex` and `hsc2hs` inside.
- **Both make shared code only**, as fhc does. That is to cabal's advantage: by default it has GHC make each module's code twice, for shared and for static libraries.
- **A package with a `configure` script or a `Setup.hs` of its own** is built by fhc's cabal, which does what the real one does, with fhc in the place of `ghc`. Both build it as cabal does by
  default then: for shared and static libraries, and with `-O2` if its description asks for that. Both take what it needs from the same store.
- **"A change in one module"** is a comment that is added to a module of the library, always the same one, chosen by chance.
- **Both may use four processors.** cabal compiles the modules of a component one after another unless its user asks for something else; fhc compiles those side by side that don't need
  each other.
- **Both share the machine with other builds.** Several packages are built at the same time on an Apple M4 Max laptop, which slows its processor down when it gets hot. The clock is noted every
  two seconds, and [popular.csv](popular.csv) has its median for each package. That makes the seconds longer than those of a single build on a cool machine, but hardly changes how fhc and cabal
  compare: they build a package one after the other.

## How failures are checked

cabal and GHC try each package that fhc can't build, first with the other packages that fhc has built, and from nothing if they fail for another reason or not at all. "Can't be built with cabal and
GHC on this Mac either" means that the package's code doesn't compile with GHC 9.8.4, or that it needs a C library that neither Nix nor Homebrew has for macOS.

## How the files are compared

GHC compiles each module that fhc has compiled again, with `ghc -c`, the same options, and the interfaces that fhc has written for the modules that it imports. It is GHC as it comes, with clang for
the C preprocessor and the assembler. Both files, `.hi` and `.o`, have to be the same in every byte. [packages.md](packages.md) says more about that.

- **Why not with the files that `cabal build` leaves:** one run of `ghc --make` numbers local names on from module to module, so its object files depend on what it has compiled before.
- **Source files have the names that cabal gives them,** such as `./Data/Shape.hs` for a package that doesn't name a folder for its sources. These names go into the object files, but `ghc -c`
  alone would write `Data/Shape.hs`. So the comparison calls GHC's own functions from a small program, `tests/packages/forks.hs`, which passes the name on as it is.
- **An interface can name files with code that a splice ran.** If a splice uses the package's own library, the interface names the file with that library's code: fhc's file with fhc, cabal's with
  `ghc --make`, and none with `ghc -c`. Such a line, and the hash that covers it, don't count as a difference. The table says how many modules have one.
- **Programs and shared libraries aren't compared.** `fhc build` links programs with a linker of its own, so they differ from what Apple's `ld` makes, and it links a package's library only
  for programs that aren't its own ([design.md](design.md)). The `cabal` and `ghc` in fhc's `bin` leave that to `ld`, as the originals do.
- **GHC compiles a module once.** The hashes of files that turned out to be GHC's are kept. A later version of fhc is compared with them, and GHC gets only the modules whose files have changed.
