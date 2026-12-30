# Files for editors

With `-fwrite-ide-info`, GHC writes an `.hie` file for each module: what stands at each place of the source, of which type it is, and how the names there are used.
Haskell Language Server, hiedb, weeder and stan read them. The exact compiler writes the same bytes. Without the flag none of what follows runs.

## From a module to its file

| Step | Files in `src/exact/hie` | GHC's module |
|---|---|---|
| The parser notes places that nothing else asks for, such as those of the arguments in a type's head | `places.blood` | `GHC.Parser` |
| A walk through the typechecked bindings and then through the renamed module lists what it finds: syntax, types, names, and with `-haddock` the comments | `walk.blood`, `decls.blood` | `GHC.Iface.Ext.Ast` |
| The list becomes a tree: what lies within a place becomes its child | `nodes.blood` | `GHC.Iface.Ext.Utils` (`mergeSortAsts`) |
| Each type gets a number, and equal types the same one | `write.blood` | `GHC.Iface.Ext.Utils` (`compressTypes`) |
| All of it is written, last the tables of names and texts | `write.blood` | `GHC.Iface.Ext.Binary` |

**The order of the walk shows in the file.** If two types belong to the same name at the same place, the first one stays. If a local name says several places, as the kind
variables of a declaration do, the table of names has the one that is written last. So the walk goes through the trees as GHC's does, although editors wouldn't see a
difference.

**`forall` types are found by a hash.** GHC finds equal types in a trie. Our map for types compares a type that begins with `forall` with all others of that kind, and a
module such as aeson's `Data.Aeson.Types.ToJSON` has thousands of them.

## What `--make` adds

`ghc --make` writes other `.hie` files than `ghc -c`. A name from another module has the place where it is declared, but only if the same run of GHC has compiled that module:
an interface file doesn't say it. Our `--make` compiles modules in several processes, so it reads these places from the `.hie` files of the modules that declare the names
(`earlier.blood`).

**`fhc build` puts these places in for all modules of the same component**, also for those that an earlier build has compiled. With cabal and GHC, places in modules that
were left alone are missing after an edit. If a declaration only moves, modules that use it are left alone, as with GHC, and their files still have its old place.

**With `--make`, our files have the names at one place in the order of `ghc -c`.** GHC sorts them by the numbers that names got when it first met them, and with `--make`
these depend on all modules compiled before. Whoever reads the file sorts the names anew, so only a comparison of bytes shows it. `hie.py --loose` compares without this order.

## Tests

| What | How |
|---|---|
| Modules with every kind of syntax, evidence, kind variables, comments, `LINE` pragmas | `tests/ghc/run.sh editors`, and `make` for `--make` |
| Whole packages | `python3 -I tests/ghc/packages.py PLACE ORDER.json.. -- -fwrite-ide-info` |
| What a file says, or how two differ | `python3 -I tests/ghc/hie.py FILE [FILE]` |

## What is missing

- **`-fvalidate-ide-info`**, with which GHC checks its own file, and modules with typed quotations (`[|| .. ||]`). They go to GHC.
- **Places of names from other modules, if GHC compiles a module during our `--make`.** It does so in a process of its own, as `ghc -c`.
- **A type that GHC has twice.** In the table for megaparsec's `Text.Megaparsec.Internal`, GHC doesn't find a `forall` type that is there already and adds it once more. Ours
  has it once, so all later numbers differ.
- **Some nodes of files in which a line marker goes back.** The places of two declarations can then overlap. GHC loses one of two such nodes, and which one depends on the
  order in which it merges them. With markers at random places, about 1 file in 30 has another node than GHC's.
