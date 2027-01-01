# The most popular packages on Hackage

`tests/packages/popular.py` builds the packages that are downloaded the most, once with fhc and once with cabal and GHC. It measures how long both take, and compares each module's files with
those that GHC makes of it. The program writes the tables below. [popular.csv](popular.csv) has a line about each package.

<!-- written by tests/packages/popular.py report --write -->
**fhc builds 1,634 of the 2,000 most popular packages, half of them more than 52 times as fast as cabal with GHC**, and after a change in one module more than 40 times as fast. **54,886 of the 54,886 modules that were compared have the same files as from GHC, byte for byte**: 1,134 of them with `-O` or `-O2`, all others with `-O0`. Of the other 366, 15 are parts of GHC, 187 have no version for GHC 9.8.4, 160 can't be built with cabal and GHC on this Mac either and 4 are compiled by GHC as a whole.

**Of the next 4,256 packages that were tried, fhc builds 2,598**, and 33,527 of their 33,529 modules have the same files as from GHC. 904 have no version for GHC 9.8.4, 733 can't be built with cabal and GHC on this Mac either, 6 are built by cabal with GHC only, 12 are left to GHC as a whole and 3 are parts of GHC.

**With `-O1`, 74,649 of 74,651 modules have the same files as from GHC.** They are those of 3,941 of these packages, which fhc has built once more with optimization (`fhc build -O1`).

### Files

| Packages | the first 100 | the first 500 | the first 1,000 | the first 2,000 | the first 5,000 | the first 10,000 |
|---|---|---|---|---|---|---|
| built with fhc | 89 | 434 | 832 | 1,557 | 3,401 | 4,092 |
| built with fhc by its cabal, because of a `configure` script or a `Setup.hs` | 6 | 22 | 36 | 77 | 133 | 140 |
| compiled by GHC, because fhc leaves the whole package to it | 0 | 0 | 0 | 4 | 10 | 13 |
| built by the real cabal with GHC, because fhc leaves packages with signatures (Backpack) to them | 0 | 0 | 0 | 0 | 2 | 3 |
| part of GHC, compared with GHC itself | 1 | 5 | 9 | 15 | 18 | 18 |
| no version for GHC 9.8.4 | 2 | 17 | 67 | 187 | 714 | 1,091 |
| neither fhc nor cabal with GHC can build it on this Mac | 2 | 22 | 56 | 160 | 673 | 893 |
| only cabal with GHC builds it | 0 | 0 | 0 | 0 | 5 | 6 |
| not tried yet | 0 | 0 | 0 | 0 | 44 | 3,744 |
| of the first two, built without upper bounds | 0 | 1 | 7 | 45 | 191 | 251 |
| of the first two, built without upper bounds and with mtl 2.2.2 | 2 | 4 | 5 | 11 | 11 | 11 |

| Modules of those built with fhc | the first 100 | the first 500 | the first 1,000 | the first 2,000 | the first 5,000 | the first 10,000 |
|---|---|---|---|---|---|---|
| all, with tests and benchmarks | 8,250 | 20,823 | 35,810 | 55,024 | 80,618 | 88,782 |
| compiled by GHC, because fhc leaves them to it | 4 | 50 | 72 | 124 | 272 | 322 |
| that `ghc -c` refuses by mistake, though `ghc --make` compiles them | 0 | 1 | 1 | 7 | 8 | 8 |
| for which GHC itself writes other files each time, because a splice asks for the time or for random numbers | 0 | 3 | 3 | 7 | 8 | 8 |
| compared with `ghc -c` | 8,246 | 20,769 | 35,734 | 54,886 | 80,301 | 88,415 |
| both files the same, byte for byte | 8,246 | 20,769 | 35,734 | 54,886 | 80,299 | 88,413 |
| of those, the interface also names files of fhc with code that a splice ran (see below) | 100 | 242 | 306 | 442 | 735 | 766 |
| compared with `-O` or `-O2` | 774 | 855 | 957 | 1,134 | 1,394 | 1,396 |
| of those both files the same | 774 | 855 | 957 | 1,134 | 1,394 | 1,396 |
| source files written by `alex`, `happy`, `hsc2hs` and such programs, compared where times were taken | 39 | 160 | 250 | 810 | 811 | 811 |
| of those the same as from the original programs | 39 | 160 | 250 | 810 | 811 | 811 |
| the same but for numbers in names that nobody sees | 0 | 0 | 0 | 0 | 2 | 2 |
| different | 0 | 0 | 0 | 0 | 0 | 0 |

### Times

| 1,666 packages | fhc: half take less than | cabal: half take less than | fhc: 19 of 20 | cabal: 19 of 20 | fhc: all together | cabal: all together | times as fast, half of them more than |
|---|---|---|---|---|---|---|---|
| from nothing | 0.18 s | 9.2 s | 2.3 s | 33 s | 30 min | 398 min | 52 |
| after a change in one module | 0.04 s | 2.1 s | 0.21 s | 5.5 s | 272 s | 71 min | 39 |
| nothing to do | 0.01 s | 0.08 s | 0.01 s | 0.13 s | 10.3 s | 145 s | 15 |

![Build times of 1,666 packages: from nothing, half take cabal less than 9.2 s and fhc less than 0.18 s; after a change in one module, half take cabal less than 2.1 s and fhc less than 0.04 s.](popular.svg)

The processor ran at 3.9 GHz or less for half of these packages and at 3.6 GHz or less for one in ten. A single build on a cool Mac gets up to 4.5 GHz. One package was measured on battery.

Seven packages at a time were built like this. 30 of them, chosen by chance, were timed again one after another, with nothing else running: from nothing half of them then take fhc less than 0.17 s, instead of 0.20 s, and cabal less than 7.7 s, instead of 10.0 s; after a change they take fhc less than 0.03 s, instead of 0.05 s, and cabal less than 1.9 s, instead of 2.2 s.

GHC and cabal come from Nix on this Mac, whose GHC starts the C compiler and the linker through slower scripts. 41 packages, chosen by chance, were also timed with those that ghcup installs: from nothing half of them then take cabal less than 7.8 s, instead of 11.4 s, and after a change less than 1.4 s, instead of 2.4 s. So fhc is 34 and 26 times as fast there, instead of 52 and 43 times.

From nothing, by size:

| Modules | Packages | fhc: half take less than | cabal: half take less than | times as fast: 9 of 10 more than | half more than | 1 of 10 more than |
|---|---|---|---|---|---|---|
| 1 | 113 | 0.07 s | 4.9 s | 36 | 67 | 89 |
| 2 to 3 | 220 | 0.11 s | 7.1 s | 29 | 58 | 80 |
| 4 to 10 | 437 | 0.15 s | 8.1 s | 23 | 52 | 78 |
| 11 to 30 | 495 | 0.20 s | 10.1 s | 20 | 51 | 72 |
| 31 to 100 | 285 | 0.32 s | 16.1 s | 17 | 47 | 73 |
| more than 100 | 99 | 0.90 s | 40 s | 10 | 44 | 71 |

With `--semaphore`, GHC compiles the modules of a component side by side, too. From nothing, half of 87 packages then take cabal less than 12.5 s, instead of 13.6 s without it and 0.31 s with fhc.

### The first 50

| | Package | Downloads | Modules | From nothing: fhc | cabal | After a change: fhc | cabal | Modules with the same files |
|---|---|---|---|---|---|---|---|---|
| 1 | git-annex-10.20250721 | 2,076 | 778 | 12.7 s | 291 s | 1.8 s | 33 s | 778 of 778 |
| 2 | pandoc-3.6 | 1,450 | 282 | 1.8 s | 114 s | 0.11 s | 6.2 s | 282 of 282 |
| 3 | ghc-lib-9.8.5.20250214 | 1,113 | 408 | 2.6 s | 110 s | 0.41 s | 5.4 s | 408 of 408 |
| 4 | ghc-lib-parser-9.8.5.20250214 | 1,070 | 441 | 4.1 s | 161 s | 0.17 s | 10.8 s | 441 of 441 |
| 5 | texmath-0.12.10.1 | 1,041 | 22 | 0.44 s | 23 s | 0.05 s | 3.1 s | 22 of 22 |
| 6 | http2-5.3.10 | 938 | 66 | 0.46 s | 15.1 s | 0.17 s | 3.0 s | 66 of 66 |
| 7 | warp-3.4.8 | 785 | 97 | 0.35 s | 12.7 s | 0.10 s | 4.0 s | 97 of 97 |
| 8 | persistent-sqlite-2.13.3.0 | 759 | 6 | 1.7 s | 13.6 s | 0.21 s | 5.2 s | 6 of 6 |
| 9 | aeson-2.2.3.0 | 716 | 74 | 0.65 s | 28 s | 0.05 s | 10.1 s | 74 of 74 |
| 10 | futhark-0.25.32 | 681 | 357 | 3.5 s | 131 s | 0.11 s | 4.2 s | 357 of 357 |
| 11 | crypton-1.0.4 | 607 | 196 | 3.0 s | 40 s | 0.05 s | 2.8 s | 196 of 196 |
| 12 | vulkan-3.26.4 | 602 | 974 | 7.6 s | 215 s | 0.33 s | 60 s | 974 of 974 |
| 13 | tls-2.1.1 | 600 | 88 | 0.50 s | 18.6 s | 0.10 s | 2.2 s | 88 of 88 |
| 14 | hspec-2.11.12 | 589 | 6 | 0.06 s | 4.8 s | 0.02 s | 0.87 s | 6 of 6 |
| 15 | network-3.2.8.0 | 567 | 34 | 4.6 s | 30 s | 0.53 s | 3.6 s | 34 of 34 |
| 16 | QuickCheck-2.14.3 | 525 | 24 | 0.24 s | 13.7 s | 0.04 s | 4.3 s | 24 of 24 |
| 17 | persistent-2.14.6.3 | 518 | 79 | 0.98 s | 33 s | 0.06 s | 16.7 s | 79 of 79 |
| 18 | lens-5.3.5 | 484 | 100 | 1.4 s | 33 s | 0.06 s | 13.7 s | 100 of 100 |
| 19 | sbv-11.0 | 482 | 375 | 1.9 s | 69 s | 0.06 s | 9.2 s | 375 of 375 |
| 20 | skylighting-0.14.5 | 482 | 165 | 0.28 s | 14.4 s | 0.04 s | 1.1 s | 165 of 165 |
| 21 | haskoin-store-1.5.16 | 464 | 17 | 0.59 s | 17.1 s | 0.08 s | 3.0 s | 17 of 17 |
| 22 | rattletrap-14.1.4 | 463 | 145 | 0.31 s | 24 s | 0.05 s | 2.3 s | 145 of 145 |
| 23 | hspec-core-2.11.12 | 452 | 139 | 0.33 s | 24 s | 0.07 s | 4.8 s | 139 of 139 |
| 24 | haskell-src-exts-1.23.1 | 430 | 20 | 1.1 s | 36 s | 0.04 s | 2.7 s | 20 of 20 |
| 25 | unordered-containers-0.2.20 | 428 | 22 | 0.32 s | 13.0 s | 0.06 s | 2.9 s | 22 of 22 |
| 26 | ghc-9.8.4 | 426 |  |  |  |  |  | part of GHC, compared with GHC itself |
| 27 | conduit-1.3.6.1 | 423 | 19 | 0.29 s | 13.8 s | 0.05 s | 3.1 s | 19 of 19 |
| 28 | cpsa-4.4.6 | 417 | 187 | 0.64 s | 34 s | 0.06 s | 1.7 s | 187 of 187 |
| 29 | hashable-1.4.7.0 | 413 | 10 | 0.27 s | 9.2 s | 0.06 s | 1.6 s | 10 of 10 |
| 30 | ansi-terminal-1.1.3 | 405 | 2 | 0.07 s | 5.2 s | 0.03 s | 1.2 s | 2 of 2 |
| 31 | hlint-3.8 | 404 | 63 | 0.34 s | 17.0 s | 0.06 s | 2.5 s | 63 of 63 |
| 32 | wai-extra-3.1.16 | 404 | 55 | 0.22 s | 16.3 s | 0.07 s | 3.7 s | 55 of 55 |
| 33 | text-2.1.1 | 402 | 55 | 0.85 s | 17.3 s | 0.04 s | 3.1 s | 55 of 55 |
| 34 | yesod-core-1.6.27.1 | 399 | 84 | 0.46 s | 22 s | 0.06 s | 10.6 s | 84 of 84 |
| 35 | egison-5.1.0 | 398 | 59 | 0.46 s | 23 s | 0.04 s | 2.4 s | 59 of 59 |
| 36 | dataframe-0.3.0.1 | 394 | 131 | 0.61 s | 15.3 s | 0.09 s | 2.7 s | 131 of 131 |
| 37 | scientific-0.3.8.0 | 393 | 6 | 0.14 s | 8.3 s | 0.03 s | 1.9 s | 6 of 6 |
| 38 | tagged-0.8.8 | 392 | 2 | 0.08 s | 4.7 s | 0.03 s | 0.78 s | 2 of 2 |
| 39 | http-client-0.7.19 | 390 | 30 | 0.24 s | 11.3 s | 0.12 s | 2.5 s | 30 of 30 |
| 40 | primitive-0.9.1.0 | 379 | 22 | 0.25 s | 10.8 s | 0.03 s | 2.5 s | 22 of 22 |
| 41 | tasty-1.5.3 | 376 | 25 | 0.29 s | 8.6 s | 0.20 s | 2.6 s | 25 of 25 |
| 42 | megaparsec-9.6.1 | 371 | 20 | 0.23 s | 10.9 s | 0.05 s | 2.2 s | 20 of 20 |
| 43 | hspec-discover-2.11.12 | 367 | 12 | 0.12 s | 7.7 s | 0.06 s | 1.8 s | 12 of 12 |
| 44 | tidal-1.9.5 | 356 | 46 | 0.30 s | 21 s | 0.07 s | 3.1 s | 46 of 46 |
| 45 | vector-0.13.2.0 | 351 | 67 | 2.0 s | 24 s | 0.05 s | 1.8 s | 65 of 65 |
| 46 | shake-0.19.8 | 350 | 270 | 0.76 s | 23 s | 0.05 s | 2.6 s | 270 of 270 |
| 47 | darcs-2.18.5 | 349 | 310 | 4.0 s | 82 s | 1.2 s | 7.5 s | 310 of 310 |
| 48 | th-abstraction-0.7.1.0 | 346 | 6 | 0.23 s | 9.0 s | 0.02 s | 2.0 s | 6 of 6 |
| 49 | Agda-2.7.0.1 | 345 | 436 | 11.8 s | 251 s | 1.8 s | 7.5 s | 435 of 435 |
| 50 | fast-logger-3.2.6 | 345 | 15 | 0.14 s | 8.8 s | 0.06 s | 2.3 s | 15 of 15 |

### Modules that differ

| Package | Module | Interface | Object file |
|---|---|---|---|
| large-records-0.4.3 | Test.Record.Sanity.QualifiedImports | same | numbers |
| large-records-0.4.3 | Main | same | numbers |

### What nobody can build here

| Reason | Packages | For example |
|---|---|---|
| its Haskell code doesn't compile | 540 | AERN-Real-0.9.8 |
| the Haskell code of a package that it needs doesn't compile | 193 | ADPfusion-0.6.0.0 |
| a C library is missing | 52 | BerkeleyDBXML-0.7.2 |
| its C code doesn't compile on a Mac | 34 | Hipmunk-5.2.0.17 |
| its `configure` step fails | 17 | Combinatorrent-0.2.2 |
| a program is missing, such as `mysql_config` | 10 | accelerate-llvm-ptx-1.4.0.0 |
| a library for `pkg-config` is missing | 9 | alsa-pcm-0.6.1.1 |
| a C header is missing | 5 | gtk-traymanager-1.0.1 |
| cabal refuses its description, which names a module twice | 5 | Rasenschach-0.1.3.2 |
| no plan fits this Mac | 5 | gitlib-libgit2-3.1.2.1 |
| a package that it needs can't be built here | 2 | bioinformatics-toolkit-0.10.0 |
| error: Gpgme.hsc:10:5: warning: variable length array folded to constant array as an extension [-Wgnu-folding-constant] 10 \| hsc_integral_t (off_t); \| ^~~~~~~~~ | 2 | bindings-gpgme-0.1.8 |
| 0x0005): symbol not found in flat namespace '_vlknzm3zi26zi4zmd3336b21_VulkanziCore11ziOriginallyzuBasedzuOnzuVKzuKHRzusubgroup_zdfxFromCStructPhysicalDeviceSub | 1 | keid-frp-banana-0.1.2.1 |
| Error: .. | 1 | lambdabot-novelty-plugins-5.3.1.2 |
| Error: [Cabal-7125] Failed to build HsHTSLib-1.9.2.2-inplace. Error: [Cabal-7125] Failed to build HsHTSLib-1.9.2.2. | 1 | HsHTSLib-1.9.2.2 |
| Error: [Cabal-7125] Failed to build blucontrol-0.7.1.0 (which is required by test:test from blucontrol-0.7.1.0 and exe:blucontrol from blucontrol-0.7.1.0). | 1 | blucontrol-0.7.1.0 |
| Error: [Cabal-7125] Failed to build fudgets-0.18.4 (which is required by exe:texteditor from fudgets-0.18.4, exe:fudgetclock from fudgets-0.18.4 and others). Co | 1 | fudgets-0.18.4 |
| Error: [Cabal-7125] Failed to build vector-static-0.3.0. Error: [Cabal-7125] Failed to build vector-static-0.3.0. | 1 | vector-static-0.3.0 |
| Error: [Cabal-7554] can't find source for StackTraceDebug in ., build/aarch64-osx/ghc-9.8.4/print-debugger-0.0/noopt/build/autogen, build/aarch64-osx/ghc-9.8. E | 1 | print-debugger-0.0 |
| Error: [Cabal-7620] The program 'c2hs' version >=0.15 is required but it could not be found. Error: [Cabal-7125] Failed to build gntls-0.3.1-a79ea25a. Error: [C | 1 | network-protocol-xmpp-0.5.2 |
| Error: [Cabal-7620] The program 'c2hs' version >=0.15 is required but it could not be found. Error: [Cabal-7125] Failed to build gnutls-0.3.1-inplace. Error: [C | 1 | gnutls-0.3.1 |
| Error: [Cabal-7620] The program 'c2hs' version >=0.15 is required but it could not be found. Error: [Cabal-7125] Failed to build hsshellscript-3.6.4-inplace. Er | 1 | hsshellscript-3.6.4 |
| Error: setup: can't find source for Language/CoCoSpec/AbsCoCoSpec in src, build/aarch64-osx/ghc-9.8.4/ogma-language-cocospec-1.0.6/noopt/build/autogen, build/aa | 1 | ogma-language-cocospec-1.0.6 |
| In file included from cbits/Cbc.cpp:1:0: error: In file included from cbits/coin/CbcModel.hpp:14:0: error: In file included from cbits/coin/CoinWarmStartBasis.h | 1 | limp-cbc-0.3.2.3 |
| aeson-gadt-th-0.2.5.4/README.lhs:1:1: error: `unlit' failed in phase `Literate pre-processor'. (Exit code: 1) \| 1 \| aeson-gadt-th \| ^ Error: [Cabal-7125] Failed | 1 | aeson-gadt-th-0.2.5.4 |
| c2hs: .. not found in: .. . .local/state/cabal/store/ghc-9.8.4-inplace/c2hs-0.28.8-2b7 | 1 | chiphunk-0.1.0.3 |
| cabal can't unpack it | 1 | hackport-0.9.1.0 |
| checking for llvm-config... configure: line 2371: error:: command not found no configure: line 2388: --cppflags: command not found configure: line 2389: --inclu | 1 | llvm-0.5.0.1 |
| error: Undefined symbols for architecture arm64: .., referenced from: _main in Types_hsc_make.o .., referenced from: _main in Typ | 1 | zoovisitor-0.2.7.0 |
| error: unknown argument: '--cpp' `cc' failed in phase `C Compiler'. (Exit code: 1) /nix/store/149bdvyldc5jg3wb1d6klmljn9wwab4i-ghc-9.8.4/bin/ghc returned ExitFa | 1 | layers-game-0.8.0 |
| error: unknown argument: '--cpp' `cc' failed in phase `C Compiler'. (Exit code: 1) Error: [Cabal-7125] Failed to build Gamgine-0.7.0. error: unknown argument: ' | 1 | Gamgine-0.7.0 |
| it refuses this GHC with `#error` | 1 | vacuum-2.2.0.0 |
| its C libraries want another version of each other | 1 | gi-gsk-4.0.9 |
| its description doesn't name a program that it runs, such as `hspec-discover` | 1 | hecc-0.4.1.1 |
| libtorch not found in local cache, installing to .cache/libtorch/2.5.0/macos-arm64/cpu Downloading libtorch from: .. | 1 | libtorch-ffi-2.0.1.8 |
| libtorch not found in local cache, installing to .cache/libtorch/2.9.1/macos-arm64/cpu Downloading libtorch from: .. | 1 | dataframe-hasktorch-0.4.0.4 |
| reflex-process-0.3.3.2/README.lhs:1:1: error: `unlit' failed in phase `Literate pre-processor'. (Exit code: 1) \| 1 \| reflex-process \| ^ Error: [Cabal-7125] Fail | 1 | reflex-process-0.3.3.2 |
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
- **All times of fhc are from one version.** The whole run took most of a day, in which fhc got faster. So fhc alone built all packages once more at the end, with the version that is published
  (`--fhc-times`), five at a time, so that the processor ran as fast as in the first turn. cabal and GHC didn't change, and their times are those of the first turn. Only the 30 packages
  that were timed with nothing else running have times of a version that is five hours older.
- **"A change in one module"** is a comment that is added to a module of the library, always the same one, chosen by chance.
- **Both may use four processors.** cabal compiles the modules of a component one after another unless its user asks for something else; fhc compiles those side by side that don't need
  each other.
- **Both share the machine with other builds.** Several packages are built at the same time on an Apple M4 Max laptop, which slows its processor down when it gets hot. The clock is noted every
  two seconds, and [popular.csv](popular.csv) has its median for each package. That makes the seconds longer than those of a single build on a cool machine, but hardly changes how fhc and cabal
  compare, as the packages above show that were timed with nothing else running.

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
