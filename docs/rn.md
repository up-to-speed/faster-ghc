# From the source to the checked module

The parser, the renamer and the checks of a whole module give what GHC's give: the same tree, the same places, new names in the same order. The renamed and checked
tree of every module we tried is GHC's: 1,347 of 1,348 of Hackage, 1,072 of 1,072 of GHC's libraries, 812 of 812 of `ghc` itself. The one that is missing runs a splice.

    let front = front_module(move s, source, FrontOptions { path, flags, warnings })            // parses; `source` comes from `fhc.parse.prepare`
    front.tc.rn.finder.add(package, name, FoundImport { module_ })                                // where each import is
    let checked = front.tc.tc_rn_module(front.tree)?                                              // renames and checks

`s` must have the interface files of everything that the imports reach. `rn_whole_module` renames without checking types; it exists for tests.

## Where things are

| Files in `src/exact/` | From `compiler/GHC/` | What they do |
|---|---|---|
| `parse/*` | `Parser.y`, `Parser/{PostProcess,Lexer}` | text to `HsModule`, in one pass; the lexer is `src/lex` with `LexOptions.exact` |
| `rn/front` | `Tc/Utils/Monad` (`initTc`) | from a file to the state that the renamer starts from |
| `rn/{gre,avail,state}` | `Types/{Name/Reader,GREInfo,Avail}` | what names mean in a module, and through which imports |
| `rn/{imports,names,export}` | `Rename/Names`, `Tc/Gen/Export` | imports, the module's own names, exports |
| `rn/{env,utils}` | `Rename/{Env,Utils,Fixity}` | looking names up |
| `rn/{expr,stmts,applicative,pat,bind,hs_type,module,splice}` | `Rename/*` | one file for each of GHC's, `stmts` and `applicative` out of `Expr` |
| `rn/unused` | `Rename/{Names,Utils,Bind}` | the renamer's warnings |
| `tc/module` | `Tc/Module` | the order of everything, `main`, the `TcModule` for the desugarer |
| `tc/{tycl,tycl_*}` | `Tc/TyCl`, `Tc/TyCl/*` | declarations of types, classes and instances |
| `tc/{validity,typeable,fam_inst,boot,splice}` | `Tc/{Validity,Instance/*,Module,Gen/Splice}` | what may be declared, `$tc..`, family instances, comparison with an `hs-boot` file, quotes |
| `tc/safe` | `Driver/Main` (Safe Haskell) | whether the module may be trusted, and what a `Safe` module can't have |

## The parser

- **It never goes back.** GHC reads patterns and the left sides of declarations as expressions and converts them. Here a look ahead (`binds`, `view_ahead`) says what comes, and one function reads it.
- **Each function stops at the first token it can't use.** Whoever opened a layout block closes it there. That is GHC's rule that a syntax error ends a block.
- **A position is one number:** file, line and column in 64 bits, so places are compared and copied like integers.
- **Pragmas without a meaning still count for layout.** GHC's lexer applies the layout rule to `{-# HLINT .. #-}` and to a `LANGUAGE` pragma below the head before it skips them (`Lexed.skipped`).
- **Comments for Haddock aren't in the tree.** With `-haddock` tables beside it say what each is about ([haddock.md](haddock.md)).

## The renamer

- **Used names are one list.** GHC's functions return the free variables of what they rename; ours push names on `tc.rn.uses`, and whoever needs the set of a part marks where it began (`begin_uses`).
- **Names of a scope** go between `open_scope` and `close_scope`. GHC passes the rest of the work as a function; here the names stay until the scope is closed.
- **New names take their numbers where GHC's do,** also those that nobody sees, because later stages sort by them.
- **An interface file is opened when GHC opens it.** Imported names get their numbers then, and these decide the order of tables in object files. Some lookups only serve that: `declare_inst`
  looks up the class of every instance, because GHC does it to find data instances in it.
- **Fields beside `..` are looked up before anything in the construction is renamed.** If several fields have the same name, their constructors decide which is looked at first: the one whose
  text GHC has met first (`Tc.by_name_space`).
- **The quoter of a quasi-quote that makes declarations doesn't count as used** (`tc.drop_uses`), so the interface file doesn't list it.

## Errors

**The renamer notes an error and goes on,** as GHC's does: `tc.rn_err(why, error)` keeps what the message needs (`RnErr` in `msg/rn_errors.blood`), and the lookup answers with an
unbound name. A module with errors ends where GHC ends it: after the imports, or after all declarations are renamed. [messages.md](messages.md) says how the text is made.

What we haven't ported fails with `tc.lacks("what")`, and an error without a text with `tc.err("TcRnX")`. GHC compiles such a module again. Never accept a module that GHC refuses.

## Warnings

**A warning is GHC's name for its flag, a place, and what its text needs** (`tc.warnings`; [messages.md](messages.md) says how the text is made). They are noted whether the flag is on or not,
unless finding them costs time; ask `tc.gbl.warnings.has_name(flag)` before you count them.

- **Unused names:** `bind_local_name` is followed by `report_unused(what)`, and `close_scope` warns if nothing used the name. A binding that only itself uses counts as unused; `mark_uses_of_binds` finds those as GHC's
  `findUses` does, from the last group to the first.
- **Unused imports** and top-level names come last (`report_unused_names`), from the names that the whole module used.
- **The lexer notes** tabs, unknown and misplaced pragmas and unusual white space around operators in `Lexed.remarks`. `parse_module` gives them their flags.

## Tests

| What | How |
|---|---|
| Small modules, each with something that was wrong once | `tests/rn/modules.sh` |
| GHC's own test suite, tests of several modules too: do both accept, with the same tree and the same warnings, or both refuse? | `python3 -I tests/rn/suite/run.py [PART..]` |
| Warnings on whole packages, with their texts if you say `--texts` | `python3 -I tests/rn/warnings.py [--flags -Wall] PACKAGE..` |
| Whole packages | `out/module-tool BUILTIN INDEX HOMES DUMPS..` on what `export.py --stage ps,rn,iface,tc` writes |
| Only the parser, only the renamer, only type and class declarations | `fhc.exact.core.{parsetool,rntool,tycltool}.main` |

`run.py --flags -Wall` runs the suite with all usual warnings. A tool says which module differs and where; `--show N` sets how much, `--print` writes both trees to files for `diff`.

## What is missing

- **`signature` files.**
