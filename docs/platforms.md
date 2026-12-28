# Where fhc runs

**fhc runs on Macs with Apple silicon and on Linux, on arm64 and x86-64. With GHC 9.8.4 it compiles by itself on all three, to the same files as GHC.**
With another GHC it does cabal's work, and your GHC compiles: in one process that stays alive, with the modules of all packages side by side. "Nothing to do" takes a hundredth of a second everywhere.

<!-- tests/platforms/run.sh writes this table -->
The table with the results for each machine isn't here yet. These are its rows:
<!-- end of the table -->

- **The example project** (`src/drive/tests/run.sh`) is built, changed, broken, repaired, tested and run in all the ways that fhc has. A check fails if the result, the messages or what is compiled again
  are wrong. With another GHC than 9.8.4, and off macOS on arm64, the checks about fhc's own compilers are left out.
- **Plans** (`tests/cabal`): fhc's answers against those recorded from cabal 3.14.1.0, for 157 packages from Hackage, whole sessions, updates, and damaged files.
- **Errors** (`tests/errors`): what modules and projects with a mistake print, word for word against GHC and cabal.
- **Files** (`tests/ghc`): what `fhc --as-ghc` writes and says, byte for byte against GHC.
- **Generators and tools**: alex, happy, hsc2hs, ghc-pkg, shake and the C preprocessor against the originals.

[packages.md](packages.md) says for each platform how many modules of other people's packages come out as GHC's, byte for byte.

## What fhc does itself on each platform

| | macOS on arm64 | Linux on arm64 | Linux on x86-64 |
|---|---|---|---|
| cabal's commands, plans, `Up to date` | yes | yes | yes |
| Compiling Haskell with GHC 9.8.4 | yes | yes | `-O0`; GHC compiles modules with `-O` |
| Compiling Haskell with other GHCs | GHC | GHC | GHC |
| C preprocessor for Haskell modules | yes | the C compiler | the C compiler |
| Object files | Mach-O | ELF | ELF |
| Linking programs and libraries | yes | the C compiler that GHC calls | the C compiler that GHC calls |
| Packages that no store has | all at once, module by module | the same | the same |
| Splices when code below them has changed | run again only if they can run that code | run again | run again |
| alex, happy, hsc2hs, ghc-pkg, shake | yes | yes | yes |

## Versions of GHC and cabal

| | What fhc does |
|---|---|
| GHC 9.8.4, from ghcup or Nix | everything in the table above |
| GHC 9.6.6, 9.10.3, 9.12.4, 9.14.2 | cabal's work. GHC compiles, in one process that stays alive |
| GHC 9.4.8 | plans, and decides what to build. fhc's helper programs don't compile with it: GHC starts anew for each build, and cabal builds missing packages |
| cabal 3.10.3, 3.12.1, 3.14.1, 3.14.2, 3.16.1, 3.18.2 | the same plan as each of them, all other commands with 3.14.1 itself |

These are the versions that the tests run with. Others from GHC 9.6 on should work like their neighbours.

## Limits

**An Intel Mac can't run fhc**, because Blood makes no programs for it. But GHC for Intel runs on a Mac with Apple silicon, and with that one fhc compiles as for Linux on x86-64: `-O0` by itself, and
the C compiler links.

Messages follow the locale, as GHC's do: where it isn't UTF-8, as in most containers, quotes and bullets are ASCII. fhc keeps all other letters; GHC prints `?` for them. `LANG=C.UTF-8` gives both back
their quotes.

In a container that forbids `unshare`, as Docker's do by default, splices of different packages wait for each other instead of running at the same time.

A project whose GHC compiles for another machine (`with-compiler: aarch64-linux-gnu-ghc`) goes to the real cabal, and fhc says so.

## Set it up on Linux

It needs GHC, `git`, `curl`, `tar`, and to build fhc Clang 16 or newer with lld: the packages `clang` and `lld` on Ubuntu 24.04, `clang-19` and `lld-19` on Debian 12. fhc itself uses only GHC and the C
compiler that GHC calls. Everything else is as on a Mac ([using.md](using.md)):

```sh
git clone -b fhc https://github.com/up-to-speed/faster-ghc ~/faster-ghc
~/faster-ghc/tools/build.sh
```

`tools/get-blood.sh` fetches the Blood compiler for the machine and checks its checksum.

**[Cubix](https://github.com/cubix-framework/cubix) builds from nothing in 57 seconds** in a fresh Debian 12 container on a Mac (arm64), with the 89 packages that it needs. The next build says `Up to date`
after a hundredth of a second, and the unit tests pass. Besides the packages above it needs `zlib1g-dev` and, on a machine without SSH keys for GitHub, this line. Both are the same with cabal.

```sh
git config --global url."https://github.com/".insteadOf git@github.com:
```

## Test a machine

```sh
tests/platforms/run.sh
```

It needs fhc built, and GHC and cabal on PATH. It runs the tests that make sense there, writes the result into `tests/platforms/results`, and the table above from all of these files. A test that has passed
runs again only when fhc or the test changes. For another version of GHC, put that one on PATH first.

## What Windows would take

Nothing works there yet. In the order in which it would have to be done:

1. **fhc itself.** Blood builds programs for Windows on x86-64, still experimental, with Microsoft's linker and `clang.exe`. fhc starts and ends processes the way Unix does, talks to its servers over Unix
   sockets, locks files with `fcntl`, and counts on being able to replace a file that somebody has open. Windows has other ways for each of these.
2. **The helpers** in `helper/` use the package `unix`. On Windows GHC has `Win32` in its place.
3. **One kind of object files, not two.** GHC for Windows has no shared libraries. fhc has GHC compile everything with `-dynamic`, so that the same files serve programs and Template Haskell; there they
   would have to be the static ones, which GHC's own linker loads for splices.
4. **Paths**: drives, `\`, names that differ only in case, the limit of 260 characters, and command lines that are too long for the system and go into files. Unit ids are shorter; `src/cabal` knows them.
5. **Packages with a `configure` script** need MSYS2's shell, which GHC for Windows doesn't bring along.
6. **The own compiler**: Windows' rules for C calls in the generator for x86-64 (four arguments in registers, 32 bytes of room above the return address, ten more registers that a function keeps), names of
   functions from other libraries (`__imp_`), and COFF object files. GHC merges the C code of a module into its object with `ar`, not with a linker.

After steps 1 to 4 GHC could compile behind fhc, as it does with other versions of GHC.
