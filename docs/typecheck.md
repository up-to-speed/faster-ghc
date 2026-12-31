# The state of the front end

The renamer, the type checker and the desugarer call each other: the renamer runs splices, the type checker renames derived code, and splices are
desugared in the middle of both. So all three are methods of one struct, `Tc` (`src/exact/tc/env.blood`), named `rn_*`, `tc_*` and `ds_*`
where GHC's name has no prefix of its own. `tc.s` is the `Store` with names, types and trees ([core.md](core.md), [syntax.md](syntax.md)).

## How GHC's monad maps to it

| GHC | Here |
|---|---|
| `TcM a` | a method of `Tc` with `mut`, which `fails { Stop }` if it can fail |
| `TcGblEnv` and its references | `tc.gbl`, plain fields |
| `TcLclEnv` | `tc.lcl`, a small value: `let outer = tc.lcl; tc.lcl.level += 1; ..; tc.lcl = outer` |
| `TcRef`s in `TcLclEnv` | slots of `tc.lies`, `tc.usages`, `tc.pending`; `tc.lcl` has the slot's number |
| `captureConstraints m` | `let c = tc.begin_capture(); ..; let wanted = tc.end_capture(c)` |
| `tcCollectingUsage m` | `tc.begin_usage()`, `tc.end_usage(u)` |
| `setSrcSpan l m` | `let outer = tc.lcl; tc.at(l); ..; tc.lcl = outer` |
| `newUnique` | `tc.new_unique()` |
| `Bag a` | `Bag<T>`: `tc.s.hs.{unit_bag, join, snoc, cons, elems}` |
| `addErrTc err` | `tc.tc_err("TcRnX", CODE, "text with %", [.Name(n)])`: notes the error and goes on ([messages.md](messages.md)) |
| `failWithTc err` | `fail tc.fail_with(..)` with the same arguments: notes it and gives up |
| `failM` | `fail tc.stop_told()` |
| an error whose words we haven't ported | `fail tc.err("TcRnX")` |
| something we haven't ported | `fail tc.lacks("arrow notation")` |
| `recoverM r m`, `attemptM`, `mapAndRecoverM` | `let a = tc.begin_attempt(); m catch { e => { tc.recover(a, e)?; r } }; tc.end_attempt(a)` |
| `checkNoErrs m`, `askNoErrs m` | `let c = tc.begin_check(); ..; tc.end_check(c)?` or `tc.end_ask(c)` |
| `addErrCtxt` | `tc.push_ctxt(what)`; `tc.leave(outer)` takes it off again |
| `addDiagnostic` | `tc.warn_of("unused-imports", span, msg)` |
| `traceTc` | left out |
| `readMetaTyVar`, `writeMetaTyVar`, `CoercionHole`s | a variable's `MetaInfo` in the `Store`; `s.hole_value`, `s.set_hole_value` |

**Go on after an error where GHC does.** It tells as many errors as it finds in one run, so every place where it catches a failure needs an attempt here
(`tc/attempt.blood`). Only an error whose words we haven't ported ends the module at once: GHC then compiles it again and says everything. Where GHC tries something and only wants
to know whether it failed (`tcCheckGivens` of the pattern checker, `simplifyTop` of a hole), use `try .. catch`.

**Take unique numbers where GHC does, in its order**, even if the result is thrown away. The order in which GHC sorts bindings, constraints and
free variables often is that of the numbers.

## Functions that take a function

Where GHC passes code that runs inside of something, there are two functions here, `begin_..` and `end_..`, and the code lies between them.

| GHC | Here |
|---|---|
| levels, implications, skolems | the table at the top of `tc/unify.blood` |
| `tcPats pats $ thing`, one pattern in another | `let m = tc.pat_mark(); tc.begin_..; ..; tc.end_pats(m)` |
| statements of `do` | `tc.stmt_mark()`, `begin_stmts`, `end_stmts` |
| `tcLocalBinds binds thing` | `begin_local_binds`, `end_local_binds` |
| `tcSyntaxOp op args res thing` | `begin_syntax_op`, `end_syntax_op` |
| binders of `forall` | `begin_outer_tk_bndrs`, `begin_explicit_tk_bndrs`, `end_..` |

What GHC builds after the inner code returns (a wrapper, evidence) is allocated at `begin_..` as `.Missing` and filled at `end_..`.

## What GHC looks at late

GHC is lazy, so it often takes a number, or reads a declaration, long after the line of code that asks for it. Object files show the difference, so it happens here at the same
time ([hi.md](hi.md) has the rules for interface files). In the type checker this takes some care:

- **A number first, then the predicate.** `newEvVar pred` takes its number before anything looks at `pred`. If your code has to look at it before, take the number with
  `tc.new_unique()` and call `tc.ev_var_numbered(unique, pred)`.
- **An evidence variable's name waits, too,** and with it the synonym that a constraint such as `HasCallStack` may be. GHC looks at it when the solver puts the constraint into its
  work list, otherwise in the final zonk.
- **Which evidence a solved implication needs** is worked out when something looks at the list that `solveNestedImplications` gives back: `superClassesMightHelp`, the next round of
  the solver, the parent's `isSolvedWC`, or the end of the run. The last implication comes first.
- **What only the final zonk looks at** waits in `tc.unread`, in the order of the bindings it belongs to: numbers of the variables in wrappers (`newSysLocalIds`), types with an unread
  synonym, casts of patterns for data instances, the type of a method that an instance has no code for. Add bindings to the module with `tc.add_first` and `tc.add_last`, which keep that order. Names in the bindings for `Typeable` wait in
  `tc.unread_reps`.
- **Call stacks as evidence** stay `PushCall` nodes until `s.ev_term_at(t)` makes the expression: the solver asks for its free variables (`tc.look_at_needs`), or the zonk for all of it.
- **What inferring the context of a derived instance needs** is worked out when it is emitted (`PredSpec` in `tc/deriv_utils.blood`).
- **A given implicit parameter hides older dictionaries** only when somebody looks into the map (`tc.inert_dicts()`, `tc.solved_dicts()`): this reads superclasses, of the class with
  the largest unique first. (`mapMaybe` of a `Word64Map` looks at the right part of a node before the left.)
- **A newtype without parameters is derived for without reading its constructor.** GHC eta-reduces the right side of a newtype only if it has parameters, so what is inside stays a
  `LaterTy.Inside` until the derived code is renamed or its context is inferred.
- **The code of a derived instance is written when it is renamed**, but the names of its bindings outside of the instance (`$tT`, `$cC`, `$tag2con_T`, `$maxtag_T`) get their numbers with
  the instance (`tc.new_deriv_names`): those of standalone instances before the contexts of the others are inferred.
- **The check whether a class can be derived looks at the fields of every constructor**, also for `Lift`, which allows any type.
- **Which types get a `Typeable` binding** is worked out after everything that the bindings are made of has been looked up (`tc.type_reps`): it looks at the kinds of constructors.
- **The roles of a group of types** are inferred when something first asks for one of them: the check of role annotations (for every type that isn't a class), the comparison with
  the `hs-boot` file, the eta reduction of a newtype that has parameters, a representational equality, `deriving Functor`; at the latest the interface file. Inferring reads
  the synonyms in the constructors' fields. So ask with `s.tycon_roles(tc)`; `s.tycon(tc).roles` may have only what is written down.
- **The text of a type-level string or a label gets its number when something first looks at it**: `CmpSymbol`, a key in one of the solver's maps, two equal types (also a type and itself: `Store.compare_same`), the
  name of an instance, the evidence for `KnownSymbol` in a splice. The solver's maps stand in the order of these numbers, so in a record that sorts its labels from the last to the first, `#f3` comes before `#f2`.
  Strings from interface files got theirs when GHC opened the file, unless the module's own source has a name with the same text: `x ^. _2 + x ^. _1` puts `"_2"` first (`Store.string_key`).
  The names in the package databases come before all others: for `(r.place, r.time)` GHC finds `(HasField "time" r b, HasField "place" r a)`, because a package is called `time`
  (`ModuleSource.first_names`). fhc's own build reads these names only when a module has put several such texts in order. If they give another order, it stops there and compiles the module again, and it keeps what it has found out for the next build (`MetNames`).
  `Store.follow_texts` in `core/type_map.blood` switches this on for modules with such texts. All other texts get their numbers when GHC reads the source (`Parser.source_texts`: names, implicit
  parameters, C functions) or an interface file, and those of names and string literals in what a splice has made when it is converted. Texts inside a quotation get theirs when it is
  desugared (`core_string_lit`). The equations of a closed family are compared with those before
  them when the declaration is checked (`isDominatedBy`), but which of them contradict an equation GHC only asks when that one first applies (`cab_incomps` is lazy; `Store.apartness_check`).
- **An instance takes over the pragmas of the class's default methods** only if no splice stands between the class and the instance.
- **A check that only serves a warning** looks at nothing when the warning is off: ask `tc.gbl.warnings.has_name(flag)` where GHC asks `woptM`.

## The final zonk works in place

GHC's last pass over a module copies the tree without unification variables. Ours (`tc/zonk.blood`) changes everything that was made since
`let from = s.zonk_mark()`: `tc.zonk_top(from)?`. So nothing may keep a type of the module that should stay as it was.

## What is where

All in `src/exact/tc` unless the file has a folder.

| Files | From `compiler/GHC/` |
|---|---|
| `env`, `monad`, `lookup`, `origin`, `constraint`, `core/predicate` | `Tc/Types`, `Tc/Types/{LclEnv,BasicTypes,TH,Origin,Constraint}`, `Tc/Utils/{Monad,Env}`, `Core/Predicate` |
| `mtype`, `tc_type`, `instantiate`, `unify`, `concrete`, `usage` | `Tc/Utils/{TcMType,TcType,Instantiate,Unify,Concrete}`, `Core/UsageEnv` |
| `evidence`, `hs/tree`, `hs/bag` | `Tc/Types/Evidence` (`Wrapper`, `EvBinds`, `EvTerm`), `Data/Bag` |
| `module`, `boot` | `Tc/Module`, with the comparison of a module and its own `hs-boot` file |
| `tycl`, `tycl_knot`, `tycl_class`, `tycl_inst`, `tycl_methods`, `tycl_utils` | `Tc/TyCl`, `Tc/TyCl/{Class,Instance,Utils,Build}`: declarations of types, classes and instances |
| `validity`, `tycl_validity` | `Tc/Validity`, the checks at the end of `Tc/TyCl` |
| `hs_type`, `sig` | `Tc/Gen/{HsType,Sig}` |
| `expr`, `app`, `head`, `match`, `pat`, `record_update`, `syntax_op`, `arrow` | `Tc/Gen/{Expr,App,Head,Match,Pat,Arrow}` |
| `bind`, `pat_syn`, `foreign`, `rule` | `Tc/Gen/{Bind,Foreign,Rule,Default}`, `Tc/TyCl/PatSyn` |
| `splice` | `Tc/Gen/Splice`: quotes. `src/exact/th` runs splices and annotations (`Tc/Gen/Annotation`) |
| `solver`, `solve`, `solver_monad`, `inert`, `rewrite`, `equality`, `dict`, `fundeps` | `Tc/Solver`, `Tc/Solver/{Solve,Irred,Monad,InertSet,Rewrite,Equality,Dict}`, `Tc/Instance/FunDeps` |
| `class_inst`, `fam_inst`, `typeable` | `Tc/Instance/{Class,Family,Typeable}` |
| `deriv`, `deriv_*` | `Tc/Deriv`, `Tc/Deriv/*` ([deriving.md](deriving.md)) |
| `zonk`, `zonk_type` | `Tc/Zonk/*` |
| `group_dump`, `solve_dump`, `deriving_dump`, `deriv_dump`, `*tool` | ours: GHC's data for a part of a module, and programs that compare |

**Not ported:** `Unsatisfiable` given by a context, plugins, and everything that only words messages. `python3 -I tools/ported.py Tc/Utils/Monad Core/Coercion ..` lists the functions of a GHC module that have no counterpart.

## Tests

| Command | What is compared with GHC |
|---|---|
| `bash tests/hi/solve.sh PACKAGE..` | the solver, on GHC's constraints of each group of declarations |
| `bash tests/deriv/run.sh` | derived instances |
| `blood build fhc.exact.core.moduletool.main` | whole type-checked modules, from GHC's parsed tree |
| `bash tests/compile/run.sh` | whole modules, from the source to both files |
