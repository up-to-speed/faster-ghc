# What the compiler tells the user

A module with warnings or errors doesn't go to GHC: the exact compiler prints what `ghc -c` prints, to the byte. That covers every warning of `-Wall` in our corpus of Hackage
packages, those that `-Werror` makes errors, and nearly all errors: syntax, names, types, instances, missing modules, and wrong declarations of types, classes and instances.
"Errors", below, lists the kinds, and the few that still go to GHC, which compiles the module again and words them. So does every message that nobody has ported yet: nothing wrong is
ever compiled silently.

    let made = finish_module(mut m)?                 // fails with `NotCompiled { messages, .. }` if the module is refused: `messages` is all that GHC says about it, or
                                                     // empty if GHC has to say it
    if made.warned != "" { .. }                      // `FILE:LINE:COL: FLAG` of a warning without a text: GHC must compile the module if somebody reads warnings
    for x in shown_with_source(made.messages) { .. } // each warning with its excerpt; reads the files that the places name

## From the place that notices to the text

| Files in `src/exact/` | From `compiler/GHC/` | What they do |
|---|---|---|
| `msg/msg` | `Tc/Errors/Types`, `Parser/Errors/Types`, `HsToCore/Errors/Types` | `Msg`, one case for each warning, and the functions that note one |
| `msg/doing` | `Tc/Utils/Monad` (`addErrCtxt`), `Tc/Gen/*` | `Doing`: what the type checker is at ("In the first argument of ‘f’, namely ..") |
| `msg/{text,renamer,checker,desugarer}` | `Tc/Errors/Ppr`, `Parser/Errors/Ppr`, `HsToCore/Errors/Ppr`, `Types/Hint/Ppr`, `Types/Error/Codes` | the words and the code of each message |
| `msg/unsolved` | `Tc/Errors` | which of the constraints that can't be solved are told, and in which order |
| `msg/{mismatch,no_instance,unbound,holes}` | `Tc/Errors`, `Tc/Errors/Ppr`, `Rename/Unbound` | the reports about them: types that don't match, missing or ambiguous instances, names that aren't in scope and what GHC suggests, holes in types |
| `msg/hole_fits` | `Tc/Errors/Hole` | the values in scope that fit into a typed hole |
| `msg/late` | `Tc/Errors`, `Tc/Types/EvTerm`, `Core/SimpleOpt` | errors that wait until the program gets there |
| `msg/tc_errors` | `Tc/Errors/Ppr`, `Tc/Errors/Types` | the errors of the type checker, whose words stand at the place that notices them |
| `tc/deriv_errors` | `Tc/Errors/Ppr`, `Tc/Deriv/Utils` | why an instance can't be derived |
| `tc/attempt` | `Tc/Utils/Monad` (`recoverM`, `checkNoErrs`, ..) | going on with the next declaration after an error |
| `msg/report` | `Types/Error`, `Utils/Error`, `Driver/Errors` | order, first line, bullets, excerpt of the source |
| `ppr/*` | `Utils/Ppr`, `Hs/*`, `Iface/{Type,Syntax}`, `Core/Ppr`, `Types/Name/Ppr` | documents, and how types, expressions, patterns, declarations and Core are printed |
| `flags/{warnings,remarks}` | `Driver/Flags`, `Driver/Session` | which warnings are on, and what GHC says about the options themselves |

- **A warning is a value until the module is done.** `tc.warn_of(flag, place, msg)` notes it without contexts, `warn_here` and `warn_at` with those of the place. GHC has the same two kinds
  (`addDiagnostic` and `addDiagnosticTc`), and which one it calls decides whether the message has bullets. A flag of `""` is a warning that has none.
- **Nothing is worded unless its flag is on.** The text is made at the end (`tell_warnings`), because it may need interface files, and GHC reads them only then. The types in it are those of the
  time when the warning is noted: they are zonked and tidied then, as in GHC. But the last zonking changes types where they are, these too. So a message notes how many such changes there were
  (`Warning.since`), and while its text is made, the later ones are taken back (`core/changes`).
- **Contexts are a chain.** `push_ctxt(what)` adds one, `leave` and `pop_ctxt` take it off. A context holds nodes and names, never text, so the type checker pays one entry of a vector for it.
- **A message that nobody has ported is `.Unported`,** and a document that can't be printed like GHC's sets `p.is_partial`. Then the text is empty. Never print a guess.
- **Names are printed as the module sees them:** `NameStyle.InScope { gres }` is GHC's `NamePprCtx`. A name that isn't in scope gets its module in front. If the user couldn't import that
  module by its name alone, because no package or several offer it, GHC puts the package before it: `containers-0.6.8:Data.Map.Internal.Map`. The compiler doesn't know the packages, so
  `tell_warnings` notes the modules it named (`tc.shown_modules`), and `finish_early` asks its caller about each (`package_of`; `Session.package_shown` in the driver). The same call
  gives the names of the packages of two types that are called alike (`tc.shown_units`): "‘Map’ is defined in ‘Data.Map.Internal’ in package ‘containers-0.6.8’".

## Order

GHC prints five groups, one after the other. Within a group it sorts by place.

1. **The command line:** options that contradict each other (`when making flags consistent: ..`), extensions that Safe Haskell ignores, then deprecated or unknown options, the last one first.
   `ghc --make` says these once, `ghc -c` for every module; the driver prints them once for each component.
2. **Misplaced pragmas**, those that stand after `module`. For these two groups the warnings count that the command line turned on, whatever the file's own pragmas say.
3. **Options in the file's pragmas.**
4. **What the desugarer says about the code of splices,** one splice after the other: GHC compiles and runs each as soon as it comes to it.
5. **All others:** those of the parser, the type checker, Safe Haskell and the desugarer (`end_of_warnings` marks where one ends).

**Of two warnings about the same place the later one comes first,** unless GHC collected some by themselves (`checkNoErrs`, `askNoErrs`): those go behind what was there before.
`begin_group` and `end_group` mark such a stretch, `drop_group` is `discardWarnings`.

## What still has no text

| Warning | What it needs |
|---|---|
| Orphan rules and rules with a wrong left side, if a coercion stands in them (a newtype's constructor, for example) | the printer of coercions |
| `-Wunsafe`, if an overlapping instance was used | the reasons that the solver gives |

The old names of extensions (`-fffi`, `-farrows`) have a warning of their own, but always leave the module to GHC.

**Errors can wait until the program gets there** (`-fdefer-type-errors`, `-fdefer-typed-holes`, `-fdefer-out-of-scope-variables`). Then the compiler only warns, and the program has the text
once more: in the place of the evidence that is missing stands a call of `typeError` with it (`Tc.error_term`). That text has no hints, and "(deferred type error)" below it. GHC makes it when its
simple optimiser or the simplifier gets there, and what it reads for it gives numbers to names; `msg/late` goes through the program in the same order. Errors in types never wait, nor do those that
the renamer finds.

The driver itself warns about modules that are missing from the `.cabal` file (`-Wmissing-home-modules`). It also warns about packages that no module needs
(`-Wunused-packages`), but counts a package as used if only a branch of an `#if` needs it.

## Colours

`ModuleSource.colours` says whether messages go to a terminal that shows colours; `-fdiagnostics-color=always` and `=never` beat it. The colours are GHC's own. If the user has chosen others
(`GHC_COLORS`, `GHC_COLOURS`), a module with warnings must go to GHC.

## Options about how messages look

`Details` and `TellStyle` in `msg/report.blood` have what these options ask for: kinds, `forall`s, representations and ticks that messages usually leave out (`-fprint-*`), names without
their modules (`-dsuppress-*`), all instances that might fit, the groups of a warning, the last error first (`-freverse-errors`), only some errors (`-fmax-errors=N`), no lines of source
(`-fno-diagnostics-show-caret`). **Errors follow the options of the command line and warnings those of the module's pragma, too**, as GHC's do if it compiles one module. What the type
checker looks for depends on the module's options: fits for a hole, similar names (`-fno-helpful-errors`), representations that it leaves open.

GHC still has to print messages with `-fprint-unicode-syntax`, `-fprint-typechecker-elaboration`, `-dppr-debug`, `-ddump-json` and `-fshow-docs-of-hole-fits`, and, with
`-fprint-explicit-coercions`, those that have a coercion in a type.

## Errors

**An error with a text ends the module without GHC:** `NotCompiled.messages` has the whole output, the driver prints it and doesn't ask GHC. That is so if all errors of the
module are of these kinds:

- **What the solver can't solve** (`reportUnsolved`): types that don't match, too many or too few arguments, missing, ambiguous and overlapping instances, type families without
  an equation, `TypeError` and `Unsatisfiable`, implicit parameters, representations that aren't fixed. Variables and constructors that aren't in scope in an expression belong
  here, too, because GHC takes them for holes.
- **How many instances could match** ("...plus 17 instances involving out-of-scope types"). `ghc --make` counts the instances of every interface that it has read, also for modules that this one
  doesn't import, so the message about one module depends on others. If a message counts instances (`Session.counted`), the driver has the module compiled once more, with the interfaces of the
  modules that GHC has read by then: those that it reaches and those that were up to date (`Works.looked_at_before`). The number can still be another one if GHC has just compiled further
  modules, because fhc compiles in another order, or if the module has splices, which don't run twice for a number.
- **Typed holes** (`_`, `_x`) with their type, the variables around them and the values that fit (`msg/hole_fits.blood`). fhc tries every value in scope as GHC does, by checking
  the hole's type against its type. With `-frefinement-level-hole-fits=N` it also finds functions that fit once they have up to N arguments.
- **What the renamer refuses:** types, classes and qualified names that aren't in scope, names that mean several things, import and export lists, names declared twice, signatures
  without a binding, extensions that aren't on, operators without a clear precedence, `do` blocks with a wrong last statement, names used at the wrong stage of a splice. The texts are
  in `msg/rn_errors.blood`, "Perhaps you meant .." and the other suggestions in `msg/unbound.blood`.
- **What the type checker refuses by itself:** wrong declarations of types, classes, families, instances and pattern synonyms, classes that can't be derived, kinds that don't match,
  wrong numbers of arguments, types that an extension has to allow, foreign imports, record updates, imports that aren't safe. The code and the words stand where the error is noticed,
  as a text with gaps (`msg/tc_errors.blood` says how it is written):

      fail tc.fail_with("TcRnTyThingUsedWrong", 10969, "Type variable ‘%’ used as a type", [.Name(name)])

- **What goes wrong in splices** (`th/run.blood`): an exception, with the code of the splice; what `fail`, `reportError` and `reportWarning` say; questions about names that have no
  type yet (`reify`); a result that isn't Haskell (`varE` with the name of a constructor, a class inside a `let`) or that doesn't fit. The process that runs the splices sends the
  words of the exception, and shows a result as the package `template-haskell` prints it (`helper/Splice.hs`). Errors inside `reifyInstances` stay with GHC, and so do results
  whose message shows the data of Template Haskell itself, such as a malformed left side of a type family's equation (`Tc.odd_th`).
- **Modules that aren't there** (`src/ghc/missing.blood`), with the packages that hide them and the modules with a similar name. Who runs the compiler says where a missing module could
  be: `Session.compile` asks its argument `explain`. Our `ghc` knows the packages already; the driver reads their databases at that moment. Modules of the package itself are
  suggested once it has been built, as with cabal, which registers a package only then.
- **What the parser refuses** (`msg/parse_errors.blood`). The exact parser stops at the first token that it can't use, but GHC often objects somewhere else, because it reads patterns
  and the heads of declarations as expressions and types first. The parser of the fast compiler (`src/parse`) knows GHC's places and words, so it reads a refused file once more. The
  pieces of the program in its messages are parsed exactly and printed as GHC prints them. An error in the module's header or imports comes alone, without the errors and
  warnings behind it, because GHC reads that part once by itself. Behind the imports, the warnings that the parser had noted before it stopped come first; if it only notes errors
  and reads on to the end, its warnings are lost.
- **Wrong commands of arrow notation** (`src/parse/command.blood`). GHC reads `proc` with the grammar of expressions and looks for what can't be a command when it has read all of it.
  So does this parser, in GHC's order, because GHC stops at the first of these errors.
- **Pragmas at the top of the file that GHC can't use** (`src/parse/header.blood`): an extension that doesn't exist, a `LANGUAGE` pragma that isn't a list of names, an
  `OPTIONS_GHC` pragma with an open quote. GHC tells the first one only, and nothing else of the module. For an option that doesn't exist it suggests
  those that are spelled alike, as on the command line.
- **Warnings that `-Werror` makes errors.**
- **What the desugarer refuses** (`Tc.ds_err`): strict and unlifted bindings at the top level, syntax that a quotation can't contain. The desugarer goes on to the end of the module and
  then tells all its errors; warnings are lost.

- **Differences between a module and its `hs-boot` file** (`tc/boot.blood`). With `ghc --make`, cabal and fhc's driver, GHC names the places in the `hs-boot` file. Interface files
  don't have them, so fhc reads the `hs-boot` file once more (`compile/boot_places.blood`).
- **What the C preprocessor and `unlit` say** (`msg/program.blood`): a missing `#endif`, `#error`, `#warning`, a header that isn't there. fhc's own preprocessor only notices that
  there is something to say. Then the program that GHC would use reads the file with GHC's options, and its words are passed on as GHC does it.
  The same happens where only the C compiler knows what a file means (`Source.unsure`): then its text is compiled, too, and never ours.

**Most errors don't stop the type checker,** neither GHC's nor ours. `tc.add_err(why, msg)` notes one as it notes a warning, and the check goes on. GHC gives up at a few places
only (`failIfErrsM`, after the imports, after the declarations, at the end), and there `tc.fail_if_errs()?` ends the module with a `Stop` that is `told`: GHC has nothing to add.
Warnings are lost then, as with GHC. The renamer does the same with `tc.rn_err(why, error)`: a name that isn't in scope becomes an unbound name, and the declarations after it are
renamed as well. In the type checker, `tc.tc_err(..)` notes an error and goes on, and `fail tc.fail_with(..)` notes it and gives up the declaration, as GHC's `addErrTc` and
`failWithTc` do. **An error without a text stops the module at once,** with `fail tc.err("TcRnX")`. Such a stop isn't told, and GHC compiles the module again.

Two rules keep a list of errors complete:

- **Where GHC catches an error and goes on, do so too** (`begin_attempt`, `recover`, `end_attempt`; `begin_check` and `end_check` for `checkNoErrs`), **or make the stop untold:**
  `catch { e => fail e.untold() }`. Otherwise the user would see the first error and miss the others.
- **An error that is noted is never forgotten.** `tc_rn_module` ends with `fail_if_errs_since(0, false)`: if a noted error reached the end after all, GHC looks at the module.

Some constraints stay unsolved without a report, because GHC expects that something else is wrong with the module. `report_unsolved` keeps the reason in `tc.unsure`, and the module goes
to GHC only if it has no error in the end.

**With `-Werror`** GHC's type checker and desugarer see no difference: they go on, and all messages come at the end of the desugarer, warnings and errors together by place. Only
in the first three groups above a fatal warning ends the run after its own group.

**Options that change how a message looks,** such as `-ferror-spans` or `LinearTypes`, count from different places. `ghc -c` prints the messages of a refused module as its command
line says, whatever the file's pragmas say. `ghc --make`, and so cabal, follows the pragmas as well, and fhc's driver does the same (`ModuleSource.make`). The warnings of a module
that is accepted always follow the pragmas.

**Instances that a message counts** ("...plus 35 instances involving out-of-scope types") are those of the interface files that were open when the constraint was reported. With
`ghc --make` that depends on the modules compiled before in the same process; fhc gives the numbers of `ghc -c`. An instance is in scope if the module can write all names in it, and it can
always write a tuple.

## Tests

| What | How |
|---|---|
| A module or a build for each code that GHC can print: the whole output and the exit code of our `ghc` against GHC's ([errors.md](errors.md)) | `tests/errors/run.py` |
| Small modules that bring each kind of warning: the whole output against that of `ghc -c`, byte for byte | `tests/compile/run.sh warnings options colours` |
| Modules with splices: their files, and what is said about those that GHC refuses | `python3 -I tests/splices/run.py`; `own/` as an argument takes only our own modules |
| Whole packages with `-Wall`, against `ghc --make` | `python3 -I tests/rn/warnings.py --texts PACKAGE..` |
| The modules of GHC's test suite that it accepts with warnings, against GHC's own functions | `python3 -I tests/rn/suite/run.py --texts` |
| The modules of GHC's test suite that it refuses: each message against GHC's | `python3 -I tests/rn/suite/run.py --refused` |
| Real modules with one typical mistake each, such as a lost bracket or a misspelt name | `python3 -I tests/errors/edits.py OUT -n 600 --kinds text FOLDER..` makes them, `run.py --list OUT/list.txt --refused` compares |
| The same in a project that fhc has built, modules with splices too, and how long the user waits for the message | `python3 -I tests/errors/project.py dist-newstyle/fhc/exact/order.json OUT` |
| The seven mistakes that are made most often, each in 30 modules of Cubix: a wrong type, a missing import, instance or case, a wrong number of arguments, a wrong name, wrong indentation | the same with `-n 210 --kinds common --each tests/errors/cubix.txt`; with `--alone` it doesn't ask GHC and only says what fhc can't word |

**In Cubix no mistake has other words than with GHC.** We made mistakes in its modules, one at a time, and compared the messages with those of `ghc -c`:

| Mistakes | Made | GHC's words, to the byte | Left to GHC |
|---|---|---|---|
| The seven common ones, in 30 modules | 840 | 840 | 0 |
| All kinds, in any module of up to 3,000 lines | 960 | 940 | 20, because the C preprocessor objects to a broken `#if` or `#endif` |

`--make` knows where the names of the package's other modules are defined and says so ("originally defined in ‘M’ at src/M.hs:3:1"); `ghc -c` and fhc don't. `warnings.py` leaves that out.
