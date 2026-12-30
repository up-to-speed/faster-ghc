# The exact compiler

`src/exact` compiles a module to the same bytes as GHC 9.8.4: the same `.o`, the same `.hi`. On arm64, for macOS and Linux, it does so with `-O0`, `-O` and `-O2`, on x86-64 with `-O0`.
It is a port of GHC's own pipeline, one stage at a time. Every stage takes and returns plain data, and for every boundary
there is a program that asks GHC for the real data, so each stage is written and tested on its own.

## Stages

| Stage | Files in `src/exact/` | Ported from (`compiler/GHC/`) | In → out |
|---|---|---|---|
| Flags | `flags` | `Driver/{Session,Flags}` | command line and pragmas → what is on |
| Parser | `parse`; `src/{lex,cpp,parse}` (shared with v1) | `Parser`, `SysTools/Cpp` | text → parsed tree |
| Interfaces, reading | `hi` | `Iface/{Binary,Syntax,Type}`, `IfaceToCore` | `.hi` → declarations |
| Renamer | `rn` | `Rename` | parsed tree → renamed tree |
| Type checker | `tc` | `Tc` | renamed tree → checked tree with evidence |
| Desugarer | `ds` | `HsToCore` | checked tree → Core |
| Core passes | `simpl` | `Core/{SimpleOpt,Opt/*}`, `Iface/Tidy` | Core → Core |
| Core to STG | `tostg` | `CoreToStg/Prep`, `CoreToStg`, `Stg` | tidied Core → STG |
| STG to Cmm | `stgcmm` | `StgToCmm` | STG → Cmm |
| Cmm passes | `cmm` | `Cmm/{Pipeline,LayoutStack,ProcPoint,Info,Info/Build,...}` | Cmm → raw Cmm |
| Native code | `ncg` | `CmmToAsm`, `Cmm/Opt` | raw Cmm → instructions |
| Assembler | `asm` | clang's assembler; for Linux GNU's | instructions → `.o` |
| Interfaces, writing | `hi` | `Iface/{Make,Recomp}` | tidied module → `.hi` |

`src/exact/backend` runs the stages from Core to STG to the assembler as one function. **`src/exact/compile` runs all of them**: `start_module` reads the options and
the source, `finish_module` gives the object and the interface.

**Everything from the renamer to CorePrep shares the namespace `fhc.exact.core`**, with files in different folders, because it all works on one
`Store` and Blood has no relative names. Names must be unique in it, so functions are methods: of `Store` if they only need types and names, of
`Tc` in the renamer, the type checker and the desugarer ([typecheck.md](typecheck.md)), and of a struct of its own for each Core pass. The back
end's namespaces are `fhc.exact.{stg,stgcmm,cmm,ncg,asm}`.

Where the stages stand:

| Stage | State |
|---|---|
| Assembler | done: 1,326 of 1,326 objects are clang's ([asm.md](asm.md)) |
| Native code | done: 2,578 of 2,578 objects are GHC's when it starts from GHC's raw Cmm ([ncg.md](ncg.md)) |
| Cmm passes | done: 888,768 of 888,768 groups at `-O0` and 1,853 of 1,853 at `-O2` are GHC's, with all their unique numbers ([cmm.md](cmm.md)) |
| Core to STG | done, CorePrep included: at `-O0` 425,948 of 425,951 bindings after CorePrep and 433,256 of 434,015 of the final STG are GHC's, uniques included, in GHC's own packages (`ghc` too) and Hackage; 757 of the others are in modules that switch `-O` on themselves, which this comparison leaves out ([tostg.md](tostg.md)) |
| STG to Cmm | done: 655,518 of 655,518 groups of GHC's own packages at `-O0` and 1,839 of 1,839 at `-O2` are GHC's, with all their unique numbers. From GHC's STG on to the object file, 3,498 of 3,498 objects are GHC's ([stgcmm.md](stgcmm.md)) |
| The whole back end | `fhc.exact.backend.compile`, from the tidied program to the object file: 3,030 of 3,081 object files are GHC's; the other 51 differ only in numbers of local labels ([tostg.md](tostg.md), "Numbers"). `Data.Map.Internal` takes 23 ms; GHC takes 190 ms for the same stages without the assembler |
| Desugarer | done: 3,132 of 3,146 modules of Hackage and GHC's own packages are GHC's (names without unique numbers), none differs ([ds.md](ds.md)) |
| Core passes | done: at `-O0`, after each of the three passes, 3,126 of 3,146 modules of GHC's own packages and Hackage are GHC's, uniques included; the others switch `-O` on themselves, but for one that imports such a module. The 25 passes of `-O2` are compared by the finished files ([simpl.md](simpl.md)) |
| Types and coercions | done: GHC's functions on them, which all stages before STG use ([core.md](core.md)) |
| Deriving | done: on 627 of 627 groups of declarations of Hackage and GHC's own packages the instances, their code and all unique numbers are GHC's ([deriving.md](deriving.md)) |
| State of the front end | done: `Tc`, constraints, evidence, origins, for the renamer, the type checker and the desugarer ([typecheck.md](typecheck.md)) |
| Syntax tree | done: read and printed at all three stages, for every module of the corpus and of GHC ([syntax.md](syntax.md)) |
| Reading interfaces | done: what we load from GHC's own files and a cabal store's is what GHC loads ([hi.md](hi.md)) |
| Writing interfaces | done: from GHC's own inputs, whole files come out byte for byte, with all fingerprints: 1,288 modules of 126 Hackage packages and GHC's `base`, `containers`, `template-haskell` ([hi.md](hi.md)) |
| Parser | done but for `OverloadedRecordUpdate`, which goes to GHC. Of the 190,603 source files in 9,003 archives from Hackage, every other one that GHC accepts gives GHC's tree |
| Renamer | done: 3,225 of 3,226 modules of Hackage and GHC's own packages are GHC's |
| Type checker | done: 1,347 of 1,348 modules of Hackage are GHC's; the last one has a splice, which the tool for this comparison doesn't run ([typecheck.md](typecheck.md)) |
| Splices and annotations | done but for a few functions (see "How splices run"). Of 636 modules that have some, nearly all of them from GHC's test suite, 418 come out as GHC's in every byte, also with `-ddump-splices`; 200 are refused in GHC's words; 18 go to GHC. Of Cubix's 254 modules all objects are GHC's in every byte |
| Documentation comments (`-haddock`) | done, also for splices that read and write them: 2,149 of 2,164 modules of Hackage and GHC's own package are GHC's, none differs ([haddock.md](haddock.md)) |
| Files for editors (`-fwrite-ide-info`) | done but for typed quotations: of 204 modules of eleven Hackage packages, 199 are GHC's, 1 differs and 4 go to GHC ([hie.md](hie.md)) |
| Whole modules, from the source to both files | of 1,348 Hackage modules at `-O0`, 1,338 have GHC's interface and 1,336 GHC's object in every byte. 7 weren't ported when that was measured: 4 ask for `-O` themselves, which works by now, and 3 for something rarer. The last 3 import one of these. Of the 34 packages that come with GHC, without `ghc` itself, all 1,072 interfaces and 1,048 objects are GHC's, and of `ghc` itself all 812 interfaces and 752 objects. 14 of these modules ask for `-O2` or `-fspec-constr`. Of 131 Hackage packages with `-O2`, all 1,219 interfaces and 1,216 of 1,217 objects are GHC's ([simpl.md](simpl.md)). Of Cubix at its commit c3bb5b14, with tests and benchmarks, all 254 objects are GHC's, and 205 interfaces. The 49 others list object files of the project's own packages among the files that a splice depends on, where GHC lists the shared libraries that it links to run the splice; fhc doesn't make those |

`-O0` still runs several passes over Core: the simple optimiser after desugaring, one run of the simplifier with
occurrence analysis, tidying, CorePrep. It never writes unfoldings into interfaces, except the compulsory ones.

## What "the same bytes" means

- Measured: `ghc -O0` gives the same `.o` for a module every time it is run the same way. Between `--make` and one-shot `-c`,
  only the numbers inside local label names (`_Lc1WQ_info`) differ: they are GHC's unique numbers, taken from one counter that runs
  through the whole compilation. Code, data and relocations are the same.
- So we aim in three steps: (1) `.o` equal apart from the numbers in local label names; (2) `.hi` equal; (3) the numbers too, against
  one-shot `ghc -O0 -c`, which is how GHC's own build compiles.
- **The order of a static reference table is the order of its names' numbers**, and imported names get theirs when their interface file is opened. So step 1 needs
  files opened in GHC's order, which needs GHC's laziness ([hi.md](hi.md)). With `--make` the tables also depend on the modules compiled before in the same process.
- For step 3 a port must take unique numbers from the supply exactly where GHC does, including laziness: `fhc.exact.Uniques`
  behaves like GHC's `UniqSupply`, whose nodes get a number when first looked at. Keep the calls in place even where it seems pointless.
  Where GHC takes a unique without looking at it, call `take_later`; the stage that first looks at it calls `look`.
- Where GHC iterates over a map or set keyed by uniques (`LabelMap`, `UniqFM`, `UniqSet`, `VarEnv`), the order is that of the unique numbers.
  Where it uses the deterministic versions (`UniqDFM`, `DVarSet`), it is insertion order. The port must do the same.

## How to port

- One GHC module becomes one file (or a few) with a first line `/// Ported from GHC.X.Y.` and the same function names in snake_case.
  A reader should be able to hold both side by side. Leave out what macOS and Linux on arm64 and x86-64 can never reach (profiling, ticky, other
  platforms, `-g`, debug assertions) and say so in one line where it is cut. What differs between them asks `fhc.target.Target`.
- Laziness, knots and closures become explicit state: a `mut` struct for the monad, ids instead of recursive values, enums instead of
  stored functions. Data structures may be faster ones, if the order of iteration is preserved.
- Shared types are in `src/exact/base.blood`, `src/exact/cmm/cmm.blood`, `src/exact/stg/stg.blood`, `src/exact/core/*.blood`, `src/exact/hs/tree.blood`. Whoever needs a change to one
  makes it, and keeps it small.
- What we can't do yet is reported as `fhc.diag.Diag` with code `fhc.diag.UNSUPPORTED`, never a trap: that module then goes to GHC.

## How the driver runs it

`fhc.exact.core.Session` (`src/exact/compile/session.blood`) is a compiler that stays for many modules. It starts with the packs of all packages and an
image of what GHC knows without reading a file (`helper/builtin-9.8.4.txt`, which `out/stages --builtin FILE` writes), finds each module's imports itself, and
takes the interface files of the project's own modules as they are made. `src/drive/exact_worker.blood` is the process around it.

**The process answers twice**: when the interface file is there, so that others can go on with it, and when the object file is. The code generator can still refuse a
module after the first answer. GHC then compiles it, and if its interface were another one, the build would start again without the exact compiler. With `-O` both answers
come at the end, because the interface then says what the code generator has found out about each function.

**A module may not depend on those compiled before it in the same process.** Strings, names and the places of declarations stay in the store; unique numbers,
declarations and which files are open start anew (`src/exact/hi/reuse.blood`). `compilespeed --one-store --digest FILE` compares: its checksums must be
those of a run without `--one-store`. `src/drive/tests/exact.sh` builds a project with this compiler and with `ghc -c` alone and compares the files.
`tests/packages/compilers.sh PROJECT` does the same with all packages that a project lacks, and lists the modules that GHC still had to compile, with the reasons.

## How splices run

**A splice becomes an object file, and a process with GHC's libraries runs it** (`helper/Splice.hs`). GHC interprets the same expression as byte code. The
renamer stops at a splice; `Tc.run_splice` (`src/exact/th/run.blood`) type checks the expression, takes it through all later stages, and sends the object
file with its one symbol. The process loads it with the code it needs, runs it, and sends the syntax back, which `src/exact/th/convert*.blood` turns into a
parsed tree, as `GHC.ThToHs` does. The renamer goes on with that.

- **The process asks when a splice wants to know something.** `reify`, `lookupName` and the like become questions, and the compiler answers from its
  `Store` (`src/exact/th/reify*.blood`). It goes through an answer in GHC's order, because the interface files that are read on the way take numbers. For a class GHC also reads the
  instances of its type families, which it then leaves out.
- **New names have GHC's numbers.** Each message has the next free number, because `newName` in the process and the compiler take numbers from one counter.
  Before GHC runs an expression, the simplifier, CorePrep and the passes on STG go over it and take numbers. We do the same (`Tc.compile_splice`); the code that we make from
  the result takes none, because GHC makes byte code from it.
- **The code of a splice is compiled as GHC does it for byte code** (`ToStg.for_splice`): a variable of a `let` counts as untagged, so the last pass on STG evaluates it before it
  goes into a strict field, which takes two numbers. The code generator reads no interface file to find out whether a value is a function, because the byte code generator
  never asks. If it did, GHC would read the same file later and take the numbers then.
- **`-ddump-splices` shows what splices have become.** `Tc.note_ran` notes each splice, and `src/exact/msg/dumps.blood` makes the texts at the end, among what the splices themselves have
  printed. They are GHC's, with the numbers of local names. GHC prints a splice at once, which also makes the texts of type-level strings in it, so `Tc.make_texts_of` does that then.
- **An interface lists the libraries that splices needed in the order in which GHC loads them.** `SpliceCode.loaded` (`src/drive/splice_code.blood`) and `UnitState` (`src/ghc/units.blood`)
  work it out from the order in which GHC first meets the ids of packages: `base`, those in the databases, and then `template-haskell` and the others whose id is their name.
- **Every expression, pattern and type splice leaves a round for finalizers** at the end of the module, also when it has none (`Tc.add_finalizers`). The round takes two numbers.
- **The code that a splice needs decides about recompilation.** GHC writes into the interface which object files and libraries it loaded for a splice, with
  their hashes. `src/exact/th/needed.blood` finds the same ones, from the external names in the splice's code.
- **The modules that a splice needs are opened in GHC's order.** GHC opens their interface files when it links the byte code, in the order in which the byte code names them, and that
  order decides the one of the names in a reference table. `Module.names_in_byte_code` (`src/exact/stg/byte_code.blood`) goes through the program as GHC's byte code generator does.
- **Typed splices run after type checking**, when their types are known (`src/exact/th/typed.blood`), then the finalizers of all splices, then the module's
  exports are checked. Annotations are expressions that run in the same way (`src/exact/th/annotation.blood`), except for strings, which need no process.
- **The process starts with the first splice that runs.** `SpliceServer` gives its address; the driver keeps one process for each project,
  and one for each package while it builds it. Our `ghc` command uses the same process ([ghc.md](ghc.md)).
- **Declarations that a splice adds come behind its group** (`addTopDecls`): `Tc.rn_added_decls` renames them as a group of their own, and both are type checked together. What a finalizer adds
  comes at the end of the module.
- **C code that a splice adds is compiled with the module** (`addForeignSource`, as in `inline-c`): `StubFiles.compile_all` (`src/exact/compile/stub.blood`) has the C compiler make an object of
  each file, and merges them all into the module's object file.
- **The compiler that has no host can't run a splice** (`SpliceHost.None`): the module then goes to GHC, as with everything that isn't ported. So does `addCorePlugin`.
- **A splice that fails ends the module with GHC's words** (docs/messages.md, "Errors"). The process sends what `show` makes of the exception; the place, the splice's code and
  what the compiler was doing are the compiler's. If the splice made something that isn't Haskell, the compiler notices when it reads the result (`src/exact/th/convert.blood`), and
  asks the process for the result in Haskell's syntax, which GHC shows in its message (`Tc.not_converted`).

    tests/splices/run.py [TEST..]     # the modules of GHC's test suite that have splices or annotations, against `ghc -c`: files and errors
    tests/splices/run.py --command G  # the same with fhc's `ghc` command G, which starts anew for each module
    tests/splices/run.py own/         # our own ones: comments around splices, names that only splices have, all that can go wrong in a splice
    tests/splices/run.py --flags "-ddump-splices -dth-dec-file"    # with options; what they show is compared, too
    tests/splices/near.sh             # an object file loads though the low addresses are taken (`helper/Near.c`)

## How dumps are made

`-ddump-simpl` and its like show a stage in GHC's words. `src/exact/flags/dumps.blood` lists the options that fhc follows; with any other one GHC compiles the module.

- **Each is printed where GHC prints it**, between two passes: `Tc.show_program` for Core, `Tc.show_stg` for STG (`src/exact/msg/core_dumps.blood`), `Dumper` for Cmm
  (`src/exact/cmm/dump.blood`). The place matters: GHC gives some names their number when it first looks at it, and printing is a look.
- **`src/exact/ppr` has GHC's printers**: `core`, `coercion`, `id_info` and `stg` for programs, `ty` for types, `names` for names, all on the layout engine in `ppr`, a port of
  GHC.Utils.Ppr.
- **What a printer can't write goes to GHC.** It calls `Ppr.unported`, nothing of the dump appears, and GHC compiles the module.

## Testing whole modules

    tests/exact.sh                    # all tests that don't need a package: the suites of the stages, unit tests and the cases below. 20 seconds
    tests/compile/run.sh [CASE..]     # from the source to the `.hi` and the `.o`, against `ghc -O0 -c`
    tests/compile/package.py out/StateVar -- -isrc src/Data/StateVar.hs     # a whole package, with the arguments that `ghc --make` would get

A case is a folder of Haskell files, with `options` for flags of GHC. `boot` has modules that import each other through `hs-boot` files, `quotes` has quotations of
every kind of syntax, `lines` has files that generators leave, `cheap` has options that change something even without optimization, `annotations` has annotations that
are strings, `stubs` has foreign declarations that need C code, `static` has static pointers, and `optimised` has modules that ask for `-O`, `-O2` or single passes, and
one without that imports them. GHC compiles each module in a process of its own, because with
`--make` the order of reference tables depends on the modules before.

**Compare GHC's own packages with the warning flags of its real build, never with `-w`.** With `-w` GHC 9.8.4 refuses correct programs: it doesn't find the instances of
a wired-in type that no source file mentions. `f x y = compare (g x) (g y) where g z = if isNaN z then Nothing else Just z` gives "No instance for (Ord (Maybe Double))" in a
module that imports neither `Maybe` nor the Prelude, as in GHC.Types.SaneDouble. Only the check for deprecated names opens GHC.Maybe, and `-w` turns that check off.

## Testing a stage alone

`tools/oracle/stages/` is a Haskell program built with the GHC API. `build.sh` there makes `out/stages`, which compiles as `ghc` would, with
the same command line, the same `.o` and `.hi` files, and also writes the data at the boundaries it is asked for:

    out/stages --stage cmm,rawcmm --dump DIR -O0 -c M.hs      # writes DIR/M.cmm and DIR/M.rawcmm
    tools/oracle/stages/export.py async-2.2.6                 # whole packages; -h lists the options

`tools/oracle/stages/ghc_source.py TREE OUT` prepares GHC's own compiler and libraries, and `export.py --args OUT/args base-4.19.2.0` takes them.

| Stage | What it is | Reader |
|---|---|---|
| `ps`, `rn`, `tc` | the parsed, renamed and type-checked module ([syntax.md](syntax.md)) | `fhc.exact.core.SyntaxDump` |
| `solve` | each group of constraints that the solver gets, and what it makes of it | `fhc.exact.core.SolveDump` |
| `deriving` | each group of derived instances | `fhc.exact.core.DerivingDump` |
| `lookups` | GHC's answers to look-ups of instances and to reductions of type families | `fhc.exact.core.Dump` |
| `iface` | what goes into a new interface file | `fhc.exact.core.NewIfaceDump` |
| `dsraw` | the program that the desugarer makes (`ModGuts`), before the simple optimiser | `fhc.exact.core.Dump` |
| `ds` | the same after the simple optimiser, as the Core passes get it | `fhc.exact.core.Dump` |
| `checks` | answers of GHC's functions on the types and coercions of a program | `fhc.exact.core.Dump` |
| `simpl` | the program after the Core passes | `fhc.exact.core.Dump` |
| `tidy` | the program after tidying (`CgGuts`) | `fhc.exact.core.Dump` |
| `prep` | the program after CorePrep | `fhc.exact.core.Dump` |
| `stg0` | the STG program that CoreToStg makes, before unarisation | `fhc.exact.stg.Dump` |
| `stg` | the final STG program that STG to Cmm gets, and what it asks about types | `fhc.exact.stg.Dump` |
| `cmm` | the groups that `cmmPipeline` gets, of Haskell modules and of `.cmm` files | `fhc.exact.cmm.Dump` |
| `rawcmm` | the raw groups that the native code generator gets | `fhc.exact.cmm.Dump` |

Each boundary has one Haskell file there and one reader in Blood next to the types it fills, built on `fhc.exact.DumpReader`;
the track that consumes the data owns both. The text format follows the Blood declarations mechanically:

- A value is its variant's name followed by its fields in declared order, separated by spaces or newlines. A struct is just its fields.
- A list is its length, then its items. A `bool` is `0` or `1`. Numbers and uniques are decimal.
- A string is in double quotes; every byte outside printable ASCII, and `"` and `\`, is written `\xx` in hex.
- Things referred to by id are written once, in tables at the front, in id order from 1: `strings N`, `modules N` (unit, name), `names N`
  (unique, module, occurrence, space, sort; `ps`, `rn` and `tc` add the place where it is defined), then the stage's own, such as `labels N`. The first line is `stage NAME`, the last `end`.
- A Core dump writes the declarations of type constructors, classes, ... in full if they are at most 5 steps from the program; those further away are
  `Unloaded`: name and kind only.
- Each Cmm group starts with `Group BEFORE AFTER`: GHC's unique counter when the next stage got the group, and when it was done with it.
- Dumps from `tc` to `prep` have a line `counter N`: GHC's unique counter when the next stage got the program. In `tidy` and `prep` two more
  numbers follow: if GHC read an interface in the middle of CorePrep, where the counter was then and how many numbers that took. These two
  end with `things`: what the next stage looks up by key.
- `dsraw`, `ds` and `simpl` dumps have two more parts before `counter`: `knownfaminsts`, the instances of the families in the dump, also those of other
  modules, and `flags`, what the module's options change in the Core passes: GHC's names of flags with `+` or `-`, then `simplPhases`, `maxSimplIterations`
  and `simplTickFactor`.
- A `cmm` dump also has the table `supply N`: the nodes of STG to Cmm's supply of uniques that GHC looked at, by number. Each is its number, that
  of the node above it (0 for none), and 1 if it is that node's right branch. `Dump.open_later` uses it to give the uniques without numbers.

Two programs are compared as text: `out/core --print FILE` prints a dump of any stage from `ps` to `prep` so that only real differences show
([syntax.md](syntax.md)). Cmm is compared after renaming uniques in order of first appearance. The last check is always the real one: whole object files
from the port fed with GHC's data, against GHC's object files (`tools/oracle/objects.py` shows where two differ).
