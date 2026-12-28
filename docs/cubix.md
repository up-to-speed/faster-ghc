# Cubix

**Cubix builds in one to three seconds now, so agents wait for its tests instead.** 27 lines in Cubix bring its unit tests from 21 to 2.5 s.

## What agents wait for

The newest commit, c3bb5b14, with its generated languages, on a MacBook Pro with M4 Max that did nothing else. While the battery is low or empty, macOS lowers the clock, and builds take two to three times as long.

| fhc, in seconds | From nothing (modules) | Function changed in `Cubix.Language.Info` | Function added there | Type changed there | Function added to a module that no other one imports |
|---|---|---|---|---|---|
| `cabal build` | 1.1 (138) | 0.10 | 0.10 | 0.10 | 0.13 |
| `cabal build cubix-sui-move` | 2.2 (162) | 0.22 | 0.16 | 0.17 | 0.12 |
| `cabal build cubix-examples` | 2.0 (149) | 0.23 | 0.20 | 0.18 | 0.07 |
| `cabal build cubix-benchmarks:mainbench` | 1.6 (139) | 0.14 | 0.18 | 0.15 | 0.65 |
| both test suites, built only | 1.3 (154) | 0.19 | 0.17 | 0.17 | 0.12 |

Everything at once, tests and benchmarks included, takes 3.3 s (227 modules, 25 programs), and less than 0.4 s after such an edit. If nothing changed, fhc answers after 0.01 s. `cabal repl cubix` answers after 3.4 s,
`cabal repl cubix:unit-tests` after 1.9 s.

**One generated module takes GHC five minutes and 10 GB of memory: `Cubix.Language.Haskell.RawParse`.** fhc makes the same bytes in 1.9 s and 0.8 GB. The module puts each of 450
constructors into one sum type; to show that a constructor belongs there, GHC walks the list of all 450 and keeps every step as a proof. fhc doesn't keep them.

[speed.md](speed.md) compares the commands with cabal.

## Make the tests eight times as fast

```sh
git apply path/to/faster-ghc/docs/cubix-tests.patch
```

The patch does two things:

- **It runs the examples side by side.** hspec runs them one after another unless a spec asks for more, so 15 of 16 processors were idle. `test/SpecHook.hs`, which hspec-discover finds by
  its name, asks for it.
- **It builds each table of dictionaries once.** `dictFor` in `compdata/src/Data/Comp/Dict.hs` turned the list of all dictionaries into a vector whenever it looked one up: nearly half of
  the tests' work. Now the vector is a field of the class `All`.

| Unit tests of `cubix`, 222 examples | Time |
|---|---|
| As they are | 21.3 s |
| Side by side | 3.8 s |
| With the tables too, which is the patch | 2.5 s |
| With `-with-rtsopts="-N8 -A64m -n4m"` in place of `-N` as well | 2.1 s |

The tests of `cubix-sui-move` take 0.3 s instead of 2.7 s. No example changes its result.

## Switch it on

Cubix tracks its `devenv.local.nix`, so the lines that [using.md](using.md) shows go there, in a commit. Every worktree has fhc from then on. `CLAUDE.md` lists the build commands: a
line there that they take 1 to 3 seconds keeps agents from waiting out of habit.

## In a new worktree, take the environment of another one

fhc has a new worktree ready in 0.2 s, but its first `devenv shell` takes 9 to 14 s, because Nix evaluates the environment again for each folder. Without a network it took 5 minutes:
devenv asks three servers for files that only this folder has. Later starts take 0.2 s. If the tool that makes your worktrees can run a command in each new one, let it be
`devenv shell -- cabal build`: then both are ready when the agent begins.

The environment is the same everywhere, so an agent can use that of a worktree that has one:

```sh
cd path/to/cubix && devenv shell -- sh -c 'cd path/to/new-worktree && cabal build'
```

Only Cubix's own scripts, such as `gen-sui-mod`, need the worktree's environment: they write to the folder that `DEVENV_ROOT` names.

## On macOS 27, the tests of C need Apple's gcc

Inside `devenv shell` on macOS 27.3, `cubix:unit-tests` stops at its first C file, and 18 of the 76 tests in `cubix:cfg-test` fail. That has nothing to do with the compiler: the tests start
`gcc`, `devenv.nix` asks for version 11, and macOS doesn't let that one start (`dyld: duplicate LC_RPATH`). With Apple's `gcc` all tests pass:

```sh
devenv shell -- sh -c 'env -u DEVELOPER_DIR -u SDKROOT PATH=/usr/bin:$PATH cabal test cubix:unit-tests cubix:cfg-test'
```
