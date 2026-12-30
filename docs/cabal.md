# cabal

`src/cabal` does what cabal 3.14.1.0 does, 10 to 40 times faster where cabal itself is the slow part: the same install
plan and `plan.json`, the same unit ids, the same calls of GHC and its tools, the same files in `dist-newstyle` and in the
store, the same first configuration file, the same messages.

    blood build fhc.cabal.main.main -o cabal
    cabal build all

On a project of 253 units, with nothing changed, `cabal build all --dry-run` takes 4 ms instead of 160. After a change to
its constraints it takes 44 ms instead of 1680. The rest of a build is GHC's time.

The commands are `build`, `install`, `haddock`, `test`, `bench`, `run`, `repl`, `list-bin`, `exec`, `configure`, `freeze`,
`update`, `sdist`, `check`, `path` and `clean`, also for scripts (`cabal run x.hs`) and for sessions without a project, and
those that need no plan: `init`, `get`, `list`, `info`, `outdated`, `gen-bounds` and `format`. The other commands say that they aren't
supported.

## How it works

A command goes through these parts from top to bottom, but for the solver's log and the messages nothing goes back up.

| Folder | What it does | From the original |
|---|---|---|
| `tool` | command line, targets, messages, one file for each command | `Distribution.Client.Cmd*`, `Setup`, `TargetSelector` |
| `project` | user's and project's settings, packages in the project, git checkouts, scripts | `ProjectConfig`, `ParseUtils`, `ScriptUtils`, `VCS` |
| `syntax` | versions, `.cabal` files, conditions, the way Cabal prints all of these | `Cabal-syntax` |
| `check` | the 139 checks of a package, for `cabal check` and before a package is built | `PackageDescription.Check` |
| `index` | the package index: cache, revisions, directories of archives, `cabal update` with its signatures | `IndexUtils`, `hackage-security` |
| `installed` | GHC's package databases | `InstalledPackageInfo`, `ghc-boot` |
| `solve` | the solver | `cabal-install-solver` |
| `plan` | units, their ids and hashes, `plan.json`, what has to be built | `ProjectPlanning`, `PackageHash`, `ProjectPlanOutput` |
| `units` | downloads, unpacks and builds units, several at once, and puts them into the store | `ProjectBuilding`, `Store`, `FetchUtils` |
| `setup` | configures and builds one component as `Setup.hs` would | the library `Cabal`, `Distribution.Simple` |

The first comment of each file names the modules that it comes from.

**An unchanged project isn't planned again.** `dist-newstyle/cache/fhc-plan` has the last plan with the time and size of
every file that it depends on. If all are as they were, the command starts from there. Next to it, `fhc-settings` has what
the settings were read from: like cabal, the program only says what is odd about them when they have changed.

**A program is asked once about itself, not once in each project.** `ghc --info` and the versions of `ar`, `ld`, `haddock`
and so on take longer than planning. The answers are in `~/.cache/cabal/fhc`, each with the time and size of the program's
file. An answer that also depends on where one asks stays in the project's `dist-newstyle/cache`: that of `/usr/bin/cc` and
its like, which pass the question on to the selected Xcode, and that of links to version managers such as mise and asdf.

**The order of things is part of the result.** The solver takes the first plan that it finds, so goals, versions and flags
are tried in the original's order. Hashes depend on the order of fields. Where the original's order comes from a Haskell
`Map` or from a walk over a graph, the code says so.

**`setup` replaces the process that runs `Setup.hs`.** Only packages with build type `Custom` still have their own one
compiled. The driver (`src/drive`) uses `plan_project` of this folder to plan, and `units` to build what is missing in
the store. A program that wants a whole command calls `fhc.cabal.main.run`; `fhc.cabal.has_command` says whether there is
one for these words.

**fhc can compile in GHC's place.** If `run` gets the path of fhc, it calls `fhc --as-ghc` wherever it would call GHC 9.8.4, except for sessions and documentation.
`Compiler.by_stand_in` puts it there only when a command starts, so names, hashes and messages stay those of GHC.

**GHC's own ghc-pkg and hsc2hs run inside this program** (`src/ghc_pkg`, `src/hsc2hs`), which saves 50 ms for each unit and 230 ms
for each `.hsc` file. A component's `.hsc` files are converted at the same time. `setup/inside.blood` recognises both programs by the
scripts that GHC installs. Any other program in their place is started, and so is hsc2hs itself for a file with a mistake in it.

**Checkouts are packed as `cabal sdist` packs them.** The archive's hash goes into the unit id, so `units/deflate.blood`
gives the same bytes as zlib 1.3.1 at its default level.

**fhc fetches only the commits that are needed** (`project/commits.blood`), without their history, all repositories at the same time and then
their submodules. Of a submodule it takes only the files that the packages' descriptions name, because cabal packs no others, and it leaves out those that no
package names. It says on standard error what it fetches. The ten git packages of Cubix take 1.5 s this way from repositories on the same disk, and a package that has all of
MystenLabs/sui as a submodule takes 3 s from GitHub. fhc keeps the packed packages in
`~/.cache/fhc/checkouts` for all projects, for its driver and for the commands that it leaves to this program (`run` in `tool/main.blood` gets the place). Cloned as
cabal does it are a tag or a branch, whose commit only the server knows, a checkout with a `post-checkout-command`, and what can't be fetched this way, say because git has to
ask for a password. `out/cabal`, this program without fhc, clones everything: there the clones in `dist-newstyle/src` are part of the result.

**C, C++ and assembler files of a component are compiled at the same time**, at most eight for each component, and one after another with
`-j1`. Their messages come in the order of the files.

## Plans like those of other versions

**fhc plans the way the project's own cabal does, from version 3.10.3 to 3.18.2.** All of them choose the same packages, because their solvers work the same way.
[`like.blood`](../src/cabal/plan/like.blood) says where their plans differ:

- 3.10 leaves the compiler's abi out of the names of the store and of the packages in it.
- 3.16 has a unit for each component of a package with a `configure` script, not one for all of it.
- 3.18 gives GHC `-hide-all-packages` everywhere, which changes the names of all packages in the store.

The versions also write the list of Hackage's packages in three layouts. We read them all, while the originals make the list anew. Only the planner knows other versions.
All commands but builds are left to a cabal that isn't 3.14.1.0.

## Tests

`tests/cabal/run.sh` takes 70 seconds on fast cores and doesn't need the original, whose answers are recorded. They depend on the folder's name, because cabal
puts hashes of paths into names and breaks lines at 80 columns. So the tests of all trees work in `/tmp/fhc-cabal-suite`, one tree after the other. It stays there if something
differs.

- `session.py` runs 1281 commands in 26 made-up projects (`cases/`) and compares output, exit status, files, and the calls
  of GHC, `ar`, `ld` and so on. Stand-ins take the place of these programs (`src/cabal/mock.blood`): they answer
  questions as the real ones do, note how they are called, and write small files.
- `plans.py` plans 157 packages from Hackage and compares `plan.json`. They have to lie in the folder `$HACKAGE`, unpacked as `NAME-VERSION/NAME-VERSION`.
- `versions.py CABAL..` plans them with other versions of cabal, which you have to name, and with fhc's driver.
- `update.py` runs `cabal update`, downloads, and projects with parts from the network against a server of its own, which
  also sends files that are damaged, too short, wrongly signed or missing.
- `proxy.py` fetches the same without a proxy, through one that passes only https, and through one that passes only http.
- `lookup.py` runs the commands without a plan in the same way, with small repositories, a user's own package database, archives and
  addresses in the place of names, and git repositories of authors.
- `format.py` writes the `.cabal` files of the 157 packages anew. `format.py --random SEED COUNT` asks the original about others.
- `odd.py` damages `.cabal` files, project files, the user's configuration and options in 900 ways, and compares what is
  refused, in what words, and what is made of the rest. It also builds a package 60 times, each time with other fields and
  options. `odd.py --random SEED COUNT` asks the original about other files.
- `commits.py` plans 20 projects with packages from git through the driver, with this program as fhc runs it, and with whole clones. Plans and packed packages must be
  the same. It makes the repositories itself, among them a server that refuses to give single commits.

`session.py --real` builds seven more projects with the real GHC and Haddock and compares all files (4 minutes).
`packages.py` asks the original, too: it builds 107 packages from Hackage with stand-ins, in one project, with `--tests`
their test suites as well, or with `--store` from their archives into a store.
`hackage.py` also asks the original: it lists all of Hackage in seven ways, describes 300 packages with `info`, and says
how long both took.
`session.py --again CASE` records what the original does; it has to be there then. Programs, index and homes are chosen in
`places.py`. Nothing touches the user's own cabal directories, which are only read.

A new behaviour is best tested by a line in a case's `session`: record it, and see what differs.

## What is different

On purpose:

- Downloads run at the same time, after a failed one too. The messages are in the original's order.
- **Behind a proxy that passes only https, downloads work.** The original asks Hackage at `http://hackage.haskell.org/`, which such a proxy refuses. If the environment names
  proxies (`http_proxy` and so on), ours asks for the same address with `https://` first. That also goes for project files, archives and git repositories.
- C files are compiled at the same time. The original compiles them one after another, whatever `-j` says.
- git never works on another repository than the checkout. The original resets the project's own one if a checkout in `dist-newstyle/src` has lost its `.git`, and
  whatever `GIT_DIR` names in a hook of git.
- A git repository that was just fetched isn't fetched a second time, and checkouts at the right commits not at all. An
  archive that `packages:` names by its address is downloaded once. The original asks for it again in the next run, and in
  each one if the server doesn't name versions.
- An archive in the cache that doesn't match the index is downloaded again. The original says that it will do so, and then
  uses the damaged file.
- `configure` scripts that autoconf has written ask the C compiler many questions at once, because they read `tools/config.site` first
  ([ghc.md](ghc.md#building-ghc-with-it)): the one of `time` takes 4.9 s instead of 8.3 s, that of `network` 2.8 s instead of 5.0 s. They find out
  the same. If the user has a file of their own for this, as `CONFIG_SITE` says, that one is used instead.
- `Setup.hs` is compiled once and then kept until something it depends on changes. The original compiles it before each
  step.
- pkg-config and other tools are only looked for when a package needs them, so a warning about a broken one that nobody
  needs doesn't come.
- For a script, and for a package in the project's root when that isn't the current directory, the original leaves empty
  directories in the current one.
- `list` and `info` print UTF-8 whatever `LANG` says. The original prints `?` for what the user's character set doesn't have.
- `gen-bounds` ignores `nix: True` in the configuration. The original looks for a `shell.nix` then.
- When a server that signs nothing is asked again for its list, it hears which version is at hand. The original sends the
  path of its note about the version instead, so such a server sends the list anew every time.
- After a damaged `01-index.cache`, `01-index.tar.idx` or `noindex.cache` the files are made anew. The original stops in some of these cases.
- The solver gives up after 400 million steps instead of running for hours.
- A change in a file that a project file imports counts at once. The original goes on with what the file said before, until
  another file of the project changes. In the same way a change of `package-dbs` makes it solve anew, and
  `install --ignore-project` always ignores the project.
- If a library was built again at another optimization level and the program that uses it wasn't, the program's search
  path names the directory that the library is in now.
- `setup-config` isn't written, because only `Setup.hs` reads it.

Because it matters little:

- `-v2` and `-v3` say less than the original. The solver's log at `-v3` is the same.
- Errors about files that can't be read or written have other words than GHC's exceptions.
- If a session has several components, they come in the order of their names; the original leaves it to the file system.
- Archives with documentation have their files in the order of names, for the same reason.
- curl fetches everything. The original asks for `http:` addresses itself, and so has other words when it can't connect.

As the original does, although it looks wrong: `clean --save-config` saves nothing, `--haddock-options` has no effect,
`install` never finds the programs in an archive that is given by its address, and a code generator is looked for in the
wrong directory when a test suite of the same package uses it.

## What is missing

`bin/cabal` gives a command that isn't here to the real cabal.

**Left out on purpose**, because hardly anybody would gain from it:

| What | Why |
|---|---|
| `upload`, `report` | The network takes their time, and they need the user's password for Hackage. |
| `fetch` | It waits for the network, too, and `cabal build --only-download` gets what a project needs. |
| `haddock-project` | It starts Haddock for each package, which takes nearly all of the time. |
| `user-config` | One needs it once, after an upgrade of cabal. |
| `man` | It prints cabal's manual page, which isn't about fhc. |
| `v1-build` and all others that begin with `v1-` | They are cabal's old way of working, and it keeps them only for old scripts. |
| packages with `signatures` (Backpack), the build type `Make` | Of the 2,000 most popular packages on Hackage, one has signatures and one has this build type. |
| checkouts with darcs, Mercurial, Subversion and others | Those packages name 153 repositories, and 151 of them are git's. |
| downloads with anything but curl | Every Mac has curl. |
| signed repositories at a `file:` address | Signatures protect what comes through a network. Archives on the own disk work as a `file+noindex:` repository. |
| `--semaphore` | It shares the processors among several GHC processes. fhc has one schedule for the modules of all packages. |

**Not there yet:**

- `build-info.json` and `--report-planning-failure`
- Windows, and other compilers than GHC
