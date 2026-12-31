# Speed

fhc is fast because nothing is done twice and nobody waits for what they don't need. Every point on this page was a measured
gain, so measure before you undo one. [popular.md](popular.md) has the times of the most popular packages on Hackage, beside those of cabal and GHC.

Building our second project (74 modules, 155 packages, six programs) on a 16-core Mac:

| | cabal with `-O0` | fhc's fast compiler | fhc with GHC behind it |
|---|---|---|---|
| First build | 59 s | 0.30 s; the exact compiler, the default, 1.2 s | 4.3 s |
| Function changed in one module | 10.7 s | 0.05 s | 1.1 s |
| Type changed in a module that 32 others need | not measured | 0.18 s | 4.2 s |
| Nothing changed | 0.2 s | 0.004 s | 0.004 s |
| First start of a program after a build | 1.0 s | 0.2 s; 0.02 s after a pause | 0.2 s; 0.02 s after a pause |
| Later starts | 0.03 s | 0.02 s | 0.02 s |

Cubix (commit c3bb5b14), with the commands that its own instructions name, one after the other in a new checkout. Both build without optimization, and the packages from Hackage are there already:

| | cabal | fhc |
|---|---|---|
| `cabal build`, 138 modules | 166 s | 1.1 s; the very first time 5.6 s |
| then `cabal build cubix-sui-move`, 25 modules | 89 s | 1.4 s |
| then `cabal build cubix-examples`, 20 modules | 58 s | 1.4 s |
| then `cabal build gen-mod`, 17 modules | 10 s | 0.5 s |
| then both test suites, built only, 19 modules | 34 s | 0.6 s |
| then both test suites, run | 20 s | 17 s |

One edit, then `cabal build`, and how many modules are compiled:

| | cabal | fhc |
|---|---|---|
| Function changed in `Cubix.Language.Info`, which most modules need | 87 s (25) | 0.10 s (1) |
| Function added there | 129 s (52) | 0.10 s (1) |
| Type changed there | 87 s (25) | 0.10 s (1) |
| Function added to a module that no other one imports | 7.6 s (1) | 0.13 s (1) |
| Nothing changed | 0.16 s | 0.01 s |

cabal also compiles the 24 modules again whose splices may use `Cubix.Language.Info`; fhc looks whether their splices can run what has changed. `gen-mod` and the tests give the same results as with cabal.
Each program had the whole Mac to itself, with its fast cores at more than 4 GHz. `tests/speed/cubix.py` makes the same changes and measures again.

GHC 9.8.4 itself, 3,416 modules in two stages, takes 152 s if its own build system uses our `ghc`, `ghc-pkg` and `hsc2hs`, and 681 s with the originals: ten jobs at a time, without
optimization, with `-haddock`. [ghc.md](ghc.md#building-ghc-with-it) says how to repeat it, and how `configure` scripts became quicker, for which everything else has to wait.

## Measure before and after

`tests/speed/run.sh DEPS` prints one line for each measurement and how far it is from the saved numbers. It takes 40 s on a
project it generates itself. Times differ by 10% between runs, instruction counts by 0.2%, so look at those first. A laptop with an
empty battery runs at a third of its speed even when it is plugged in; the first line shows it. If a new feature costs time for good
reason, save the new numbers with `--save`.

To make one part faster, use real modules and look at what else changes:

| Program | Measures |
|---|---|
| `fhc build -v2` | each step of a build |
| `fhc.speed.main DEPS LIST..` | each stage of fhc's own compiler: time, instructions, allocations. `-modules` prints them by module |
| `fhc.speed.main DEPS -digest FILE LIST..` | nothing; it writes a digest of what every stage made of every module. Compare the files of two builds |
| `linktool -again N WORDS..` | the linker, with the words for `ld` that `fhc build -v2` shows |
| `fhc.speed.backend.main FILE.dsraw..` | the exact compiler from what the desugarer makes to the object file: time and instructions of each stage, `-modules` for each module. `-digest FILE` writes checksums of the objects, `-j THREADS` divides the code generator's work. Files `.ds` start after the simple optimiser, `.tidy` with the back end |
| `ncg --time FILE.rawcmm..` | the exact code generator |
| `asmtool --time FILE.s..` | the assembler, and its builder without the reading |

Look for modules that cost far more per line than others: generated tables, long instance lists and huge tuples find every
loop inside a loop.

## The driver finds out as little as it can

- **A build with nothing to do starts no process.** It compares times and sizes of files.
- **fhc chooses the packages itself** (`src/drive/planner.blood`) in 35 ms, and only when a file that matters has changed. cabal
  takes 0.1 s with its caches and 2.2 s without.
- **Packages from git are fetched once**, all at the same time, and only the commits that are needed (`Checkouts` in
  `src/cabal/project/checkouts.blood`). fhc keeps the packed packages by commit, so the first build of a new worktree takes 0.3 s. cabal clones
  every repository with its history, one after another, and again for each worktree.
- **What one worktree has compiled serves in the others** (`src/drive/shared.blood`): Cubix's 138 modules are ready in 0.2 s in a new worktree, against
  1.1 s if they are compiled again. Keeping a module takes less than 1 ms, after everybody who waits for it has been told.
- **In a new worktree, too, only the modules that see a change are compiled** (`src/drive/near.blood`). With a new field in a type of `Cubix.Language.Info`, the first build
  compiles 3 modules instead of 85 and takes 0.40 s instead of 1.45; with a new exported function there it compiles 9 instead of 85 and takes 0.59 s instead of 1.22.
- **Only new packages' interfaces are read.** fhc's compiler needs what all packages declare in one database (`helper/Export.hs`). When
  one package changes, a new database starts from the last one: 0.4 s for a new version of cubix (100 modules) instead of 2 s for all 220 packages.
- **What GHC and the C compiler say about themselves is kept** as long as their files stay the same (`answers` in the cache).
  Asking takes 0.14 s.
- **The module graph needs only the start of each file.** fhc reads the files side by side, each down to its last import: 2 ms for
  75 modules.
- **Files are written with `std.sys.Fs.write_atomic`, never with `write`.** `write` waits for the disk twice, 9 ms for each
  file, and makes files that others can't read.

## Programs link in milliseconds and start at once

- **fhc links programs itself** (`src/link`): 10 MB in 5 ms, where Apple's `ld` takes 110 ms, most of it to read the names in 150
  libraries. fhc looks up only the names it needs, first in the library that a Haskell name starts with, and fills the file on
  all processors.
- **A program gets only the object files that it needs** (`src/link/choose.blood`), as if the project's libraries were archives, which they are
  with cabal. Programs that are linked together share what was read of each file. Cubix's 25 programs take 0.14 s; with all object files of
  each library, 17 of them took 0.53 s, and the linker needed 2.3 GB instead of 1.0.
- **Names that GHC makes from numbers stay out of programs** (`is_number` in `src/link/tail.blood`). Nobody looks for `_Lc1aB_info`, and such names
  took a fifth of a program of 50 MB.
- **At most three programs are written at once.** Twelve files of 43 MB took 98 ms with three writers, 170 ms with six and 188 ms with one, on battery.
- **A program loads one library instead of a hundred** (`src/link/bundle.blood`). macOS takes more than a millisecond for each,
  mostly to read its list of names, 0.2 s in all. This one exports a single name. Another process makes it, so no build waits.
- **That library has one path, in the cache.** macOS searches a library for malware when it is new, a second for 280 MB, and again
  when it gets another name. A hard link counts as one.

## Missing packages are built module by module

- **The modules of all packages wait in one queue** (`src/packages/site.blood`). A module starts as soon as the interfaces of its imports are
  there, before their code is. cabal starts a package when all packages it needs are finished, and `ghc --make` then compiles its modules one after another.
- **fhc's exact compiler compiles nearly all modules** (`src/packages/exact.blood`): all but 11 of the 1,636 modules in the 159 packages of
  our second project. The build takes 9 s this way, and 26 s when GHC compiles everything.
- **GHC compiles the others in processes that stay alive** (`helper/Compile.hs`), of any package. Each starts once and reads each interface once.
  For modules without optimization, fhc generates the code from the program that GHC has before its own code generation (`helper/Program.hs`,
  `src/packages/object.blood`), which saves a fifth of the work.
- **Only splices wait for code.** A library is linked when its last module is done, and all other modules need only its interfaces. A module with splices
  starts then, too, and waits for object files of its own package when a splice needs them.
- **Type families over long lists reduce in one step** (`helper/Families.hs`). GHC proves each step, and each proof repeats what is left of the
  list. A module that looks up types in a list of 300 made 57 million nodes of proofs: 36 s and 9.5 GB. Now it takes 5 s and 1.5 GB.
- **macOS searches the libraries while modules are being compiled** (`src/packages/examine.blood`). It does that when a program first loads
  a library, for 50 to 300 ms, so the first splice would wait 2 s for lens and the 31 packages it needs. For programs this is too dangerous
  (see the end of this page), but nobody deletes a library that is in the store.
- **fhc runs its own `happy` and `alex`** if a package's version is one that it has (`Plan.port`, and `Unit.port` for the project's own grammars), in a
  hundredth of the time that theirs take without optimization: `haskell-src-exts` has a grammar of 2,269 lines, for which happy takes 4.3 s and fhc 0.01 s.
- **A component's `.hsc` files are converted at the same time** (`convert_all` in `src/hsc2hs/run.blood`), because each takes a run of the C compiler: `ghc-lib-parser` has ten, which take
  0.4 s instead of 4.2 s with GHC's hsc2hs, one after another.
- **A package with a `Setup.hs` of its own gets all of fhc's tools** (`OwnSetup.stand_ins` in `src/cabal/setup/own_setup.blood`): its `Setup` finds fhc under the names `ghc`, `ghc-pkg`,
  `hsc2hs`, `alex` and `happy`, and fhc's linker makes the programs, the `Setup` itself too. `eo-phi-normalizer` has 73 modules and four such programs. It takes 9 s; with the C compiler's
  linker and the real `alex` it took fhc 20 s, and it takes cabal 63 s. The `Setup` loads Cabal as a shared library, because macOS searches a new program for malware before its first
  start: that takes 0.5 s for the 50 MB of one with Cabal inside. And what GHC's other programs say about their versions is remembered, which saves another 0.15 s.
- **Nothing is built that nobody asked for**: no static or profiling libraries, no documentation, no `Setup` program for packages that don't bring one.

GHC runs with `-A64m`. With `-A512m` it spends 8% of its time on collecting garbage instead of 12%, but the whole build takes as long.

## With fhc's own compilers, a module waits only for the interfaces of its imports

- **Each processor gets one process that compiles modules one after another**, whatever package they are in. The process says when a
  module's interface is there (`tell_early` in `src/drive/own_worker.blood`), and then makes the code while other modules go on. A module with splices waits
  for an object file only when a splice needs it.
- **The modules that hold up the most go first** (`Schedule` in `src/drive/graph.blood`): those with the most source on the longest way behind them.
- **Only modules that see what is new in an interface are compiled again** (`src/drive/stay.blood`), not all that import it, and nobody is after a change inside a
  function. GHC compiles 52 of Cubix's 138 modules again after a new function in `Cubix.Language.Info`, and 25 after a changed type there. fhc compiles only that one. The project's
  other packages are no exception: when all of Cubix is built, 227 modules, it is still 1 after the new field, and 2 after the new function. The second one includes a C header,
  and CPP could put the function's name into it.
- **Splices don't run again if they can't run what has changed** (`src/drive/runnable.blood`). In GHC's eyes any change in `Cubix.Language.Info` concerns the splices of 24 other
  modules, because it loads the object files of all modules below them. But none of these splices can run anything of it. The build after such a change took 0.30 s
  while they ran again, and takes 0.10 s now. What they can run is looked up when such code changes for the first time, so first builds don't wait for it.
- **If they can, the splices run again and not the compiler** (`src/exact/th/record.blood`). Only if they give something else is their module compiled.
- **The process that runs splices starts before a module asks for it** (`Splicer.expect`), and stays. It loads the libraries that the
  project's splices needed last time.
- **All modules run their splices at the same time**, each in the directory of its package. The thread that serves a module has a current directory of its own
  (`ownDirectory` in `helper/Splice.hs`). Only a splice that does input or output needs the directory of the whole process, because it may start other threads, and then packages
  take turns. When they always did, Cubix's four `Modularized` modules waited for each other, and all of Cubix took 3.8 s instead of 3.4.
- **All modules have the same environment**, because there is only one for the process. `fhc.limit.environment` leaves out the only variable that differs between our processes.
- **Each package that is built gets such a process of its own**, which starts as soon as the libraries that it needs are there (`Step.Serve`).
- **It has 16 MB for new data for each of its 8 threads**, in pieces of 4 MB that a busy thread can take from an idle one. With GHC's usual
  4 MB, collecting garbage took a third of a splice's time.
- **It tells GHC's linker which library a symbol is in.** GHC would search one library after another.
- **fhc words errors itself**, so nobody waits for GHC to compile the module again. Of 152 typical mistakes in real modules (`tests/errors/project.py`), half were reported within
  0.05 s; GHC alone took 0.15 s. For the few that fhc has no words for, GHC takes 1.4 s the first time and 0.2 s after that.

## With GHC behind the driver, one process does it all

- **One GHC process stays alive for each project** (`helper/Server.hs`). It has read the packages' interfaces, and it remembers
  the hashes of the libraries that splices load. GHC alone would compute those again on every build.
- **All packages are built in one load.** Here too a module starts as soon as its imports are done.
- **Importers don't wait for object files.** They need the interface, which doesn't depend on the code at `-O0`. The object file
  is written beside them (`writeObject`). Only a splice waits, and only for the object files it loads.
- **A large module's assembly is made in parts side by side** (`translate`). A part holds 200 basic blocks. A module of
  2,500 lines spent a third of its time in this step.
- **`fhc --assemble` takes the place of clang.** Starting clang for each module cost 3 s of a first build.
- **`fhc --link` takes the place of the C compiler** when GHC links or asks where a library is.
- **`fhc --cpp` takes its place for modules with CPP**: 4 ms for each instead of 52 ms, while the whole build waits for the module
  graph. It leaves to the compiler what needs a message or an answer only the compiler has (`Result.unsure` in `fhc.cpp`).
  `tests/cpp/run.sh` compares the two.

- **A new process starts where the last one stopped.** An interface doesn't list the modules and libraries of packages that its module depends
  on (`withoutPackages`), because GHC would read and hash all of them to see whether they have changed. The interfaces in `check` hold the
  modules' programs too, so splices get their byte code without compiling anything again. And while the process starts, it reads the packages'
  interfaces that the last one needed, on all processors (`readAhead`).

The server runs with `-N12 -A64m -n4m -I0` and a limit on its memory (`src/drive/memory.blood`). `-A64m` keeps garbage collections rare. `-n4m` lets one busy thread use the memory
set aside for idle ones. `-I0` stops GHC from collecting when it has nothing to do for a moment; the server does that itself
two seconds after a request.

## fhc's own compiler makes one pass over arrays

It compiles about 0.9 million lines a second on one core. These are its stages on 1,603 Hackage modules:

| Stage | Lines per second |
|---|---|
| lex | 7.3 million |
| parse, lexing included | 5.5 million |
| cpp | 5.7 million |
| rename | 8.5 million |
| check | 2.6 million |
| lower | 5.3 million |
| gen | 4.4 million |

- **Trees are arrays of small records, and names are numbers.** Nothing is allocated node by node or compared as text.
- **CPP reads what modules share once.** `fhc.cpp.prepare` reads the command line and `cabal_macros.h`, which costs more than
  most modules. Keep one `Prepared` for each set of flags and call `run` on it for each module.
- **The checker tries only instances that can match.** While an argument's type isn't known, only instances with a variable
  there can (`Tc.may_match`). Walking over all instances of `Num` for every number took a sixth of its time.
- **Pattern matches group their rows once** (`group` in `src/lower/match.blood`). Generated tables have thousands of rows, and
  a loop over rows for each constructor or literal took 60% of this stage's time.
- **Columns are counted from the last place asked for**, forward only, and eight bytes at a time when it is far.

## The exact compiler leaves out what nobody can see

- **Closed type families over long lists are worked out without a proof of each step** (`src/exact/core/quick_families.blood`). To find a type in a list of two hundred, GHC takes a
  step for each type and proves every one. Without `-O` such a proof gets into a file only if it is about kinds, and then it has all its steps. Cubix's `SuiMove.IPS.Trans` took 1.0 s
  with all proofs and takes 0.5 now. Only what the module has already looked up is used this way, so that interface files are still read in GHC's order, and `-freduction-depth` stops
  at the same place.

## The exact compiler can make a big module's code on several processors

`Session.compile` asks how many threads it may take (`fhc.exact.stg.Threads`) when it has the STG of a module, and divides the code generator's work if there is
enough of it (`src/exact/backend/threads.blood`). The file is the same with any number of threads. Milliseconds from STG to the object file:

| Module of Cubix | 1 thread | 2 | 4 | 8 |
|---|---|---|---|---|
| `C.Parametric.Full.Types`, instances of many small types | 40.8 | 25.9 | 17.5 | 11.0 |
| `C.Parametric.Common.Cfg` | 32.2 | 25.9 | 17.1 | 12.3 |
| `Java.Parse`, a generated parser | 28.0 | 22.5 | 19.5 | 19.6 |
| `C.Parametric.Common.Trans`, a few huge recursive groups | 52.0 | 41.8 | 42.9 | 43.2 |

- **A group of recursive functions stays with one thread**, so a module that is one big group gains nothing.
- **Each thread keeps tables of its own**: with 4 threads `SuiMove.RawParse`, whose object file has 56 MB, takes 2.3 GB of memory instead of 1.4 GB.
- **fhc divides a module only among processors that nobody uses** (`src/drive/free.blood`). It writes their number into memory that it shares with the
  compilers, and they look at it before each piece of the work: threads join when other modules are done, and leave when new ones begin. Modules whose code
  is made at the same time get the same part each. After an edit in one of Cubix's four generated `RawParse` modules the code generator takes 30 to 65 ms
  instead of 57 to 108. In a build of everything the code of `Haskell.Modularized`, which comes last, takes 0.31 s instead of 0.56 (at 2.5 GHz).

## The assembler's builder takes 15 ns for each line GHC would print

- **The section being written lies outside the list of sections**, so a word is added without looking anything up.
- **An instruction is matched once.** Operands aren't checked one by one: a wrong one sets a bit above the 32 of the word, and one
  test at the end finds it.
- **Names are sorted eight characters at a time.** The names of a module begin alike for dozens of characters, so comparing
  two at a time reads the same bytes again and again.

## What didn't help

- **For the GHC server:** the non-moving and the compacting collector (slower), `-A128m` and more (1 GB of memory for 2%), `-N16`,
  splices that wait for all object files, and a directory of its own for each thread (splices run in other threads).
- **For programs' first starts:** splitting them into libraries. macOS examines every new file, whatever its size. Having it
  examine a program right after the build does help, 0.02 s instead of 0.2 s, but is dangerous. When a program is deleted at that
  moment, the daemon that examines it (`syspolicyd`) crashes, and until it is back no new program can start on the Mac.
- **For splices:** larger buffers for the sockets, looking for the next message before a thread sleeps, and a processor for each module that runs splices. Those of Cubix
  ask 8,100 questions, and the answers take 0.2 s in all to arrive.
- **For the Blood code:** `--opt 3` (nothing) and `--lto thin` (1%). `--pgo` gives 8%, but every build would need a recorded
  profile first.
- **For the builder:** reserving memory for sections ahead of time.

## What might still help

What these two would gain is not measured:

- **A higher priority for the module that everybody waits for.** `Cubix.Language.Haskell.Modularized` ends a build of all of Cubix from nothing. It takes 1.5 s if
  it is compiled alone and 3.4 s beside eleven others, both at 2.5 GHz. `Schedule` knows which modules hold up the most, so the process that compiles them could
  ask macOS for a fast processor (`pthread_set_qos_class_self_np`).
- **Fewer page faults.** The same build has 1.15 million of them, for 19 GB, and macOS needs 4.4 to 6 of the 37 to 44 s of processor time for them. A compiler
  process with more than 600 MB returns what it has freed after each module (`ENOUGH` in `src/drive/exact_worker.blood`), and gets it again for the next one.
  A vector that grows moves to new pages, too.
