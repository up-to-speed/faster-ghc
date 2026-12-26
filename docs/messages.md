# What the compiler tells the user

A module with warnings doesn't go to GHC: the exact compiler prints what `ghc -c` prints, to the byte. That covers every warning of `-Wall` in our corpus of
Hackage packages, and those that `-Werror` makes errors. Other errors still go to GHC, which compiles the module again and words them. So does a warning that nobody
has ported yet: nothing is ever compiled silently.

    let made = finish_module(mut m)?                 // fails with `NotCompiled { messages, .. }` if the module is refused: `messages` is all that GHC says about it, or
                                                     // empty if GHC has to say it (always, unless it is refused for `-Werror` alone)
    if made.warned != "" { .. }                      // `FILE:LINE:COL: FLAG` of a warning without a text: GHC must compile the module if somebody reads warnings
    for x in shown_with_source(made.messages) { .. } // each warning with its excerpt; reads the files that the places name

## From the place that notices to the text

| Files in `src/exact/` | From `compiler/GHC/` | What they do |
|---|---|---|
| `msg/msg` | `Tc/Errors/Types`, `Parser/Errors/Types`, `HsToCore/Errors/Types` | `Msg`, one case for each warning, and the functions that note one |
| `msg/doing` | `Tc/Utils/Monad` (`addErrCtxt`), `Tc/Gen/*` | `Doing`: what the type checker is at ("In the first argument of ‘f’, namely ..") |
| `msg/{text,renamer,checker,desugarer}` | `Tc/Errors/Ppr`, `Parser/Errors/Ppr`, `HsToCore/Errors/Ppr`, `Types/Hint/Ppr`, `Types/Error/Codes` | the words and the code of each message |
| `msg/{holes,inaccessible}` | `Tc/Errors`, `Tc/Errors/Ppr` | holes in types, the local variables that messages mention, and code behind two types that can't be equal |
| `msg/report` | `Types/Error`, `Utils/Error`, `Driver/Errors` | order, first line, bullets, excerpt of the source |
| `ppr/*` | `Utils/Ppr`, `Hs/*`, `Iface/Type`, `Core/Ppr`, `Types/Name/Ppr` | documents, and how types, expressions, patterns, declarations and Core are printed |
| `flags/{warnings,remarks}` | `Driver/Flags`, `Driver/Session` | which warnings are on, and what GHC says about the options themselves |

- **A warning is a value until the module is done.** `tc.warn_of(flag, place, msg)` notes it without contexts, `warn_here` and `warn_at` with those of the place. GHC has the same two kinds
  (`addDiagnostic` and `addDiagnosticTc`), and which one it calls decides whether the message has bullets. A flag of `""` is a warning that has none.
- **Nothing is worded unless its flag is on.** The text is made at the end (`tell_warnings`), when all types are known. What can change until then (types with unification variables)
  is zonked and tidied when the warning is noted, as in GHC.
- **Contexts are a chain.** `push_ctxt(what)` adds one, `leave` and `pop_ctxt` take it off. A context holds nodes and names, never text, so the type checker pays one entry of a vector for it.
- **A message that nobody has ported is `.Unported`,** and a document that can't be printed like GHC's sets `p.is_partial`. Then the text is empty. Never print a guess.
- **Names are printed as the module sees them:** `NameStyle.InScope { gres }` is GHC's `NamePprCtx`. A name that isn't in scope gets its module in front. If the user couldn't import that
  module by its name alone, because no package or several offer it, GHC puts the package before it: `containers-0.6.8:Data.Map.Internal.Map`. The compiler doesn't know the packages, so
  `tell_warnings` notes the modules it named (`tc.shown_modules`), and `finish_early` asks its caller about each (`package_of`; `Session.package_shown` in the driver).

## Order

GHC prints four groups, one after the other. Within a group it sorts by place.

1. **The command line:** options that contradict each other (`when making flags consistent: ..`), extensions that Safe Haskell ignores, then deprecated or unknown options, the last one first.
   `ghc --make` says these once, `ghc -c` for every module; the driver prints them once for each component.
2. **Misplaced pragmas**, those that stand after `module`. For these two groups the warnings count that the command line turned on, whatever the file's own pragmas say.
3. **Options in the file's pragmas.**
4. **All others:** those of the parser, the type checker, Safe Haskell and the desugarer (`end_of_warnings` marks where one ends).

**Of two warnings about the same place the later one comes first,** unless GHC collected some by themselves (`checkNoErrs`, `askNoErrs`): those go behind what was there before.
`begin_group` and `end_group` mark such a stretch, `drop_group` is `discardWarnings`.

## What still has no text

| Warning | What it needs |
|---|---|
| Orphan rules and rules with a wrong left side, if a coercion stands in them (a newtype's constructor, for example) | the printer of coercions |
| Inaccessible code, if one of the types isn't known yet, comes from a type family, or has the name of a type in another package | more of GHC's type error messages |
| `-Wunsafe`, if an overlapping instance was used | the reasons that the solver gives |
| What the C preprocessor says | clang's own words: fhc's preprocessor only knows that there is something to say |

Two options have a warning of their own, but always leave the module to GHC: `-fpackage-trust` without a Safe Haskell flag, and the old names of extensions (`-fffi`, `-farrows`).

Typed holes (`-Wtyped-holes`) and other errors that wait until the program runs (`-fdefer-type-errors`) go to GHC as a whole, not only for their texts.

The driver itself warns about modules that are missing from the `.cabal` file (`-Wmissing-home-modules`). Nobody checks for packages that no module needs (`-Wunused-packages`).

## Colours

`ModuleSource.colours` says whether messages go to a terminal that shows colours; `-fdiagnostics-color=always` and `=never` beat it. The colours are GHC's own. If the user has chosen others
(`GHC_COLORS`, `GHC_COLOURS`), a module with warnings must go to GHC, and so it does with `-fno-diagnostics-show-caret`, `-freverse-errors`, `-fmax-errors=N`, `-dsuppress-*` and `-ddump-*`.

## Errors

**An error with a text ends the module without GHC:** `NotCompiled.messages` has the whole output, the driver prints it and doesn't ask GHC. Until now only `-Werror` gives such errors
(`Told.error`). GHC's type checker and desugarer never see `-Werror`: they go on, and all messages come at the end of the desugarer, warnings and errors together by place. Only in the
first three groups above a fatal warning ends the run after its own group.

## Tests

| What | How |
|---|---|
| Small modules that GHC refuses: the whole output and the exit code of our `ghc -c` against GHC's | `tests/errors/run.sh` |
| Small modules that bring each kind of warning: the whole output against that of `ghc -c`, byte for byte | `tests/compile/run.sh warnings options colours` |
| Whole packages with `-Wall`, against `ghc --make` | `python3 -I tests/rn/warnings.py --texts PACKAGE..` |
| The modules of GHC's test suite that it accepts with warnings, against GHC's own functions | `python3 -I tests/rn/suite/run.py --texts` |

`--make` knows where the names of the package's other modules are defined and says so ("originally defined in ‘M’ at src/M.hs:3:1"); `ghc -c` and fhc don't. `warnings.py` leaves that out.
