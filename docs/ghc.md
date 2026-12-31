# ghc: GHC's command line on our compiler

`src/ghc` takes the command line of GHC 9.8.4 and writes the files that GHC would write: objects, interface files, rules for
`make`, programs. **GHC 9.8.4 itself, built with it, comes out byte for byte as GHC builds it:** the compiler with its 142 MB, all 3,783 objects,
6,637 interface files and 124 archives of both stages. Only notes of the build system differ, by times and paths. In that build a real GHC compiled 36 of the
3,416 modules, those that ask for `-O2`, `-fcmm-sink` or `-fspec-constr`. Our compiler can do these since. [Building GHC with it](#building-ghc-with-it) has the command and the details.

Build systems that call `ghc` for each module, as Hadrian and shake do, run on our compiler without knowing it, and so does whoever types `ghc Main.hs`:

    tools/build.sh
    export PATH="$PWD/bin/tools:$PATH"
    ghc -c -this-unit-id main Lib.hs -o Lib.o
    ghc Main.hs && ./Main

`bin/tools` also has `ghc-pkg`, `hsc2hs`, `alex`, `happy` and `shake`; [using.md](using.md#the-compiler-and-the-tools-without-cabal) says more about the directory. `ghc` is a script
there that starts `fhc --as-ghc`. It needs the real GHC beside it, as `FHC_GHC` or as the next `ghc` in the search path. **What isn't ported goes to the real GHC with the same words.** It keeps what it knows about GHC and its packages
in `~/.cache/fhc/ghc`, or in `ghc` below `$FHC_CACHE`.

## What it does itself

| Command | What for |
|---|---|
| `-c` with one module or `hs-boot` file | the exact compiler ([exact.md](exact.md)) writes object, interface and C stubs, also with `-dynamic-too` and `-haddock`, and with `-fwrite-ide-info` the `.hie` file for editors ([hie.md](hie.md)). It runs the module's splices. If there are files from an earlier time, it first sees whether they are still right, as GHC does |
| `--make`, or no mode, with modules | compiles all modules that these reach, as far as something has changed, and links the program or the library |
| `-c` with C, C++, Objective-C or assembler files | starts the C compiler with GHC's words. What it and the linker say, `ghc` passes on as GHC does |
| `-c` with `.cmm` files, also with `-O` | starts the C preprocessor, then compiles what is left ([cmm.md](cmm.md#hand-written-files)) |
| `-M` | rules for `make`, for all modules at once |
| `--make`, or no mode, without modules | links programs and libraries, with GHC's order of packages and libraries |
| `--abi-hash` | one hash for the interfaces of a library, as Cabal asks for |
| `--info`, `--numeric-version`, `--print-..`, `--supported-..` | the real GHC's answer, asked once and remembered |

Files with a package environment count as they do for GHC: those that `-package-env` or `GHC_ENVIRONMENT` names, `.ghc.environment.*` in the folder or above it, and
the user's own.

A wrong command gets GHC's words: options that don't exist, with those that are spelled alike, wrong values, modes that exclude each other, packages and files that aren't
there. The same goes for the options in a module's `OPTIONS_GHC`.

Two things are different. A message about a module that another program writes (`-F`) names the module's own file, such as `Knot.hs:8:9`. GHC names its temporary copy,
`/tmp/ghc63527_0/ghc_1.hspp:8:9`, which is gone by then.
And `-Rghc-timing` prints GHC's line with the time and memory that fhc took. In `fhc build` this option does nothing.

## What goes to the real GHC

**Left to it on purpose**, because hardly anybody would gain from it:

| What | Why |
|---|---|
| `-e`, `--interactive` | They run Haskell code inside of GHC, so GHC has to start anyway. |
| `-prof` | One profiles a program once it is finished, not after each change, and then it should be optimized, too. |
| plugins | A plugin is Haskell code that works on GHC's own data in memory. About 20 of the 2,000 most popular packages on Hackage use one, most of them only in their tests. |
| signatures (Backpack) | One of these 2,000 packages needs them. |
| `-fvalidate-ide-info` | It has GHC look for mistakes of its own in the `.hie` files that it writes. |

**Not there yet:**

- The few warnings whose text isn't ported ([messages.md](messages.md)). `--make` has the real GHC compile only the modules with these and does the others itself.
- Splices that ask for something rare ([exact.md](exact.md#how-splices-run)), or that run with libraries or object files from the command line, with byte code
  (`-fprefer-byte-code`) or in a process of GHC's own (`-fexternal-interpreter`). The same goes for a GHC that doesn't use dynamic libraries itself.
- Messages in other colours than GHC's own, which `GHC_COLORS` asks for.
- `--make` with another C preprocessor (`-pgmP`) on the command line, because that program decides about the imports as well. In a module, or with `-c`, it's no reason.
- Words for `unlit` (`-optL`) other than `-q`, `-n`, `-c` and `-#`, which fhc's own knows.
- What some options show of a module, such as `-ddump-simpl`. If only a pragma asks for that, `--make` leaves the module to the real GHC when it has to be compiled, and
  finds out by itself when it hasn't.

`FHC_GHC_WHY=1` says on standard error why a command goes to the real GHC. With `FHC_GHC_ONLY=1` such a command fails instead.
`FHC_GHC_LOG=FILE` adds a line of JSON for each command: how long it took, why the real GHC did it, directory and words.
With `FHC_LINKER=own` fhc's own linker makes the programs, on Macs with an ARM processor. A static Haskell program then takes 0.1 s instead of 0.45 s, but it isn't the file that the C
compiler's linker makes. `fhc build` sets this for packages that have a `Setup.hs` of their own, and `FHC_GHC_WHY=1` also says why a program was left to the C compiler.

## How it works

Each command is a process of its own, so what it has to read decides how long it takes. The interface files of installed packages lie in one file for each
package, which is mapped into memory. That holds for the packages that came with GHC and for those in a store of cabal's, wherever it lies. A package whose
files can still change, such as those in Hadrian's `inplace` databases, is read each time.

`--make` first reads the heads of all modules and puts them into GHC's order. Then up to eight processes of this program compile them. Each one stays for many
modules and keeps the interface files that it has read. GHC only does that with `-j`; here it is always so, and what the modules have to say is printed in GHC's
order. Up to three modules, or modules that all wait for each other, are compiled in the first process.

**`--make` writes the objects that `ghc -c` writes for each module.** GHC's own two ways differ in the numbers of local labels and in the order of references
in some tables, because `ghc --make` goes on counting from one module to the next. The interface files are the same. Code can differ, too, where some modules ask
for `-O` in a pragma: `ghc --make` reads the interface of an installed module only once, with or without the bodies that can be inlined, as the first module needs it.

**fhc compiles modules that `ghc -c` refuses by mistake.** A module can import its own names from another one, which has them from its hs-boot file. GHC 9.8 and later then
find the instances of that file twice and say `Duplicate instance declarations`. `ghc --make` doesn't, and neither does fhc.

On Linux every program names a temporary file of GHC's, `ghc_3.c` for instance, and so does every object with C code of its own. The number says how many such files GHC has made
before, so it depends on all modules that come first. A module that may have C code therefore waits for them there, and the names come out as GHC's.

**Splices, quasi-quotes and annotations run in a server**, the one that `fhc` has for projects ([design.md](design.md)). The first command that needs one starts it for the
directory in which the command runs. It stays for the next commands, so a build that calls `ghc -c` for each module waits only once until the libraries are loaded. The
server makes way for a new one when a package that it has loaded is built anew, or when that package's own modules are compiled again: GHC's linker refuses code that it
gets twice, from a library and from an object file. It ends after 20 minutes without work. At most eight of them run at once, those of `fhc`
included. With `FHC_SERVER=off` the real GHC compiles such modules. What splices print to standard output and to standard error comes out there again.

An interface file names the object files that splices needed, those first that splices of earlier modules had loaded already. When `--make` compiles several modules with splices
at once, that order can be another one than with `ghc --make`, as it can with `ghc --make -j`.

| File | What it does | GHC's module |
|---|---|---|
| `main.blood`, `original.blood` | modes, the real GHC and its answers | `ghc/Main`, `GHC.Settings.IO` |
| `words.blood`, `table.blood`, `flags.blood` | response files, options and what the driver takes from them | `GHC.Driver.{CmdLine,Session}` |
| `units.blood`, `packs.blood` | which packages a command sees, and in which order they are linked | `GHC.Unit.State` |
| `compile.blood`, `finder.blood` | one module, and where its files are | `GHC.Driver.Pipeline.Execute`, `GHC.Unit.Finder` |
| `src/exact/hi/recompile.blood` | whether a module has to be compiled again | `GHC.Iface.Recomp` |
| `graph.blood`, `depend.blood` | the modules that are reached through imports, and `-M` | `GHC.Driver.{Make,MakeFile}` |
| `make.blood`, `lanes.blood` | `--make`: the order of the modules, and the processes that compile them | `GHC.Driver.Make` |
| `remarks.blood`, `missing.blood` | what GHC says before it compiles: files and modules that aren't there or are there twice, circles, heads that are wrong, `-Wmissing-home-modules`, `-Wunused-packages` | `GHC.Driver.{Make,Errors}`, `GHC.Iface.Errors` |
| `splices.blood` | which code splices can run, and the server that runs them | `GHC.Linker.{Loader,Deps}` |
| `environment.blood` | package environments | `GHC`, `GHC.Driver.Session` |
| `foreign.blood`, `link.blood` | the C compiler, `.cmm` files and the linker | `GHC.SysTools.{Tasks,Cpp}`, `GHC.Linker` |

`tools/gen_ghc_options.py` writes `table.blood`, the list of all 1,074 options, from GHC's source.

## Tests

| What | How |
|---|---|
| 402 commands in small projects: exit codes, messages and all files | `tests/ghc/run.sh [CASE..]` against recorded answers, `run.sh --again` records them anew |
| Splices in modules of GHC's test suite, each module with a command of its own | `python3 -I tests/splices/run.py --command out/ghc` |
| `configure` scripts with and without `tools/config.site`: what they say, find out and write | `python3 tests/configure/configure.py PACKAGE..` |
| Files of random Cmm, half of them with `-O2`: 100 of 100 objects are GHC's | `tests/ghc/random-cmm.sh [N [SEED]]` |
| All modules of packages, each in a process of its own | `python3 -I tests/ghc/packages.py PLACE ORDER.json.. [-- OPTION..]` |
| Whole packages with `--make`: anew, once more, and with a remark added to one module | `python3 -I tests/ghc/make.py PLACE ORDER.json.. [-- OPTION..]` |
| 19 modules with one very large declaration each, such as a record with 300 fields and a lens for each, or a list with 3,000 entries: all are GHC's in every byte | `python3 -I tests/ghc/large.py [-n FACTOR] [NAME..]` |

`packages.py` compared 2,164 modules, those of 145 Hackage packages and GHC's own `ghc` package, with `-haddock`: 2,149 are GHC's in every byte, none differs,
and the others went to GHC, nearly all because they ask for `-O`, which our compiler couldn't do yet then ([haddock.md](haddock.md)). With `--twice` it compiles each module again beside its old interface.
All 320 modules of `ghc-prim`, `ghc-bignum` and `base` are GHC's in every byte, also the two that ask for `-O2`.

`make.py` with aeson, megaparsec and hspec-core, one package after the other: anew 1.5 s instead of GHC's 19.2 s, with nothing changed 0.42 s instead of 2.8 s, and with
one module changed 0.44 s instead of 3.0 s.

## Building GHC with it

`tools/build-ghc.sh` builds GHC 9.8.4 with GHC's own build system, Hadrian, and the programs of this repository in the place of GHC, `ghc-pkg`, `hsc2hs` and cabal:

    tools/get-blood.sh      # once: the Blood compiler
    curl -LO https://downloads.haskell.org/ghc/9.8.4/ghc-9.8.4-src.tar.xz
    tar xf ghc-9.8.4-src.tar.xz
    tools/build-ghc.sh ghc-9.8.4 -j8
    ghc-9.8.4/_build/stage1/bin/ghc --version

It needs GHC 9.8.4 on PATH, as Hadrian does, 5 GB of disk, and once `cabal update`, because Hadrian uses packages from Hackage. The script builds `fhc` if it
isn't there yet, runs GHC's `configure`, compiles Hadrian with `fhc` and then starts it. What stands behind the directory goes to Hadrian: `-j8`, a target such as
`_build/stage0/bin/ghc`, or settings.

**Both stages take 2 min 32 s** with ten jobs at a time on an M4 Max, with `-haddock`. The original tools take 11 min 21 s under the same conditions.

**`configure` scripts ask the compiler everything at once.** Hadrian runs 13 of them, and while the one of `base` runs, nothing else can. Such a script starts the compiler for
each single question: whether a function is there, whether a structure has a member, what the value of a constant is. Scripts that autoconf has written first read the file that
`CONFIG_SITE` names, here `tools/config.site`. It asks all questions about the same headers in one program, and reads the values of constants from the assembler code instead of
linking and running a program for each. The scripts find out and write the same as before, except for what `config.log` tells about the way there:

| Script | Runs of the compiler | Time |
|---|---|---|
| `base` | 344, now 35 | 107 s, now 7.6 s |
| `unix` | 181, now 33 | 26 s, now 6.0 s |
| GHC's own | | 38 to 44 s, now 26 s |

**Only modules that ask for it in their source are optimized.** The flavour is `quickest`, which GHC's developers use to try a change, and in the first stage `-O0` takes the
place of `-O`.

**In the second stage, too, our `ghc` does the work.** Hadrian first builds a GHC with the one that is there, and with this GHC then the libraries and the compiler
again. The script puts our `ghc` in the place of the GHC that was made, which stays beside it as `ghc.real` and gets what ours can't do.

**What we compared.** The first stage with one that the installed GHC 9.8.4 built alone, and the second with one that the installed GHC, with the settings of the GHC that
had been made, built from the same first stage. All files are the same but these:

- Notes of Hadrian and Cabal: `stamp-*`, `setup-config`, `config.log`, `package.cache` and `.shake.database`. They hold times, the load of the machine, paths of the
  tools, and the order in which packages were registered.
- `ghc`, `ghc-pkg` and `hsc2hs` of the first stage, which are our scripts there; the programs themselves are beside them.
- The list of dependencies of `containers`, to which Hadrian adds four lines each time it runs. One of the two had run twice.

| Script in `tests/ghc/hadrian` | What it does |
|---|---|
| `build.sh TREE HADRIAN PLACE ARGS..` | the build, with our tools or, for comparison, with the original's |
| `compare.py THEIRS OURS` | compares two `_build` directories, all files byte for byte. A list of checksums, which `compare.py --list BUILD` prints, can stand for one of them |
| `objects.py THEIRS OURS` | says how two objects differ, or all those in two directories |
| `module.py PLACE REFERENCE MODULE.o..` | compiles single modules again and compares them |
| `record.sh TREE HADRIAN PLACE ARGS..` | only writes down which commands Hadrian runs |
| `depends.py TREE RECORD OURS` | repeats the `ghc -M` commands of a record |
| `libraries.py TREE BUILD OUT` | writes the orders with which `packages.py` compiles `ghc-prim`, `ghc-bignum` and `base` |
