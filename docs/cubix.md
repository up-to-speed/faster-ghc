# Cubix

**Cubix builds in seconds now, so agents wait for its tests instead.** After a change to a function in `Cubix.Language.Info`, the build takes 1.4 s where
cabal took 111 s, but the unit tests still take 17 s. Ten lines in Cubix halve that.

## What agents wait for

The newest commit, c3bb5b14, with its generated languages, all tests and all benchmarks (227 modules, 25 programs), on a MacBook Pro with M4 Max that runs on
battery:

| | fhc |
|---|---|
| Everything, from nothing | 5 to 8 s (3.8 s on a charger of 60 W or more) |
| Nothing changed | 0.01 s |
| `cabal repl cubix`, until it answers | 3.4 s |
| `cabal repl cubix:unit-tests` | 1.9 s |
| Unit tests | 16.8 s |

cabal would take at least five minutes for the first line, because GHC alone takes 291 s and more than 10 GB for one module, `Cubix.Language.Haskell.RawParse`. fhc
makes the same bytes in 1.9 s and 0.8 GB. The module puts each of 450 constructors into one sum type; to show that a constructor belongs there, GHC walks the list
of all 450 and keeps every step as a proof. fhc doesn't keep them. [speed.md](speed.md) compares the other commands with cabal.

## Switch it on

Cubix tracks its `devenv.local.nix`, so the lines that [using.md](using.md) shows go there, in a commit. Every worktree has fhc from then on.

## Halve the tests' time

`dictFor` in `compdata/src/Data/Comp/Dict.hs` turns the list of all dictionaries into a vector each time that it looks one up. That is nearly half of what the unit
tests do. With the vector as a field of the class `All`, each instance makes it once:

```sh
git apply ~/faster-ghc/docs/cubix-dict.patch
```

| Unit tests, 222 examples | Time | Allocated |
|---|---|---|
| As they are | 16.8 s | 90 GB |
| With `-with-rtsopts="-N -qg"` | 13.7 s | 90 GB |
| With the change | 11.6 s | 50 GB |
| With both | 8.8 s | 50 GB |

`-qg` lets one thread collect garbage instead of sixteen, which mostly wait for each other. It goes to the `ghc-options` of the test suites in `cubix.cabal` and
`cubix-sui-move.cabal`, where `-with-rtsopts=-N` is now. No test changes its result.
