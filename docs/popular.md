# The most popular packages on Hackage

`tests/packages/popular.py` builds the packages that are downloaded the most, once with fhc and once with cabal and GHC. It measures how long both take, and compares each module's files with
those that GHC makes of it. The program writes the tables below. [popular.csv](popular.csv) has a line about each package.

<!-- written by tests/packages/popular.py report --write -->
**fhc builds 877 of the 2,000 most popular packages.** **24,453 of the 24,455 modules that were compared have the same files as from GHC, byte for byte**: 821 of them with `-O` or `-O2`, all others with `-O0`. Of the other 1,123, 16 are parts of GHC, 39 have no version for GHC 9.8.4, 9 can't be built with cabal and GHC on this Mac either and 1,059 have not been tried yet.

### Files

| Packages | the first 100 | the first 500 | the first 1,000 | the first 2,000 | the first 3,000 |
|---|---|---|---|---|---|
| built with fhc | 88 | 415 | 517 | 857 | 857 |
| built with fhc by its cabal, because of a `configure` script or a `Setup.hs` | 5 | 16 | 17 | 20 | 20 |
| part of GHC, compared with GHC itself | 1 | 6 | 10 | 16 | 18 |
| no version for GHC 9.8.4 | 1 | 3 | 10 | 39 | 74 |
| neither fhc nor cabal with GHC can build it on this Mac | 1 | 2 | 3 | 9 | 9 |
| not tried yet | 4 | 58 | 443 | 1,059 | 2,022 |
| of the first two, built without upper bounds | 0 | 0 | 0 | 5 | 5 |
| of the first two, built without upper bounds and with mtl 2.2.2 | 1 | 1 | 1 | 1 | 1 |

| Modules of those built with fhc | the first 100 | the first 500 | the first 1,000 | the first 2,000 | the first 3,000 |
|---|---|---|---|---|---|
| all, with tests and benchmarks | 8,059 | 18,375 | 19,597 | 24,531 | 24,531 |
| compiled by GHC, because fhc leaves them to it | 5 | 51 | 52 | 69 | 69 |
| that `ghc -c` refuses by mistake, though `ghc --make` compiles them | 0 | 1 | 1 | 1 | 1 |
| for which GHC itself writes other files each time, because a splice asks for the time or for random numbers | 0 | 2 | 2 | 5 | 5 |
| compared with `ghc -c` | 8,054 | 18,320 | 19,541 | 24,455 | 24,455 |
| both files the same, byte for byte | 8,054 | 18,320 | 19,539 | 24,453 | 24,453 |
| compared with `-O` or `-O2` | 774 | 783 | 784 | 821 | 821 |
| of those both files the same | 774 | 783 | 784 | 821 | 821 |
| the same but for numbers in names that nobody sees | 0 | 0 | 0 | 0 | 0 |
| different | 0 | 0 | 2 | 2 | 2 |


### The first 50

| | Package | Downloads | Modules | From nothing: fhc | cabal | After a change: fhc | cabal | Modules with the same files |
|---|---|---|---|---|---|---|---|---|
| 1 | git-annex-10.20250721 | 2,076 | 778 |  |  |  |  | 778 of 778 |
| 2 | pandoc-3.6 | 1,450 | 282 |  |  |  |  | 282 of 282 |
| 3 | ghc-lib-9.8.5.20250214 | 1,113 | 408 |  |  |  |  | 408 of 408 |
| 4 | ghc-lib-parser-9.8.5.20250214 | 1,070 | 441 |  |  |  |  | 441 of 441 |
| 5 | texmath-0.12.10.1 | 1,041 | 22 |  |  |  |  | 22 of 22 |
| 6 | http2-5.3.10 | 938 | 66 |  |  |  |  | 66 of 66 |
| 7 | warp-3.4.8 | 785 | 97 |  |  |  |  | 97 of 97 |
| 8 | persistent-sqlite-2.13.3.0 | 759 | 6 |  |  |  |  | 6 of 6 |
| 9 | aeson-2.2.3.0 | 716 | 74 |  |  |  |  | 74 of 74 |
| 10 | futhark-0.25.32 | 681 | 357 |  |  |  |  | 357 of 357 |
| 11 | crypton-1.0.4 | 607 | 196 |  |  |  |  | 196 of 196 |
| 12 | vulkan-3.26.4 | 602 | 974 |  |  |  |  | 973 of 973 |
| 13 | tls-2.1.1 | 600 | 88 |  |  |  |  | 88 of 88 |
| 14 | hspec-2.11.12 | 589 | 6 |  |  |  |  | 6 of 6 |
| 15 | network-3.2.8.0 | 567 | 34 |  |  |  |  | 34 of 34 |
| 16 | QuickCheck-2.14.3 | 525 | 24 |  |  |  |  | 24 of 24 |
| 17 | persistent-2.14.6.3 | 518 | 79 |  |  |  |  | 79 of 79 |
| 18 | lens-5.3.5 | 484 | 100 |  |  |  |  | 100 of 100 |
| 19 | sbv-11.0 | 482 | 375 |  |  |  |  | 375 of 375 |
| 20 | skylighting-0.14.5 | 482 | 165 |  |  |  |  | 165 of 165 |
| 21 | haskoin-store-1.5.16 | 464 | 17 |  |  |  |  | 17 of 17 |
| 22 | rattletrap-14.1.4 | 463 | 145 |  |  |  |  | 145 of 145 |
| 23 | hspec-core-2.11.12 | 452 | 139 |  |  |  |  | 139 of 139 |
| 24 | haskell-src-exts-1.23.1 | 430 | 20 |  |  |  |  | 20 of 20 |
| 25 | unordered-containers-0.2.20 | 428 | 22 |  |  |  |  | 22 of 22 |
| 26 | ghc-9.8.4 | 426 |  |  |  |  |  | part of GHC, compared with GHC itself |
| 27 | conduit-1.3.6.1 | 423 | 19 |  |  |  |  | 19 of 19 |
| 28 | cpsa-4.4.6 | 417 | 187 |  |  |  |  | 187 of 187 |
| 29 | hashable-1.4.7.0 | 413 | 10 |  |  |  |  | 10 of 10 |
| 30 | ansi-terminal-1.1.3 | 405 | 2 |  |  |  |  | 2 of 2 |
| 31 | hlint-3.8 | 404 | 63 |  |  |  |  | 63 of 63 |
| 32 | wai-extra-3.1.16 | 404 | 55 |  |  |  |  | 55 of 55 |
| 33 | text-2.1.1 | 402 | 55 |  |  |  |  | 55 of 55 |
| 34 | yesod-core-1.6.27.1 | 399 | 84 |  |  |  |  | 84 of 84 |
| 35 | egison-5.1.0 | 398 |  |  |  |  |  | not tried yet |
| 36 | dataframe-0.3.0.1 | 394 | 131 |  |  |  |  | 131 of 131 |
| 37 | scientific-0.3.8.0 | 393 | 6 |  |  |  |  | 6 of 6 |
| 38 | tagged-0.8.8 | 392 | 2 |  |  |  |  | 2 of 2 |
| 39 | http-client-0.7.19 | 390 | 30 |  |  |  |  | 30 of 30 |
| 40 | primitive-0.9.1.0 | 379 | 22 |  |  |  |  | 22 of 22 |
| 41 | tasty-1.5.3 | 376 | 25 |  |  |  |  | 25 of 25 |
| 42 | megaparsec-9.6.1 | 371 | 20 |  |  |  |  | 20 of 20 |
| 43 | hspec-discover-2.11.12 | 367 | 12 |  |  |  |  | 12 of 12 |
| 44 | tidal-1.9.5 | 356 | 46 |  |  |  |  | 46 of 46 |
| 45 | vector-0.13.2.0 | 351 | 67 |  |  |  |  | 65 of 65 |
| 46 | shake-0.19.8 | 350 | 270 |  |  |  |  | 270 of 270 |
| 47 | darcs-2.18.5 | 349 | 310 |  |  |  |  | 310 of 310 |
| 48 | th-abstraction-0.7.1.0 | 346 | 6 |  |  |  |  | 6 of 6 |
| 49 | Agda-2.7.0.1 | 345 | 436 |  |  |  |  | 435 of 435 |
| 50 | fast-logger-3.2.6 | 345 | 15 |  |  |  |  | 15 of 15 |

### Modules that differ

| Package | Module | Interface | Object file |
|---|---|---|---|
| atomic-primops-0.8.8 | Data.Atomics | same | different |
| atomic-primops-0.8.8 | Data.Atomics.Counter | same | different |

### What nobody can build here

| Reason | Packages | For example |
|---|---|---|
| its Haskell code doesn't compile | 4 | clash-systemverilog-0.6.5 |
| its C code doesn't compile on a Mac | 2 | free-game-1.2 |
| cabal can't unpack it | 1 | hackport-0.9.1.0 |
| cabal refuses its description, which names a module twice | 1 | splot-0.3.14 |
| it refuses this GHC with `#error` | 1 | vacuum-2.2.0.0 |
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
- **All that a package needs is there before the clock starts.** cabal gets the packages that fhc has built, in a package database with nothing else, so both read the same files.
- **Programs that make source files are there, too.** For cabal they are built with optimization, as it does by default. fhc has `happy`, `alex` and `hsc2hs` inside.
- **Both make shared code only**, as fhc does. That is to cabal's advantage: by default it has GHC make each module's code twice, for shared and for static libraries.
- **A package with a `configure` script or a `Setup.hs` of its own** is built by fhc's cabal, which does what the real one does, with fhc in the place of `ghc`. Both build it as cabal does by
  default then: for shared and static libraries, and with `-O2` if its description asks for that. Both take what it needs from one store.
- **"A change in one module"** is a comment that is added to a module of the library, always the same one, chosen by chance.
- **Both may use four processors.** cabal compiles the modules of a component one after another unless its user asks for something else; fhc compiles those side by side that don't need
  each other. Four packages are built at the same time, on an Apple M4 Max. Its clock is noted all the time: 4.5 GHz while one core is busy, 4 GHz while several are. Times that were taken
  at a lower one don't count.
- **cabal's times are taken once.** They don't depend on fhc. After a change in fhc, only its own builds are measured again.

## How failures are checked

cabal and GHC try each package that fhc can't build, first with the other packages that fhc has built, and from nothing if they fail for another reason or not at all. "Can't be built with cabal and
GHC on this Mac either" means that the package's code doesn't compile with GHC 9.8.4, or that it needs a C library that neither Nix nor Homebrew has for macOS.

## How the files are compared

GHC compiles each module that fhc has compiled again, with `ghc -c`, the same options, and the interfaces that fhc has written for the modules that it imports. Both files, `.hi` and `.o`, have to
be the same in every byte. [packages.md](packages.md) says more about that.

- **Why not with the files that `cabal build` leaves:** one run of `ghc --make` numbers local names on from module to module, so its object files depend on what it has compiled before.
- **Source files have the names that cabal gives them,** such as `./Data/Shape.hs` for a package that doesn't name a folder for its sources. These names go into the object files, but `ghc -c`
  alone would write `Data/Shape.hs`. So the comparison calls GHC's own functions from a small program, `tests/packages/forks.hs`, which passes the name on as it is.
- **Programs and shared libraries aren't compared.** `fhc build` links programs with a linker of its own, so they differ from what Apple's `ld` makes, and it links a package's library only
  for programs that aren't its own ([design.md](design.md)). The `cabal` and `ghc` in fhc's `bin` leave that to `ld`, as the originals do.
- **GHC compiles a module once.** The hashes of files that turned out to be GHC's are kept. A later version of fhc is compared with them, and GHC gets only the modules whose files have changed.
