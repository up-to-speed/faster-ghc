# ghc-pkg: the libraries that GHC knows

`src/ghc_pkg` does what ghc-pkg 9.8.4 does: the same commands and options, the same `package.cache` and `.conf` files, the same
messages and exit status. Small commands take 3 to 5 ms instead of 50.

    blood build fhc.ghc_pkg.main -o ghc-pkg
    ghc-pkg --global-package-db=$(ghc --print-libdir)/package.conf.d list

It can take the place of the program that GHC's script `ghc-pkg-9.8.4` starts. The script names the global database. `bin/tools/ghc-pkg` is such a script for ours ([using.md](using.md#the-compiler-and-the-tools-without-cabal)).

| Command | original | ours |
|---|---|---|
| `init` | 50 ms | 3 ms |
| `describe base`, `dump` of GHC's 37 units | 51 ms | 4 ms |
| `dump` of a store with 240 units | 270 ms | 30 ms |
| `recache` of that store | 229 ms | 40 ms |
| `check` of that store | 364 ms | 47 ms |

These are medians of 15 runs of an optimized build on an M4 Max. The original gets past its start after 45 ms.

## How it works

A database is a directory with a file for each unit and a cache. The cache has two parts: what GHC needs, and all fields of the
units, for ghc-pkg. Commands that only read take the units from the cache if no file is newer. `register`, `recache` and the
like lock the database, read it, change it and write files and cache under another name before they put them in place. The lock is
the one of programs compiled by GHC (`src/haskell/lock.blood`: `fcntl` on Linux, `flock` on macOS), so ours and the original wait for each other.

The order of the units in the cache is the order in which the file system lists the files; a unit that is new or changed comes
first. The port keeps both, so it reads directories with `std.os.list_dir`, which doesn't sort.

| File | What it does | in the original |
|---|---|---|
| `main.blood`, `run.blood` | command line, messages, exit status | `Main.hs` |
| `database.blood`, `read_database.blood` | which databases count, locks, reading them | `getPkgDatabases`, `readParseDatabase` |
| `change.blood` | writing files and the cache | `changeDB`, `updateDBCache`, `GHC.Unit.Database` |
| `check.blood` | what is wrong with a unit | `validatePackageConfig`, `checkConsistency` |
| `commands.blood`, `show.blood`, `wanted.blood`, `paths.blood` | the commands, `*` in names, `${pkgroot}` | |
| `text.blood`, `unit.blood`, `values.blood`, `license.blood`, `spdx.blood` | a unit's fields: reading, writing, complaints | `Distribution.InstalledPackageInfo` |
| `cache.blood` | the bytes of `package.cache` | `GHC.Unit.Database` |

`tools/gen_spdx.py` makes `spdx.blood`, the licenses and exceptions that Cabal knows.

`Start.answer` runs a command inside another program: it gets the arguments, the environment and the input, and gives back what
would be printed. The caller keeps a `Memory` of the files that were read, so that a store with 200 units isn't read again for
each new one. Our cabal uses this instead of starting ghc-pkg (`src/cabal/setup/inside.blood`).

## Tests

`tests/ghc_pkg/run.sh` compares 516 commands with recorded results: all commands and options, stacks of databases, old single-file
databases, broken files and caches, files that can't be read or written. Then 24 programs register a unit in one database at the same time, and
one more waits for a program that has locked it. `--random` uses both programs on GHC's own database, on
150 random units and on 300 files with mistakes in them.

## What is different

- `register -` reads its input before it looks at the databases.
- Ours looks for units again once it has the lock. The original goes on with those that it saw before, if one of them was newer than the
  cache, and so forgets a unit that another program registered while it waited.
- Without `HOME` there is no user database; the original asks the system for the home directory.
- An unfinished string at the very end of a file makes the original stop with an error of its own; the port says what is wrong.
