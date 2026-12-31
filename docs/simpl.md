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
| `constant_fold`, `num_folding`, `case_folding` | `Core.Opt.ConstantFold` | the rules GHC has built in; with `-O` also `x + 1 + 2` and `case x +# 1# of` |
| `rules` | `Core.Rules` | the `RULES` of the program and of the modules below it |
| `float_out` | `Core.Opt.SetLevels`, `.FloatOut` | moves what is the same in each call out of functions, and constants to the top level; without `-O` only for `StaticPointers` |
| `static_ptr` | `Iface.Tidy.StaticPtrTable` | the values of static forms, and the C code that registers them |
| `tidy_program`, `tidy_core` | `Iface.Tidy`, `Core.Tidy` | which functions other modules see, final names, and what is said about each variable |

Only with `-O` or `-O2`:

| File | From `compiler/GHC/Core/Opt/` | What it does |
|---|---|---|
| `specialise` | `Specialise` | copies overloaded functions for the types they are called at, and makes rules that use the copies |
| `float_in` | `FloatIn` | moves bindings to where they are used |
| `call_arity` | `CallArity` | finds functions that all callers give more arguments than they have lambdas |
| `dmd_anal`, `dmds`, `unbox` | `DmdAnal`, `../../Types/Demand`, `WorkWrap.Utils` | how often each variable is evaluated, and which parts of it |
| `cpr_anal` | `CprAnal`, `../../Types/Cpr` | which functions always build their result anew |
| `work_wrap` | `WorkWrap`, `WorkWrap.Utils` | splits a function into a worker with unboxed arguments and results, and a wrapper that is inlined |
| `exitify` | `Exitify` | moves what a loop does at its end out of the loop |
| `cse` | `CSE` | computes the same thing once |
| `liberate_case` | `LiberateCase` | unrolls a recursive function once if it looks at a variable from outside |
| `spec_constr` | `SpecConstr` | copies recursive functions for arguments whose constructor is known |
| `static_args` | `StaticArgs` | makes a recursive function a loop without the arguments that never change; only with `-fstatic-argument-transformation` |
| `free_sets` | | the free variables of each part of an expression, for `float_in` and `exitify` |

What other passes need as well is in `src/exact/core` ([core.md](core.md)): `Core.{FVs,Subst,Utils,Make,Unfold,Opt.Arity,Unify}` and so on.

`Simplifier.run` is one loop for `simplExprF`, `rebuild` and all they call: what is left to do with an expression is a linked list (`SimplCont`), and what GHC
does after a recursive call returns is on `Simplifier.frames`. So deeply nested programs need no stack.

## What runs at `-O0`

1. The simple optimiser, in the desugarer. It breaks loops by the same scores as the simplifier, with one difference: in the evidence of the whole module (`ModGuts.evidence`) a use of the
   module's own instance doesn't count as a constructor application. GHC zonks this evidence before the instances, so they have no `dfunInlinePragma` there yet.
2. One pass of the simplifier in the phase `Final`. It ends with the first round that changes nothing, at the latest with the fourth. With `-fenable-rewrite-rules`
   in a module the phases 2, 1 and 0 come before it; the rules of programs are used then.
3. Tidying.

With `StaticPointers` two passes come before step 2: a run of the simplifier in its first phase (`simpl_gently`), and `float_outwards`, which gives every static form a name at
the top level. It moves constant expressions as well, so such a module has more top-level bindings than its neighbours.

**On at `-O0`:** eta-expansion, eta-reduction, inlining what is used once (`-fsimpl-pre-inlining`), floating bindings out of right-hand sides, and the built-in
rules: arithmetic with literals, `seq`, class methods of known instances, `unpackFoldrCString#`.

**Off:** everything that looks into imported functions, folding with variables (`x + 1 + 2`), `caseRules`, merging nested cases. Functions of other modules
have arity 0 here and no unfoldings, apart from constructors, class methods, primitive operations and what GHC knows by heart.

## What runs at `-O` and `-O2`

`CoreFlags.core_to_do()` lists the passes, and `s.core_pass(mut guts, pass)` runs one. Those of `-O2` alone are marked. A module can also ask
for single passes, or for those that no level has (`-fstatic-argument-transformation`, `-flate-specialise`, `-flate-dmd-anal`):

1. simplifier (`simpl_gently`), Specialise, FloatOut, simplifier in the phases 2, 1 and 0, FloatIn, CallArity, simplifier
2. demand analysis, CPR analysis, worker/wrapper, simplifier
3. Exitify, FloatOut (now calls with more arguments than the function's arity, too), CSE, FloatIn, simplifier
4. LiberateCase\*, simplifier\*, SpecConstr\*, simplifier\*, CSE\*, simplifier\*, demand analysis

**Interface and object come out as GHC's in every byte**: those of all 14 modules in GHC's own packages that ask for `-O` or one of its passes, and those of whole packages (see "Tests").
A module with an option that isn't ported goes to GHC as a whole (`Flags.lacks`).

**With `-O` the simplifier sees what interface files say about functions**: unfoldings, rules, arities, strictness (`s.hi.pragmas`). Each is read when something first
looks at it. `s.open_unfolding(at)` reads an unfolding and everything in it: every pass that goes through a stable one must use it.

**Nothing may loop.** Each pass counts how deeply it is nested, SpecConstr and Specialise also their steps, and all give up with `s.panic`.

## What GHC does in an unexpected way

- **CSE misses some expressions.** GHC's `CoreMap` compares a key as a whole while it has only one, and branches on the parts of its keys once it has more. The two ways disagree about
  a `let` that isn't recursive, about coercions as arguments, and about types that name a variable of their own below a cast. So the first proof of `Bool ~ Bool` in a module may be lost, and GHC
  makes a second one. The map also tells the variables of a key apart by the number of binders around them, counted from the outside: two functions that begin alike, but with groups of
  local functions of different size, share nothing from the first variable on (`Store.enter_level`). fhc has the same map (`core/core_map.blood`) and asks it wherever that matters. All
  other lookups go through a map by a hash (`Cse.find`).
- **CSE and SpecConstr read declarations.** Comparing `Nothing @UserID` with `Nothing @GroupID` asks what the two synonyms mean, and that may be the first time anybody does. It takes unique
  numbers, so fhc compares the same parts in the same order, and leaves the parts of a type that nobody looks at (`expand_synonyms_later`).
- **A call knows the rewrite rules from before its arguments.** Simplifying an argument can open an interface file with rules for the function that is called. They count from the next look on
  (`ArgInfo.rules_until`).
- **Matching a rule looks at an argument only as far as the template goes.** For a template with a lambda and a function with an unfolding GHC optimizes the unfolding applied to its
  arguments (`exprIsLambda_maybe`). That result is lazy, and the match mostly fails early, so the call stacks in it are never read. Our optimizer has a mode for that
  (`SimpleOpt.lazy`): `settle` works out the outermost part of an expression, `settle_inside` all of it.
- **Nobody asks what is in scope when a coercion is pushed into a constructor** (`pushCoDataCon`): the substitution is mostly empty. So `Scope` keeps the coercions that would tell, and works
  the set out when it is needed (`Store.force`).
- **Joining two ordered maps puts the shorter one into the longer one**, so the order of joined bags in Specialise depends on their sizes (`Maps.dplus`).
- **A join point's `let` ends the continuation without `-fcase-of-case`**, as in the first run of the simplifier: what comes after it is done outside.
- **Rules of the module count even if they are never used**: a function that has some gets its arguments simplified as if a rule might match.
- **A binding that FloatOut moves keeps the type that its expression had before parts of it moved out** (`Floated.ty`). What is left can have the same type in another form, `String` instead of
  `[Char]`.
- **The simple optimiser rebuilds the type of each binder once it has replaced anything,** types without variables included, and drops casts in them that do nothing. The simplifier leaves such
  types alone (`s.subst_id_type_always`).
- **A worker passes a text instead of an argument that nobody uses.** The text names the argument's type as a dump prints it: `Type` instead of `*`, and with casts (`s.absent_message`).
- **`uniqAway` depends on everything in scope**: it takes the number after the greatest one below the end of tag `X`. A scope with one variable too many gives other names.
- **Tidying numbers functions in the order in which they are found** from the exported ones on, those sorted by name. Local functions are visible from outside only if an
  exported unfolding mentions them, and at `-O0` only compulsory unfoldings are exported.
- **Family instances matter**: `improveSeq` replaces the binder of a `seq` on a data family by one of the representation type.
- **GHC never evaluates some endless substitutions.** `niFixSubst` may go in a circle where nothing asks for its result. Ours counts steps and gives up.
- **`{-# SCC f #-}` on a function leaves a tick in Core**, also without `-prof`.
- **The alternatives of a `case` are analysed from the last to the first** (`foldr orUDs`, as GHC's optimizer has compiled it), so the constructors in the last one are the first to
  be read from their interface files.
- **A pass sees only the family instances of interface files that were open when it began**, and each round of the simplifier takes stock again (`Store.fix_instances`). The
  type checker and the desugarer ask anew each time.
- **How many arguments all callers give a function (`CallArity`) counts for one round of the simplifier.** After it nobody knows that any more, so the next round may give the function
  its old arity back.
- **With `--make`, a module that switches on `-O` changes those that import it**, even at `-O0`: they see its unfoldings, strictness and rules, which its interface
  file hides. With `-c` they don't.
- **The simplifier gives up** ("Simplifier ticks exhausted") after a number of steps that depends on the program's size (`-fsimpl-tick-factor`); so does ours, at the same step.

## Numbers

The simplifier takes unique numbers for the binders it makes, tidying takes one for each top-level name that isn't visible from outside yet. Occurrence analysis,
the simple optimiser and substitutions take none of their own. But they are often the first to look at something that GHC has put off, and then it takes its numbers:

| Put off | Until |
|---|---|
| the variables of a pattern in an unfolding from an interface file | the occurrence analyser comes to the pattern, or something looks up a local variable in its arm ([hi.md](hi.md), `look_at_late_alt`) |
| the variables for the parts of a result that a worker returns unboxed | the next pass goes through the program. If the function isn't divided in the end, they never get any (`size_late`) |
| how the constructor of such a result stores its fields | the function is divided |
| the operations of a dictionary function that is an argument under a cast | something asks for one of them. The cast around it comes after that (`s.arg_cast`) |
| the variables of patterns in an `INLINE` function without its lambdas | the search for the function's free variables comes to the pattern (`LateVars.walks`) |
| the types of the variables that eta expansion adds | the simplifier has added them: it looks at all of them at once. CorePrep is lazier ([tostg.md](tostg.md)) |
| the type of an argument, when somebody works out how large a function is | the argument gets a discount (`s.add_discount`) |
| in an unfolding that a rule is matched against: the right side and the body of a `let`, what a `case` examines, the body under a cast | the match comes to it (`SimpleOpt.settle_for_type`) |
| the variables for a constructor's fields where `case dataToTag# x of` becomes `case x of` | something looks at the pattern: a `case` around it that may be an identity, the arity of the function, another turn of the simplifier; at the latest the next pass or round, which goes through the program first. If the `case` merges into one that has the constructor already, they never get any (`waiting_pat_vars`) |
| the variables that a pattern has for unpacked fields | the occurrence analyser comes to it (`look_at_late`) |
| the variables of the arm that `refineDefaultAlt` makes of a default | the simplifier uses the arm. They come one by one, and each type is looked at before the next number is taken (`LatePat`) |
| types and declarations in interface files ([hi.md](hi.md)) | something looks at them: `tryEtaReduce` at the type of a body only once an argument fits, `rebuildCall` at a function's result type only after the last argument it knows about |
| the coercion of a newtype whose constructor a match takes off, if its declaration is unread (`s.unwrap_newtype_later`) | the occurrence analyser comes to it, so never if nothing uses the field. Before that `exprType` looks at it for a `let` around the match, and `needsCaseBinding` if the field may be unlifted (`s.look_at_cast`) |
| what `makeTrivial` finds out about the variables that it makes | all arguments have theirs (`finish_named`) |
| the values of bindings at the top level, for SpecConstr | a later binding looks at its environment. Nobody asks for the last ones (`values_so_far`) |
| the numbers of local functions that move to the top level | something looks at them, or at the levels of an expression inside their scope (`look_at_levels`) |
| comparing the demand on a dictionary that a `\` takes with its type, if nobody calls the `\` where it stands | the whole pass is over. The rounds of the demand analysis before the last one read nothing for it (`DmdAnal.unasked`) |

The simple optimiser itself is lazy in GHC. `coreBindsSize` is the first to look at all of its result, from the first binding to the last, before the first round of the simplifier.

## Tests

    tests/simpl/run.sh                                 # stored programs, 1 second
    tests/simpl/run.sh --programs FILE.hs..            # single programs, compiled with GHC
    tests/simpl/run.sh --ghc async-2.2.6               # packages
    tests/simpl/run.sh --literals primops.txt.pp       # every primitive operation on many literals
    tests/simpl/run.sh --passes FILE.hs..              # all passes of `-O2` on single programs

All compare the whole program after each pass, with types, all that is known about each variable, and unique numbers. By hand:

    tools/oracle/stages/build.sh && blood build fhc.exact.core.simpltool.main -o out/simpl
    out/stages --stage dsraw,ds,simpl,tidy --dump DIR -O0 -c M.hs && out/simpl --uniques --show 5 DIR/M.*

`--ours` and `--theirs` print a program. `tests/simpl/Corners.hs` has the forms that real packages hardly use.

Whole packages from Hackage with `-O1` and `-O2`, compiled from source, both files of each module compared with those of `ghc -c`:

| | `-O1` | `-O2` |
|---|---|---|
| Packages | 74 | 131 |
| Packages in which all files are GHC's in every byte | 73 | 129 |
| Interfaces that are GHC's | 462 of 462 | 1,219 of 1,219 |
| Objects that are GHC's | 462 of 462 | 1,217 of 1,217 |
| Modules that aren't ported | 1 | 2 |

containers, text, vector, aeson and lens are among them, with both levels. The modules that aren't ported ask for `-ddump-simpl` or have splices, which the tool for this comparison doesn't
run.

With `-O0`:

| Programs | Modules the same after each pass |
|---|---|
| `ghc` | 744 of 752 |
| 34 other packages in GHC's own source | 1,042 of 1,048 |
| 134 packages from Hackage | 1,340 of 1,346 |
| 6,695 programs of GHC's test suite | all but one |

8 modules of `ghc`, 6 of the other packages and 5 from Hackage switch on `-O` or one of its passes themselves. The last one from Hackage and the one of the test suite import such a module.

With `-O2`, single programs from the folders of GHC's test suite for these passes (`simplCore`, `stranal`, `cpranal`, `arityanal`, `callarity`, `simplStg`), compared as finished files:

| Programs that GHC compiles alone | 558 |
|---|---|
| both files are GHC's in every byte | 544 |
| not compiled: options such as `-g` and `-ddump-simpl`, and splices, which the tool for this comparison doesn't run | 14 |

**The passes of `-O2`, one after another, make GHC's program of all 14 modules** in GHC's own packages that ask for `-O` or one of its passes. Unique numbers aren't compared there,
because the exporter itself looks at things that GHC would look at later; its stage `counts` only writes how many GHC has taken before each step. Its stage `passes` writes the program before each pass (`M.p00`, `M.p01`, ..). `--in-turn` starts with `M.p00` and
gives each pass what ours made before; without it each pass gets GHC's program. `tests/simpl/Passes.hs` gives each of them something to do. By hand (`--join` names the interface files that
the programs may use, HOMES is a list of those of their own package):

    out/stages --stage passes --dump DIR -O2 -c M.hs
    out/simpl --join out/hi/builtin.things out/hi/index.txt HOMES --in-turn DIR/M.p*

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

- Ticks of `-g`, `-prof` and `-fhpc`: only those of `SCC` are there.
