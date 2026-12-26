# ghc: GHC's command line on our compiler

`src/ghc` takes the command line of GHC 9.8.4 and writes the files that GHC would write with `-O0`: objects, interface files, rules for
`make`, programs. Build systems that call `ghc` for each module, as Hadrian and shake do, then run on our compiler without knowing it.

    blood build fhc.ghc.main -o out/ghc
    out/ghc -c -this-unit-id main Lib.hs -o Lib.o

It needs the real GHC beside it, as `FHC_GHC` or as the next `ghc` in the search path. **What isn't ported, and every command with a mistake in
it, goes to the real GHC with the same words**, so errors read as GHC's do. It keeps what it knows about GHC and its packages
in `~/.cache/fhc/ghc`, or in `ghc` below `$FHC_CACHE`.

## What it does itself

| Command | What for |
|---|---|
| `-c` with one module or `hs-boot` file | the exact compiler ([exact.md](exact.md)) writes object, interface and C stubs, also with `-dynamic-too` and `-haddock` |
| `-c` with C, C++, Objective-C or assembler files | starts the C compiler with GHC's words |
| `-M` | rules for `make`, for all modules at once |
| no mode, or `--make`, without modules | links programs and libraries, with GHC's order of packages and libraries |
| `--abi-hash` | one hash for the interfaces of a library, as Cabal asks for |
| `--info`, `--numeric-version`, `--print-..`, `--supported-..` | the real GHC's answer, asked once and remembered |

## What goes to the real GHC

- `--make`, `-e` and `--interactive` with modules, `.cmm` files, `-prof`, options of plugins and hs-boot signatures.
- Modules that the exact compiler refuses: `-O`, on the line or in a pragma, splices, and the few warnings whose text isn't
  ported ([messages.md](messages.md)).
- Modules with warnings if `GHC_COLORS` asks for other colours than GHC's own.
- `-c` for a module whose object is newer than its source, where GHC would first see whether anything has to be done.

`FHC_GHC_WHY=1` says on standard error why a command goes to the real GHC. With `FHC_GHC_ONLY=1` such a command fails instead.
`FHC_GHC_LOG=FILE` adds a line of JSON for each command: how long it took, why the real GHC did it, directory and words.

## How it works

Each command is a process of its own, so what it has to read decides how long it takes. The interface files of installed packages lie in one file for each
package, which is mapped into memory. A package whose files can still change, such as those in Hadrian's `inplace` databases, is read each time.

| File | What it does | GHC's module |
|---|---|---|
| `main.blood`, `original.blood` | modes, the real GHC and its answers | `ghc/Main`, `GHC.Settings.IO` |
| `words.blood`, `table.blood`, `flags.blood` | response files, options and what the driver takes from them | `GHC.Driver.{CmdLine,Session}` |
| `units.blood`, `packs.blood` | which packages a command sees, and in which order they are linked | `GHC.Unit.State` |
| `compile.blood`, `finder.blood` | one module, and where its files are | `GHC.Driver.Pipeline.Execute`, `GHC.Unit.Finder` |
| `graph.blood`, `depend.blood` | the modules that are reached through imports, and `-M` | `GHC.Driver.{Make,MakeFile}` |
| `foreign.blood`, `link.blood` | the C compiler and the linker | `GHC.SysTools.Tasks`, `GHC.Linker` |

`tools/gen_ghc_options.py` writes `table.blood`, the list of all 1,074 options, from GHC's source.

## Tests

| What | How |
|---|---|
| 114 commands in small projects: exit codes, messages and all files | `tests/ghc/run.sh [CASE..]` against recorded answers, `run.sh --again` records them anew |
| All modules of packages, each in a process of its own | `python3 -I tests/ghc/packages.py PLACE ORDER.json.. [-- OPTION..]` |

`packages.py` compared 2,164 modules, those of 145 Hackage packages and GHC's own `ghc` package, with `-haddock`: 2,149 are GHC's in every byte, none differs,
and the others go to GHC, nearly all because they ask for `-O` ([haddock.md](haddock.md)).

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
