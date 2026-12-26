# Core passes

`src/exact/simpl` takes the program that the desugarer makes and turns it into the tidied one, which goes to CorePrep and into the interface file.

    let (binds, rules, _) = s.simple_opt_pgm(guts.flags.simple_opts(), guts.binds, guts.rules)   // the end of desugaring; `s` is a `fhc.exact.core.Store`
    s.core_to_core(mut guts)                                                                     // the simplifier
    let (program, details) = s.tidy_program(move guts, .None)                                    // `CgGuts` for CorePrep, `ModDetails` for the interface

Whatever GHC would panic on, and what isn't ported, is noted in `s.refused`.

| File | From `compiler/GHC/` | What it does |
|---|---|---|
| `simple_opt` | `Core.SimpleOpt` | the simple optimiser at the end of desugaring, also for unfoldings; `expr_is_con_app` (`exprIsConApp_maybe`) and its like |
| `occur_anal`, `uses` | `Core.Opt.OccurAnal` | how often and where each variable occurs; sorts recursive groups, picks loop breakers, finds join points |
| `pipeline` | `Core.Opt.Pipeline` | which passes run, by the module's flags (`ModGuts.flags`) |
| `simplify` | `Core.Opt.Simplify`, `.Monad` | the rounds of the simplifier, and its limit of steps |
| `iteration` | `Core.Opt.Simplify.Iteration` | one round |
| `env`, `cont`, `simpl_utils`, `inline` | `Core.Opt.Simplify.{Env,Utils,Inline}` | its substitution and floating bindings, its continuations, single bindings and cases, inlining |
| `constant_fold` | `Core.Opt.ConstantFold` | the rules GHC has built in |
| `rules` | `Core.Rules` | the `RULES` of the program |
| `float_out` | `Core.Opt.SetLevels`, `.FloatOut` | moves static forms and constants to the top level, for `StaticPointers` |
| `static_ptr` | `Iface.Tidy.StaticPtrTable` | the values of static forms, and the C code that registers them |
| `tidy_program`, `tidy_core` | `Iface.Tidy`, `Core.Tidy` | which functions other modules see, final names, and what is said about each variable |

What other passes need as well is in `src/exact/core` ([core.md](core.md)): `Core.{FVs,Subst,Utils,Make,Unfold,Opt.Arity,Unify}` and so on.

`Simplifier.run` is one loop for `simplExprF`, `rebuild` and all they call: what is left to do with an expression is a linked list (`SimplCont`), and what GHC
does after a recursive call returns is on `Simplifier.frames`. So deeply nested programs need no stack.

## What runs at `-O0`

1. The simple optimiser, in the desugarer.
2. One pass of the simplifier in the phase `Final`. It ends with the first round that changes nothing, at the latest with the fourth. With `-fenable-rewrite-rules`
   in a module the phases 2, 1 and 0 come before it; the rules of programs are used then.
3. Tidying.

With `StaticPointers` two passes come before step 2: a run of the simplifier in its first phase (`simpl_gently`), and `float_outwards`, which gives every static form a name at
the top level. It moves constant expressions as well, so such a module has more top-level bindings than its neighbours.

**On at `-O0`:** eta-expansion, eta-reduction, inlining what is used once (`-fsimpl-pre-inlining`), floating bindings out of right-hand sides, and the built-in
rules: arithmetic with literals, `seq`, class methods of known instances, `unpackFoldrCString#`.

**Off:** everything that looks into imported functions, folding with variables (`x + 1 + 2`), `caseRules`, merging nested cases. Functions of other modules
have arity 0 here and no unfoldings, apart from constructors, class methods, primitive operations and what GHC knows by heart.

## What GHC does in an unexpected way

- **Rules of the module count even if they are never used**: a function that has some gets its arguments simplified as if a rule might match.
- **`uniqAway` depends on everything in scope**: it takes the number after the greatest one below the end of tag `X`. A scope with one variable too many gives other names.
- **Tidying numbers functions in the order in which they are found** from the exported ones on, those sorted by name. Local functions are visible from outside only if an
  exported unfolding mentions them, and at `-O0` only compulsory unfoldings are exported.
- **Family instances matter**: `improveSeq` replaces the binder of a `seq` on a data family by one of the representation type.
- **GHC never evaluates some endless substitutions.** `niFixSubst` may go in a circle where nothing asks for its result. Ours counts steps and gives up.
- **`{-# SCC f #-}` on a function leaves a tick in Core**, also without `-prof`.
- **With `--make`, a module that switches on `-O` changes those that import it**, even at `-O0`: they see its unfoldings, strictness and rules, which its interface
  file hides. With `-c` they don't.
- **The simplifier gives up** ("Simplifier ticks exhausted") after a number of steps that depends on the program's size (`-fsimpl-tick-factor`); so does ours, at the same step.

## Numbers

The simplifier takes unique numbers for the binders it makes, tidying takes one for each top-level name that isn't visible from outside yet. Occurrence analysis,
the simple optimiser and substitutions take none of their own. But they are often the first to look at something that GHC has put off, and then it takes its numbers:

| Put off | Until |
|---|---|
| the variables of a pattern in an unfolding from an interface file | the occurrence analyser comes to the pattern, or something looks up a variable in its arm (`look_at_late_alt`) |
| the variables that a pattern has for unpacked fields | the occurrence analyser comes to it (`look_at_late`) |
| the variables of the arm that `refineDefaultAlt` makes of a default | the simplifier uses the arm. They come one by one, and each type is looked at before the next number is taken (`LatePat`) |
| types and declarations in interface files ([hi.md](hi.md)) | something looks at them: `tryEtaReduce` at the type of a body only once an argument fits, `rebuildCall` at a function's result type only after the last argument it knows about |
| the numbers of local functions that move to the top level | something looks at them, or at the levels of an expression inside their scope (`look_at_levels`) |

The simple optimiser itself is lazy in GHC. `coreBindsSize` is the first to look at all of its result, from the first binding to the last, before the first round of the simplifier.

## Tests

    tests/simpl/run.sh                                 # stored programs, 1 second
    tests/simpl/run.sh --programs FILE.hs..            # single programs, compiled with GHC
    tests/simpl/run.sh --ghc async-2.2.6               # packages
    tests/simpl/run.sh --literals primops.txt.pp       # every primitive operation on many literals

All compare the whole program after each pass, with types, all that is known about each variable, and unique numbers. By hand:

    tools/oracle/stages/build.sh && blood build fhc.exact.core.simpltool.main -o out/simpl
    out/stages --stage dsraw,ds,simpl,tidy --dump DIR -O0 -c M.hs && out/simpl --uniques --show 5 DIR/M.*

`--ours` and `--theirs` print a program. `tests/simpl/Corners.hs` has the forms that real packages hardly use.

| Programs | Modules the same after each pass |
|---|---|
| `ghc` | 744 of 752 |
| 34 other packages in GHC's own source | 1,042 of 1,048 |
| 134 packages from Hackage | 1,340 of 1,346 |
| 6,695 programs of GHC's test suite | all but one |

The 8, 6 and 5 of the others switch on `-O` or one of its passes. The last one of Hackage and that of the test suite import such a module.

## Speed

The simplifier takes a quarter to a third of GHC's time, the simple optimiser and tidying less (milliseconds, from `out/simpl --times`):

| Module | Simple optimiser | Simplifier | GHC's simplifier | Tidying | GHC's tidying |
|---|---|---|---|---|---|
| `GHC.Hs.Instances` | 53 | 460 | 1,804 | 38 | 196 |
| `GHC.Parser` | 14 | 98 | 320 | 7 | 29 |
| `GHC.Driver.Session` | 18 | 76 | 374 | 9 | 22 |
| `GHC.Core.Opt.Simplify.Iteration` | 2 | 8 | 22 | 1 | 2 |

**Bindings that didn't change are taken over** (`simpl/again.blood`). GHC simplifies the whole program up to four times, as long as anything changes, and rounds 3 and 4 make
almost only what was there before. A binding, at the top or nested, is kept if simplifying it took no tick and no new name. A later round takes the result over if the occurrence analyser finds
the same binding again (`Again.compare`), and if each free variable is still the very same `Var`, with the same unfolding and arity (`Again.is_current`). A binding that is simplified and comes
out as in the round before gets that round's `Var` (`Again.as_before`), or nothing that mentions it could be taken over. Steps of the four rounds on Cubix's 20 most expensive modules, in
millions: 2.66, 2.51, 2.31 and 0.46 before, now 1.16, 0.96, 0.35 and 0.08. The first round has fewer because a call and all its arguments are one step.

**What was made for one binding at the top is given back** once it is done (`Simplifier.release`), if nothing that comes later needs it. A big module filled a gigabyte in each round
otherwise. Expressions stay, and an application whose parts didn't change is the old node again (`Store.app_again`).

Templates of unfoldings that were read from interface files are analysed when somebody asks for them (`s.unfolding_template(u)`), as GHC does: most never are.

**What GHC works out from a type is remembered by the type's number** (`Store.number_of`, `core/numbers.blood`: equal types have the same one). `type_arity` does so from the simplifier to
the end of tidying, and CoreToStg for how values of a type are held. GHC looks through newtypes for both each time; a parser made by happy has ten thousand functions of a few types. A number
doesn't tell the kind of a variable, nor a type of this module from the one in its `hs-boot` file: `is_told_by_number` says when that matters.

**Tidying keeps the top level in two arrays** (`TidiedTop`, `core/tidy.blood`): which names are taken, and what became of each function. Only what is bound inside a function goes into
persistent maps.

**Coercions are optimised once.** In data types à la carte (Cubix, `KnownNat (Position f fs)`) a coercion can have hundreds of nodes, and GHC optimises it in each round and
each time its unfolding is used. `opt_coercion` remembers what became of a coercion whose variables all stay as they are, and answers with the coercion itself if nothing changed. The types on
both sides are remembered as well (`coercion_l_kind`, `coercion_r_kind`). Both hold only for coercions that nothing can change later (`is_lasting_co`): no unification variable, no role or
type that waits. It saved 43 % of the simple optimiser and 15 % of the simplifier for Cubix's 20 most expensive modules. If only a part changes, the other parts stay the nodes they were,
and before two sides are compared, a look at their type constructors tells most of them apart (`are_tops_apart`).

## Missing

- The passes that only `-O` runs. A module that asks for one is refused.
- Ticks of `-g`, `-prof` and `-fhpc`: only those of `SCC` are there.
