# faster-ghc

`fhc` builds Haskell projects that use cabal, without the wait. It takes the place of cabal, GHC, the linker, `alex`, `happy`, `hsc2hs`, `ghc-pkg` and `shake`, and is written in
[Blood](https://github.com/anomalyco/blood).

| our second project (74 modules, six programs) | cabal and GHC | cabal and GHC with `-O0` | fhc |
|---|---|---|---|
| First build of the project's own packages | 511 s | 59 s | 0.3 s |
| Type changed in a module most others use | 206 to 270 s | not measured | 0.18 s |

fhc has two compilers. The fast one compiles most projects at 0.9 million lines a second. The exact one is a port of GHC 9.8.4 that writes the same object and interface files as
`ghc -O0`, byte for byte, so its files mix with GHC's. GHC still compiles what neither can, and words every error message.

**To use it**, build it and put `bin` on PATH: [docs/using.md](docs/using.md) says how, and what changes for you.

| To read about | See |
|---|---|
| why builds were slow, and what else we looked at | [docs/research.md](docs/research.md) |
| how fhc works, from the driver to the machine code | [docs/design.md](docs/design.md) |
| the exact compiler: its stages, what "the same bytes" means, how far each stage is | [docs/exact.md](docs/exact.md) |
| its warnings, which are GHC's to the letter | [docs/messages.md](docs/messages.md) |
| what makes it fast, and how to measure | [docs/speed.md](docs/speed.md) |
| the tools: cabal, `alex`, `happy`, `hsc2hs`, `ghc-pkg`, `shake`, and GHC's own command line `ghc` | [docs/cabal.md](docs/cabal.md), [alex.md](docs/alex.md), [happy.md](docs/happy.md), [hsc2hs.md](docs/hsc2hs.md), [ghc-pkg.md](docs/ghc-pkg.md), [shake.md](docs/shake.md), [ghc.md](docs/ghc.md) |

To check a change, run `. tools/env.sh`, `blood check src`, and the tests of the part you changed: each folder in `tests` has a script that compares with the original.
