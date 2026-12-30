# The most popular packages on Hackage

`tests/packages/popular.py` builds the packages that are downloaded the most, once with fhc and once with cabal and GHC. It measures how long both take, and compares each module's files with
those that GHC makes of it. The program writes the tables below. [popular.csv](popular.csv) has a line about each package.

<!-- written by tests/packages/popular.py report --write -->
**fhc builds 1,631 of the 2,000 most popular packages, half of them more than 50 times as fast as cabal with GHC**, and after a change in one module more than 39 times as fast. **54,319 of the 54,319 modules that were compared have the same files as from GHC, byte for byte**: 1,134 of them with `-O` or `-O2`, all others with `-O0`. Of the other 369, 16 are parts of GHC, 187 have no version for GHC 9.8.4, 162 can't be built with cabal and GHC on this Mac either and 4 are compiled by GHC as a whole.

**Of the next 201 packages that were tried, fhc builds 69**, and 117 of their 117 modules have the same files as from GHC. 125 have no version for GHC 9.8.4, 4 can't be built with cabal and GHC on this Mac either and 3 are parts of GHC.

### Files

| Packages | the first 100 | the first 500 | the first 1,000 | the first 2,000 | the first 5,000 | the first 6,000 |
|---|---|---|---|---|---|---|
| built with fhc | 89 | 433 | 831 | 1,554 | 1,622 | 1,622 |
| built with fhc by its cabal, because of a `configure` script or a `Setup.hs` | 6 | 22 | 36 | 77 | 78 | 78 |
| compiled by GHC, because fhc leaves the whole package to it | 0 | 0 | 0 | 4 | 4 | 4 |
| part of GHC, compared with GHC itself | 1 | 6 | 10 | 16 | 19 | 19 |
| no version for GHC 9.8.4 | 2 | 17 | 67 | 187 | 286 | 312 |
| neither fhc nor cabal with GHC can build it on this Mac | 2 | 22 | 56 | 162 | 166 | 166 |
| not tried yet | 0 | 0 | 0 | 0 | 2,825 | 3,799 |
| of the first two, built without upper bounds | 0 | 1 | 7 | 44 | 52 | 52 |
| of the first two, built without upper bounds and with mtl 2.2.2 | 2 | 4 | 5 | 11 | 11 | 11 |

| Modules of those built with fhc | the first 100 | the first 500 | the first 1,000 | the first 2,000 | the first 5,000 | the first 6,000 |
|---|---|---|---|---|---|---|
| all, with tests and benchmarks | 8,250 | 20,686 | 35,673 | 54,819 | 54,936 | 54,936 |
| compiled by GHC, because fhc leaves them to it | 4 | 50 | 72 | 127 | 127 | 127 |
| that `ghc -c` refuses by mistake, though `ghc --make` compiles them | 0 | 1 | 1 | 7 | 7 | 7 |
| for which GHC itself writes other files each time, because a splice asks for the time or for random numbers | 0 | 3 | 3 | 7 | 7 | 7 |
| to be compared again, because the comparison itself has changed since | 0 | 0 | 0 | 359 | 359 | 359 |
| compared with `ghc -c` | 8,246 | 20,632 | 35,597 | 54,319 | 54,436 | 54,436 |
| both files the same, byte for byte | 8,246 | 20,632 | 35,597 | 54,319 | 54,436 | 54,436 |
| of those, the interface also names files of fhc with code that a splice ran (see below) | 100 | 241 | 305 | 432 | 432 | 432 |
| compared with `-O` or `-O2` | 774 | 855 | 957 | 1,134 | 1,134 | 1,134 |
| of those both files the same | 774 | 855 | 957 | 1,134 | 1,134 | 1,134 |
| source files written by `alex`, `happy`, `hsc2hs` and such programs, compared where times were taken | 39 | 160 | 250 | 801 | 801 | 801 |
| of those the same as from the original programs | 39 | 160 | 250 | 801 | 801 | 801 |
| the same but for numbers in names that nobody sees | 0 | 0 | 0 | 0 | 0 | 0 |
| different | 0 | 0 | 0 | 0 | 0 | 0 |

### Times

| 1,475 packages | fhc: half take less than | cabal: half take less than | fhc: 19 of 20 | cabal: 19 of 20 | fhc: all together | cabal: all together | times as fast, half of them more than |
|---|---|---|---|---|---|---|---|
| from nothing | 0.20 s | 9.3 s | 2.6 s | 34 s | 29 min | 363 min | 50 |
| after a change in one module | 0.05 s | 2.1 s | 0.22 s | 5.5 s | 255 s | 62 min | 39 |
| nothing to do | 0.01 s | 0.08 s | 0.01 s | 0.13 s | 10.6 s | 128 s | 14 |

![Build times of 1,475 packages: from nothing, half take cabal less than 9.3 s and fhc less than 0.20 s; after a change in one module, half take cabal less than 2.1 s and fhc less than 0.05 s.](popular.svg)

So far times have been taken of 1,475 of the 1,631 packages that fhc builds: first of one in eight, chosen by chance, then of the rest of the 200 most popular ones, then of the others.

The processor ran at 3.9 GHz or less for half of these packages and at 3.6 GHz or less for one in ten. A single build on a cool Mac gets up to 4.5 GHz.

Seven packages at a time were built like this. 30 of them, chosen by chance, were timed again one after another, with nothing else running: from nothing half of them then take fhc less than 0.17 s, instead of 0.21 s, and cabal less than 7.7 s, instead of 10.0 s; after a change they take fhc less than 0.03 s, instead of 0.05 s, and cabal less than 1.9 s, instead of 2.0 s.

GHC and cabal come from Nix on this Mac, whose GHC starts the C compiler and the linker through slower scripts. 41 packages, chosen by chance, were also timed with those that ghcup installs: from nothing half of them then take cabal less than 7.8 s, instead of 11.4 s, and after a change less than 1.4 s, instead of 2.4 s. So fhc is 32 and 28 times as fast there, instead of 46 and 40 times.

From nothing, by size:

| Modules | Packages | fhc: half take less than | cabal: half take less than | times as fast: 9 of 10 more than | half more than | 1 of 10 more than |
|---|---|---|---|---|---|---|
| 1 | 95 | 0.08 s | 4.9 s | 39 | 63 | 87 |
| 2 to 3 | 189 | 0.12 s | 7.1 s | 27 | 56 | 78 |
| 4 to 10 | 371 | 0.15 s | 8.1 s | 24 | 50 | 72 |
| 11 to 30 | 446 | 0.21 s | 10.2 s | 17 | 49 | 72 |
| 31 to 100 | 264 | 0.34 s | 16.0 s | 18 | 47 | 71 |
| more than 100 | 95 | 0.89 s | 40 s | 10 | 45 | 65 |

With `--semaphore`, GHC compiles the modules of a component side by side, too. From nothing, half of 87 packages then take cabal less than 12.5 s, instead of 13.6 s without it and 0.32 s with fhc.

### The first 50

| | Package | Downloads | Modules | From nothing: fhc | cabal | After a change: fhc | cabal | Modules with the same files |
|---|---|---|---|---|---|---|---|---|
| 1 | git-annex-10.20250721 | 2,076 | 778 | 14.2 s | 319 s | 1.9 s | 42 s | 778 of 778 |
| 2 | pandoc-3.6 | 1,450 | 282 | 1.9 s | 114 s | 0.09 s | 6.2 s | 282 of 282 |
| 3 | ghc-lib-9.8.5.20250214 | 1,113 | 408 | 2.5 s | 110 s | 0.45 s | 5.4 s | 408 of 408 |
| 4 | ghc-lib-parser-9.8.5.20250214 | 1,070 | 441 | 3.8 s | 161 s | 0.12 s | 10.8 s | 441 of 441 |
| 5 | texmath-0.12.10.1 | 1,041 | 22 | 0.43 s | 23 s | 0.05 s | 3.1 s | 22 of 22 |
| 6 | http2-5.3.10 | 938 | 66 | 0.36 s | 15.1 s | 0.15 s | 3.0 s | 66 of 66 |
| 7 | warp-3.4.8 | 785 | 97 | 0.33 s | 12.7 s | 0.10 s | 4.0 s | 97 of 97 |
| 8 | persistent-sqlite-2.13.3.0 | 759 | 6 | 2.2 s | 13.6 s | 0.31 s | 5.2 s | 6 of 6 |
| 9 | aeson-2.2.3.0 | 716 | 74 | 0.64 s | 28 s | 0.05 s | 10.1 s | 74 of 74 |
| 10 | futhark-0.25.32 | 681 | 357 | 3.6 s | 131 s | 0.10 s | 4.2 s | 357 of 357 |
| 11 | crypton-1.0.4 | 607 | 196 | 3.1 s | 40 s | 0.06 s | 2.8 s | 196 of 196 |
| 12 | vulkan-3.26.4 | 602 | 974 | 7.4 s | 215 s | 0.28 s | 60 s | 974 of 974 |
| 13 | tls-2.1.1 | 600 | 88 | 0.83 s | 18.6 s | 0.15 s | 2.2 s | 88 of 88 |
| 14 | hspec-2.11.12 | 589 | 6 | 0.07 s | 4.8 s | 0.03 s | 0.87 s | 6 of 6 |
| 15 | network-3.2.8.0 | 567 | 34 | 5.2 s | 32 s | 0.54 s | 4.1 s | 34 of 34 |
| 16 | QuickCheck-2.14.3 | 525 | 24 | 0.32 s | 13.7 s | 0.04 s | 4.3 s | 24 of 24 |
| 17 | persistent-2.14.6.3 | 518 | 79 | 1.3 s | 33 s | 0.08 s | 16.7 s | 79 of 79 |
| 18 | lens-5.3.5 | 484 | 100 | 1.8 s | 33 s | 0.07 s | 13.7 s | 100 of 100 |
| 19 | sbv-11.0 | 482 | 375 | 4.4 s | 69 s | 0.07 s | 9.2 s | 375 of 375 |
| 20 | skylighting-0.14.5 | 482 | 165 | 0.24 s | 14.4 s | 0.04 s | 1.1 s | 165 of 165 |
| 21 | haskoin-store-1.5.16 | 464 | 17 | 0.73 s | 17.1 s | 0.09 s | 3.0 s | 17 of 17 |
| 22 | rattletrap-14.1.4 | 463 | 145 | 0.29 s | 24 s | 0.05 s | 2.3 s | 145 of 145 |
| 23 | hspec-core-2.11.12 | 452 | 139 | 0.48 s | 24 s | 0.08 s | 4.8 s | 139 of 139 |
| 24 | haskell-src-exts-1.23.1 | 430 | 20 | 1.1 s | 36 s | 0.04 s | 2.7 s | 20 of 20 |
| 25 | unordered-containers-0.2.20 | 428 | 22 | 0.27 s | 13.0 s | 0.06 s | 2.9 s | 22 of 22 |
| 26 | ghc-9.8.4 | 426 |  |  |  |  |  | part of GHC, compared with GHC itself |
| 27 | conduit-1.3.6.1 | 423 | 19 | 0.30 s | 13.8 s | 0.06 s | 3.1 s | 19 of 19 |
| 28 | cpsa-4.4.6 | 417 | 187 | 1.0 s | 34 s | 0.08 s | 1.7 s | 187 of 187 |
| 29 | hashable-1.4.7.0 | 413 | 10 | 0.30 s | 9.2 s | 0.06 s | 1.6 s | 10 of 10 |
| 30 | ansi-terminal-1.1.3 | 405 | 2 | 0.08 s | 5.2 s | 0.03 s | 1.2 s | 2 of 2 |
| 31 | hlint-3.8 | 404 | 63 | 0.37 s | 17.0 s | 0.07 s | 2.5 s | 63 of 63 |
| 32 | wai-extra-3.1.16 | 404 | 55 | 0.24 s | 16.3 s | 0.08 s | 3.7 s | 55 of 55 |
| 33 | text-2.1.1 | 402 | 55 | 0.99 s | 17.3 s | 0.05 s | 3.1 s | 55 of 55 |
| 34 | yesod-core-1.6.27.1 | 399 | 84 | 0.60 s | 22 s | 0.07 s | 10.6 s | 84 of 84 |
| 35 | egison-5.1.0 | 398 | 59 | 0.43 s | 23 s | 0.04 s | 2.4 s | 59 of 59 |
| 36 | dataframe-0.3.0.1 | 394 | 131 | 0.57 s | 15.3 s | 0.10 s | 2.7 s | 131 of 131 |
| 37 | scientific-0.3.8.0 | 393 | 6 | 0.15 s | 8.3 s | 0.03 s | 1.9 s | 6 of 6 |
| 38 | tagged-0.8.8 | 392 | 2 | 0.09 s | 4.7 s | 0.03 s | 0.78 s | 2 of 2 |
| 39 | http-client-0.7.19 | 390 | 30 | 0.25 s | 11.3 s | 0.13 s | 2.5 s | 30 of 30 |
| 40 | primitive-0.9.1.0 | 379 | 22 | 0.31 s | 10.8 s | 0.04 s | 2.5 s | 22 of 22 |
| 41 | tasty-1.5.3 | 376 | 25 | 0.36 s | 8.6 s | 0.30 s | 2.6 s | 25 of 25 |
| 42 | megaparsec-9.6.1 | 371 | 20 | 0.27 s | 10.9 s | 0.05 s | 2.2 s | 20 of 20 |
| 43 | hspec-discover-2.11.12 | 367 | 12 | 0.14 s | 7.7 s | 0.07 s | 1.8 s | 12 of 12 |
| 44 | tidal-1.9.5 | 356 | 46 | 0.34 s | 21 s | 0.08 s | 3.1 s | 46 of 46 |
| 45 | vector-0.13.2.0 | 351 | 67 | 2.1 s | 24 s | 0.07 s | 1.8 s | 65 of 65 |
| 46 | shake-0.19.8 | 350 | 270 | 0.87 s | 23 s | 0.06 s | 2.6 s | 270 of 270 |
| 47 | darcs-2.18.5 | 349 | 310 | 4.6 s | 82 s | 1.4 s | 7.5 s | 310 of 310 |
| 48 | th-abstraction-0.7.1.0 | 346 | 6 | 0.25 s | 9.0 s | 0.02 s | 2.0 s | 6 of 6 |
| 49 | Agda-2.7.0.1 | 345 | 436 | 14.9 s | 278 s | 2.4 s | 10.5 s | 435 of 435 |
| 50 | fast-logger-3.2.6 | 345 | 15 | 0.14 s | 8.8 s | 0.06 s | 2.3 s | 15 of 15 |

### What nobody can build here

| Reason | Packages | For example |
|---|---|---|
| its Haskell code doesn't compile | 88 | Graphalyze-0.15.0.0 |
| the Haskell code of a package that it needs doesn't compile | 42 | BiobaseXNA-0.11.1.1 |
| a C library is missing | 13 | CV-0.3.7 |
| its C code doesn't compile on a Mac | 6 | Hipmunk-5.2.0.17 |
| its `configure` step fails | 5 | beam-duckdb-0.3.2.0 |
| a library for `pkg-config` is missing | 4 | gi-dbusmenugtk3-0.4.16 |
| cabal refuses its description, which names a module twice | 2 | hat-2.9.4 |
| a C header is missing | 1 | Raincat-1.2.3 |
| a package that it needs can't be built here | 1 | bioinformatics-toolkit-0.10.0 |
| a program is missing, such as `mysql_config` | 1 | cuda-0.11.0.1 |
| cabal can't unpack it | 1 | hackport-0.9.1.0 |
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
- **fhc's times are taken again at the end.** The whole run takes most of a day, in which fhc has got faster. So fhc alone builds all packages once more, with the version that is published
  (`--fhc-times`), again seven at a time. cabal and GHC don't change, and their times are those of the first turn. This second turn isn't through yet: some times are those of versions from
  the hours before.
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
