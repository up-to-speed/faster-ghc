# The pattern-match checker

`src/exact/pmc` finds clauses that nothing reaches and values that no clause takes, as `GHC.HsToCore.Pmc` does. It also changes object files: its steps take unique
numbers from the counter that names local labels. So it runs where GHC's runs, even if all its warnings are off, and does everything in the same order and as often.

The desugarer calls it at every match ([ds.md](ds.md)):

    tc.pmc_matches(ctxt, vars, matches)?     // the clauses of a function or a case: what is known in each right-hand side
    tc.pmc_grhss(ctxt, rhs)?                 // guards alone
    tc.pmc_pat_bind(ctxt, x, pat)?           // one pattern

Warnings go to `tc.warnings` with what their texts need: the patterns, and the values that no clause takes ([messages.md](messages.md)).

| File | From `compiler/GHC/HsToCore/Pmc` | What it does |
|---|---|---|
| `pmc` | `Pmc.hs`, `Utils` | the ways in, what is known at a place of the program (`tc.ds.ldi`), which warnings to give |
| `desugar` | `Desugar` | patterns and guards become lists of simple steps: a constructor, a bang, a `let` |
| `check` | `Check` | follows the values through the steps |
| `solver` | `Solver` | adds what a step says to what is known |
| `inhabit` | `Solver` | finds out whether any value is left, and gives examples of what is left |
| `types`, `literal` | `Solver`, `Solver.Types` | which constructors make values of a type; when two literals are equal |
| `state` | `Types`, `Solver.Types` | the data: a `Nabla` is what is known about types and variables |
| `../tc/pattern_solver` | `GHC.Tc.Solver` | whether constraints contradict each other, by the type checker's solver |

## Good to know

- **A clause is desugared twice.** The checker desugars guards and view patterns itself, to know what they say, and that takes numbers as well.
- **Long-distance information is worked out late.** `tc.ds.ldi` names what is known at a place; GHC does the work when a match further in needs it, which may be never.
- **Copies of existential variables get their numbers late,** too: when GHC looks at them (`clone_late`, `look_at_type`). A `forall` in a field's type makes it look at all of them, because a
  substitution that meets one asks which variables are in scope (`ScopedVar`). So does one in the meaning of a type synonym, such as `type Lens s a = forall f. ..`, when GHC
  expands the synonym (`look_at_synonyms`).
- **A new variable's type is looked at when somebody first asks about the variable** (`lookupVarInfo`): `isCoVarType` then expands a type synonym. That holds only for variables that the
  checker makes itself (`mkPmId`): for a field that a pattern names or matches with `_`, GHC may never read what a synonym in its type means.
- **Whether a strict field can have a value is worked out once for each type** (`pm_instantiate`); after that, the answer comes with the numbers that GHC takes for the test. A module with 250 lenses
  for a record of 250 strict fields asks 62,500 times. Answers in which something known about types had a part aren't kept: for a constructor with a class constraint, GHC tests all other variables
  again.
- **Expressions that are equal share one variable** (`represent_core_expr`). GHC finds them in a map whose keys are lazy, and looking into a key can read superclasses, because
  dictionaries of one class at one type count as equal. A map with one key compares it with the expression, functions before arguments, and stops at the first difference. A map
  with more keys looks at the outermost part of all of them, the newest first. `core/core_map.blood` does the same looks, and `pmc/core_map.blood` skips them when hashes show the answer.
- **Lists of constructors are sorted as `Data.List.sortBy` does it,** step by step, because GHC's comparison isn't an order.
- **A `COMPLETE` pragma of another module is read when somebody looks at it.** That may open interface files, and their order counts, too. The names in it and the type it is for come
  first (`con_set_result`): that is enough to say that the set is for another type. The pattern synonyms themselves are read when somebody searches the set (`con_set`). A match on a constructor
  does that with all sets, also with those for other types, because it takes the constructor out of each (`mark_matched`).

## Tests

    tests/pmc/run.sh                                # stored programs
    tests/pmc/run.sh --programs FILE.hs..           # single programs, with all of the checker's warnings
    tests/pmc/run.sh --ghc async-2.2.6 ..           # packages of the corpus, with GHC's usual warnings

They compare the places of all warnings, and the desugarer's program with all unique numbers. For that, `WARM=1` makes `out/stages` desugar each module three times and dump
the third run: the first two have read all interface files, so the numbers of the third are the desugarer's own.

All 157 modules of GHC's own tests (`tests/pmcheck`) are right, with all of the checker's warnings and with GHC's usual ones.

**To find a difference,** compare who takes the numbers. GHC says it with `out/timeline OUT -O0 -ddump-ec-trace FILE.hs` (`tools/oracle/timeline`): each message of the checker comes with the counter.
