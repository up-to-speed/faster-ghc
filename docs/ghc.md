# ghc: GHC's command line on our compiler

`src/ghc` takes the command line of GHC 9.8.4 and writes the files that GHC would write with `-O0`: objects, interface files, rules for
`make`, programs. Build systems that call `ghc` for each module, as Hadrian and shake do, then run on our compiler without knowing it, and so does
whoever types `ghc Main.hs`.

    blood build fhc.ghc.main -o out/ghc
    out/ghc -c -this-unit-id main Lib.hs -o Lib.o
    out/ghc Main.hs && ./Main

It needs the real GHC beside it, as `FHC_GHC` or as the next `ghc` in the search path. **What isn't ported, and every command with a mistake in
it, goes to the real GHC with the same words**, so errors read as GHC's do. It keeps what it knows about GHC and its packages
in `~/.cache/fhc/ghc`, or in `ghc` below `$FHC_CACHE`.

## What it does itself

| Command | What for |
|---|---|
| `-c` with one module or `hs-boot` file | the exact compiler ([exact.md](exact.md)) writes object, interface and C stubs, also with `-dynamic-too` and `-haddock`. If there are files from an earlier time, it first sees whether they are still right, as GHC does |
| `--make`, or no mode, with modules | compiles all modules that these reach, as far as something has changed, and links the program or the library |
| `-c` with C, C++, Objective-C or assembler files | starts the C compiler with GHC's words |
| `-M` | rules for `make`, for all modules at once |
| `--make`, or no mode, without modules | links programs and libraries, with GHC's order of packages and libraries |
| `--abi-hash` | one hash for the interfaces of a library, as Cabal asks for |
| `--info`, `--numeric-version`, `--print-..`, `--supported-..` | the real GHC's answer, asked once and remembered |

Files with a package environment count as they do for GHC: those that `-package-env` or `GHC_ENVIRONMENT` names, `.ghc.environment.*` in the folder or above it, and
the user's own.

## What goes to the real GHC

- `-e` and `--interactive`, `.cmm` files, `-prof`, options of plugins and hs-boot signatures.
- Modules that the exact compiler refuses: `-O`, on the line or in a pragma, splices, and the few warnings whose text isn't
  ported ([messages.md](messages.md)). `--make` has the real GHC compile only these and does the others itself.
- Modules with warnings if `GHC_COLORS` asks for other colours than GHC's own.
- `--make` with an import that isn't there, with modules that import each other in a circle, or with something that GHC warns about before it compiles: modules that
  aren't listed, packages that aren't needed.

`FHC_GHC_WHY=1` says on standard error why a command goes to the real GHC. With `FHC_GHC_ONLY=1` such a command fails instead.
`FHC_GHC_LOG=FILE` adds a line of JSON for each command: how long it took, why the real GHC did it, directory and words.

## How it works

Each command is a process of its own, so what it has to read decides how long it takes. The interface files of installed packages lie in one file for each
package, which is mapped into memory. A package whose files can still change, such as those in Hadrian's `inplace` databases, is read each time.

`--make` first reads the heads of all modules and puts them into GHC's order. Then up to eight processes of this program compile them. Each one stays for many
modules and keeps the interface files that it has read. GHC only does that with `-j`; here it is always so, and what the modules have to say is printed in GHC's
order. Up to three modules, or modules that all wait for each other, are compiled in the first process.

**`--make` writes the objects that `ghc -c` writes for each module.** GHC's own two ways differ in the numbers of local labels and in the order of references
in some tables, because `ghc --make` goes on counting from one module to the next. The interface files are the same. Code can differ, too, where some modules ask
for `-O` in a pragma: `ghc --make` reads the interface of an installed module only once, with or without the bodies that can be inlined, as the first module needs it.

| File | What it does | GHC's module |
|---|---|---|
| `main.blood`, `original.blood` | modes, the real GHC and its answers | `ghc/Main`, `GHC.Settings.IO` |
| `words.blood`, `table.blood`, `flags.blood` | response files, options and what the driver takes from them | `GHC.Driver.{CmdLine,Session}` |
| `units.blood`, `packs.blood` | which packages a command sees, and in which order they are linked | `GHC.Unit.State` |
| `compile.blood`, `finder.blood` | one module, and where its files are | `GHC.Driver.Pipeline.Execute`, `GHC.Unit.Finder` |
| `src/exact/hi/recompile.blood` | whether a module has to be compiled again | `GHC.Iface.Recomp` |
| `graph.blood`, `depend.blood` | the modules that are reached through imports, and `-M` | `GHC.Driver.{Make,MakeFile}` |
| `make.blood`, `lanes.blood` | `--make`: the order of the modules, and the processes that compile them | `GHC.Driver.Make` |
| `environment.blood` | package environments | `GHC`, `GHC.Driver.Session` |
| `foreign.blood`, `link.blood` | the C compiler and the linker | `GHC.SysTools.Tasks`, `GHC.Linker` |

`tools/gen_ghc_options.py` writes `table.blood`, the list of all 1,074 options, from GHC's source.

## Tests

| What | How |
|---|---|
| 201 commands in small projects: exit codes, messages and all files | `tests/ghc/run.sh [CASE..]` against recorded answers, `run.sh --again` records them anew |
| All modules of packages, each in a process of its own | `python3 -I tests/ghc/packages.py PLACE ORDER.json.. [-- OPTION..]` |
| Whole packages with `--make`: anew, once more, and with a remark added to one module | `python3 -I tests/ghc/make.py PLACE ORDER.json.. [-- OPTION..]` |

`packages.py` compared 2,164 modules, those of 145 Hackage packages and GHC's own `ghc` package, with `-haddock`: 2,149 are GHC's in every byte, none differs,
and the others go to GHC, nearly all because they ask for `-O` ([haddock.md](haddock.md)). With `--twice` it compiles each module again beside its old interface.
Of `ghc-prim`, `ghc-bignum` and `base`, 318 of 320 modules are GHC's in every byte. The other two ask for `-O2`.

`make.py` with aeson, megaparsec and hspec-core, one package after the other: anew 1.5 s instead of GHC's 19.2 s, with nothing changed 0.42 s instead of 2.8 s, and with
one module changed 0.44 s instead of 3.0 s.

## Building GHC with it

`tests/ghc/hadrian` builds GHC 9.8.4 with Hadrian and this program in the place of the GHC that is there. The first stage, GHC's own package and all that it
needs, takes 1 min 55 s instead of 3 min 39 s with six jobs at a time. Both ran at `-O0` and without `-haddock`.

| Script | What it does |
|---|---|
| `build.sh TREE HADRIAN PLACE ARGS..` | the build, with our tools or, for comparison, with the original's |
| `compare.py THEIRS OURS` | compares two `_build` directories, all files byte for byte |
| `objects.py THEIRS OURS` | says how two objects differ, or all those in two directories |
| `module.py PLACE REFERENCE MODULE.o..` | compiles single modules again and compares them |
| `record.sh TREE HADRIAN PLACE ARGS..` | only writes down which commands Hadrian runs |
| `depends.py TREE RECORD OURS` | repeats the `ghc -M` commands of a record |
| `libraries.py TREE BUILD OUT` | writes the orders with which `packages.py` compiles `ghc-prim`, `ghc-bignum` and `base` |
