# Documentation comments in interface files

With `-haddock`, GHC writes the documentation comments of a module into its interface file, and `haddock`, `:doc` in GHCi and editors read them from there.
Hadrian compiles GHC's libraries in this way. The exact compiler writes the same bytes. Without the flag it skips these comments, and none of what follows runs.

## From a comment to the interface file

| Step | Files | GHC's module |
|---|---|---|
| The lexer keeps comments that begin with `\|`, `^`, `*` or `$name` | `src/lex/doc.blood` | `GHC.Parser.Lexer` |
| Each comment goes to the declaration, argument, field or instance that it stands before or behind | `src/exact/parse/haddock.blood` | `GHC.Parser.PostProcess.Haddock` |
| Names in quotes are looked up | `src/exact/rn/doc.blood` | `GHC.Rename.Doc`, `GHC.Parser.HaddockLex` |
| After type checking, the comments are listed by name, and the export list or the declarations give the order of the module's page | `src/exact/ds/docs.blood` | `GHC.HsToCore.Docs` |
| All of it is written (`mi_docs`) | `src/exact/hi/docs.blood` | `GHC.Hs.Doc`, `GHC.Hs.DocString` |

**The tree doesn't change.** GHC puts the comments into its tree. Here tables beside the tree say by the places of things which comments are about them (`DocNotes`),
so the stages that have nothing to do with comments don't know of them.

## The order of names

**The module's page shows the order in which GHC first met the texts of names.** For `module M` in an export list and for what belongs to a type, GHC walks through an
environment sorted by the numbers of its texts, and a text gets its number when it is first made. So `src/exact/rn/texts.blood` goes through everything that GHC reads
until then:

1. what the command line and the package databases name: units, packages, modules
2. the options in the source file (`getOptionsFromFile`), then its header; the names of modules with dots are made while the header is parsed
3. the other tokens of the source; the first word and the first symbol also bring those that are reserved
4. the interface files, in the order in which they are opened, with the names of built-in things in each module that they mention

`src/lex/texts.blood` and `src/exact/parse/texts.blood` have the parts for the source, `src/ghc/units.blood` the part for a command line. A plugin that prints
GHC's table of texts showed this order. `ghc --make` has no fixed one: there it depends on the modules compiled before.

## Tests

| What | How |
|---|---|
| Eight modules with a comment at every kind of place | `tests/compile/run.sh haddock`, and `tests/ghc/run.sh docs` for our `ghc` |
| Comments around splices, and those that splices read and write | `python3 -I tests/splices/run.py --flags -haddock own/`; without `own/` GHC's own test suite |
| Whole packages | `python3 -I tests/ghc/packages.py PLACE ORDER.json.. -- -haddock` |

**With `-haddock`, 2,149 of 2,164 modules are GHC's in every byte of the interface and the object, and none differs:** 1,345 of 1,352 modules of 145 Hackage packages
and 804 of 812 modules of GHC's own `ghc` package. Of the other 15, 14 ask for `-O`, which our compiler couldn't do yet then, or for options such as `-ddump-simpl`, and
one has a splice that the program for this comparison can't run.

## Comments that splices read and write

- **`putDoc`** gives a declaration, an argument, an instance or the module a text. It takes the place of the comment in the source, and the last one counts. It has no place in a
  file, so the interface file marks it as made by a splice.
- **`getDoc`** gives such a text, else the comment in the source. For a name of another module it gives what that module's interface file says.

Without `-haddock` GHC keeps neither, so `getDoc` finds only comments of other modules.
