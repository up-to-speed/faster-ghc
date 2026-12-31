# Design

fhc builds Haskell projects in one program: it plans like cabal, compiles like GHC 9.8.4, and links. It
uses what GHC and cabal have built already: the packages in cabal's store, GHC's runtime system and its C libraries.

## Why it is faster

GHC spent 89.5% of a 200-second build of one real component in its optimizer. Without the optimizer, most of its time goes into starting
over: each process reads the same interface files, each module waits for clang to assemble it, and each package waits for the whole
package before it. fhc avoids that work:

- **Interfaces are read once.** Those of packages are in files that fhc maps into memory, and what one module has read stays there for the next.
- **Trees are arrays.** Types, syntax and code are small values in arrays, named by numbers, so there is nothing to trace or free.
- **Every core is used.** A module compiles as soon as the interfaces that it imports are there. It waits for object code only if a splice runs it.
- **Unchanged modules are skipped**, and so are the importers of a module whose interface did not change.
- **Nothing starts a program that fhc has inside**: the assembler, the linker, the preprocessors, `alex`, `happy` and `ghc-pkg`.

## Binary compatibility

fhc's object files follow GHC's calling convention, closure layout and symbol names for the exact
compiler version the project uses. They link with GHC's runtime system and with any package GHC
compiled. Packages that cabal has built are used as they are.

When fhc meets something it does not support, it says so and builds the project with GHC, tuned to
be as fast as GHC gets (no optimization, dynamic objects only, parallel modules).

## How the driver uses the compilers

**fhc has two compilers, and the exact one compiles unless you ask for the other.** The exact one
(`fhc --exact-compiler`, `src/drive/exact_worker.blood`) makes the same files as GHC ([exact.md](exact.md)), so
GHC only has to compile the modules that this one can't. The fast one (`fhc --compiler`,
`src/drive/own_worker.blood`) is for `FHC_COMPILER=own`. It compiles all modules or none: a function that GHC compiled and the same function
compiled by it can take different numbers of arguments, so their object files don't mix. It is three times as fast, but on a project of 70 modules that is half a
second, and agents need the warnings that it doesn't print. If neither works, for example because most of the
project's modules use a plugin, GHC compiles everything.

**One queue serves both** (`src/drive/own.blood`). Each processor gets a process that compiles modules. The driver sends it one
line of JSON for each module and reads one back. If the process crashes, only that module's work is lost.

**All processes share one limit on memory** (`src/drive/memory.blood`), because a generated parser can need ten times as much as other modules. Together they may
take half of the machine's memory, at most 16 GB (`FHC_MEMORY`). If they take more, the largest one ends (only a child of the fhc that looks after them, because macOS gives the numbers of other processes out again), and its module is compiled again with nothing beside it. The notes
remember that for the next build. fhc remembers the sources that a compiler couldn't compile by their hashes and tries again once they have changed.

**GHC compiles single modules with `ghc -c`** (`src/drive/exact.blood`), which starts in 0.1 s. A package database in
`dist-newstyle/fhc/exact` tells it where the interface files of the project's other libraries are. A splice or plugin can run code of these libraries, whose files for that aren't
made yet, so GHC gets the object files on its command line.

**What the exact compiler makes of a module serves in every folder** (`src/drive/shared.blood`). A module's entry in `~/.cache/fhc/modules` is found by all
that is known before compiling: this fhc, the packages, options, text, and the hashes of the interfaces that it reaches. It lists what only compiling
showed, with their hashes: the files that CPP, splices and the C compiler read, and the modules whose code splices ran. It also lists where a header was looked for before it was found
(`src/drive/passed_over.blood`), because one that another folder has there would be taken instead. If all is the same here, the module is taken. Object files don't depend
on the folder and are copied as clones, which take no space. Interface files name headers and object files by their full paths and have a hash of the
options, so `moved_iface` puts the new paths and hashes in: every byte is what GHC writes in that folder. No other text in them is touched, and a module whose types have such a path as a text
isn't kept. The record of its splices comes along, so
they can run again alone here, too, and a module whose splices gave the same with changed code is kept once more, with the hashes of that code. A module
stays where it is if its splices do input or output and name no file, if its object file has the project's folder in it (`Paths_NAME`), if it asks CPP whether there is a file (`__has_include`) or what time it is (`__DATE__`), or if GHC compiled it.

**If no entry fits, one with other imports may** (`src/drive/near.blood`). For each text of a module the cache also has the hashes of all interfaces with which its last
eight results were compiled, and it keeps these interfaces. So fhc can tell what has changed below a module since a result was made, and treats the result like the module's files from an earlier
build in the same folder (see below). In a new worktree in which somebody has changed a type, only the modules that use the type are compiled.

**After the machine has started again, fhc looks for files without their content** (`src/drive/restart.blood`). It never waits until a file is on the disk, because that can take longer
than compiling it. So if the machine goes down without warning, the last files may have their names and sizes, but zeros inside, and the cache would give such a file to every new worktree.
The first build after each start of the machine therefore looks into what was written in the last minute before, in the cache and in `dist-newstyle/fhc`. If a file has only zeros at its
beginning or end, it goes, with all that is in the same folder, and is made again. Packages that are built are left alone, as cabal leaves those in its store.

**Files for editors lie beside the interface files first** (`Shop.offer_hie` in `src/drive/own.blood`). If the options say `-fwrite-ide-info`, each module gets one, and at the end of
a build fhc copies the new ones to where the options want them. Several programs of a project often want theirs at the same place, `.hie/Main.hie`, and are compiled at the same time.

**Each process of the exact compiler has the interface files of all packages at hand**, because it finds out in the middle of a
module which ones it needs. They are in packs, one file for each package, which it maps into memory (`src/drive/packs.blood`,
`src/exact/hi/pack.blood`). All projects share them. A package that is built again, even under the same id, gets a new pack, and a pack goes when nobody has used it for 30 days. What the process has
once read of an interface file it keeps for the modules that follow; numbers and declarations start anew for each module, so
that a module comes out as in a process of its own (`src/exact/hi/reuse.blood`).

**GHC has the last word on errors that fhc can't word.** The exact compiler prints nearly all errors itself, in GHC's words ([messages.md](messages.md)). After any other error, and any
error of the fast compiler, GHC checks the same modules, and its messages are the ones shown. If GHC finds nothing wrong, it takes over: the whole
project from the fast compiler, the module from the exact one.

**A module is compiled again when its key changes.** The key stands for its options, its source, and the
interfaces of all modules it reaches through imports, and for the object files of the modules whose code its
splices ran. Files that CPP and splices read are checked by time and size, then by hash.

**An import of an `hs-boot` file can mean the module itself** (`Builder.follow_make` in `src/drive/graph.blood`). With cabal one run of `ghc --make` compiles a component. Once it has
compiled a module, everybody gets that instead of its `hs-boot` file, and their interface files have its hashes. So a module that imports only the file waits for the module itself, if
that comes earlier in GHC's order (`src/ghc/plan.blood`). `ghc -c` always takes the file.

**An `hs-boot` file counts even if no import leads to it.** GHC compiles it whenever it lies beside its module, because the module has to define what the file promises: `instance Show Shape` in the
file means a name `$fxShowShape` in the module, and whoever imports the file uses that name. If it is missing, a program that needs it doesn't start. So `Builder` and `Site.find_reach`, which
builds packages, both hand the file to its module, and preprocessors copy it to the place of the module that they make (`Preprocess.copy_boot`).

**A module that doesn't see what is new in an interface stays as it is** (`src/drive/stay.blood`). When an interface comes out different, fhc notes which declarations
aren't what they were and which names have come into the export list or left it (`src/exact/hi/change.blood`). A module is compiled again if its interface file says
that it uses one of these declarations, if its text mentions one of these names, if it is a name that syntax can use without a mention (`guard` in a monad comprehension with
`RebindableSyntax`, or the `main` of a program), or if its splices asked about one of either. For all others only the hashes in the interface file change, to
those that GHC would write now. A change without a name, for example an instance for another module's type, concerns every module that reaches it. GHC compares the
declarations too, but compiles every module again that imports one with a new export list. For a module of another package an interface file has a single hash, so fhc keeps a list
of its own of the names that are used from the project's other packages (`Store.used_elsewhere`).

**fhc also sees changes that GHC misses.** GHC compares hashes, and some things are in none of them: COMPLETE pragmas, annotations of a module, whether an instance may overlap, the
fixity of a pattern synonym or an associated type, what an associated type is in an instance next to its class, and the headers that the C code of a module includes. When one of these changes, `ghc --make`
and cabal leave modules as they are that would come out different from nothing, or wouldn't compile. The same goes for a new header that comes before the one that a module included.

**A file that appears can matter as much as one that changes.** A new `one/M.hs` takes the place of `two/M.hs` if `hs-source-dirs` names `one` first. So a build also notes where it looked for each module and header before it
found one (`src/drive/passed_over.blood`), and "nothing to do" means that nothing is there still. cabal does so for modules.

An object file that stays can differ from a new one in the numbers of local labels, because a module's names count, too. The same happens when GHC leaves a module alone.

**If code has changed that a module's splices can't run, the module stays.** GHC loads the object files of nearly all modules below a module before it runs its splices, and
compiles the module again when one of them changes. Most of that code has nothing to do with the splices. What they can run follows from the object files: fhc starts from the symbols
that the splices' own object files need, and follows relocations and jumps through the project's (`src/link/pieces.blood`, `src/drive/runnable.blood`). It does so when such a file has
changed for the first time, and keeps hashes of what it found beside the module's interface. If the changed files have nothing of it, or have the same as before, the splices would
give the same again, so only the hashes of these files in the interface are new. Splices that do input or output are left out of this. So are files that refer to code of other
modules than before: all that they refer to is loaded, too, and the interface names those files.

**If it is code that they can run, the splices run again before the module does.** The exact compiler keeps what they said to the process
that runs them, beside the interface (`src/exact/th/record.blood`). That process gets the same messages again, now with the new code. While its answers are the
same, the compiler would do the same as before, so if all of them are, the module's files stay here, too. Otherwise the module is compiled.

**Everybody else finds things where cabal puts them** (`src/drive/places.blood`), because scripts and agents know those places. Programs in `dist-newstyle/build` are
links to fhc's, and test logs and `cache/plan.json` are there, too. When a link replaces a program that cabal has built, fhc deletes cabal's note about it and the program's `Main.o`,
so that the real cabal links it again. Packages from git are unpacked in `dist-newstyle/src/NAME-VERSION`, never under the name of cabal's checkout: cabal runs `git reset --hard`
there, and without a repository in that folder git takes the project's own.

**A package from elsewhere that uses one of the project's packages is built with the project** (`src/packages/guests.blood`), such as `wai-logger` in the project of `wai`. It changes
with the project, so no store can have it, and cabal does the same. The planning process unpacks its archive in `dist-newstyle/fhc/cabal/src/NAME-VERSION`. From then on it is like one
of the project's own packages, but options for those don't concern it, and `all` doesn't name it.

**The planner tells the driver what the settings say about each package** (`src/drive/settings.blood`), because it has read them all: `cabal.project` and the files beside it, with their
conditions, the user's own configuration, and the command line. What a file says about a package by its name counts more than the command line does, as with cabal.

**What only cabal can build doesn't take the rest of the project with it.** `Unit.why_cabal` says whether that is so for a component; a command goes to cabal only if one of its targets
needs such a component. `Build.leave_rest` takes these targets out of a `cabal build` first, and cabal gets them by name when the others are built (`Unsupported.words`). It
leaves the command whole if cabal's part needs more than half of all components, since cabal would compile most of the project a second time.

**GHCi gets these files as they are.** `cabal repl` (`src/drive/repl.blood`) brings the component and all below it up to date, then starts `ghc --interactive` with the
component's modules as targets. GHCi takes a module's files only if it has the same options that the compiler had, and if the object file isn't older than the interface. fhc
leaves an object file alone that comes out the same again, so it sets the interface's time back (`trust`). Errors are left to GHCi, which compiles again what failed.

**An editor's language server gets such a session, too** (`Request.for_editor`). It sends a file and, with `--with-compiler`, a script in GHC's place, which notes the words of the
session and starts nothing; the language server then loads the modules itself. fhc asks the script which GHC it hands everything else to. If that is the project's, only the
session gets the script, and its files stay when fhc ends.

**The project's other libraries are linked and registered only for processes that aren't fhc's** (`src/drive/libraries.blood`): for GHCi, and for whoever reads the environment
file that `write-ghc-environment-files` asks for. fhc's own programs contain the object files, and its splices load them.

**Splices run in one process for each project** (`helper/Splice.hs`). It stays between builds, with the
packages' libraries loaded. A package that is being built has a process of its own, which ends with the build. If the process stops while a module needs it,
perhaps because of another module's splice, the module is compiled once more with a new one. GHC gets it only if that stops too, and the next build asks fhc first again.

**In a sandbox without sockets the process listens at a named pipe** in `dist-newstyle/fhc`, and makes two more for each connection (`src/th/line.blood`). Only builds in the
sandbox use it. A build outside has a process of its own at a socket, because any program in the sandbox could answer in the other one's place.

**`fhc clean` ends that process also if it is only just starting.** Behind a build, another fhc starts it for the next one. So `fhc clean` first deletes a note, `splicer.ahead`, and
then looks for processes, and whoever has started one looks for the note once it is there. It also waits until a process at a pipe has ended, which needs the names of its client's
pipes until then.

The process makes way for a new one once object files that were replaced take 1 GB, because GHC's linker gives no memory back. On macOS that linker also scatters an object's
sections once the lowest 2 GB are taken, and then stops the process; `helper/Near.c` gives it addresses of its own.

**Splices rarely call C code of the project, so modules don't wait for it.** If a splice's code lacks a symbol, fhc waits until the C sources of the units involved are compiled, links
them into a shared library, and runs the splice again (`Shop.c_library`). Later builds of that project name the library at once: the process may still have the one of an earlier build.

**C code rarely needs a header that GHC makes from a module, so it is compiled beside the modules, too.** `M_stub.h` has the functions that `M` exports to C. If the text of a C source, or of a header in
its folders, mentions such a file, or the C compiler doesn't find one, the source is compiled after the modules (`Recipe.late`). Then it is up to date only if the header is still the same.

## How the driver builds missing packages

**Packages go into a store of fhc's own**, on top of cabal's. Their names contain a hash of everything they are made from, as in cabal's store,
and fhc builds them without optimization, so they get other names there. A package that cabal's store has is used from there.

**The exact compiler compiles their modules, and GHC the few that it can't** (`src/packages/exact.blood`). Both write the
same interface files, so any mix of them works. Each processor gets a process of the exact compiler, as in a project, which hears of packages and
modules when it needs them. `helper/Compile.hs` is a GHC that stays alive too and compiles one module at a time, of any package. Of modules
without optimization it only does the first half: it hands over the program that is left before code generation (`helper/Program.hs`), and
`fhc.exact.backend` makes the object file, byte for byte what GHC would make. `Yard.hand` in `src/packages/yard.blood` is the only function that
knows who compiles a module.

**Only one fhc at a time builds packages this way**, so what another has just built needn't be built again. Packages that only cabal's way can build, most of them with a `Setup.hs` of
their own, come after that under a second lock: they can take minutes, and whoever needs other packages goes on meanwhile.

**One queue holds the steps of all packages**: unpack, configure, find the modules, compile each, link, register. A step waits only for the
steps it needs, whatever package they belong to, and the one with the longest chain of work behind it comes first
(`src/packages/board.blood`, `site.blood`).

**A package that doesn't fit is built as cabal does it** (`src/cabal/units`), for example one with a `Setup.hs` of its own. fhc compiles its modules, too: what cabal
or the `Setup` calls as `ghc`, `ghc-pkg`, `hsc2hs`, `alex` or `happy` is fhc (the last three if fhc has the version that the package gets), and fhc's own linker makes the programs, the
`Setup` itself too. After that the packages that need it are built here again. If a package can't be built at all, that also gives the user cabal's message.

## Where the code is

| Part | Source | What it does |
|---|---|---|
| Driver | `src/drive` | `cabal.project` → components, module graph, programs |
| Packages | `src/packages` | builds the packages that no store has, for fhc's store |
| Exact compiler | `src/exact` | a module → GHC's interface and object file; [exact.md](exact.md) has its stages |
| Fast compiler | `src/compile` and others, see below | a module → an object file and an interface of its own kind |
| Linker | `src/link` | object files, static libraries and shared ones → program, with only those object files of a static library or of the project's own that it needs. What it doesn't know it leaves to Apple's `ld` |
| Tools | `src/cabal`, `src/alex`, `src/happy`, `src/hsc2hs`, `src/ghc_pkg`, `src/shake`, and `src/ghc` for GHC's own command line | ports of the originals, each with a page here |
| Haskell helpers | `helper` | run splices and annotations, export interfaces for the fast compiler, compile what fhc can't; built with the project's own GHC |

## The fast compiler

| Stage | Source | From → to |
|---|---|---|
| One module | `src/compile` | runs the stages below |
| Preprocessor | `src/cpp` | `CPP` modules → plain source with the same line numbers (for both compilers) |
| Lexer | `src/lex` | bytes → tokens (for both compilers) |
| Parser | `src/parse` | tokens → `fhc.ast` |
| Renamer | `src/rename` | names → references, fixities, dependency order |
| Type checker | `src/tc` | `fhc.ast` → `fhc.core`, with class evidence made explicit |
| Deriving | `src/tc/derive` | `deriving` clauses → instances as syntax, checked like written ones |
| Template Haskell | `src/th` | splices → syntax, by asking the helper process |
| Lowering | `src/lower` | `fhc.core` → `fhc.stg` |
| Code generator | `src/gen` | `fhc.stg` → Mach-O object, in one pass without optimization |
| Interfaces | `src/db` | reads and writes the format in [interfaces.md](interfaces.md). GHC's interface files are exported once into one database |

**Types are checked, then forgotten.** Generated code depends on types only through how values are
held (pointer, integer, double) and which dictionaries are passed. The checker emits an untyped
core language directly, with class evidence filled in once its constraints are solved. There are no
coercions to carry around.

**Kinds are checked separately.** Kind arguments are left out of types everywhere, so the type
checker's work is about the types the user wrote. A separate pass infers kinds for declarations
and signatures.

**One interface format.** Dependencies and home modules use the same tables, so there is one way
to look anything up.

**Every node is a small value in an array.** Syntax, types and code are named by `u32` indexes
into arrays of their kind; index 0 means "none". A module is a handful of growing arrays, with
nothing to trace or free.

**Haskell runs in GHC's runtime.** Template Haskell needs to run arbitrary code, so a helper
process loads the packages' dynamic libraries and our object files and runs splices on request.
fhc answers its questions (`reify`) from the interface tables.

## Conventions

- Namespaces are `fhc.<directory>`; `fhc.ast`, `fhc.ext`, `fhc.stg`, `fhc.core` and `fhc.diag` hold
  the shared definitions.
- Internal errors never trap: report a `Diag` saying what isn't supported, so the driver can fall
  back to GHC.
- Error text and codes follow GHC's (`[GHC-83865]`), because people and agents know them.
- Hot paths index arrays; they don't clone, build strings or use `Map` where an array will do.
- Every stage is tested against GHC: the same tokens, the same syntax tree, the same programs
  accepted, the same output when run.
