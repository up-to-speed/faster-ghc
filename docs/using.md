# Using fhc in a project

`fhc` builds Haskell projects that use cabal. Put its `bin` directory first on PATH, and everyone
who types `cabal build` or `cabal test` there, agents included, waits a second instead of minutes.

Cubix, with the commands its agents use (138 modules, without optimization, on a 16-core Mac):

| | cabal and GHC 9.8.4 | fhc |
|---|---|---|
| First build in a new checkout | 166 s | 1.1 s |
| The same in a new worktree, once another one is built | 166 s | 0.15 s |
| Function changed in its core module, which most others need | 87 s | 0.1 s |
| Function added to a module that no other one imports | 7.6 s | 0.1 s |
| Nothing changed | 0.16 s | 0.01 s |

**A project that asks for optimization gains more.** Another one of ours, 74 modules with `-O2`, takes 511 s with cabal, 59 s with cabal and `-O0`, and 1.2 s with fhc, which ignores
`-O2`. The times of all commands are in [speed.md](speed.md).

The very first build takes up to 3 s more, once: fhc reads the interfaces of all packages, which takes 0.4 s if you only use those of GHC, and compiles a helper program if a module has
splices. When packages change later, it reads only the new ones, which takes 0.1 to 0.5 s.

## Build fhc

You need GHC 9.8.4 with its libraries, from Nix, ghcup or anywhere else, and a Mac with Apple silicon and Apple's Command Line Tools, or [Linux](platforms.md) with a C compiler. With another GHC, that
one compiles ([below](#which-compiler-compiles-your-project)).

```sh
git clone -b fhc https://github.com/up-to-speed/faster-ghc ~/faster-ghc
~/faster-ghc/tools/build.sh
```

The script fetches the Blood compiler into `.toolchain` and builds `out/fhc`, in about two minutes. `bin/cabal` and `bin/fhc` start that program. Nothing gets installed.
After a `git pull`, run the script again. If you forget it and fhc has become slower for that reason, `bin/cabal` says so.

## Switch it on for one project

`bin/cabal` stands in for cabal. It gives `build`, `test`, `run`, `bench`, `repl`, `list-bin` and `clean` to
fhc, and every other command to fhc's own port of cabal or to the real one, which it finds further along PATH.

**With devenv**, add this to `devenv.local.nix` next to `devenv.nix`, or create that file. devenv reads it by itself, also when direnv
calls it:

```nix
{ ... }: {
  enterShell = ''
    if [ -d "$HOME/faster-ghc/bin" ]; then
      export PATH="$HOME/faster-ghc/bin:$PATH"
    fi
  '';
}
```

**For worktrees, commit it.** Conductor and the like make a new worktree for each agent, and that has only what git tracks. Cubix tracks its
`devenv.local.nix`, so commit the change there. Projects made by `devenv init` keep that file out of git: put the lines into `devenv.nix` instead.
On a machine without fhc they do nothing.

**Without devenv**, put the same `export` line in the project's `.envrc`, or type it in the shell
that starts the agent.

To check, run `devenv shell -- which cabal`: it should print the path of `faster-ghc/bin/cabal`.

**Tell the agents**, or they go on as if builds were slow: with builds in the background, `sleep`, and as few builds as possible. One line in `CLAUDE.md` or `AGENTS.md` does it:

```
`cabal build` takes 1 to 3 seconds here. Run it in the foreground after every change; never sleep or poll for it.
```

## Switch it off

Delete the `export` line. To use the real cabal for a single command, set `FHC=off`:

```sh
FHC=off cabal build all
```

The two don't disturb each other. fhc keeps its files in `dist-newstyle/fhc`, so the first real
`cabal build` after a switch continues where cabal left off. It only links the programs again, because
fhc puts links to its own in their places.

## What changes for you

Messages, exit codes and test logs follow cabal's and GHC's format. These things are different:

### Programs aren't optimized

- **fhc ignores `-O` settings in `.cabal` and project files**, because optimizing takes most of a build's time. Pass `-O1` if you want it. Results for `-O0` and `-O1` are
  kept side by side. A module of your project whose source asks for it (`{-# OPTIONS_GHC -O2 #-}`) is optimized in any case. So is a component whose `ghc-options` name the plugin
  of `inspection-testing`, which tests what the optimizer makes of the code; its project gets optimized packages from the start.
- **fhc ignores settings for files that it doesn't make**: `library-profiling`, `static`, `shared`, `library-for-ghci`, `split-sections`, `executable-stripping`, `library-stripping`,
  `build-info` and `documentation`. It follows the others in project files, in `~/.config/cabal/config` and on the command line, such as `test-options`, `extra-include-dirs` or
  `alex-options`.
- **Packages that no store has are built twice**, for example those of a new commit in `cabal.project`. First fhc builds them without optimization, so that your project can go on
  after seconds. Then another process builds them with the optimization that cabal would give them, and as soon as all are there, the next build uses those. On a machine that has only GHC,
  the first build of Cubix with its 89 packages takes 8 s, the optimized ones are ready 26 s later, and then its unit tests take 20 s instead of 200. cabal and GHC need more than
  5 minutes to get there. `FHC_PACKAGES=optimized` waits for the optimized ones from the start, which suits CI, and `FHC_PACKAGES=plain` leaves it at the first ones.
- **fhc keeps the packages that it builds in `~/.cache/fhc`.** It uses those in cabal's store too, but never writes there. With `FHC_PACKAGES=cabal` the real cabal builds the missing ones, into
  its own store.
- **Programs run on this machine only**, because they load all their packages as one library from `~/.cache/fhc/bundles`. For a program to give away, use `FHC=off cabal install`.
  Another process makes that library after a project's first build, and the next build that links something uses it. Until then programs take 0.2 s to start, and
  from then on 0.02 s. The library takes 100 MB, or 280 MB if a package needs GHC's own
  library, once with `-threaded` and once without. Each project keeps a clone of it, which takes no space, so that its programs go on working if you delete the cache.
  `FHC_BUNDLE=off` does without.
- **A new program's first start takes 0.1 to 0.4 s longer**, because macOS searches it for malware. According to
  [nextest's guide](https://nexte.st/docs/installation/macos/), macOS leaves that out for programs that your terminal starts, if you allow the terminal
  under System Settings > Privacy & Security > Developer Tools. fhc never changes that setting: whether you trust all that you start there is up to you.

### Modules are compiled only when something they see has changed

- **What one worktree has compiled serves in the others**, and again when you come back to an earlier version of a file. fhc keeps
  what the exact compiler (see below) makes of each module in `~/.cache/fhc/modules`, and takes it wherever the module has the same text and options
  and nothing has changed that it uses. You see the module's warnings again, but no line that says `Compiling`, unless it had warnings here before and has none now. A splice that reads a file and doesn't tell GHC so
  (`addDependentFile`) runs in every worktree. `FHC_SHARE=off` does without all this.
- **fhc compiles modules again that GHC wrongly leaves alone**: those that see a changed COMPLETE pragma, annotation of a module, `OVERLAPPABLE` or the like on an instance,
  fixity of a pattern synonym or associated type, or associated type in an instance next to its class. The same goes for a name in `reexported-modules` that now stands for another module of
  the same package. After such a change, `ghc --make` and cabal can build what wouldn't compile from nothing. Nor does GHC notice a changed header that the C code of a `capi` import includes, or a new
  header that now comes before the one that a module included.
  After a new DEPRECATED pragma or a change of `-W` options they don't bring the warnings about compiled modules up to date; fhc does.

### Other tools get their answers sooner

- **Haskell Language Server answers in seconds**, in editors and for agents that look things up with it. For the first file of each component it asks cabal for a session, and the
  real cabal has GHC build everything below that component first. In a new worktree of Cubix, the first file of `cubix-sui-move` took 4 min 47 s until the language server could
  begin; with fhc it takes 11 s, and 1 s if another worktree is built already. Checking the file itself takes as long as before.
- **`cabal repl` starts in seconds**, because GHCi loads what fhc has compiled and interprets only a program's main module. Of a compiled module it shows just the
  exports: `:load *Module` interprets that module and shows all of it. The real cabal opens sessions with several components.
- **`cabal typecheck` is new.** It reports type errors without producing programs. (`fhc check` is
  the same; `cabal check` stays what it was.)
- **Programs, test logs and sources are where cabal puts them**, so scripts that look there find them: links to the programs and the logs of test suites in
  `dist-newstyle/build/…`, the plan in `dist-newstyle/cache/plan.json`, and what comes from git in `dist-newstyle/src`. There the folders are called
  `cubix-0.8.0`; cabal's own names end in a hash.
- **`ghc`, `ghci` and `doctest` find the project's packages after a build** if the project says `write-ghc-environment-files: always`, as they do after cabal's.
- **hiedb, weeder and stan find their `.hie` files** where `ghc-options: -fwrite-ide-info -hiedir=.hie` puts them, or without `-hiedir` where cabal does: in
  `extra-compilation-artifacts/hie` in the component's folder of `dist-newstyle/build`. They say the same as GHC's ([hie.md](hie.md)).
- **The output of each test suite stays in one piece.** Suites run at the same time, as with cabal, but cabal mixes their lines. In a terminal fhc runs them one after another, so that
  each has it to itself; `| cat` makes them run at once there, too.

### Builds use memory and disk space within limits

- **A build may use half of the machine's memory**, and at most 16 GB. A splice that allocates
  for ever ends with an error that names its module, and doesn't freeze your Mac. `FHC_MEMORY=32` allows
  32 GB. Programs you run have no limit, and neither do packages that the real cabal builds.
- **A process stays behind** after a build, so the next one can start where it left off. It belongs to
  the project and exits after 20 minutes without work. The one that runs Template Haskell takes 150 MB, and up to
  2 GB in a big project after many edits of a module that all others need; then a new one takes its place. At most eight of these run at once, for all worktrees together.
  GHC, if the project needed it, takes 0.6 to 4 GB while it works and half of that afterwards. At most
  three GHC processes run at once. `FHC_SERVER=off` does without them.
- **Two builds of a project take turns.** The second one says that it waits. Builds in other worktrees don't wait for each other.
- **`~/.cache/fhc` holds what all projects share** (or `$FHC_CACHE`), and you may delete it: the next build makes again what it needs. It has the packages that fhc has built,
  at most four of the libraries described above, and at most 2 GB of compiled modules, but no more than an eighth of what the disk has free. What fhc has read from the packages you use
  takes 200 MB for a project with 240 of them, and goes 30 days after its last use.

### Builds work in the sandboxes of coding agents

**Codex and Claude Code can have commands run in a sandbox that lets them write only in the project and in a temporary folder.** There fhc keeps in `dist-newstyle/fhc/cache` what
`~/.cache/fhc` lacks, and reaches the program for splices through named pipes in `dist-newstyle/fhc`, because such a sandbox often allows no sockets. An edit is built as fast there as
outside. Two things need a build outside of it, as they do with cabal: packages that aren't built yet, and a first `~/.config/cabal/config`. With another GHC than 9.8.4, each build
there starts GHC anew.

`-v2` shows the commands that fhc runs and how long each step takes.

## Which compiler compiles your project

**fhc's own compiler compiles nearly everything, and nobody can tell its files from GHC's.** It is a port of GHC 9.8.4, `-O` and `-O2` included: the same object and
interface files, the same warnings, and the same words for nearly all errors. What it can't do, GHC does:

- **Single modules.** fhc names them: `GHC compiles src/Fast.hs: it asks for -fregs-graph.` In later builds the module's line ends with `[by GHC]`. Those are modules with such rare options, splices that do something rare,
  such as adding a plugin (`addCorePlugin`), or one of the few warnings that fhc can't word.
- **Modules with errors that fhc has no words for**, such as some in arrow notation. GHC then decides whether the error is real, and you read its message.
  That is rare, because fhc words nearly all errors itself, as GHC does: parse errors, missing modules, names that aren't in scope, type errors, wrong instances and `deriving` clauses,
  declarations that don't fit the `hs-boot` file, exceptions in splices, C code that the C compiler refuses. [errors.md](errors.md) says which errors are left to GHC.
- **Components with an option that only GHC knows**, such as a plugin: `GHC compiles app-1-inplace-app: it is compiled with -fplugin Plugin.` Programs that make the text of
  modules are no reason: fhc runs `hspec-discover` (`-F -pgmF`), `markdown-unlit` (`-pgmL`), `cpphs` (`-pgmP`) and their like itself. It also prints
  splices (`-ddump-splices`) and rules (`-ddump-rules`) itself; for Core (`-ddump-simpl`) it calls GHC. [flags.md](flags.md) lists all such options. With `-ddump-to-file` they lie in the files where cabal has GHC put them. With
  another GHC than 9.8.4 a program's files with dumps lie at the same places too, but without `thr` in their names, and with absolute paths in them.
- **Everything**, if the project uses another GHC than 9.8.4, or if more than half of its modules are in such components, because one GHC for all of them is faster then:
  `GHC compiles this project: …`

The compiler's processes, one for each processor, share one limit on memory. A module that needs too much beside others is compiled alone, and the next build
does that at once.

`FHC_COMPILER` chooses something else:

| `FHC_COMPILER=` | Who compiles |
|---|---|
| `own` | fhc's other compiler, which is three times as fast but prints no warnings, and compiles a whole project or nothing of it. If it lacks something, the one above takes over |
| `ghc` | GHC, all modules in one process |
| `ghc-modules` | GHC, every module in a process of its own |

## What fhc leaves to cabal

fhc says so on standard error, then cabal gets the same words:

- **Commands**: `haddock`, `install`, `exec`, `update` and the rest.
- **Options** fhc doesn't know, such as `--dry-run`, `--enable-profiling` or `--enable-coverage`.
- **Packages** of the project with a `Setup.hs` or a `configure` script of their own (`build-type: Custom` or `Configure`).
  fhc still compiles their modules and links their programs. Those you depend on fhc builds itself.
- **Packages** whose settings ask for `profiling`, `coverage` or `executable-static`.
- **Components** that are foreign libraries or `detailed` test suites, or that have signatures
  (Backpack), `.chs` files (`c2hs`) or `-prof`.
- **Projects that use a package from a database of their own** (`package-dbs`).
- **Projects** with a package whose `cabal-version` is newer than the Cabal library that comes with the project's GHC.
- **Projects with a compiler plugin of their own**, or a mixin for one of their own packages, if the GHC isn't 9.8.4: then one GHC process compiles all packages, and it can do neither.
- **Targets** that name nothing in the project: cabal has the words for that.

**One package or component of that kind doesn't slow down the others.** cabal only gets commands that need it. For `cabal build all`, fhc builds everything else first and hands cabal
the rest, as in `build fancy`. `cabal test all` works in the same way. If that is more than half of the work, cabal gets the whole command.

If your cabal is version 3.14.1.0, fhc's own port of it does that work, with the same results ([cabal.md](cabal.md)). If the project's GHC is 9.8.4, the port has fhc compile and link in GHC's
place, which gives the same files in much less time; [ghc.md](ghc.md#what-goes-to-the-real-ghc) says what still goes to GHC. With `FHC_COMPILER=ghc` GHC does all of it. The real cabal is
only started for commands that the port lacks, such as `fetch`, `user-config` and `upload`, and always with `FHC_PLANNER=cabal`.

fhc chooses the versions of the packages you depend on itself, and makes the plan that your cabal would make, if that is version 3.10.3, 3.12, 3.14, 3.16 or 3.18. If it is
another one, or the project has something fhc's planner lacks, cabal chooses them and also builds the missing ones: `-v2` says
why, and `FHC_PLANNER=cabal` always has cabal do it.

## The compiler and the tools without cabal

Makefiles, shake, scripts and you yourself can call fhc's compiler as `ghc`, without a cabal project. The programs in `bin/tools` take the command lines of the originals and write the
same files:

```sh
export PATH="$HOME/faster-ghc/bin/tools:$PATH"
ghc Main.hs && ./Main
```

| Program | The same as | More about it |
|---|---|---|
| `ghc` | GHC 9.8.4 with `-O0` | [ghc.md](ghc.md) |
| `ghc-pkg`, `hsc2hs` | those that come with GHC 9.8.4 | [ghc-pkg.md](ghc-pkg.md), [hsc2hs.md](hsc2hs.md) |
| `alex`, `happy` | 3.5.4.2 and 2.1.7, or the version after `--alex-version=` and `--happy-version=` | [alex.md](alex.md), [happy.md](happy.md) |
| `shake` | 0.19.8 | [shake.md](shake.md) |

**Keep the real GHC on PATH, behind them.** `ghc` asks it where its libraries are, and has it do what our compiler can't, such as `ghc -e`. `FHC=off` before a command starts the
real program.

**You don't need them for cabal**, so they aren't in `bin` with it. If both directories are on PATH, `cabal build` works as before: it looks for the real GHC and passes over this one.
Editors and other tools that look for `ghc` on PATH do find this one.

## If something looks wrong

- `fhc clean` deletes `dist-newstyle/fhc` and ends the project's processes that stay behind a build.
- `FHC_COMPILER=ghc cabal build` compiles with GHC. If that behaves differently, fhc's compiler is at fault.
- `FHC_SERVER=off FHC_COMPILER=ghc cabal build` compiles with a fresh `ghc --make`. If only that behaves
  differently, the GHC process is at fault; its log is in `/tmp/fhc-$USER`, or in `~/.cache/fhc/servers` where fhc can't use that folder.
- `FHC_PLANNER=cabal cabal build` has cabal choose the packages.
- `FHC_PACKAGES=ghc cabal build` has GHC compile the missing packages, which fhc's exact compiler otherwise does as far as it can. To
  build all of them again, delete `store` and `optimized` in `~/.cache/fhc`.
- `FHC=off cabal build` shows what cabal does.
