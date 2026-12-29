# The desugarer

`src/exact/ds` turns a typechecked module into a Core program, as `GHC.HsToCore` does. Its functions are methods of `Tc`, because splices are desugared
in the middle of type checking ([typecheck.md](typecheck.md)).

    tc.ds.flags = flags                 // a `CoreFlags`; also needed: `tc.gbl.{module_, exts, keep}`
    let guts = tc.de_sugar(m)?          // `m` is a `TcModule`, the result a `ModGuts`. The simple optimiser comes next (simpl.md).

| File | From `compiler/GHC/HsToCore` | What it does |
|---|---|---|
| `module` | `HsToCore.hs` | the whole module: bindings, rules, foreign declarations, what is exported and kept |
| `binds`, `rules` | `Binds` | bindings, generalised ones too; `SPECIALISE` pragmas and `RULES` |
| `evidence` | `Binds` | dictionaries, casts and `Typeable` evidence: `ds_hs_wrapper`, `ds_ev_binds` |
| `expr`, `do`, `list_comp`, `fraction` | `Expr`, `ListComp`, `Match.Literal` | expressions, statements, comprehensions |
| `match`, `group`, `match_con`, `match_lit`, `guarded` | `Match`, `Match.*`, `GuardedRHSs` | equations with patterns become decision trees |
| `result` | `Utils`, `Monad` | `MatchResult` (a tree that still lacks what to do on failure) and `DsWrap` (something around an expression) |
| `foreign`, `foreign_c` | `Foreign.*` | foreign imports and exports, and the C source that they need |
| `warnings` | `Expr`, `Match.Literal` | what the desugarer warns about (`tc.warnings`, [messages.md](messages.md)) |
| `arrows` | `Arrows` | `proc` expressions |
| `quote`, `quote_expr`, `quote_type`, `quote_decl` | `Quote` | Template Haskell quotations, also those of `DeriveLift`: Core that builds the quoted syntax |
| `utils`, `monad` | `Utils`, `Monad` | selectors, calls of `patError` and its like, new variables |

`src/exact/ppr` lays out text as GHC does: patterns, with the types and expressions in them, appear in the messages of programs that fail to match, so they are
part of the object file. Error messages and dumps come from there too ([exact.md](exact.md)).

**Where GHC passes functions around, we build small trees.** GHC's `MatchResult` and `CoreExpr -> CoreExpr` are closures that run at the end; new variables get their
numbers at that point. `run_match_result` and `ds_wrap` walk our trees at the same moment, in the same order.

## Good to know

- **Another program for each way to fail.** Which binding becomes a `fail_1` function, and which default is written out, depends on whether the failure is used
  more than once and whether it is an atom.
- **A command is desugared in two steps.** GHC builds the arrow of a command and finds the variables it uses at the same time, by feeding a result back into the
  function that makes it. Here `ds_cmd` finds the variables and takes the unique numbers, and `cmd_code` builds the arrow when it is known what comes in.
- **`{-# SCC f #-}` leaves a tick without `-prof`.** The type checker puts it on the binding (`scc` of `FunBind`).
- **C wrappers of `capi` imports are numbered** with the type checker's counter, which every `foreign export` moves on.
- **The pattern-match checker runs at every match** and takes unique numbers there ([pmc.md](pmc.md)).
- **A function that is looked up by name is read later** (`dsLookupGlobalId`, `dsLookupTyCon`). Its interface file is opened at once, but its declaration is read
  when something looks at the function, which usually is the occurrence analyser at the end of desugaring, and reading takes unique numbers. `Store.id_later` gives such
  a function: only its name is known (`IdDetails.Unread`) until `look_at_id` reads the rest. `known_con_later` and `known_ty_later` do the same for constructors and types,
  `last_arg_later` and `expr_type_later` for types that GHC works out late.
- **Looking at an application looks at its arguments too,** because `mkCoreAppTyped` asks of each whether it is a type. A string among them reads both functions that
  unpack strings. So a string is read early where the checker desugars a guard, or where evidence is built from it: `Store.force_expr` does this.
- **An `INLINE` function is eta-expanded at the first look, and so is its unfolding made** (`makeCorePair` is lazy in both). The occurrence analyser looks, first at
  the right side and then at the unfolding. Whoever goes through a binding of the desugarer's before that takes `Store.right_side(pair)`, not `pair.rhs`:
  `expand_later` has noted there that lambdas are missing. Such an unfolding is a `LaterUnfolding.Written`.
- **The function of a `SPECIALISE` pragma is the exported one,** with its pragma and its unfolding: for an instance, the dictionary function with its operations (`ds_specs`). The unfolding
  of the specialised function is only made when something looks at it, and for an imported function the right side, too (`LaterUnfolding.Specialised`).
- **Variables for the parts of unpacked fields get their numbers later too**: when the occurrence analyser comes to the alternative that has them (`LateVars`).

Not ported: coverage and profiling, and the text of an `SCC` pragma, a local pattern synonym or a quoted declaration inside a view
pattern that may fail lazily. Such modules end with a `Stop` that isn't an error, and GHC compiles them.

## Tests

    tests/ds/run.sh                            # stored programs, 2 seconds
    tests/ds/run.sh --programs FILE.hs..       # single programs, compiled with GHC
    tests/ds/run.sh --ghc async-2.2.6 ..       # packages of the corpus

`blood build fhc.exact.core.dstool.main -o out/ds` builds the tool: `out/ds M.tc` desugars GHC's typechecked module and compares with `M.dsraw`.

| Programs | The same | Different | Not ported |
|---|---|---|---|
| Hackage corpus | 1,345 | 0 | 1 (text of a type in a pattern) |
| GHC's own packages without `ghc` | 1,045 | 0 | 3 |
| Package `ghc` | 742 | 0 | 10 (texts of patterns) |
| Programs of GHC's test suite with quotations | 303 (324 modules) | 0 | 0 |
| Its programs with `proc` that GHC compiles | 39 | 0 | 0 |

Of GHC's own packages only those with quotations (bytestring, containers, filepath, template-haskell) were compared again after quotations were ported.
The test suite has 404 programs with quotations; 101 of them don't compile, most because they test an error.
