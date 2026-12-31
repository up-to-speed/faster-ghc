# faster-ghc

`fhc` builds Haskell projects that use cabal, without the wait. It takes the place of cabal, GHC, the linker, `alex`, `happy`, `hsc2hs`, `ghc-pkg` and `shake`, and is written in
[Blood](https://github.com/anomalyco/blood).

| Without optimization | cabal and GHC 9.8.4 | fhc |
|---|---|---|
| Cubix, 138 modules: first build in a new checkout | 166 s | 1.1 s |
| The same in a new worktree, once another one is built | 166 s | 0.15 s |
| Function changed in `Cubix.Language.Info`, which most modules need | 87 s | 0.1 s |
| Function added to a module that no other one imports | 7.6 s | 0.1 s |
| GHC 9.8.4 itself, 3,416 modules, with its own build system | 681 s | 152 s |
| 1,632 of the [2,000 most popular packages](docs/popular.md) on Hackage, each from nothing: half take less than | 9.1 s | 0.18 s |

**Its compiler is a port of GHC 9.8.4**, `-O` and `-O2` included. It writes the same object and interface files, byte for byte, and the same warnings, so its files mix with GHC's.
GHC itself comes out of it [the same to the last byte](docs/ghc.md). GHC still
compiles single modules that do something rare, and words a few rare errors. A second compiler is three times as fast but prints no warnings; `FHC_COMPILER=own` chooses it.

**It needs GHC 9.8.4**, whose libraries and runtime system it uses, on a Mac with Apple silicon or [on Linux](docs/platforms.md). In projects with another GHC, fhc still does cabal's work, and that
GHC compiles.

**To use it**, build it and put `bin` on PATH: [docs/using.md](docs/using.md) says how, and what changes for you.

| To read about | See |
|---|---|
| why builds were slow, and what else we looked at | [docs/research.md](docs/research.md) |
| what a big program in Blood taught us about the language | [docs/blood.md](docs/blood.md) |
| how fhc works, from the driver to the machine code | [docs/design.md](docs/design.md) |
| the exact compiler: its stages, what "the same bytes" means, how far each stage is | [docs/exact.md](docs/exact.md) |
| its warnings and errors, which are GHC's to the letter | [docs/messages.md](docs/messages.md) |
| what makes it fast, and how to measure | [docs/speed.md](docs/speed.md) |
| the tools: cabal, `alex`, `happy`, `hsc2hs`, `ghc-pkg`, `shake`, and GHC's own command line `ghc` | [docs/cabal.md](docs/cabal.md), [alex.md](docs/alex.md), [happy.md](docs/happy.md), [hsc2hs.md](docs/hsc2hs.md), [ghc-pkg.md](docs/ghc-pkg.md), [shake.md](docs/shake.md), [ghc.md](docs/ghc.md) |
| what it has been tried with: the most popular packages, a Stackage snapshot, errors, options of GHC, machines | [docs/popular.md](docs/popular.md), [packages.md](docs/packages.md), [errors.md](docs/errors.md), [flags.md](docs/flags.md), [platforms.md](docs/platforms.md) |
| how to check a change | [docs/testing.md](docs/testing.md) |
