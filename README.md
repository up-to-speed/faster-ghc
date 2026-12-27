# faster-ghc

`fhc` builds Haskell projects that use cabal, without the wait. It takes the place of cabal, GHC, the linker, `alex`, `happy`, `hsc2hs`, `ghc-pkg` and `shake`, and is written in
[Blood](https://github.com/anomalyco/blood).

| Without optimization | cabal and GHC 9.8.4 | fhc |
|---|---|---|
| Cubix, 138 modules: first build in a new checkout | 168 s | 5.7 s |
| The same in a new worktree, once another one is built | 168 s | 1 s |
| Function changed in `Cubix.Language.Info`, which most modules need | 111 s | 1.4 s |
| Function added to a module that no other one imports | 7.2 s | 0.2 s |
| GHC 9.8.4 itself, 3,416 modules, with its own build system | not measured yet | 244 s |

**Its compiler is a port of GHC 9.8.4 without optimization.** It writes the same object and interface files, byte for byte, and the same warnings, so its files mix with GHC's.
GHC itself comes out of it [the same to the last byte](docs/ghc.md). GHC still
compiles single modules that ask for `-O` or do something rare, and words some errors. A second compiler is three times as fast but prints no warnings; `FHC_COMPILER=own` chooses it.

**It needs a Mac with Apple silicon and GHC 9.8.4**, whose libraries and runtime system it uses. In projects with another GHC, fhc still does cabal's work and the linking, and that GHC compiles.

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
